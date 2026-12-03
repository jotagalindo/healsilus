-- Datos guardados de las bolsas (HealsilusBagsDB, de la cuenta): opciones, cambios de apartado a mano,
-- posiciones de las ventanas y lo que tiene cada personaje. Se normalizan al cargar: lo que falta se
-- rellena con lo de serie y lo que no se entiende se descarta.
local _, ns = ...

local Database = { VERSION = 1 }
ns.Database = Database

Database.DEFAULT_SETTINGS = { replaceBlizzard = true, columns = 10, itemSize = 36, tooltipCounts = true }
Database.LIMITS = { columns = { 6, 20 }, itemSize = { 28, 44 } }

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

-- Lista de huecos ocupados { link, count }; nil si no es una lista.
local function NormalizeSlots(list)
  if type(list) ~= "table" then
    return nil
  end
  local slots = {}
  for _, entry in ipairs(list) do
    if type(entry) == "table" and type(entry.link) == "string" and type(entry.count) == "number" and entry.count > 0 then
      slots[#slots + 1] = { link = entry.link, count = math.floor(entry.count) }
    end
  end
  return slots
end

-- bank queda en nil si ese personaje aún no ha visitado el banco.
local function NormalizeCharacter(saved)
  if type(saved) ~= "table" then
    return nil
  end
  return {
    class = type(saved.class) == "string" and saved.class or nil,
    money = type(saved.money) == "number" and saved.money or 0,
    bags = NormalizeSlots(saved.bags) or {},
    bank = NormalizeSlots(saved.bank),
  }
end

local function NormalizePosition(saved)
  if type(saved) ~= "table" or type(saved.point) ~= "string" or type(saved.relativePoint) ~= "string"
    or type(saved.x) ~= "number" or type(saved.y) ~= "number" then
    return nil
  end
  return { point = saved.point, relativePoint = saved.relativePoint, x = saved.x, y = saved.y }
end

function Database.Normalize(saved)
  local data = type(saved) == "table" and saved or {}
  local settings = type(data.settings) == "table" and data.settings or {}
  local defaults = Database.DEFAULT_SETTINGS
  local normalized = {
    version = Database.VERSION,
    settings = {
      replaceBlizzard = Boolean(settings.replaceBlizzard, defaults.replaceBlizzard),
      columns = Number(settings.columns, Database.LIMITS.columns, defaults.columns),
      itemSize = Number(settings.itemSize, Database.LIMITS.itemSize, defaults.itemSize),
      tooltipCounts = Boolean(settings.tooltipCounts, defaults.tooltipCounts),
    },
    overrides = {}, characters = {}, positions = {},
  }
  if type(data.overrides) == "table" then
    for itemID, category in pairs(data.overrides) do
      if type(itemID) == "number" and ns.Categories.VALID[category] then
        normalized.overrides[itemID] = category
      end
    end
  end
  if type(data.characters) == "table" then
    for key, character in pairs(data.characters) do
      if type(key) == "string" then
        normalized.characters[key] = NormalizeCharacter(character)
      end
    end
  end
  if type(data.positions) == "table" then
    normalized.positions.bags = NormalizePosition(data.positions.bags)
    normalized.positions.bank = NormalizePosition(data.positions.bank)
  end
  return normalized
end

-- ADDON_LOADED: el cliente ya ha cargado HealsilusBagsDB.
function Database:Initialize()
  HealsilusBagsDB = Database.Normalize(HealsilusBagsDB)
  ns.db = HealsilusBagsDB
  return ns.db
end
