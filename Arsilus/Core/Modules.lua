-- Interruptor de cada módulo (Curación, Tanque, Bolsas): se enciende y se apaga al momento, sin recargar, y se
-- guarda por personaje en ArsilusDB.characters[PJ].disabledModules. Lo usan la pestaña Módulos, el menú del
-- botón del minimapa y /ars on|off.
local _, ns = ...
local L = ns.L

-- registered: clave → { label, order, deferredInCombat, setEnabled }; order: claves en su orden.
local Modules = { registered = {}, order = {} }
ns.Modules = Modules

local function ByOrder(left, right)
  local first, second = Modules.registered[left], Modules.registered[right]
  if first.order ~= second.order then
    return first.order < second.order
  end
  return left < right
end

-- options: label (nombre que se ve), order (puesto en las listas y en la ventana), deferredInCombat (el módulo
-- aplica el cambio al salir de combate: se avisa) y setEnabled(enabled), que aplica el estado al momento.
-- Registra también el grupo del módulo en la ventana, con la misma clave, nombre y orden.
function Modules.Register(key, options)
  if type(key) ~= "string" or Modules.registered[key] then
    error("Arsilus: module " .. tostring(key) .. " registered twice or without a key")
  end
  if type(options.setEnabled) ~= "function" then
    error("Arsilus: module " .. key .. " needs setEnabled")
  end
  Modules.registered[key] = {
    label = options.label, order = options.order, deferredInCombat = options.deferredInCombat == true,
    setEnabled = options.setEnabled,
  }
  Modules.order[#Modules.order + 1] = key
  table.sort(Modules.order, ByOrder)
  ns.Config:RegisterGroup(key, options.label, options.order)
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

-- Guarda la elección, la aplica al momento, lo dice en el chat y lo anuncia (MODULE_TOGGLED, protegido: la
-- pestaña Módulos y el botón del minimapa se ponen al día aunque otro receptor falle). Si el módulo falla al
-- aplicarla, se anota y la elección se queda guardada (se aplicará al volver a entrar). Devuelve true si el
-- módulo la aplicó sin errores.
function Modules.SetEnabled(key, enabled)
  local module = Modules.registered[key]
  if not module then
    ns.Print(string.format(L.MODULE_UNKNOWN, table.concat(Modules.order, ", ")))
    return false
  end
  local disabled = DisabledModules()
  if not disabled then
    error("Arsilus: modules can only be switched after login")
  end
  enabled = enabled == true
  disabled[key] = (not enabled) or nil
  local ok, failure = pcall(module.setEnabled, enabled)
  if not ok then
    ns.RecordError("Module:" .. key, failure)
  end
  ns.Print(string.format(enabled and L.MODULE_ENABLED or L.MODULE_DISABLED, module.label))
  if module.deferredInCombat and InCombatLockdown() then
    ns.Print(L.MODULE_AFTER_COMBAT)
  end
  ns.Events:FireProtected("MODULE_TOGGLED", key, enabled)
  return ok
end

function Modules.Toggle(key)
  return Modules.SetEnabled(key, not Modules.IsEnabled(key))
end
