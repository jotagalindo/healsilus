-- Inspeccionar a otros jugadores y recordar su GearScore en la sesión, por GUID. Como la ventana de inspeccionar de
-- Forever (Camelot/Blizzard_InspectUI.lua de la rama forever): CanInspect(unidad), NotifyInspect(unidad),
-- INSPECT_READY(guid) cuando el cliente ya tiene su equipo y ClearInspectPlayer() al acabar.
-- - Una petición cada 1,5 s y una a la vez, ninguna en combate ni con la ventana de inspeccionar de Blizzard abierta
--   (la suya manda). Sin distancia: el menú de unidad de Forever tampoco la mira; una petición sin respuesta caduca a
--   los 3 s. Con la cola ocupada, el último señalado se pide en cuanto quede libre (Pump), sin volver a pasar el ratón;
--   con la cola libre y "inspeccionar solo", se va pidiendo a los del grupo o la banda (fuera de combate, a la vista).
-- - INSPECT_READY llega también con las inspecciones de Blizzard (su ventana): se leen igual.
-- - El GUID lleva SecretWhenUnitIdentityRestricted (mazmorras, bandas, PvP): sin un GUID legible no se recuerda a nadie
--   y no se pide nada.
-- - Si falta algún objeto por cargar, se vuelve a leer en cuanto llega (GET_ITEM_INFO_RECEIVED) o cada 0,4 s, hasta
--   3,2 s; después se guarda lo que haya.
local _, ns = ...

local Inspect = {
  -- [guid] = { score, itemLevel, complete, time }: lo último leído de cada jugador.
  known = {},
  -- La petición del módulo que espera su INSPECT_READY: { guid, unit, time }.
  pending = nil,
  -- Cuándo se pidió la última (GetTime).
  lastRequest = nil,
  -- A quien se señaló con la cola ocupada (otra petición o lectura en curso, o la anterior hace menos de 1,5 s):
  -- { unit, guid }. Se pide en cuanto se pueda, sin volver a pasar el ratón; solo el último.
  wanted = nil,
  -- La lectura que espera objetos por cargar: { guid, unit, started, serial, soon }.
  reading = nil,
  serial = 0,
  -- Cuándo toca el próximo repaso de la cola (GetTime), para no apilar relojes.
  pumpAt = nil,
  -- [guid] = cuándo falló su última petición (sin respuesta o ya en ninguna unidad): el repaso del grupo no lo vuelve a
  -- pedir hasta FAILED_SECONDS después.
  failed = {},
  -- Para /ars diag: pedidas, recibidas (leídas), caducadas, avisos con el GUID secreto, pedidas al quedar libre la
  -- cola (queued) y del repaso del grupo (group).
  counts = { requested = 0, received = 0, expired = 0, secret = 0, queued = 0, group = 0 },
}
ns.Inspect = Inspect

Inspect.FRESH_SECONDS = 300
-- Lo que se espera entre dos peticiones: el ritmo de las bibliotecas de inspección de Classic, que el servidor
-- contesta sin cortar respuestas. No se baja.
Inspect.THROTTLE_SECONDS = 1.5
Inspect.EXPIRE_SECONDS = 3
-- Mientras faltan objetos se vuelve a leer con cada GET_ITEM_INFO_RECEIVED y, si no llega, cada RETRY_DELAY; pasado
-- MAX_WAIT_SECONDS desde la primera lectura se guarda lo que haya.
Inspect.RETRY_DELAY = 0.4
Inspect.MAX_WAIT_SECONDS = 3.2
Inspect.FAILED_SECONDS = 60
Inspect.PARTY_UNITS, Inspect.RAID_UNITS = {}, {}
for index = 1, 4 do
  Inspect.PARTY_UNITS[index] = "party" .. index
end
for index = 1, 40 do
  Inspect.RAID_UNITS[index] = "raid" .. index
end
-- Unidades donde se busca al dueño de un GUID que llega con INSPECT_READY, además de la de la petición y la de la
-- ventana de Blizzard: las del ratón, el objetivo y el foco, y las del grupo (las de las barras de curación y los
-- marcos de grupo), por si la inspección llega cuando la petición ya caducó.
Inspect.UNITS = { "mouseover", "target", "focus" }
for _, units in ipairs({ Inspect.PARTY_UNITS, Inspect.RAID_UNITS }) do
  for _, unit in ipairs(units) do
    Inspect.UNITS[#Inspect.UNITS + 1] = unit
  end
end

-- GUID legible de una unidad, o nil (no existe o llega secreto).
function Inspect.GUID(unit)
  local guid = UnitGUID(unit)
  if ns.IsSecret(guid) or type(guid) ~= "string" then
    return nil
  end
  return guid
end

-- ¿Es la unidad tu personaje? Por el GUID si se leen los dos; si no, UnitIsUnit (un secreto cuenta como no).
function Inspect.IsPlayer(unit)
  if unit == "player" then
    return true
  end
  local guid, own = Inspect.GUID(unit), Inspect.GUID("player")
  if guid and own then
    return guid == own
  end
  return ns.IsSet(UnitIsUnit(unit, "player"))
end

-- ¿Hay algo de ese jugador leído hace menos de FRESH_SECONDS?
function Inspect:IsFresh(guid)
  local entry = self.known[guid]
  return entry ~= nil and GetTime() - entry.time < Inspect.FRESH_SECONDS
end

-- ¿Está ese jugador pedido, leyéndose o esperando a que la cola quede libre? (El tooltip dice "cargando…".)
function Inspect:Waiting(guid)
  return (self.pending ~= nil and self.pending.guid == guid) or (self.wanted ~= nil and self.wanted.guid == guid)
    or (self.reading ~= nil and self.reading.guid == guid)
end

-- Olvida la petición pendiente si ya caducó (no llegó su INSPECT_READY: lejos, desconectado...). Nunca mientras se
-- lee: la lectura acaba sola.
function Inspect:ExpirePending(now)
  local pending = self.pending
  if pending and not self.reading and now - pending.time >= Inspect.EXPIRE_SECONDS then
    self.pending = nil
    self.counts.expired = self.counts.expired + 1
    self.failed[pending.guid] = now
    ns.Protect("GearScore:Tooltip", ns.Tooltips.Unavailable, ns.Tooltips, pending.guid)
  end
end

-- El GUID del jugador de una unidad si se le puede pedir, o nil: no es jugador, eres tú, su GUID llega secreto, ya se
-- sabe de él o el cliente no lo inspecciona.
function Inspect:Eligible(unit)
  if not ns.IsSet(UnitIsPlayer(unit)) or Inspect.IsPlayer(unit) then
    return nil
  end
  local guid = Inspect.GUID(unit)
  if not guid or self:IsFresh(guid) or not ns.IsSet(CanInspect(unit)) then
    return nil
  end
  return guid
end

-- ¿Se puede pedir ahora? true; si no, false y cuántos segundos faltan para volver a mirar (nil en combate: se vuelve
-- a mirar con COMBAT_ENDED). Nada mientras se lee una inspección: pedir otra cambiaría lo que el cliente da.
function Inspect:Free(now)
  self:ExpirePending(now)
  if ns.CombatQueue:InCombat() then
    return false, nil
  end
  if ns.PaperDoll:InspectWindowOpen() then
    return false, Inspect.THROTTLE_SECONDS
  end
  if self.reading then
    return false, Inspect.RETRY_DELAY
  end
  if self.pending then
    return false, math.max(0, self.pending.time + Inspect.EXPIRE_SECONDS - now)
  end
  if self.lastRequest and now - self.lastRequest < Inspect.THROTTLE_SECONDS then
    return false, Inspect.THROTTLE_SECONDS - (now - self.lastRequest)
  end
  return true
end

-- Vuelve a mirar la cola dentro de delay segundos (un solo reloj: si ya hay uno antes, basta ese).
function Inspect:Schedule(delay)
  local now = GetTime()
  local at = now + delay
  if self.pumpAt and self.pumpAt >= now and self.pumpAt <= at then
    return
  end
  self.pumpAt = at
  C_Timer.After(delay, function()
    if Inspect.pumpAt == at then
      Inspect.pumpAt = nil
    end
    ns.Protect("GearScore:InspectQueue", Inspect.Pump, Inspect)
  end)
end

-- Manda la petición.
function Inspect:Send(unit, guid, now)
  self.lastRequest = now
  self.pending = { guid = guid, unit = unit, time = now }
  if self.wanted and self.wanted.guid == guid then
    self.wanted = nil
  end
  self.counts.requested = self.counts.requested + 1
  NotifyInspect(unit)
  self:Schedule(Inspect.EXPIRE_SECONDS)
end

-- Pide inspeccionar a un jugador (no a ti). Devuelve true si se pidió ya. Si la cola está ocupada, lo apunta como el
-- último señalado y lo pide en cuanto quede libre (nunca en combate ni con la ventana de Blizzard abierta).
function Inspect:Request(unit)
  local guid = self:Eligible(unit)
  if not guid or (self.pending and self.pending.guid == guid) then
    return false
  end
  local now = GetTime()
  local free, wait = self:Free(now)
  if free then
    self:Send(unit, guid, now)
    return true
  end
  if wait and not ns.PaperDoll:InspectWindowOpen() then
    self.wanted = { unit = unit, guid = guid }
    self:Schedule(wait)
  end
  return false
end

-- ¿Falló hace poco la petición de ese jugador?
function Inspect:FailedRecently(guid, now)
  local failed = self.failed[guid]
  return failed ~= nil and now - failed < Inspect.FAILED_SECONDS
end

-- A quién pedir ahora: el último señalado si sigue en su unidad y hace falta; si no, con "inspeccionar solo"
-- encendido, el primero del grupo o la banda a la vista y conectado del que no se sepa nada reciente. Devuelve la
-- unidad, su GUID y de dónde sale ("queued" o "group"), o nil.
function Inspect:Next(now)
  local wanted = self.wanted
  if wanted then
    if self:Eligible(wanted.unit) == wanted.guid then
      return wanted.unit, wanted.guid, "queued"
    end
    self.wanted = nil
  end
  local settings = ns.Tooltips.Settings()
  if not settings or not settings.autoInspect then
    return nil
  end
  local units = (ns.IsSet(IsInRaid()) and Inspect.RAID_UNITS) or (ns.IsSet(IsInGroup()) and Inspect.PARTY_UNITS)
  if not units then
    return nil
  end
  for _, unit in ipairs(units) do
    if ns.IsSet(UnitIsConnected(unit)) and ns.IsSet(UnitIsVisible(unit)) then
      local guid = self:Eligible(unit)
      if guid and not self:FailedRecently(guid, now) and not (self.pending and self.pending.guid == guid) then
        return unit, guid, "group"
      end
    end
  end
  return nil
end

-- Repaso de la cola: primero caduca la petición sin respuesta (su reloj lo pone Send); si hay a quién pedir y se
-- puede, se pide; si hay que esperar, se vuelve a mirar entonces.
function Inspect:Pump()
  if not ns.IsEnabled() then
    return
  end
  local now = GetTime()
  self:ExpirePending(now)
  local unit, guid, source = self:Next(now)
  if not unit then
    return
  end
  local free, wait = self:Free(now)
  if not free then
    if wait then
      self:Schedule(wait)
    end
    return
  end
  self.counts[source] = self.counts[source] + 1
  self:Send(unit, guid, now)
end

-- La unidad que es ahora el jugador de ese GUID: la de la petición, la de la ventana de Blizzard o una de UNITS.
function Inspect:UnitFor(guid)
  local candidates = {}
  if self.pending then
    candidates[#candidates + 1] = self.pending.unit
  end
  candidates[#candidates + 1] = ns.PaperDoll:InspectWindowUnit()
  for _, unit in ipairs(Inspect.UNITS) do
    candidates[#candidates + 1] = unit
  end
  for _, unit in ipairs(candidates) do
    if Inspect.GUID(unit) == guid then
      return unit
    end
  end
  return nil
end

-- Lee el equipo de la unidad inspeccionada (started: GetTime de la primera lectura). Si falta algún objeto, espera a
-- que llegue (WaitItems); si no, o pasado MAX_WAIT_SECONDS, lo guarda y acaba.
function Inspect:Read(guid, unit, started)
  local result = ns.Score.Unit(unit, true)
  if not result.complete and GetTime() - started < Inspect.MAX_WAIT_SECONDS then
    self:WaitItems(guid, unit, started)
    return
  end
  self:Finish(guid, result)
end

-- Espera objetos: vuelve a leer en cuanto llegue uno (GET_ITEM_INFO_RECEIVED, escuchado solo mientras tanto: con la
-- subasta abierta llegan cientos) o, si no llega, dentro de RETRY_DELAY.
function Inspect:WaitItems(guid, unit, started)
  self.serial = self.serial + 1
  local serial = self.serial
  self.reading = { guid = guid, unit = unit, started = started, serial = serial }
  Inspect.eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  C_Timer.After(Inspect.RETRY_DELAY, function()
    ns.Protect("GearScore:Inspect", Inspect.Reread, Inspect, serial)
  end)
end

-- Llegó un objeto: se vuelve a leer en el fotograma siguiente, una vez aunque lleguen muchos juntos.
function Inspect:ItemArrived()
  local reading = self.reading
  if not reading or reading.soon then
    return
  end
  reading.soon = true
  local serial = reading.serial
  C_Timer.After(0, function()
    ns.Protect("GearScore:Inspect", Inspect.Reread, Inspect, serial)
  end)
end

-- Deja de esperar objetos.
function Inspect:StopWaiting()
  self.reading = nil
  Inspect.eventFrame:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
end

-- Otra lectura de la espera serial (si sigue siendo la de ahora): el token puede ser ya de otro (otro objetivo, otro
-- ratón); se busca otra vez.
function Inspect:Reread(serial)
  local reading = self.reading
  if not reading or reading.serial ~= serial then
    return
  end
  self:StopWaiting()
  local guid, unit = reading.guid, reading.unit
  if Inspect.GUID(unit) ~= guid then
    unit = self:UnitFor(guid)
  end
  if not unit then
    self:Finish(guid, nil)
    return
  end
  self:Read(guid, unit, reading.started)
end

-- Guarda lo leído (si se leyó algún objeto), suelta la petición del módulo (y la inspección del cliente, si la ventana
-- de Blizzard no la usa), avisa al tooltip y a las ventanas y mira la cola.
function Inspect:Finish(guid, result)
  local entry = nil
  if result and result.items > 0 then
    entry = { score = result.score, itemLevel = result.itemLevel, complete = result.complete, time = GetTime() }
    self.known[guid] = entry
    self.failed[guid] = nil
  end
  if self.pending and self.pending.guid == guid then
    self.pending = nil
    if not entry then
      self.failed[guid] = GetTime()
    end
    if not ns.PaperDoll:InspectWindowOpen() then
      ClearInspectPlayer()
    end
  end
  if entry then
    ns.Protect("GearScore:Tooltip", ns.Tooltips.Inspected, ns.Tooltips, guid, entry)
    ns.Protect("GearScore:PaperDoll", ns.PaperDoll.Inspected, ns.PaperDoll, guid)
  else
    ns.Protect("GearScore:Tooltip", ns.Tooltips.Unavailable, ns.Tooltips, guid)
  end
  self:Pump()
end

-- INSPECT_READY(guid): el cliente ya tiene el equipo de ese jugador. Una lectura de otro que aún esperaba objetos se
-- deja: el cliente ya da el equipo del nuevo.
function Inspect:OnInspectReady(guid)
  if not ns.IsEnabled() then
    return
  end
  if ns.IsSecret(guid) or type(guid) ~= "string" then
    self.counts.secret = self.counts.secret + 1
    return
  end
  local reading = self.reading
  if reading and reading.guid ~= guid then
    self:StopWaiting()
    if self.pending and self.pending.guid == reading.guid then
      self.pending = nil
    end
  end
  local unit = self:UnitFor(guid)
  if not unit then
    -- Ya no está en ninguna unidad: se suelta la petición (si era la nuestra) sin guardar nada.
    self:Finish(guid, nil)
    return
  end
  self.counts.received = self.counts.received + 1
  self:Read(guid, unit, GetTime())
end

-- Cuántos jugadores se recuerdan (para /ars diag).
function Inspect:KnownCount()
  local count = 0
  for _ in pairs(self.known) do
    count = count + 1
  end
  return count
end

-- Marco propio, protegido: INSPECT_READY, los objetos que llegan mientras se espera alguno y los cambios del grupo
-- (gente nueva que inspeccionar).
local eventFrame = CreateFrame("Frame")
Inspect.eventFrame = eventFrame
eventFrame:RegisterEvent("INSPECT_READY")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:SetScript("OnEvent", function(_, event, first)
  if event == "INSPECT_READY" then
    ns.Protect("GearScore:InspectReady", Inspect.OnInspectReady, Inspect, first)
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    ns.Protect("GearScore:Inspect", Inspect.ItemArrived, Inspect)
  else
    ns.Protect("GearScore:InspectQueue", Inspect.Pump, Inspect)
  end
end)

-- Del núcleo: al estar listo, al salir de combate y al cambiar los ajustes, se mira si hay a quién inspeccionar.
local function PumpProtected()
  ns.Protect("GearScore:InspectQueue", Inspect.Pump, Inspect)
end
ns.Events:Register("READY", PumpProtected)
ns.Events:Register("COMBAT_ENDED", PumpProtected)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "gear" then
    PumpProtected()
  end
end)
