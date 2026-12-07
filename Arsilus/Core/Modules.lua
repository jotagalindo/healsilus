-- Interruptor de cada módulo (Curación, Tanque, Bolsas): se enciende y se apaga al momento, sin recargar, y se
-- guarda por personaje en ArsilusDB.characters[PJ].disabledModules. Lo usan la pestaña Módulos, el menú del
-- botón del minimapa y /ars on|off.
local _, ns = ...
local L = ns.L

-- registered: clave → { label, order, deferredInCombat, setEnabled }; order: claves en su orden; notApplied:
-- módulos cuyo último cambio se guardó pero falló al aplicarse (clave → true, hasta que otro cambio salga bien).
local Modules = { registered = {}, order = {}, notApplied = {} }
ns.Modules = Modules

local function ByOrder(left, right)
  local first, second = Modules.registered[left], Modules.registered[right]
  if first.order ~= second.order then
    return first.order < second.order
  end
  return left < right
end

-- options: label (nombre que se ve), order (puesto en las listas y en la ventana), deferredInCombat (el módulo
-- aplica el cambio al salir de combate: se avisa) y setEnabled(enabled), que aplica al momento el estado que recibe
-- (el que SetEnabled acaba de guardar: lo que el módulo lea después con IsEnabled es lo mismo); lo que espera a
-- salir de combate aplica el de la última llamada.
-- Registra también el grupo del módulo en la ventana, con la misma clave, nombre y orden. Todo se comprueba y el
-- grupo se registra antes de guardar nada: si algo falla, el módulo no queda registrado a medias.
function Modules.Register(key, options)
  if type(key) ~= "string" or Modules.registered[key] then
    error("Arsilus: module " .. tostring(key) .. " registered twice or without a key")
  end
  if type(options.label) ~= "string" then
    error("Arsilus: module " .. key .. " needs a label")
  end
  if type(options.order) ~= "number" then
    error("Arsilus: module " .. key .. " needs a number as its order")
  end
  if type(options.setEnabled) ~= "function" then
    error("Arsilus: module " .. key .. " needs setEnabled")
  end
  ns.Config:RegisterGroup(key, options.label, options.order)
  Modules.registered[key] = {
    label = options.label, order = options.order, deferredInCombat = options.deferredInCombat == true,
    setEnabled = options.setEnabled,
  }
  Modules.order[#Modules.order + 1] = key
  table.sort(Modules.order, ByOrder)
end

-- Claves de los módulos cargados en su orden (copia: quien la recibe puede cambiarla).
function Modules.KeyList()
  local keys = {}
  for position, key in ipairs(Modules.order) do
    keys[position] = key
  end
  return keys
end

function Modules.Label(key)
  return Modules.registered[key].label
end

-- Módulos apagados de este personaje, o nil antes de saber quién es (antes de PLAYER_LOGIN).
local function DisabledModules()
  if not ns.Database.db or not ns.Profiles.characterKey then
    return nil
  end
  local character = ns.Profiles:Character()
  return character and character.disabledModules
end

-- Encendido salvo que este personaje lo apagara. Antes de saber quién es el personaje, encendido.
function Modules.IsEnabled(key)
  local disabled = DisabledModules()
  return not (disabled and disabled[key])
end

-- Hay módulos y todos están apagados (el botón del minimapa sale en gris).
function Modules.AllDisabled()
  if #Modules.order == 0 then
    return false
  end
  for _, key in ipairs(Modules.order) do
    if Modules.IsEnabled(key) then
      return false
    end
  end
  return true
end

-- /ars on|off con un módulo que no existe o sin módulo: "módulo desconocido" si se nombró uno, cómo se usa si
-- no se nombró ninguno o no hay módulos cargados, y la lista de los que hay.
local function PrintUsage(key)
  local parts = {}
  if key ~= nil and key ~= "" then
    parts[#parts + 1] = L.MODULE_UNKNOWN
  end
  if key == nil or key == "" or #Modules.order == 0 then
    parts[#parts + 1] = L.MODULE_USAGE
  end
  if #Modules.order > 0 then
    parts[#parts + 1] = string.format(L.MODULE_LIST, table.concat(Modules.order, ", "))
  end
  ns.Print(table.concat(parts, " "))
end

-- Guarda la elección, la aplica al momento, lo dice en el chat y lo anuncia (MODULE_TOGGLED, protegido: la
-- pestaña Módulos y el botón del minimapa se ponen al día aunque otro receptor falle). Si el módulo falla al
-- aplicarla, se anota, la elección se queda guardada (se aplicará al volver a entrar), el chat lo dice cada vez
-- (RecordError solo avisa la primera vez de cada contexto) y /ars diag lo señala (notApplied) hasta que otro
-- cambio salga bien. Devuelve true si el módulo la aplicó sin errores. Sin ArsilusDB (no se pudo cargar) no hay
-- dónde guardarla: se dice, no cambia nada y la ventana vuelve a enseñar el estado de verdad.
function Modules.SetEnabled(key, enabled)
  local module = Modules.registered[key]
  if not module then
    PrintUsage(key)
    return false
  end
  if not ns.Database.db then
    ns.Print(L.MODULE_NO_SAVED_DATA)
    ns.Config:Refresh()
    return false
  end
  local disabled = DisabledModules()
  if not disabled then
    error("Arsilus: modules can only be switched after login")
  end
  enabled = enabled == true
  disabled[key] = (not enabled) or nil
  local ok = ns.Protect("Module:" .. key, module.setEnabled, enabled)
  if ok then
    Modules.notApplied[key] = nil
    ns.Print(string.format(enabled and L.MODULE_ENABLED or L.MODULE_DISABLED, module.label, key))
    if module.deferredInCombat and InCombatLockdown() then
      ns.Print(L.MODULE_AFTER_COMBAT)
    end
  else
    Modules.notApplied[key] = true
    ns.Print(string.format(L.MODULE_NOT_APPLIED, module.label))
  end
  ns.Events:FireProtected("MODULE_TOGGLED", key, enabled)
  return ok
end

function Modules.Toggle(key)
  return Modules.SetEnabled(key, not Modules.IsEnabled(key))
end
