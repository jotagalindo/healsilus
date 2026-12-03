-- Lo que tiene cada personaje, guardado en HealsilusBagsDB.characters (compartido por la cuenta):
-- clase, oro y, de bolsas y banco, la lista de huecos ocupados (enlace y cantidad). La clave es la de
-- Healsilus ("Nombre-Reino"). Los recuentos por objeto (tooltips) usan un índice que se rehace solo
-- cuando algo cambia.
local _, ns = ...

local CharacterStore = { version = 0 }
ns.CharacterStore = CharacterStore

local index, indexSource, indexVersion = nil, nil, -1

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
-- aún no está guardado.
function CharacterStore.SaveInfo(characters, key, info)
  local character = characters[key]
  if not character then
    character = { bags = {} }
    characters[key] = character
  end
  character.class = info.class or character.class
  character.money = info.money or character.money or 0
  return character
end

-- ¿Las dos listas de huecos guardados tienen lo mismo, en el mismo orden? saved puede ser nil.
local function SameSlots(saved, slots)
  if saved == nil or #saved ~= #slots then
    return false
  end
  for position, entry in ipairs(slots) do
    local other = saved[position]
    if other.link ~= entry.link or other.count ~= entry.count then
      return false
    end
  end
  return true
end

-- info: { class, money }. kind: "bags" o "bank". items: los de Inventory.Read (con link y count);
-- los que no tienen enlace legible no se guardan. Si los huecos no cambiaron, el índice de los
-- recuentos no se rehace.
function CharacterStore.Save(characters, key, info, kind, items)
  local character = CharacterStore.SaveInfo(characters, key, info)
  local slots = {}
  for _, item in ipairs(items) do
    if type(item.link) == "string" then
      slots[#slots + 1] = { link = item.link, count = item.count or 1 }
    end
  end
  if not SameSlots(character[kind], slots) then
    character[kind] = slots
    Touch()
  end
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

-- { [itemID] = { [clave] = { bags = n, bank = n } } }
local function BuildIndex(characters)
  local built = {}
  for key, character in pairs(characters) do
    for _, kind in ipairs({ "bags", "bank" }) do
      for _, entry in ipairs(character[kind] or {}) do
        local itemID = CharacterStore.ItemIDFromLink(entry.link)
        if itemID then
          local perItem = built[itemID]
          if not perItem then
            perItem = {}
            built[itemID] = perItem
          end
          local counts = perItem[key]
          if not counts then
            counts = { bags = 0, bank = 0 }
            perItem[key] = counts
          end
          counts[kind] = counts[kind] + entry.count
        end
      end
    end
  end
  return built
end

-- Quién tiene el objeto: { { key, class, bags, bank, total } } por orden de clave; vacío si nadie.
function CharacterStore.Count(characters, itemID)
  if index == nil or indexSource ~= characters or indexVersion ~= CharacterStore.version then
    index, indexSource, indexVersion = BuildIndex(characters), characters, CharacterStore.version
  end
  local result = {}
  for key, counts in pairs(index[itemID] or {}) do
    local character = characters[key]
    result[#result + 1] = {
      key = key, class = character and character.class, bags = counts.bags, bank = counts.bank,
      total = counts.bags + counts.bank,
    }
  end
  table.sort(result, function(left, right)
    return left.key < right.key
  end)
  return result
end
