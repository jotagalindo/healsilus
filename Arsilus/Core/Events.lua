-- Bus de eventos: internos del addon (Register/Fire/FireProtected) y del juego (RegisterGameEvent) en un único
-- marco. Con Fire, los errores de un receptor no se capturan: el cliente los muestra con su traza. Con
-- FireProtected (avisos que escuchan varios módulos) se anotan y los demás receptores siguen.
local _, ns = ...

local Events = { callbacks = {}, gameHandlers = {} }
ns.Events = Events

local eventFrame = CreateFrame("Frame")
Events.frame = eventFrame

function Events:Register(name, callback)
  local list = self.callbacks[name]
  if not list then
    list = {}
    self.callbacks[name] = list
  end
  list[#list + 1] = callback
end

function Events:Fire(name, ...)
  local list = self.callbacks[name]
  if not list then
    return
  end
  for _, callback in ipairs(list) do
    callback(...)
  end
end

-- Como Fire, pero cada receptor va protegido: el que falla se anota (/ars diag) y los demás siguen. Para los
-- avisos que escuchan los módulos al arrancar (LOGIN_STARTED, PROFILES_READY, READY), al cambiar de perfil
-- (PROFILE_CHANGED) y al encender o apagar uno (MODULE_TOGGLED): un módulo roto no deja al núcleo ni a los otros
-- módulos a medias.
function Events:FireProtected(name, ...)
  local list = self.callbacks[name]
  if not list then
    return
  end
  for _, callback in ipairs(list) do
    local ok, failure = pcall(callback, ...)
    if not ok then
      ns.RecordError("Event:" .. name, failure)
    end
  end
end

-- Devuelve false si el cliente no conoce el evento (algunos de Mainline no existen en Forever).
function Events:RegisterGameEvent(event, callback)
  if not ns.IsEventValid(event) then
    return false
  end
  local list = self.gameHandlers[event]
  if not list then
    list = {}
    self.gameHandlers[event] = list
    eventFrame:RegisterEvent(event)
  end
  list[#list + 1] = callback
  return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
  local list = Events.gameHandlers[event]
  if not list then
    return
  end
  for _, callback in ipairs(list) do
    callback(event, ...)
  end
end)
