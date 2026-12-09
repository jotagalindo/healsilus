-- Cuántos tienen tus personajes de cada objeto, al final de su tooltip: "Arsilus: 12 (bolsas 10,
-- banco 2)" con el nombre del color de su clase y "Total: 14" si son dos o más. Se engancha con
-- TooltipDataProcessor (todos los tooltips de objeto: bolsas, banco, tienda, botín, enlaces del chat).
-- Un objeto secreto o sin número no añade nada. Se puede apagar en las opciones o apagando el módulo.
local _, ns = ...
local L = ns.L

local TooltipCounts = {}
ns.TooltipCounts = TooltipCounts

-- Las últimas líneas hechas: el cliente rehace el tooltip de un objeto de las bolsas cada 0,2 s mientras el ratón
-- sigue encima (UpdateTooltip de la plantilla), siempre con el mismo objeto. Valen mientras no cambie nada guardado
-- (CharacterStore.version).
local last = { itemID = nil, characters = nil, version = nil, lines = nil }

-- Líneas para un objeto: { { left, right, r, g, b } }. Vacío si nadie lo tiene.
function TooltipCounts.Lines(characters, itemID)
  local version = ns.CharacterStore.version
  if last.itemID == itemID and last.characters == characters and last.version == version then
    return last.lines
  end
  local lines = TooltipCounts.BuildLines(characters, itemID)
  last.itemID, last.characters, last.version, last.lines = itemID, characters, version, lines
  return lines
end

function TooltipCounts.BuildLines(characters, itemID)
  local counts = ns.CharacterStore.Count(characters, itemID)
  local lines = {}
  local total = 0
  for _, entry in ipairs(counts) do
    local red, green, blue = ns.Media.ClassColor(entry.class)
    lines[#lines + 1] = {
      left = ns.CharacterStore.DisplayName(entry.key) .. ":",
      right = string.format(L.TOOLTIP_LINE, entry.total, entry.bags, entry.bank),
      r = red, g = green, b = blue,
    }
    total = total + entry.total
  end
  if #counts >= 2 then
    lines[#lines + 1] = { left = L.TOOLTIP_TOTAL .. ":", right = tostring(total), r = 1, g = 1, b = 1 }
  end
  return lines
end

-- Solo el tooltip normal y el de los enlaces del chat (no los de comparar equipo).
local function IsCountedTooltip(tooltip)
  return tooltip ~= nil and (tooltip == GameTooltip or tooltip == ItemRefTooltip)
end

function TooltipCounts.OnTooltipItem(tooltip, data)
  if not ns.db or not ns.db.settings.tooltipCounts or not ns.IsEnabled() or not IsCountedTooltip(tooltip) then
    return
  end
  if data == nil or ns.IsSecret(data) then
    return
  end
  local itemID = data.id
  if ns.IsSecret(itemID) or type(itemID) ~= "number" then
    return
  end
  for _, line in ipairs(TooltipCounts.Lines(ns.db.characters, itemID)) do
    tooltip:AddDoubleLine(line.left, line.right, line.r, line.g, line.b, line.r, line.g, line.b)
  end
end

-- Devuelve false (y lo anota) si el cliente no tiene TooltipDataProcessor.
function TooltipCounts:Initialize()
  if not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall or not Enum or not Enum.TooltipDataType then
    ns.RecordError("Bags:TooltipCounts", "TooltipDataProcessor missing")
    return false
  end
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    ns.Protect("Bags:TooltipCounts", TooltipCounts.OnTooltipItem, tooltip, data)
  end)
  return true
end
