-- El GearScore en los tooltips, con TooltipDataProcessor.AddTooltipPostCall (Blizzard_SharedXMLGame/Tooltip/
-- TooltipDataHandler.lua de la rama forever), como los recuentos de las bolsas:
-- - jugador (GameTooltip): "GearScore 1234" con su color y "iLvl 85". Tú, siempre al momento; otro, lo que se recuerda
--   de él (Core/Inspect.lua) y, si no hay nada reciente, se le inspecciona y la línea se añade cuando llega. Una sola
--   vez por tooltip (OnTooltipCleared lo olvida). También en los tooltips de los marcos de unidad (barras de curación,
--   marcos de grupo), donde GetUnit puede no dar unidad (ver UnitOf);
-- - objeto que se equipa (GameTooltip y el de los enlaces del chat): "GearScore 105" e "iLvl 88".
local _, ns = ...
local L = ns.L

local Tooltips = {}
ns.Tooltips = Tooltips

-- Color del texto del nivel de objeto (el dorado de NORMAL_FONT_COLOR).
Tooltips.ITEM_LEVEL_COLOR = { 1, 0.82, 0 }

-- Ajustes de dónde se ve (perfil → gear), o nil si no se ve en ningún sitio: módulo apagado en este personaje,
-- apartado sin preparar o sin perfil activo.
function Tooltips.Settings()
  if not ns.IsEnabled() or not ns.SectionReady() then
    return nil
  end
  local active = ns.Profiles.active
  return active and active.gear or nil
end

-- Añade al tooltip el GS (con su color) y, si se quiere, el nivel de objeto a la derecha.
function Tooltips.AddLines(tooltip, score, itemLevel, red, green, blue, settings)
  local scoreText = string.format(L.GEARSCORE_VALUE, score)
  if settings.itemLevel then
    local gold = Tooltips.ITEM_LEVEL_COLOR
    tooltip:AddDoubleLine(scoreText, string.format(L.ITEM_LEVEL_VALUE, itemLevel), red, green, blue, gold[1],
      gold[2], gold[3])
  else
    tooltip:AddLine(scoreText, red, green, blue)
  end
end

-- De dónde salió el jugador de cada tooltip, para /ars diag: de GetUnit, del marco dueño del tooltip, del ratón, solo
-- de su GUID (sin unidad) o de nada legible.
Tooltips.counts = { tooltip = 0, owner = 0, mouseover = 0, guid = 0, none = 0 }

-- Un texto legible, o nil si no hay, no es texto o llega secreto.
local function Readable(value)
  if ns.IsSecret(value) or type(value) ~= "string" then
    return nil
  end
  return value
end

-- El GUID que trae el aviso del tooltip (data.guid), o nil si no hay o llega secreto.
function Tooltips.GuidOf(data)
  if type(data) ~= "table" or ns.IsSecret(data) then
    return nil
  end
  return Readable(data.guid)
end

-- La unidad del marco dueño del tooltip: su atributo "unit" (botones seguros de unidad, como las barras de curación y
-- los marcos de grupo de Blizzard) o su campo unit. nil si no hay.
function Tooltips.OwnerUnit(tooltip)
  local owner = tooltip:GetOwner()
  if type(owner) ~= "table" then
    return nil
  end
  local unit = owner.GetAttribute and Readable(owner:GetAttribute("unit"))
  return unit or Readable(rawget(owner, "unit"))
end

-- La unidad del tooltip y de dónde sale ("tooltip", "owner" o "mouseover"), o nil. En Forever, GetUnit da
-- UnitTokenFromGUID del GUID que enseña el tooltip (TooltipUtil.GetDisplayedUnit), que con el tooltip de un marco de
-- unidad (SetUnit("party2") de las barras de curación) puede no dar ninguna. Entonces, como hacen otros addons, la
-- unidad del marco dueño y después "mouseover", solo si su GUID es el del tooltip (guid, de Tooltips.GuidOf).
function Tooltips.UnitOf(tooltip, guid)
  local _, unit = tooltip:GetUnit()
  unit = Readable(unit)
  if unit then
    return unit, "tooltip"
  end
  if not guid then
    return nil
  end
  local owned = Tooltips.OwnerUnit(tooltip)
  if owned and ns.Inspect.GUID(owned) == guid then
    return owned, "owner"
  end
  if ns.Inspect.GUID("mouseover") == guid then
    return "mouseover", "mouseover"
  end
  return nil
end

-- Añade la línea de un jugador ({ score, itemLevel }) y apunta que el tooltip ya la tiene.
local function AddUnitEntry(tooltip, entry, settings)
  local red, green, blue = ns.Score.Color(entry.score)
  Tooltips.AddLines(tooltip, entry.score, entry.itemLevel, red, green, blue, settings)
  tooltip.arsilusGearScoreShown = true
end

-- ¿Es tu personaje? Por la unidad si se sabe; si no, por el GUID.
local function IsOwn(unit, guid)
  if unit then
    return ns.Inspect.IsPlayer(unit)
  end
  return guid ~= nil and guid == ns.Inspect.GUID("player")
end

-- Tooltip de una unidad (data: lo que trae el aviso, con su GUID): solo GameTooltip y solo jugadores. Sin unidad (ver
-- UnitOf) se enseña lo que se recuerda de ese GUID, sin inspeccionar: NotifyInspect pide una unidad.
function Tooltips:OnUnit(tooltip, data)
  local settings = Tooltips.Settings()
  if tooltip ~= GameTooltip or not settings or not settings.players then
    return
  end
  local guid = Tooltips.GuidOf(data)
  local unit, source = Tooltips.UnitOf(tooltip, guid)
  if unit and not ns.IsSet(UnitIsPlayer(unit)) then
    return
  end
  source = source or (guid and "guid" or "none")
  Tooltips.counts[source] = Tooltips.counts[source] + 1
  local entry
  if IsOwn(unit, guid) then
    entry = ns.Score.Unit("player")
  else
    guid = guid or (unit and ns.Inspect.GUID(unit))
    if not guid then
      return
    end
    tooltip.arsilusGearScoreGuid = guid
    entry = ns.Inspect.known[guid]
    if unit and settings.autoInspect and not ns.Inspect:IsFresh(guid) then
      ns.Inspect:Request(unit)
    end
  end
  if entry and entry.score > 0 then
    AddUnitEntry(tooltip, entry, settings)
  end
end

-- Llega una inspección: si el tooltip está enseñando a ese jugador y aún no tiene la línea, se añade.
function Tooltips:Inspected(guid, entry)
  local settings = Tooltips.Settings()
  local tooltip = GameTooltip
  if not settings or not settings.players or entry.score <= 0 or not tooltip:IsShown() then
    return
  end
  if rawget(tooltip, "arsilusGearScoreGuid") ~= guid or rawget(tooltip, "arsilusGearScoreShown") then
    return
  end
  AddUnitEntry(tooltip, entry, settings)
  tooltip:Show()
end

-- El objeto del tooltip: su enlace (GetItem) o, si no, el número que trae el aviso. nil si no hay o llega secreto.
function Tooltips.ItemOf(tooltip, data)
  local _, link = tooltip:GetItem()
  if not ns.IsSecret(link) and type(link) == "string" then
    return link
  end
  local itemID = type(data) == "table" and not ns.IsSecret(data) and data.id or nil
  if ns.IsSecret(itemID) or type(itemID) ~= "number" then
    return nil
  end
  return itemID
end

-- Tooltip de un objeto: solo el normal y el de los enlaces del chat, y solo lo que se equipa y cuenta.
function Tooltips:OnItem(tooltip, data)
  local settings = Tooltips.Settings()
  if not settings or not settings.items or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then
    return
  end
  local item = Tooltips.ItemOf(tooltip, data)
  local value = item and ns.Score.Item(item)
  if not value or not value.raw then
    return
  end
  local red, green, blue = ns.Score.ItemColor(value.raw)
  Tooltips.AddLines(tooltip, value.score, math.floor(value.itemLevel), red, green, blue, settings)
end

-- Se engancha a los tooltips de objeto y de unidad. Devuelve false (y lo anota) si falta algo.
function Tooltips:Initialize()
  local types = Enum and Enum.TooltipDataType
  if not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall or not types or not types.Item
    or not types.Unit then
    ns.RecordError("GearScore:Tooltips", "TooltipDataProcessor missing")
    return false
  end
  TooltipDataProcessor.AddTooltipPostCall(types.Item, function(tooltip, data)
    ns.Protect("GearScore:ItemTooltip", Tooltips.OnItem, Tooltips, tooltip, data)
  end)
  TooltipDataProcessor.AddTooltipPostCall(types.Unit, function(tooltip, data)
    ns.Protect("GearScore:UnitTooltip", Tooltips.OnUnit, Tooltips, tooltip, data)
  end)
  GameTooltip:HookScript("OnTooltipCleared", function(tooltip)
    tooltip.arsilusGearScoreGuid, tooltip.arsilusGearScoreShown = nil, nil
  end)
  return true
end
