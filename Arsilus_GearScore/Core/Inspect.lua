-- Inspeccionar a otros jugadores y recordar su GearScore en la sesión, por GUID. Como la ventana de inspeccionar de
-- Forever (Camelot/Blizzard_InspectUI.lua de la rama forever): CanInspect(unidad), NotifyInspect(unidad),
-- INSPECT_READY(guid) cuando el cliente ya tiene su equipo y ClearInspectPlayer() al acabar.
-- - Una petición cada 1,5 s, ninguna en combate ni con la ventana de inspeccionar de Blizzard abierta (la suya manda).
--   Sin distancia: el menú de unidad de Forever tampoco la mira; una petición sin respuesta caduca a los 3 s.
-- - INSPECT_READY llega también con las inspecciones de Blizzard (su ventana): se leen igual.
-- - El GUID lleva SecretWhenUnitIdentityRestricted (mazmorras, bandas, PvP): sin un GUID legible no se recuerda a nadie
--   y no se pide nada.
-- - Si falta algún objeto por cargar, se vuelve a leer hasta 8 veces cada 0,4 s; después se guarda lo que haya.
local _, ns = ...

local Inspect = {
  -- [guid] = { score, itemLevel, complete, time }: lo último leído de cada jugador.
  known = {},
  -- La petición del módulo que espera su INSPECT_READY: { guid, unit, time }.
  pending = nil,
  -- Cuándo se pidió la última (GetTime).
  lastRequest = nil,
  -- Para /ars diag: pedidas, recibidas (leídas), caducadas y avisos con el GUID secreto.
  counts = { requested = 0, received = 0, expired = 0, secret = 0 },
}
ns.Inspect = Inspect

Inspect.FRESH_SECONDS = 300
Inspect.THROTTLE_SECONDS = 1.5
Inspect.EXPIRE_SECONDS = 3
Inspect.RETRY_DELAY = 0.4
Inspect.MAX_RETRIES = 8
-- Unidades donde se busca al dueño de un GUID que llega con INSPECT_READY, además de la de la petición y la de la
-- ventana de Blizzard: las del ratón, el objetivo y el foco, y las del grupo (las de las barras de curación y los
-- marcos de grupo), por si la inspección llega cuando la petición ya caducó.
Inspect.UNITS = { "mouseover", "target", "focus" }
for index = 1, 4 do
  Inspect.UNITS[#Inspect.UNITS + 1] = "party" .. index
end
for index = 1, 40 do
  Inspect.UNITS[#Inspect.UNITS + 1] = "raid" .. index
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

-- Olvida la petición pendiente si ya caducó (no llegó su INSPECT_READY: lejos, desconectado...).
function Inspect:ExpirePending(now)
  if self.pending and now - self.pending.time >= Inspect.EXPIRE_SECONDS then
    self.pending = nil
    self.counts.expired = self.counts.expired + 1
  end
end

-- Pide inspeccionar a un jugador (no a ti). Devuelve true si se pidió.
function Inspect:Request(unit)
  local now = GetTime()
  self:ExpirePending(now)
  if self.pending or ns.CombatQueue:InCombat() or ns.PaperDoll:InspectWindowOpen() then
    return false
  end
  if self.lastRequest and now - self.lastRequest < Inspect.THROTTLE_SECONDS then
    return false
  end
  if not ns.IsSet(UnitIsPlayer(unit)) or Inspect.IsPlayer(unit) then
    return false
  end
  local guid = Inspect.GUID(unit)
  if not guid or self:IsFresh(guid) or not ns.IsSet(CanInspect(unit)) then
    return false
  end
  self.lastRequest = now
  self.pending = { guid = guid, unit = unit, time = now }
  self.counts.requested = self.counts.requested + 1
  NotifyInspect(unit)
  return true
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

-- Lee el equipo de la unidad inspeccionada. Si falta algún objeto, vuelve a leer más tarde (attempt: lecturas hechas);
-- si no, o tras MAX_RETRIES, lo guarda y acaba.
function Inspect:Read(guid, unit, attempt)
  local result = ns.Score.Unit(unit, true)
  if not result.complete and attempt < Inspect.MAX_RETRIES then
    C_Timer.After(Inspect.RETRY_DELAY, function()
      ns.Protect("GearScore:Inspect", Inspect.Retry, Inspect, guid, unit, attempt + 1)
    end)
    return
  end
  self:Finish(guid, result)
end

-- Otra lectura más tarde: el token puede ser ya de otro (otro objetivo, otro ratón); se busca otra vez.
function Inspect:Retry(guid, unit, attempt)
  if Inspect.GUID(unit) ~= guid then
    unit = self:UnitFor(guid)
  end
  if not unit then
    self:Finish(guid, nil)
    return
  end
  self:Read(guid, unit, attempt)
end

-- Guarda lo leído (si se leyó algún objeto), suelta la petición del módulo (y la inspección del cliente, si la ventana
-- de Blizzard no la usa) y avisa al tooltip y a las ventanas.
function Inspect:Finish(guid, result)
  local entry = nil
  if result and result.items > 0 then
    entry = { score = result.score, itemLevel = result.itemLevel, complete = result.complete, time = GetTime() }
    self.known[guid] = entry
  end
  if self.pending and self.pending.guid == guid then
    self.pending = nil
    if not ns.PaperDoll:InspectWindowOpen() then
      ClearInspectPlayer()
    end
  end
  if entry then
    ns.Protect("GearScore:Tooltip", ns.Tooltips.Inspected, ns.Tooltips, guid, entry)
    ns.Protect("GearScore:PaperDoll", ns.PaperDoll.Inspected, ns.PaperDoll, guid)
  end
end

-- INSPECT_READY(guid): el cliente ya tiene el equipo de ese jugador.
function Inspect:OnInspectReady(guid)
  if not ns.IsEnabled() then
    return
  end
  if ns.IsSecret(guid) or type(guid) ~= "string" then
    self.counts.secret = self.counts.secret + 1
    return
  end
  local unit = self:UnitFor(guid)
  if not unit then
    -- Ya no está en ninguna unidad: se suelta la petición (si era la nuestra) sin guardar nada.
    self:Finish(guid, nil)
    return
  end
  self.counts.received = self.counts.received + 1
  self:Read(guid, unit, 0)
end

-- Cuántos jugadores se recuerdan (para /ars diag).
function Inspect:KnownCount()
  local count = 0
  for _ in pairs(self.known) do
    count = count + 1
  end
  return count
end

-- Marco propio: INSPECT_READY, protegido.
local eventFrame = CreateFrame("Frame")
Inspect.eventFrame = eventFrame
eventFrame:RegisterEvent("INSPECT_READY")
eventFrame:SetScript("OnEvent", function(_, _, guid)
  ns.Protect("GearScore:InspectReady", Inspect.OnInspectReady, Inspect, guid)
end)
