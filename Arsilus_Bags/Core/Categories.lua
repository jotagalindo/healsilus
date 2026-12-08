-- A qué apartado va cada objeto: por su clase (C_Item.GetItemInfoInstant) y su calidad, o el que el
-- jugador eligió a mano (ArsilusBagsDB.overrides, por número de objeto, para todos los personajes).
local _, ns = ...

local Categories = {}
ns.Categories = Categories

-- Orden de los apartados en la ventana. "free" (Libres) va siempre al final y no guarda objetos.
Categories.ORDER = { "equipment", "consumables", "materials", "quest", "keys", "other", "junk" }
Categories.VALID = {}
for _, category in ipairs(Categories.ORDER) do
  Categories.VALID[category] = true
end

-- Clase de objeto "Misión" (Enum.ItemClass.Questitem).
Categories.QUEST_CLASS = 12

-- Clases de objeto: 0 consumible, 2 arma, 4 armadura, 5 componente, 7 comerciable, 9 receta, 12 misión, 13 llave
-- (Enum.ItemClass.Key: las del llavero y las que van sueltas en las bolsas).
Categories.CLASS_CATEGORY = {
  [0] = "consumables", [2] = "equipment", [4] = "equipment", [5] = "materials", [7] = "materials",
  [9] = "materials", [Categories.QUEST_CLASS] = "quest", [13] = "keys",
}

Categories.AUTOMATIC = "automatic"
local POOR_QUALITY = 0

-- classID nil: el cliente aún no sabe la clase del objeto; va a "other".
function Categories.Automatic(classID, quality)
  if quality == POOR_QUALITY then
    return "junk"
  end
  if classID == nil then
    return "other"
  end
  return Categories.CLASS_CATEGORY[classID] or "other"
end

function Categories.For(itemID, classID, quality, overrides)
  local chosen = itemID and overrides and overrides[itemID]
  if chosen and Categories.VALID[chosen] then
    return chosen
  end
  return Categories.Automatic(classID, quality)
end

-- category: un apartado de ORDER, o "automatic" (o nil) para quitar el cambio a mano.
function Categories.SetOverride(overrides, itemID, category)
  if category == nil or category == Categories.AUTOMATIC then
    overrides[itemID] = nil
    return
  end
  if not Categories.VALID[category] then
    error("unknown section " .. tostring(category))
  end
  overrides[itemID] = category
end

-- Nombre del apartado en el idioma del cliente (también "free" y "automatic").
function Categories.Label(category)
  return ns.L["CATEGORY_" .. string.upper(category)]
end
