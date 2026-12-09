-- Lo que tiene cada personaje, guardado en ArsilusBagsDB.characters (compartido por la cuenta):
-- clase, oro y, de bolsas y banco, la lista de huecos ocupados (enlace y cantidad). La clave es la de
-- Arsilus ("Nombre-Reino"). Los recuentos por objeto (tooltips) salen de un recuento por lista de huecos, que solo se
-- hace para una lista nueva: Save nunca cambia una lista guardada, pone otra (version sube con cada cambio).
local _, ns = ...

local CharacterStore = { version = 0 }
ns.CharacterStore = CharacterStore

-- Recuento por objeto de cada lista de huecos guardada ({ [itemID] = cantidad }). Claves débiles: el de una lista que
-- ya no está guardada se va con ella.
local countsBySlots = setmetatable({}, { __mode = "k" })

local function Touch()
  CharacterStore.version = CharacterStore.version + 1
end

function CharacterStore.ItemIDFromLink(link)
  if type(link) ~= "string" then
    return nil
  end
  return tonumber(string.match(link, "item:(%d+)"))
end

-- "Arsilus-Bah" → "Arsilus" (los nombres de personaje no llevan guion).
function CharacterStore.DisplayName(key)
  return string.match(key, "^([^%-]+)") or key
end

-- info: { class, money }. Solo clase y oro (los recuentos no dependen de ellos). Crea el personaje si
-- aún no está guardado. La clase da el color de su línea en los tooltips: si cambia, sube version.
function CharacterStore.SaveInfo(characters, key, info)
  local character = characters[key]
  if not character then
    character = { bags = {} }
    characters[key] = character
  end
  if info.class and info.class ~= character.class then
    character.class = info.class
    Touch()
  end
  character.money = info.money or character.money or 0
  return character
end

-- ¿Lo guardado (saved, puede ser nil) tiene lo mismo que items, en el mismo orden? Solo cuentan los objetos con
-- enlace legible. Se compara sin construir nada: casi siempre es igual.
local function SameAsItems(saved, items)
  if saved == nil then
    return false
  end
  local position = 0
  for _, item in ipairs(items) do
    if type(item.link) == "string" then
      position = position + 1
      local other = saved[position]
      if other == nil or other.link ~= item.link or other.count ~= (item.count or 1) then
        return false
      end
    end
  end
  return position == #saved
end

-- info: { class, money }. kind: "bags" o "bank". items: los de Inventory.Read (con link y count);
-- los que no tienen enlace legible no se guardan. Solo si cambió algo se guarda otra lista (y sube version).
function CharacterStore.Save(characters, key, info, kind, items)
  local character = CharacterStore.SaveInfo(characters, key, info)
  if SameAsItems(character[kind], items) then
    return character
  end
  local slots = {}
  for _, item in ipairs(items) do
    if type(item.link) == "string" then
      slots[#slots + 1] = { link = item.link, count = item.count or 1 }
    end
  end
  character[kind] = slots
  Touch()
  return character
end

-- Nunca el personaje actual. Devuelve true si lo borró.
function CharacterStore.Delete(characters, key, currentKey)
  if key == currentKey or characters[key] == nil then
    return false
  end
  characters[key] = nil
  Touch()
  return true
end

-- El personaje actual primero (si está guardado) y el resto por orden alfabético.
function CharacterStore.Keys(characters, currentKey)
  local keys = {}
  for key in pairs(characters) do
    if key ~= currentKey then
      keys[#keys + 1] = key
    end
  end
  table.sort(keys)
  if characters[currentKey] then
    table.insert(keys, 1, currentKey)
  end
  return keys
end

-- Cuántos hay de itemID en una lista de huecos guardada (nil si no la hay). Su recuento por objeto se hace una vez.
local function CountIn(slots, itemID)
  if type(slots) ~= "table" then
    return 0
  end
  local counts = countsBySlots[slots]
  if not counts then
    counts = {}
    for _, entry in ipairs(slots) do
      local entryID = CharacterStore.ItemIDFromLink(entry.link)
      if entryID then
        counts[entryID] = (counts[entryID] or 0) + entry.count
      end
    end
    countsBySlots[slots] = counts
  end
  return counts[itemID] or 0
end

local function ByKey(left, right)
  return left.key < right.key
end

-- Quién tiene el objeto: { { key, class, bags, bank, total } } por orden de clave; vacío si nadie.
function CharacterStore.Count(characters, itemID)
  local result = {}
  for key, character in pairs(characters) do
    local bags, bank = CountIn(character.bags, itemID), CountIn(character.bank, itemID)
    if bags + bank > 0 then
      result[#result + 1] = { key = key, class = character.class, bags = bags, bank = bank, total = bags + bank }
    end
  end
  table.sort(result, ByKey)
  return result
end
