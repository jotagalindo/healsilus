-- Línea del GearScore en /ars diag: si está encendido, tu GS y nivel de objeto ahora (y si se leyó todo), cuántos
-- jugadores se recuerdan, cómo van las inspecciones (pedidas, leídas, caducadas y avisos con el GUID secreto) y si la
-- hoja de personaje y la ventana de inspeccionar están enganchadas. Con ella se comprueba en el juego que inspecciona.
local _, ns = ...
local L = ns.L

local GearScoreDiagnostics = {}
ns.GearScoreDiagnostics = GearScoreDiagnostics

local function YesNo(value)
  return value and L.DIAG_YES or L.DIAG_NO
end

function GearScoreDiagnostics.Line()
  local own = ns.Score.Unit("player")
  local counts = ns.Inspect.counts
  local hooked = ns.PaperDoll:Summary()
  local reading = own.complete and L.DIAG_GEAR_COMPLETE or L.DIAG_GEAR_INCOMPLETE
  return string.format(L.DIAG_GEAR, YesNo(ns.IsEnabled()), own.score, own.itemLevel, reading,
    ns.Inspect:KnownCount(), counts.requested, counts.received, counts.expired, counts.secret,
    YesNo(hooked.character), YesNo(hooked.inspect))
end

function GearScoreDiagnostics.Lines()
  return { GearScoreDiagnostics.Line() }
end

ns.Diagnostics.AddLines("gearscore", GearScoreDiagnostics.Lines)
