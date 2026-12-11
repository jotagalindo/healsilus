-- Arsilus: tabla del núcleo y utilidades seguras ante valores secretos. Los módulos (Arsilus_Healing,
-- Arsilus_Tank, Arsilus_Bags, Arsilus_Power, Arsilus_Groups, Arsilus_GearScore) la leen en el global Arsilus.
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

ns.name = addonName
-- Debe coincidir con "## Version" de las ocho TOC (tests/core/test_init.lua y tools/check.lua).
ns.version = "0.3.0"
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

-- Errores y correcciones registrados para /ars diag. Nunca se tragan en silencio. distinct: fallos ya anotados por
-- ProtectOnce (contexto y mensaje).
ns.Diagnostics = { errors = {}, reported = {}, distinct = {} }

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

-- Resultado de pcall(action, ...): si salió bien, true y lo que devolvió la acción; si falló, el error se anota con
-- record(context, mensaje) y devuelve false y el mensaje.
local function Settle(record, context, ok, ...)
  if ok then
    return true, ...
  end
  local message = ...
  record(context, message)
  return false, message
end

-- La única forma de proteger una llamada en Arsilus y sus módulos: ejecuta action(...) y, si falla, anota el error
-- en /ars diag con context (RecordError) en vez de cortar lo que venga detrás. Devuelve true y lo que devuelva
-- action, o false y el mensaje del error.
function ns.Protect(context, action, ...)
  return Settle(ns.RecordError, context, pcall(action, ...))
end

-- Anota un fallo solo la primera vez que llega con ese contexto y ese mensaje.
local function RecordDistinctError(context, message)
  local key = tostring(context) .. "\n" .. tostring(message)
  if not ns.Diagnostics.distinct[key] then
    ns.Diagnostics.distinct[key] = true
    ns.RecordError(context, message)
  end
end

-- Como Protect, para lo que se repite sin parar (el repaso de las placas cada 0,3 s): cada fallo distinto se anota
-- una sola vez y no llena /ars diag con el mismo error.
function ns.ProtectOnce(context, action, ...)
  return Settle(RecordDistinctError, context, pcall(action, ...))
end

-- Un carácter UTF-8: su primer byte y los de continuación (0x80-0xBF) que lo siguen. Una letra rusa o una "ñ" son
-- dos bytes: # y string.sub cuentan bytes y pueden partir una letra por la mitad.
local UTF8_CHARACTER = "[%z\1-\127\194-\244][\128-\191]*"
local UTF8_CHARACTER_AT = "()(" .. UTF8_CHARACTER .. ")"

-- Letras de un texto legible (lo que escribe el usuario, como el nombre de un estilo). Nunca con un secreto: no se
-- puede medir. Los nombres de jugador van tal cual a su texto, que los corta el cliente con "…".
function ns.Utf8Length(text)
  local count = 0
  for _ in string.gmatch(text, UTF8_CHARACTER) do
    count = count + 1
  end
  return count
end

-- Las primeras letras de un texto legible (characters como mucho), sin partir ninguna.
function ns.Utf8Prefix(text, characters)
  local count, finish = 0, 0
  for start, character in string.gmatch(text, UTF8_CHARACTER_AT) do
    if count >= characters then
      break
    end
    count = count + 1
    finish = start + #character - 1
  end
  return string.sub(text, 1, finish)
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
-- viene de Healsilus no cambia. Profiles no está: cada módulo con apartado recibe una vista con solo el suyo.
ns.SHARED_NAMES = {
  "IsSecret", "IsSet", "ReadableRole", "IsTank", "CanReadAuras", "DeepCopy", "Print", "Debug", "RecordError",
  "Protect", "ProtectOnce", "Utf8Length", "Utf8Prefix", "CharacterKey", "IsEventValid", "Extend", "Diagnostics", "Events", "CombatQueue",
  "Modules", "Media", "Curves", "Theme", "Widgets", "Config", "Commands", "MinimapButton", "Serializer",
}

-- Por qué no funciona un módulo cuyo apartado no se pudo preparar, con su nombre (o la clave del apartado si aún
-- no se registró). Se arma al usarlo: Modules se carga después de este fichero.
local function SectionNotReadyText(section)
  local module = ns.Modules and ns.Modules.registered[section]
  return string.format(ns.L.SECTION_NOT_READY, module and module.label or tostring(section))
end

-- Prepara la tabla de un módulo: nombre, versión, carpeta de sus texturas, el núcleo (Core), los servicios
-- compartidos, traducciones propias que caen en las del núcleo, IsEnabled (¿encendido en este personaje? Lo pregunta
-- a la tabla Modules compartida) y RegisterTab, que pone sus pestañas en su grupo con su icono (el que se dé o, si
-- no, Media/Icons/<clave de la pestaña>). key: la clave del módulo en Modules.Register, la de su grupo en la ventana
-- y la de su apartado de los perfiles.
-- options.section = false: módulo sin apartado en los perfiles (Bolsas guarda todo en su variable de la cuenta). No
-- recibe vista de los perfiles ni SectionReady/RequireSection: nada suyo puede quedar sin preparar en el núcleo, y así
-- una llamada por error falla a la vista en vez de dar por listo un apartado que no existe. Sus pestañas se
-- construyen tal cual y se refrescan también sin perfil activo (needsProfile = false en Config:RegisterTab).
-- Con apartado (lo de serie): la vista de los perfiles con solo el suyo (Profiles) y la única comprobación de que está
-- listo en esta sesión (si no se pudo preparar, el error está en /ars diag y su Profiles.active es false), que se
-- decide al entrar al mundo y no cambia después: SectionReady la responde, RequireSection la exige a comandos y
-- botones (si no, dice por qué y devuelve false) y las pestañas sin su apartado solo dicen por qué y no se refrescan
-- (sus controles leen y escriben el apartado); con él, se refrescan solo con perfil activo, como las del núcleo que
-- lo leen. La ventana se construye después de entrar al mundo, cuando ya se sabe.
function ns.Share(moduleNs, moduleName, key, options)
  assert(moduleNs.Core == nil, moduleName .. " is already shared")
  moduleNs.name = moduleName
  moduleNs.version = ns.version
  moduleNs.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(moduleName) .. "\\Media\\"
  moduleNs.Core = ns
  moduleNs.L = setmetatable({}, { __index = ns.L })
  for _, name in ipairs(ns.SHARED_NAMES) do
    moduleNs[name] = ns[name]
  end
  function moduleNs.IsEnabled()
    return moduleNs.Modules.IsEnabled(key)
  end
  local function AddTab(tabKey, label, build, refresh, icon, tabOptions)
    ns.Config:RegisterTab(tabKey, label, build, refresh, icon or (moduleNs.MEDIA_PATH .. "Icons\\" .. tabKey), key,
      tabOptions)
  end
  if options and options.section == false then
    function moduleNs.RegisterTab(tabKey, label, build, refresh, icon)
      AddTab(tabKey, label, build, refresh, icon, { needsProfile = false })
    end
    return moduleNs
  end
  local section = key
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
  function moduleNs.RegisterTab(tabKey, label, build, refresh, icon)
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
    AddTab(tabKey, label, GuardedBuild, GuardedRefresh, icon)
  end
  return moduleNs
end
