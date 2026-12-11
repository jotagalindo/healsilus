-- La fórmula del GearScore: la de GearScoreLite (Mirrikat45), la de los addons de Classic y TBC Classic, tal como la
-- lleva Gearscore_Forever 1.4.1 (Daeler, Modules/Score.lua). El GearScore de un objeto solo depende de su nivel de
-- objeto, su calidad y su hueco:
--   floor((nivel - A) / B × peso del hueco × 1,8618 × escala de calidad)
-- y el de un personaje es la suma de sus huecos 1 a 18 sin la camisa. El color va en tramos de 200 (la escala de
-- Classic de nivel 60: lo de Naxxramas da unos 1200, naranja). Diseño: docs/superpowers/specs/
-- 2026-12-11-arsilus-gearscore-design.md.
-- Nivel de objeto (rama forever de wow-ui-source): C_Item.GetDetailedItemLevelInfo y, si no, el cuarto valor de
-- C_Item.GetItemInfo, que no da nada de un objeto que el cliente aún no tiene (se pide con
-- C_Item.RequestLoadItemDataByID). La media: GetAverageItemLevel() para ti (lo que enseña la hoja de personaje,
-- Camelot/PaperDollFrame.lua) y C_PaperDollInfo.GetInspectItemLevel(unidad) para quien se inspecciona; si llegan
-- secretas o a 0, la media de los objetos leídos. Sin estado: todo se lee cada vez.
local _, ns = ...

local Score = {}
ns.Score = Score

-- Peso de cada hueco (INVTYPE_* del cuarto valor de equipo de GetItemInfo). La camisa no cuenta.
Score.SLOT_WEIGHTS = {
  INVTYPE_RELIC = 0.3164, INVTYPE_TRINKET = 0.5625, INVTYPE_2HWEAPON = 2, INVTYPE_WEAPONMAINHAND = 1,
  INVTYPE_WEAPONOFFHAND = 1, INVTYPE_RANGED = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164,
  INVTYPE_SHIELD = 1, INVTYPE_WEAPON = 1, INVTYPE_HOLDABLE = 1, INVTYPE_HEAD = 1, INVTYPE_NECK = 0.5625,
  INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1,
  INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75, INVTYPE_FINGER = 0.5625, INVTYPE_CLOAK = 0.5625,
  INVTYPE_BODY = 0,
}

-- A y B de cada calidad (2 poco común, 3 rara, 4 épica) por tramo de nivel de objeto, de GearScoreLite.
Score.FORMULAS = {
  -- Por encima de lo que da el nivel 60.
  HIGH = {
    [4] = { A = 91.45, B = 0.65 }, [3] = { A = 81.375, B = 0.8125 }, [2] = { A = 73, B = 1 },
  },
  MIDDLE = {
    [4] = { A = 26, B = 1.2 }, [3] = { A = 0.75, B = 1.8 }, [2] = { A = 8, B = 2 },
  },
  -- Épicas por debajo de 100: todo lo de nivel 60.
  LOW_EPIC = { [4] = { A = 0.25, B = 1.6275 } },
}
Score.SCALE = 1.8618

-- Calidad del cliente (Enum.ItemQuality) → calidad de la tabla y escala. La legendaria (5) y la de artefacto (6)
-- cuentan como épica y valen un 30 % más; la reliquia familiar (7), como rara; pobre y común (0 y 1), como poco común
-- y casi nada.
Score.QUALITIES = {
  [0] = { rarity = 2, scale = 0.005 }, [1] = { rarity = 2, scale = 0.005 }, [2] = { rarity = 2, scale = 1 },
  [3] = { rarity = 3, scale = 1 }, [4] = { rarity = 4, scale = 1 }, [5] = { rarity = 4, scale = 1.3 },
  [6] = { rarity = 4, scale = 1.3 }, [7] = { rarity = 3, scale = 1 },
}

-- Huecos de inventario que cuentan: del 1 (cabeza) al 18 (a distancia) sin el 4 (camisa). La munición (0) y el tabardo
-- (19) no.
Score.SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
Score.MAIN_HAND_SLOT, Score.OFF_HAND_SLOT, Score.RANGED_SLOT = 16, 17, 18
-- Cazador: las armas cuerpo a cuerpo cuentan poco y la de distancia mucho.
Score.HUNTER_MELEE, Score.HUNTER_RANGED = 0.3164, 5.3224

-- Color: seis tramos de 200 (gris, blanco, verde, azul, morado y naranja); por encima de 1199 se queda en naranja.
-- Cada canal es { inicio, tramo de origen, pendiente, sentido }: inicio + (GS - origen × 200) × pendiente × sentido,
-- entre 0 y 1. Es la tabla de GearScoreLite con sus filas "Green" y "Blue" ya cambiadas de sitio, como las usa ella.
Score.BRACKET = 200
Score.COLORS = {
  { red = { 0.55, 0, 0.00045, 1 }, green = { 0.55, 0, 0.00045, 1 }, blue = { 0.55, 0, 0.00045, 1 } },
  { red = { 1, 1, 0.00088, -1 }, green = { 1, 0, 0, 0 }, blue = { 1, 1, 0.001, -1 } },
  { red = { 0.12, 2, 0.00012, -1 }, green = { 1, 2, 0.0005, -1 }, blue = { 0, 2, 0.001, 1 } },
  { red = { 0, 3, 0.00069, 1 }, green = { 0.5, 3, 0.00022, -1 }, blue = { 1, 3, 0.00003, -1 } },
  { red = { 0.69, 4, 0.00025, 1 }, green = { 0.28, 4, 0.00019, 1 }, blue = { 0.97, 4, 0.00096, -1 } },
  { red = { 0.94, 5, 0.00006, 1 }, green = { 0.47, 5, 0.00047, -1 }, blue = { 0, 0, 0, 0 } },
}
Score.NO_SCORE_COLOR = { 0.55, 0.55, 0.55 }
-- El color del GS de un objeto: el de un personaje con ese objeto en todos sus huecos (GearScoreLite).
Score.ITEM_COLOR_FACTOR = 11.25

-- Un número legible (ni secreto ni otra cosa), o nil.
local function Readable(value)
  if ns.IsSecret(value) or type(value) ~= "number" then
    return nil
  end
  return value
end

-- La tabla de A y B para un nivel de objeto y una calidad de la tabla (2, 3 o 4).
function Score.Formula(itemLevel, rarity)
  local formulas = Score.FORMULAS
  local tier
  if rarity == 4 and itemLevel < 100 then
    tier = formulas.LOW_EPIC
  elseif (rarity == 4 and itemLevel < 168) or (rarity == 3 and itemLevel < 148) or (rarity == 2 and itemLevel < 138)
    or itemLevel <= 120 then
    tier = formulas.MIDDLE
  else
    tier = formulas.HIGH
  end
  return tier[rarity] or formulas.MIDDLE[rarity]
end

-- GearScore de un objeto por su nivel, su calidad y su hueco. Devuelve el GS y su valor sin peso (para su color), o
-- 0 y nil si el hueco no cuenta o la calidad no se conoce. Un resultado negativo cuenta 0.
function Score.ItemScore(itemLevel, quality, equipLocation)
  local weight = Score.SLOT_WEIGHTS[equipLocation]
  local entry = Score.QUALITIES[quality]
  if not weight or weight == 0 or not entry then
    return 0, nil
  end
  local formula = Score.Formula(itemLevel, entry.rarity)
  local raw = (itemLevel - formula.A) / formula.B * Score.SCALE
  local score = math.floor(raw * weight * entry.scale)
  if score < 0 then
    return 0, 0
  end
  return score, math.floor(raw)
end

-- Nivel de objeto de un objeto (enlace o número): el que da GetDetailedItemLevelInfo o, si no, baseLevel.
function Score.ItemLevel(item, baseLevel)
  local detailed = C_Item.GetDetailedItemLevelInfo and Readable(C_Item.GetDetailedItemLevelInfo(item))
  if detailed and detailed > 0 then
    return detailed
  end
  return baseLevel
end

-- Lo que vale un objeto (enlace o número): { score, itemLevel, equipLocation, raw }, o nil si el cliente aún no lo
-- tiene o llega secreto. En ese caso pide que lo cargue (GET_ITEM_INFO_RECEIVED avisa cuando llega).
function Score.Item(item)
  local _, _, quality, baseLevel, _, _, _, _, equipLocation = C_Item.GetItemInfo(item)
  quality, baseLevel = Readable(quality), Readable(baseLevel)
  if not quality or not baseLevel or ns.IsSecret(equipLocation) or type(equipLocation) ~= "string" then
    C_Item.RequestLoadItemDataByID(item)
    return nil
  end
  local itemLevel = Score.ItemLevel(item, baseLevel)
  local score, raw = Score.ItemScore(itemLevel, quality, equipLocation)
  return { score = score, itemLevel = itemLevel, equipLocation = equipLocation, raw = raw }
end

-- Lo que pesa el GS de un hueco para la clase: el cazador cuenta poco sus armas cuerpo a cuerpo y mucho la de
-- distancia.
local function HunterFactor(slot)
  if slot == Score.MAIN_HAND_SLOT or slot == Score.OFF_HAND_SLOT then
    return Score.HUNTER_MELEE
  end
  if slot == Score.RANGED_SLOT then
    return Score.HUNTER_RANGED
  end
  return 1
end

-- La media de nivel de objeto que da el cliente: GetAverageItemLevel() (la equipada) para ti y
-- C_PaperDollInfo.GetInspectItemLevel para quien se acaba de inspeccionar. nil si no la da, llega secreta o es 0.
function Score.ClientItemLevel(unit, inspected)
  local level
  if unit == "player" then
    local _, equipped = GetAverageItemLevel()
    level = Readable(equipped)
  elseif inspected then
    level = Readable(C_PaperDollInfo.GetInspectItemLevel(unit))
  end
  if level and level > 0 then
    return math.floor(level)
  end
  return nil
end

-- GearScore de una unidad con lo que lleva puesto: { score, itemLevel, items, complete }. items: objetos leídos;
-- complete es falso si algún hueco con algo no se pudo leer (el cliente aún no tiene el objeto o llega secreto), y
-- entonces el GS se queda corto. inspected: la unidad se acaba de inspeccionar (su media la da el cliente).
function Score.Unit(unit, inspected)
  local _, classFile = UnitClass(unit)
  local hunter = not ns.IsSecret(classFile) and classFile == "HUNTER"
  local total, levels, items, complete = 0, 0, 0, true
  for _, slot in ipairs(Score.SLOTS) do
    local link = GetInventoryItemLink(unit, slot)
    if ns.IsSecret(link) then
      complete = false
    elseif link then
      local item = Score.Item(link)
      if item then
        total = total + item.score * (hunter and HunterFactor(slot) or 1)
        levels = levels + item.itemLevel
        items = items + 1
      else
        complete = false
      end
    else
      -- Sin enlace pero con objeto: el cliente aún no lo tiene.
      local itemID = GetInventoryItemID(unit, slot)
      if ns.IsSecret(itemID) then
        complete = false
      elseif itemID then
        complete = false
        C_Item.RequestLoadItemDataByID(itemID)
      end
    end
  end
  local itemLevel = Score.ClientItemLevel(unit, inspected)
  if not itemLevel then
    itemLevel = items > 0 and math.floor(levels / items) or 0
  end
  return { score = math.floor(total), itemLevel = itemLevel, items = items, complete = complete }
end

-- Un canal del color en un tramo.
local function Channel(channel, score)
  local value = channel[1] + (score - channel[2] * Score.BRACKET) * channel[3] * channel[4]
  return math.max(0, math.min(1, value))
end

-- Color (rojo, verde, azul) de un GearScore.
function Score.Color(score)
  if type(score) ~= "number" or score <= 0 then
    return unpack(Score.NO_SCORE_COLOR)
  end
  local top = Score.BRACKET * #Score.COLORS - 1
  if score > top then
    score = top
  end
  local row = Score.COLORS[math.ceil(score / Score.BRACKET)]
  return Channel(row.red, score), Channel(row.green, score), Channel(row.blue, score)
end

-- Color del GS de un objeto, por su valor sin peso (Score.Item(...).raw).
function Score.ItemColor(raw)
  if not raw then
    return unpack(Score.NO_SCORE_COLOR)
  end
  return Score.Color(raw * Score.ITEM_COLOR_FACTOR)
end
