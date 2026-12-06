-- Arsilus: tabla del núcleo y utilidades seguras ante valores secretos. Los módulos (Arsilus_Healing,
-- Arsilus_Tank, Arsilus_Bags) la leen en el global Arsilus.
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

ns.name = addonName
-- Debe coincidir con "## Version" de las cinco TOC (tests/core/test_init.lua y tools/check.lua).
ns.version = "0.1.0"
-- Carpeta de las texturas propias (logo e iconos de la ventana), con el nombre real de la carpeta.
ns.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName) .. "\\Media\\"

-- Global del núcleo: lo leen los módulos al cargarse y sirve para /run. Los otros globales son ArsilusDB,
-- los SLASH_ARSILUS* y las funciones del desplegable de addons (UI/MinimapButton.lua).
Arsilus = ns

-- Traducciones: los ficheros de Locales rellenan esta tabla. Si falta una clave, se muestra la clave.
ns.L = setmetatable({}, {
  __index = function(_, key)
    return key
  end,
})

-- Errores y correcciones registrados para /ars diag. Nunca se tragan en silencio.
ns.Diagnostics = { errors = {}, reported = {} }

-- Solo sirve para elegir ruta de dibujo; jamás para leer el contenido de un secreto.
function ns.IsSecret(value)
  if issecretvalue then
    return issecretvalue(value) == true
  end
  return false
end

-- Un valor secreto no se puede comparar: cuenta como "no".
function ns.IsSet(value)
  return not ns.IsSecret(value) and value ~= nil and value ~= false
end

-- Rol asignado ("TANK", "HEALER", "DAMAGER", "NONE") o nil si no se sabe o llega secreto.
function ns.ReadableRole(unit)
  if not UnitGroupRolesAssigned then
    return nil
  end
  local role = UnitGroupRolesAssigned(unit)
  if ns.IsSecret(role) then
    return nil
  end
  return role
end

-- Tanque: rol de tanque o tanque principal de la banda.
function ns.IsTank(unit)
  if ns.ReadableRole(unit) == "TANK" then
    return true
  end
  if GetPartyAssignment and ns.IsSet(GetPartyAssignment("MAINTANK", unit)) then
    return true
  end
  return false
end

-- ¿Se pueden leer ahora las auras? Solo fuera de combate y cuando el cliente no las devuelve secretas.
-- Ojo: C_Secrets.HasSecretRestrictions() no vale para esto: dice si la versión del juego tiene
-- restricciones (en Forever, siempre), no si en este momento las auras salen como secretos.
function ns.CanReadAuras()
  if InCombatLockdown() then
    return false
  end
  if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() == true then
    return false
  end
  return C_UnitAuras ~= nil
end

function ns.DeepCopy(value)
  if type(value) ~= "table" then
    return value
  end
  local copy = {}
  for key, entry in pairs(value) do
    copy[ns.DeepCopy(key)] = ns.DeepCopy(entry)
  end
  return copy
end

function ns.Print(message)
  print("|cff33ff99Arsilus:|r " .. tostring(message))
end

-- La casilla de depuración vive en ArsilusDB.global.core (/ars debug).
function ns.Debug(message)
  local db = ns.Database and ns.Database.db
  if db and db.global.core.debug then
    ns.Print("[debug] " .. tostring(message))
  end
end

-- Guarda el error con su contexto y lo muestra en el chat la primera vez que aparece ese contexto.
function ns.RecordError(context, message)
  local errors = ns.Diagnostics.errors
  errors[#errors + 1] = { context = context, message = tostring(message) }
  if not ns.Diagnostics.reported[context] then
    ns.Diagnostics.reported[context] = true
    ns.Print(string.format(ns.L.ERROR_RECORDED, context, tostring(message)))
  end
end

function ns.CharacterKey()
  local name = UnitName("player")
  local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName()
  return tostring(name) .. "-" .. tostring(realm)
end

-- Registrar un evento que el cliente no conoce da error: se comprueba antes cuando la API existe.
function ns.IsEventValid(event)
  if C_EventUtils and C_EventUtils.IsEventValid then
    return C_EventUtils.IsEventValid(event) == true
  end
  return true
end

-- Une a una pieza del núcleo lo que le añade un módulo sin escribir en la tabla del núcleo: se lee primero lo
-- añadido y, si no está, lo de base. Las funciones de base llamadas con ":" sobre la unión reciben base como
-- self, así que lo que guardan se queda en la pieza del núcleo (que es la que ven los demás módulos).
function ns.Extend(base, additions)
  assert(getmetatable(additions) == nil, "Extend: additions already have a metatable")
  local wrappers = {}
  return setmetatable(additions, {
    __index = function(union, key)
      local value = base[key]
      if type(value) ~= "function" then
        return value
      end
      local wrapper = wrappers[value]
      if not wrapper then
        wrapper = function(first, ...)
          if first == union then
            return value(base, ...)
          end
          return value(first, ...)
        end
        wrappers[value] = wrapper
      end
      return wrapper
    end,
  })
end

-- Servicios del núcleo que los módulos usan con el mismo nombre (ns.Events, ns.Print…): así el código que
-- viene de Healsilus no cambia. Profiles no está: cada módulo recibe una vista con solo su apartado.
ns.SHARED_NAMES = {
  "IsSecret", "IsSet", "ReadableRole", "IsTank", "CanReadAuras", "DeepCopy", "Print", "Debug", "RecordError",
  "CharacterKey", "IsEventValid", "Extend", "Diagnostics", "Events", "CombatQueue", "Modules", "Media", "Curves",
  "Widgets", "Config", "Commands", "MinimapButton", "Serializer",
}

-- Por qué no funciona un módulo cuyo apartado no se pudo preparar, con su nombre (o la clave del apartado si aún
-- no se registró). Se arma al usarlo: Modules se carga después de este fichero.
local function SectionNotReadyText(section)
  local module = ns.Modules and ns.Modules.registered[section]
  return string.format(ns.L.SECTION_NOT_READY, module and module.label or tostring(section))
end

-- Prepara la tabla de un módulo: nombre, versión, carpeta de sus texturas, el núcleo (Core), los servicios
-- compartidos, traducciones propias que caen en las del núcleo, la vista de su apartado de los perfiles
-- (section) y RegisterTab, que pone sus pestañas en su grupo con su icono (Media/Icons/<clave>).
-- También la única comprobación de que su apartado está listo en esta sesión (si no se pudo preparar, el error
-- está en /ars diag y su Profiles.active es false), que se decide al entrar al mundo y no cambia después:
-- SectionReady la responde, RequireSection la exige a comandos y botones (si no, dice por qué y devuelve false)
-- y las pestañas sin su apartado solo dicen por qué y no se refrescan (sus controles leen y escriben el apartado).
-- La ventana se construye después de entrar al mundo, cuando ya se sabe.
function ns.Share(moduleNs, moduleName, section)
  assert(moduleNs.Core == nil, moduleName .. " is already shared")
  moduleNs.name = moduleName
  moduleNs.version = ns.version
  moduleNs.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(moduleName) .. "\\Media\\"
  moduleNs.Core = ns
  moduleNs.L = setmetatable({}, { __index = ns.L })
  for _, name in ipairs(ns.SHARED_NAMES) do
    moduleNs[name] = ns[name]
  end
  moduleNs.Profiles = ns.Profiles:View(section)
  function moduleNs.SectionReady()
    return ns.Database.IsReady(section)
  end
  function moduleNs.RequireSection()
    if moduleNs.SectionReady() then
      return true
    end
    ns.Print(SectionNotReadyText(section))
    return false
  end
  function moduleNs.RegisterTab(key, label, build, refresh)
    local function GuardedBuild(panel)
      if not moduleNs.SectionReady() then
        local note = ns.Widgets.Label(panel, SectionNotReadyText(section))
        note:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
        return
      end
      build(panel)
    end
    local GuardedRefresh = refresh and function(panel)
      if moduleNs.SectionReady() then
        refresh(panel)
      end
    end
    ns.Config:RegisterTab(key, label, GuardedBuild, GuardedRefresh, moduleNs.MEDIA_PATH .. "Icons\\" .. key, section)
  end
  return moduleNs
end
