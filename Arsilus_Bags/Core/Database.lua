-- Datos guardados de las bolsas (ArsilusBagsDB, de la cuenta): opciones, cambios de apartado a mano,
-- posiciones de las ventanas, lo que tiene cada personaje, los objetos marcados para vender (junk) y los grises que
-- se quedan (keep), por número de objeto. Se normalizan al cargar: lo que falta se
-- rellena con lo de serie y lo que no se entiende se descarta. Cada valor guardado que se cambia o se descarta se
-- anota con su ruta ("bags.settings.columns") en la lista de datos corregidos del núcleo, como los de los apartados
-- de los perfiles, y sale en /ars diag.
local _, ns = ...

local Database = { VERSION = 1 }
ns.Database = Database

Database.DEFAULT_SETTINGS = {
  replaceBlizzard = true, columns = 10, itemSize = 36, tooltipCounts = true, showKeyring = true,
  compactSections = true,
}
Database.LIMITS = { columns = { 6, 20 }, itemSize = { 28, 44 } }

-- Claves de ArsilusBagsDB; cualquier otra se descarta.
local TOP_LEVEL_KEYS = {
  version = true, settings = true, overrides = true, characters = true, positions = true, junk = true, keep = true,
}

-- Anota en fixes la ruta de un valor guardado que no se pudo conservar tal cual.
local function Note(fixes, path, key)
  fixes[#fixes + 1] = path .. "." .. tostring(key)
end

local function Boolean(value, fallback)
  if type(value) == "boolean" then
    return value
  end
  return fallback
end

local function Number(value, limits, fallback)
  if type(value) ~= "number" or value ~= value then
    return fallback
  end
  return math.max(limits[1], math.min(limits[2], math.floor(value + 0.5)))
end

-- Lista de huecos ocupados { link, count }; nil si no es una lista. path: su ruta, para anotar los huecos
-- descartados o con el número de objetos corregido.
local function NormalizeSlots(list, path, fixes)
  if type(list) ~= "table" then
    return nil
  end
  local slots = {}
  for position, entry in ipairs(list) do
    if type(entry) == "table" and type(entry.link) == "string" and type(entry.count) == "number" and entry.count > 0 then
      slots[#slots + 1] = { link = entry.link, count = math.floor(entry.count) }
      if slots[#slots].count ~= entry.count then
        Note(fixes, path, position)
      end
    else
      Note(fixes, path, position)
    end
  end
  return slots
end

-- Lo que se vio nuevo en las bolsas de un personaje y aún no ha tenido el ratón encima: { ["bolsa:hueco"] = itemID }.
local function NormalizeNewItems(saved, path, fixes)
  if type(saved) ~= "table" then
    return nil
  end
  local newItems = {}
  for key, itemID in pairs(saved) do
    if type(key) == "string" and string.match(key, "^%-?%d+:%d+$") and type(itemID) == "number" then
      newItems[key] = itemID
    else
      Note(fixes, path, key)
    end
  end
  return newItems
end

-- bank queda en nil si ese personaje aún no ha visitado el banco.
local function NormalizeCharacter(saved, path, fixes)
  if type(saved) ~= "table" then
    return nil
  end
  local character = {
    class = type(saved.class) == "string" and saved.class or nil,
    money = type(saved.money) == "number" and saved.money or 0,
    bags = NormalizeSlots(saved.bags, path .. ".bags", fixes) or {},
    bank = NormalizeSlots(saved.bank, path .. ".bank", fixes),
    newItems = NormalizeNewItems(saved.newItems, path .. ".newItems", fixes),
  }
  for _, key in ipairs({ "class", "money", "bags", "bank", "newItems" }) do
    if saved[key] ~= nil and type(saved[key]) ~= type(character[key]) then
      Note(fixes, path, key)
    end
  end
  return character
end

local function NormalizePosition(saved)
  if type(saved) ~= "table" or type(saved.point) ~= "string" or type(saved.relativePoint) ~= "string"
    or type(saved.x) ~= "number" or type(saved.y) ~= "number" then
    return nil
  end
  return { point = saved.point, relativePoint = saved.relativePoint, x = saved.x, y = saved.y }
end

-- saved: lo guardado (nil o false sin datos: así lo deja el cliente la primera vez). fixes: lista donde anotar lo
-- corregido (la del núcleo al cargar; sin ella no se anota nada). Devuelve una tabla nueva con todo normalizado.
function Database.Normalize(saved, fixes)
  fixes = fixes or {}
  if saved and type(saved) ~= "table" then
    fixes[#fixes + 1] = "bags"
  end
  local data = type(saved) == "table" and saved or {}
  for key in pairs(data) do
    if not TOP_LEVEL_KEYS[key] then
      Note(fixes, "bags", key)
    end
  end
  local parts = {}
  for _, key in ipairs({ "settings", "overrides", "characters", "positions", "junk", "keep" }) do
    if data[key] ~= nil and type(data[key]) ~= "table" then
      Note(fixes, "bags", key)
    end
    parts[key] = type(data[key]) == "table" and data[key] or {}
  end
  local settings = parts.settings
  local defaults = Database.DEFAULT_SETTINGS
  local normalized = {
    version = Database.VERSION,
    settings = {
      replaceBlizzard = Boolean(settings.replaceBlizzard, defaults.replaceBlizzard),
      columns = Number(settings.columns, Database.LIMITS.columns, defaults.columns),
      itemSize = Number(settings.itemSize, Database.LIMITS.itemSize, defaults.itemSize),
      tooltipCounts = Boolean(settings.tooltipCounts, defaults.tooltipCounts),
      showKeyring = Boolean(settings.showKeyring, defaults.showKeyring),
      compactSections = Boolean(settings.compactSections, defaults.compactSections),
    },
    overrides = {}, characters = {}, positions = {}, junk = {}, keep = {},
  }
  for key, value in pairs(settings) do
    if normalized.settings[key] ~= value then
      Note(fixes, "bags.settings", key)
    end
  end
  for itemID, category in pairs(parts.overrides) do
    if type(itemID) == "number" and ns.Categories.VALID[category] then
      normalized.overrides[itemID] = category
    else
      Note(fixes, "bags.overrides", itemID)
    end
  end
  -- Marcados para vender y grises que se quedan: { [itemID] = true }.
  for _, key in ipairs({ "junk", "keep" }) do
    for itemID, marked in pairs(parts[key]) do
      if type(itemID) == "number" and marked == true then
        normalized[key][itemID] = true
      else
        Note(fixes, "bags." .. key, itemID)
      end
    end
  end
  for key, character in pairs(parts.characters) do
    local path = "bags.characters." .. tostring(key)
    normalized.characters[key] = type(key) == "string" and NormalizeCharacter(character, path, fixes) or nil
    if normalized.characters[key] == nil then
      fixes[#fixes + 1] = path
    end
  end
  for key, position in pairs(parts.positions) do
    if key == "bags" or key == "bank" then
      normalized.positions[key] = NormalizePosition(position)
    end
    if normalized.positions[key] == nil then
      Note(fixes, "bags.positions", key)
    end
  end
  return normalized
end

-- ADDON_LOADED: el cliente ya ha cargado ArsilusBagsDB.
function Database:Initialize()
  ArsilusBagsDB = Database.Normalize(ArsilusBagsDB, ns.Core.Database.fixes)
  ns.db = ArsilusBagsDB
  return ns.db
end
