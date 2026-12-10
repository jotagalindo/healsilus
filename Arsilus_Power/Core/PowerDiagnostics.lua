-- Línea de las barras de recurso del jugador en /ars diag: si se ven, dónde se anclaron, el recurso de ahora y, por
-- cada barra marcada, si se ve con su valor y su máximo tal como llegan. Con ella se comprueba en el juego que el
-- maná se mueve en forma de gato.
local _, ns = ...
local L = ns.L

local PowerDiagnostics = {}
ns.PowerDiagnostics = PowerDiagnostics

PowerDiagnostics.ANCHOR_TEXTS = {
  container = L.DIAG_POWER_ANCHOR_CONTAINER, player = L.DIAG_POWER_ANCHOR_PLAYER, none = L.DIAG_POWER_ANCHOR_NONE,
}
PowerDiagnostics.BAR_NAMES = { mana = L.POWER_MANA, energy = L.POWER_ENERGY, rage = L.POWER_RAGE }

-- Un número como llega: redondeado, "secreto" o "no se sabe" (nil). Un secreto no se compara.
local function DescribeNumber(value)
  if ns.IsSecret(value) then
    return L.DIAG_POWER_SECRET
  end
  if type(value) ~= "number" then
    return L.DIAG_POWER_UNKNOWN
  end
  return string.format("%.0f", value)
end

-- Nombre del recurso de ahora: el de una de las barras, el número de Enum.PowerType si es otro o "no se sabe".
local function DescribeType(powerType)
  if powerType == nil then
    return L.DIAG_POWER_UNKNOWN
  end
  for key, entry in pairs(ns.PowerBars.TYPES) do
    if entry.powerType == powerType then
      return PowerDiagnostics.BAR_NAMES[key]
    end
  end
  return tostring(powerType)
end

function PowerDiagnostics.Line()
  local summary = ns.PowerBars:Summary()
  local parts = {}
  for _, bar in ipairs(summary.bars) do
    parts[#parts + 1] = string.format(L.DIAG_POWER_BAR, PowerDiagnostics.BAR_NAMES[bar.key],
      bar.shown and L.DIAG_POWER_SHOWN or L.DIAG_POWER_HIDDEN, DescribeNumber(bar.value), DescribeNumber(bar.maximum))
  end
  local bars = #parts > 0 and table.concat(parts, "; ") or L.DIAG_POWER_NO_BARS
  local anchor = PowerDiagnostics.ANCHOR_TEXTS[summary.anchor] or L.DIAG_POWER_ANCHOR_NOT_YET
  return string.format(L.DIAG_POWER, summary.enabled and L.DIAG_YES or L.DIAG_NO, anchor,
    DescribeType(summary.currentType), bars)
end

function PowerDiagnostics.Lines()
  return { PowerDiagnostics.Line() }
end

ns.Diagnostics.AddLines("power", PowerDiagnostics.Lines)
