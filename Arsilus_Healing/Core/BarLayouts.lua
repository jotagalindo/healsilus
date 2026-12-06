-- Plantillas de disposición: dónde va cada cosa dentro de la barra (nombre, vida, estado, rol, aggro,
-- HoTs, debuffs y buff que falta), sus tamaños, el tamaño de la barra y cuántos iconos caben. Se aplican
-- al estilo activo sin tocar colores, texturas ni fuentes. Las guardadas son de toda la cuenta
-- (ArsilusDB.global.healing.barLayouts). Sin APIs de WoW: se prueba fuera del juego.
local _, ns = ...
local L = ns.L

local BarLayouts = {}
ns.BarLayouts = BarLayouts

local MAX_SAVED = 12

-- Rutas del estilo que forman una disposición.
BarLayouts.STYLE_PATHS = {
  "layout.width", "layout.height", "layout.spacing", "power.thickness",
  "text.name.size", "text.name.point", "text.name.x", "text.name.y", "text.name.widthPct",
  "text.health.size", "text.health.point", "text.health.x", "text.health.y", "text.health.mode",
  "text.status.size", "text.status.point", "text.status.x", "text.status.y",
  "role.show", "role.size", "role.point", "role.x", "role.y",
  "aggro.dots", "aggro.size", "aggro.point", "aggro.x", "aggro.y",
}
for _, group in ipairs({ "hots", "debuffs", "buffs" }) do
  for _, key in ipairs({ "position", "x", "y", "iconSize", "grow" }) do
    BarLayouts.STYLE_PATHS[#BarLayouts.STYLE_PATHS + 1] = "auras." .. group .. "." .. key
  end
end

-- Del perfil: cuántos HoTs y debuffs se dibujan (el sitio que ocupan depende de ello).
BarLayouts.PROFILE_PATHS = { "auras.hotsMax", "auras.debuffsMax" }

local function Split(path)
  local parts = {}
  for part in string.gmatch(path, "[^%.]+") do
    parts[#parts + 1] = part
  end
  return parts
end

local function Read(root, path)
  local current = root
  for _, part in ipairs(Split(path)) do
    if type(current) ~= "table" then
      return nil
    end
    current = current[part]
  end
  return current
end

local function Write(root, path, value)
  local parts = Split(path)
  local current = root
  for position = 1, #parts - 1 do
    current = current[parts[position]]
  end
  current[parts[#parts]] = value
end

-- Disposición del estilo y el perfil dados: { style = { [ruta] = valor }, profile = { ... } }.
function BarLayouts.Capture(style, profile)
  local data = { style = {}, profile = {} }
  for _, path in ipairs(BarLayouts.STYLE_PATHS) do
    data.style[path] = Read(style, path)
  end
  for _, path in ipairs(BarLayouts.PROFILE_PATHS) do
    data.profile[path] = Read(profile, path)
  end
  return data
end

local function ValidValue(path, value, defaultValue)
  if type(value) ~= type(defaultValue) then
    return false
  end
  local key = string.match(path, "([^%.]+)$")
  local enum = ns.Database.ENUMS[key]
  if enum and not enum[value] then
    return false
  end
  local range = ns.Database.RANGES[key]
  if range and (value < range[1] or value > range[2]) then
    return false
  end
  return true
end

-- Validación estricta (datos guardados o importados): solo rutas conocidas, con tipo y valores válidos.
function BarLayouts.IsValid(data)
  if type(data) ~= "table" or type(data.style) ~= "table" or type(data.profile) ~= "table" then
    return false
  end
  local style, profile = ns.StyleData.DefaultStyle(), ns.Database.DefaultProfile()
  local known = {}
  for _, path in ipairs(BarLayouts.STYLE_PATHS) do
    known[path] = true
  end
  for path, value in pairs(data.style) do
    if not known[path] or not ValidValue(path, value, Read(style, path)) then
      return false
    end
  end
  local knownProfile = {}
  for _, path in ipairs(BarLayouts.PROFILE_PATHS) do
    knownProfile[path] = true
  end
  for path, value in pairs(data.profile) do
    if not knownProfile[path] or not ValidValue(path, value, Read(profile, path)) then
      return false
    end
  end
  return true
end

-- Aplica la disposición al estilo y al perfil (solo lo que trae; el resto se queda como estaba).
function BarLayouts.Apply(data, style, profile)
  for path, value in pairs(data.style) do
    Write(style, path, value)
  end
  for path, value in pairs(data.profile) do
    Write(profile, path, value)
  end
  ns.StyleData.NormalizeStyle(style, {})
end

-- Propuestas de serie: sus medidas están en Core/StyleData.lua (StyleData.LAYOUT_SHAPES), porque también
-- son la disposición de los estilos de serie "Healsilus" y "Compacto banda".
BarLayouts.PRESETS = {
  { key = "healer", name = L.BAR_LAYOUT_HEALER, description = L.BAR_LAYOUT_HEALER_DESC },
  { key = "raid", name = L.BAR_LAYOUT_RAID, description = L.BAR_LAYOUT_RAID_DESC },
}

function BarLayouts.Preset(key)
  local shape = ns.StyleData.LAYOUT_SHAPES[key]
  if not shape then
    return nil
  end
  return BarLayouts.Capture(shape.style, shape.profile)
end

local function Store()
  return ns.Database.db.barLayouts
end

function BarLayouts.SavedNames()
  local names = {}
  for name in pairs(Store()) do
    names[#names + 1] = name
  end
  table.sort(names)
  return names
end

-- Guarda la disposición actual con un nombre. Devuelve el nombre limpio, o nil y el motivo.
function BarLayouts.Save(name, style, profile)
  if not ns.StyleData.IsValidName(name) then
    return nil, "bad name"
  end
  local clean = string.match(name, "^%s*(.-)%s*$")
  if Store()[clean] then
    return nil, "name taken"
  end
  if #BarLayouts.SavedNames() >= MAX_SAVED then
    return nil, "full"
  end
  Store()[clean] = BarLayouts.Capture(style, profile)
  return clean
end

function BarLayouts.Delete(name)
  Store()[name] = nil
end

-- Al cargar: se quitan las guardadas que no sean válidas (y se anota en fixes).
function BarLayouts.Normalize(saved, fixes)
  for name, data in pairs(saved) do
    if type(name) ~= "string" or not BarLayouts.IsValid(data) then
      saved[name] = nil
      fixes[#fixes + 1] = "barLayouts." .. tostring(name)
    end
  end
end
