-- Estilos (skins): todo lo visual de los marcos, con nombre y compartido por toda la cuenta.
-- Aquí están el esquema, los valores por defecto, los estilos de serie y la validación. Sin APIs de WoW.
local _, ns = ...
local L = ns.L
local Database = ns.Database

local StyleData = {}
ns.StyleData = StyleData

-- Situaciones en las que el perfil elige estilo, en el orden de la pestaña Estilos.
StyleData.CONTEXTS = { "solo", "party", "raid10", "raid20", "raid40" }

-- Letras como mucho en el nombre de un estilo (no bytes: una letra rusa o una "ñ" son dos).
local MAX_NAME_LENGTH = 40
local MIN_THRESHOLD_GAP = 0.02

local function TextElement(size, point, x, y)
  return { size = size, outline = "NONE", point = point, x = x, y = y }
end

-- El nombre además tiene un ancho máximo (fracción del ancho útil de la barra): si es más largo se
-- corta con "…" en vez de pisar los iconos que haya en su misma fila.
function StyleData.NameElement(size, point, x, y)
  local element = TextElement(size, point, x, y)
  element.widthPct = 1
  return element
end

-- Dirección de crecimiento por defecto: hacia el centro de la barra (desde la derecha, a la izquierda).
function StyleData.DefaultGrow(position)
  if string.find(position, "RIGHT") then
    return "LEFT"
  end
  return "RIGHT"
end

function StyleData.AuraGroup(position, iconSize)
  return { position = position, x = 0, y = 0, iconSize = iconSize, grow = StyleData.DefaultGrow(position) }
end

-- Estilos guardados o exportados antes de la versión 6: hotsPoint, debuffsPoint e iconSize sueltos.
function StyleData.UpgradeAuras(style)
  local auras = type(style) == "table" and style.auras
  if type(auras) ~= "table" then
    return
  end
  local size = type(auras.iconSize) == "number" and auras.iconSize or nil
  local function Upgrade(key, oldKey, fallback)
    if type(auras[key]) ~= "table" then
      local position = type(auras[oldKey]) == "string" and auras[oldKey] or fallback
      auras[key] = StyleData.AuraGroup(position, size or 14)
    end
  end
  if auras.hotsPoint ~= nil or auras.debuffsPoint ~= nil or size then
    Upgrade("hots", "hotsPoint", "BOTTOMRIGHT")
    Upgrade("debuffs", "debuffsPoint", "TOPRIGHT")
  end
  auras.hotsPoint, auras.debuffsPoint, auras.iconSize = nil, nil, nil
end

function StyleData.DefaultStyle()
  local health = TextElement(10, "BOTTOMLEFT", 4, 3)
  health.mode = "DEFICIT"
  return {
    layout = { width = 110, height = 34, spacing = 2, columns = 8, unitsPerColumn = 5, growth = "DOWN", sortBy = "GROUP" },
    bar = {
      texture = "BLIZZARD",
      colorMode = "CLASS",
      outOfRangeAlpha = 0.4,
      background = { r = 0.06, g = 0.06, b = 0.06, a = 0.9 },
      healthy = { r = 0, g = 1, b = 0 },
      injured = { r = 1, g = 1, b = 0 },
      critical = { r = 1, g = 0, b = 0 },
      injuredAt = 0.65,
      criticalAt = 0.3,
      -- Con la vida llena la barra (relleno, fondo, maná y textos) se ve con esta opacidad.
      fullHealthAlpha = 1,
    },
    text = {
      font = "FRIZQT",
      name = StyleData.NameElement(11, "TOPLEFT", 4, -3),
      health = health,
      status = TextElement(10, "BOTTOMRIGHT", -4, 3),
    },
    -- Icono del rol elegido en el grupo (tanque, sanador, DPS); showDamager también pinta el de DPS.
    role = { show = false, showDamager = true, size = 12, point = "LEFT", x = 3, y = 0 },
    -- Aggro: borde rojo alrededor de quien tanquea y/o puntos rojos, uno por nivel de amenaza (como HealBot).
    aggro = { border = true, dots = true, blink = false, size = 8, point = "RIGHT", x = -3, y = 0 },
    -- Barra de maná, ira, energía… (el recurso que use cada unidad) debajo de la de vida.
    -- healersOnly la deja solo en quien tiene el rol de sanador; thickness es su alto en píxeles.
    -- types: qué recursos se ven (maná, ira, energía, foco de mascotas, poder rúnico y el resto).
    power = {
      show = true, healersOnly = false, thickness = 4,
      types = { MANA = true, RAGE = true, ENERGY = true, FOCUS = true, RUNIC_POWER = true, OTHER = true },
    },
    -- Grupos de iconos sobre la barra: posición (dentro o fuera), desplazamiento, tamaño y hacia dónde
    -- crecen. buffs es el aviso de buff tuyo que falta (un icono).
    auras = {
      hots = StyleData.AuraGroup("BOTTOMRIGHT", 14),
      debuffs = StyleData.AuraGroup("TOPRIGHT", 14),
      buffs = StyleData.AuraGroup("TOPLEFT", 10),
      dispelMode = "RING",
      dispelColors = Database.DefaultDispelColors(),
    },
  }
end

-- Disposiciones de serie (plantillas "Sanador" y "Banda compacta" de Core/BarLayouts.lua), pensadas por
-- filas para que nada se pise (lo comprueba tests/test_bar_layouts.lua). Viven aquí porque también son
-- la disposición de los estilos de serie "Healsilus" y "Compacto banda", que se crean al iniciar la base
-- de datos. Separación de 4 px entre barras: el borde de aggro (2 px por fuera) de dos vecinas no se toca.
--
-- "Sanador": barra 140 × 52, zona de vida 136 × 43.
--   Arriba: nombre (corta antes de los debuffs) · debuffs a la derecha (2 de 16 px).
--   Centro: puntos de aggro pequeños a la izquierda.
--   Abajo: rol · vida (o estado) · buff que falta · HoTs a la derecha (3 de 14 px).
-- "Banda compacta": barra 90 × 36, zona de vida 86 × 28, para bandas de 20 a 40.
--   Arriba: rol pequeño · nombre centrado.
--   Abajo: debuffs a la izquierda (2) · buff que falta en el centro · HoTs a la derecha (3).
--   Sin número de vida ni puntos de aggro (queda el borde rojo); el estado va abajo, en el centro.
local function ShapeGroup(position, x, iconSize, grow)
  return { position = position, x = x, y = 0, iconSize = iconSize, grow = grow }
end

StyleData.LAYOUT_SHAPES = {
  healer = {
    style = {
      layout = { width = 140, height = 52, spacing = 4 },
      power = { thickness = 4 },
      text = {
        name = { size = 12, point = "TOPLEFT", x = 4, y = -3, widthPct = 0.73 },
        health = { size = 11, point = "BOTTOMLEFT", x = 19, y = 3, mode = "DEFICIT" },
        status = { size = 10, point = "BOTTOMLEFT", x = 19, y = 3 },
      },
      role = { show = true, size = 12, point = "BOTTOMLEFT", x = 3, y = 3 },
      aggro = { dots = true, size = 6, point = "LEFT", x = 3, y = 0 },
      auras = {
        hots = ShapeGroup("BOTTOMRIGHT", 0, 14, "LEFT"),
        debuffs = ShapeGroup("TOPRIGHT", 0, 16, "LEFT"),
        buffs = ShapeGroup("BOTTOMRIGHT", -46, 13, "LEFT"),
      },
    },
    profile = { auras = { hotsMax = 3, debuffsMax = 2 } },
  },
  raid = {
    style = {
      layout = { width = 90, height = 36, spacing = 4 },
      power = { thickness = 3 },
      text = {
        name = { size = 10, point = "TOP", x = 0, y = -2, widthPct = 0.8 },
        health = { size = 9, point = "BOTTOM", x = 0, y = 3, mode = "NONE" },
        status = { size = 9, point = "BOTTOM", x = 0, y = 3 },
      },
      role = { show = true, size = 8, point = "TOPLEFT", x = 2, y = -2 },
      aggro = { dots = false, size = 6, point = "TOPRIGHT", x = -2, y = -2 },
      auras = {
        hots = ShapeGroup("BOTTOMRIGHT", 0, 10, "LEFT"),
        debuffs = ShapeGroup("BOTTOMLEFT", 0, 12, "RIGHT"),
        buffs = ShapeGroup("BOTTOM", 0, 10, "RIGHT"),
      },
    },
    profile = { auras = { hotsMax = 3, debuffsMax = 2 } },
  },
}

local function MergeInto(target, source)
  for key, value in pairs(source) do
    if type(value) == "table" then
      if type(target[key]) ~= "table" then
        target[key] = {}
      end
      MergeInto(target[key], value)
    else
      target[key] = value
    end
  end
  return target
end

-- Pone en el estilo la disposición de serie key ("healer" o "raid"). Solo toca tamaños y posiciones:
-- colores, texturas y fuentes se quedan como estaban. Devuelve el mismo estilo.
function StyleData.ApplyLayoutShape(style, key)
  return MergeInto(style, ns.DeepCopy(StyleData.LAYOUT_SHAPES[key].style))
end

-- El estilo de serie "Healsilus": los valores por defecto con la disposición "Sanador".
function StyleData.HealsilusStyle()
  return StyleData.ApplyLayoutShape(StyleData.DefaultStyle(), "healer")
end

-- "Compacto banda": la disposición "Banda compacta" con la textura de banda.
local function CompactRaid()
  local style = StyleData.ApplyLayoutShape(StyleData.DefaultStyle(), "raid")
  style.bar.texture = "RAID"
  return style
end

local function LargeParty()
  local style = StyleData.DefaultStyle()
  style.layout.width, style.layout.height, style.layout.spacing = 170, 46, 4
  style.layout.columns, style.layout.unitsPerColumn = 1, 40
  style.text.name = StyleData.NameElement(13, "TOPLEFT", 6, -4)
  style.text.health.size, style.text.health.x, style.text.health.y = 12, 6, 4
  style.text.status = TextElement(12, "BOTTOMRIGHT", -6, 4)
  style.auras.hots.iconSize, style.auras.debuffs.iconSize, style.auras.buffs.iconSize = 18, 18, 12
  return style
end

local function Classic()
  local style = StyleData.DefaultStyle()
  style.layout.width, style.layout.height = 120, 24
  style.bar.colorMode = "HEALTH"
  style.text.name = StyleData.NameElement(10, "LEFT", 4, 0)
  style.text.health.point, style.text.health.x, style.text.health.y = "RIGHT", -4, 0
  style.text.status = TextElement(10, "CENTER", 0, 0)
  style.auras.hots.iconSize, style.auras.debuffs.iconSize = 12, 12
  style.auras.dispelMode = "BAR"
  return style
end

StyleData.PRESETS = {
  { name = L.STYLE_DEFAULT_NAME, build = StyleData.HealsilusStyle },
  { name = L.STYLE_COMPACT_NAME, build = CompactRaid },
  { name = L.STYLE_LARGE_NAME, build = LargeParty },
  { name = L.STYLE_CLASSIC_NAME, build = Classic },
}

-- Ancho de la caja del nombre: el ancho útil de la barra (sin márgenes) por la fracción elegida.
function StyleData.NameWidth(style)
  return math.max(10, (style.layout.width - 12) * style.text.name.widthPct)
end

-- Margen hacia dentro de la barra para cada posición: 4 px desde un lado, 3 px desde arriba o abajo,
-- y 0 en el eje en que el texto va centrado. Se aplica al elegir una posición nueva.
StyleData.EDGE_PADDING_X, StyleData.EDGE_PADDING_Y = 4, 3

function StyleData.DefaultOffset(point)
  local x, y = 0, 0
  if string.find(point, "LEFT") then
    x = StyleData.EDGE_PADDING_X
  elseif string.find(point, "RIGHT") then
    x = -StyleData.EDGE_PADDING_X
  end
  if string.find(point, "TOP") then
    y = -StyleData.EDGE_PADDING_Y
  elseif string.find(point, "BOTTOM") then
    y = StyleData.EDGE_PADDING_Y
  end
  return x, y
end

-- Quita el margen de esquina que quedó en el eje centrado (|x| ≤ 6, |y| ≤ 4: los márgenes de serie).
function StyleData.RecenterLeftovers(element)
  if type(element) ~= "table" or type(element.point) ~= "string" then
    return
  end
  local point = element.point
  local centeredX = not string.find(point, "LEFT") and not string.find(point, "RIGHT")
  local centeredY = not string.find(point, "TOP") and not string.find(point, "BOTTOM")
  if centeredX and type(element.x) == "number" and math.abs(element.x) <= 6 then
    element.x = 0
  end
  if centeredY and type(element.y) == "number" and math.abs(element.y) <= 4 then
    element.y = 0
  end
end

-- Lados por fuera de la barra: se anclan al botón entero (con su borde) y crecen alejándose de él.
-- Encima y debajo crecen hacia la izquierda o la derecha según el grupo; a los lados, siempre hacia fuera.
local OUTSIDE_GAP = 3
local OUTSIDE = {
  ABOVE = { vertical = "Up" },
  BELOW = { vertical = "Down" },
  OUTSIDE_LEFT = { point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -OUTSIDE_GAP, y = 0, horizontal = "Left", vertical = "Down" },
  OUTSIDE_RIGHT = { point = "TOPLEFT", relativePoint = "TOPRIGHT", x = OUTSIDE_GAP, y = 0, horizontal = "Right", vertical = "Down" },
}

-- Cómo anclar un grupo de iconos ({ position, x, y, grow } del estilo): uno de los nueve puntos dentro
-- de la barra de vida (1 px hacia dentro desde los bordes) o un lado por fuera del botón, más el
-- desplazamiento del usuario. relativeTo: "BAR" (barra de vida) o "BUTTON" (botón entero).
function StyleData.AuraAnchor(group)
  local position = group.position
  local towardsLeft = group.grow == "LEFT"
  local horizontal = towardsLeft and "Left" or "Right"
  local x, y = group.x or 0, group.y or 0
  local outside = OUTSIDE[position]
  if outside and outside.point then
    return {
      relativeTo = "BUTTON", point = outside.point, relativePoint = outside.relativePoint,
      x = outside.x + x, y = outside.y + y, horizontal = outside.horizontal, vertical = outside.vertical,
    }
  end
  if outside then
    -- Encima o debajo: empieza en la esquina del lado desde el que crece.
    local above = position == "ABOVE"
    local side = towardsLeft and "RIGHT" or "LEFT"
    return {
      relativeTo = "BUTTON",
      point = (above and "BOTTOM" or "TOP") .. side, relativePoint = (above and "TOP" or "BOTTOM") .. side,
      x = x, y = (above and OUTSIDE_GAP or -OUTSIDE_GAP) + y, horizontal = horizontal, vertical = outside.vertical,
    }
  end
  local insetX = string.find(position, "LEFT") and 1 or string.find(position, "RIGHT") and -1 or 0
  local insetY = string.find(position, "TOP") and -1 or string.find(position, "BOTTOM") and 1 or 0
  return {
    relativeTo = "BAR", point = position, relativePoint = position,
    x = insetX + x, y = insetY + y,
    horizontal = horizontal, vertical = string.find(position, "BOTTOM") and "Up" or "Down",
  }
end

function StyleData.IsValidName(name)
  if type(name) ~= "string" then
    return false
  end
  local trimmed = string.match(name, "^%s*(.-)%s*$")
  return trimmed ~= "" and ns.Utf8Length(trimmed) <= MAX_NAME_LENGTH
end

-- Quita claves que el esquema no conoce (en cualquier nivel) y las anota en fixes.
local function RemoveUnknown(target, defaults, path, fixes)
  for key, value in pairs(target) do
    local fieldPath = path .. "." .. tostring(key)
    local defaultValue = defaults[key]
    if defaultValue == nil then
      target[key] = nil
      fixes[#fixes + 1] = fieldPath
    elseif type(value) == "table" and type(defaultValue) == "table" then
      RemoveUnknown(value, defaultValue, fieldPath, fixes)
    end
  end
end

function StyleData.NormalizeStyle(style, fixes)
  StyleData.UpgradeAuras(style)
  local defaults = StyleData.DefaultStyle()
  -- Las texturas y fuentes pueden venir de LibSharedMedia: cualquier nombre de texto vale.
  RemoveUnknown(style, defaults, "style", fixes)
  Database.FillDefaults(style, defaults, "style", fixes)
  local bar = style.bar
  if bar.injuredAt < bar.criticalAt + MIN_THRESHOLD_GAP then
    bar.injuredAt = math.min(1, bar.criticalAt + MIN_THRESHOLD_GAP)
    bar.criticalAt = math.min(bar.criticalAt, bar.injuredAt - MIN_THRESHOLD_GAP)
  end
  return style
end

-- Validación estricta, para estilos importados. Devuelve true, o false y la ruta del primer fallo.
local function ValidateAgainst(value, defaultValue, path)
  if type(value) ~= type(defaultValue) then
    return false, path
  end
  if type(defaultValue) ~= "table" then
    local key = string.match(path, "([^%.]+)$")
    if Database.ENUMS[key] and not Database.ENUMS[key][value] then
      return false, path
    end
    local range = Database.RANGES[key]
    if range and (value < range[1] or value > range[2]) then
      return false, path
    end
    if type(value) == "string" and value == "" then
      return false, path
    end
    return true
  end
  for key, entry in pairs(value) do
    local fieldPath = path .. "." .. tostring(key)
    if defaultValue[key] == nil then
      return false, fieldPath
    end
    local valid, failedPath = ValidateAgainst(entry, defaultValue[key], fieldPath)
    if not valid then
      return false, failedPath
    end
  end
  return true
end

function StyleData.ValidateStyle(style)
  return ValidateAgainst(style, StyleData.DefaultStyle(), "style")
end

-- Copias que se instalan la primera vez que se usa el addon (o al pasar a la versión 2).
function StyleData.InstallPresets(styles)
  for _, preset in ipairs(StyleData.PRESETS) do
    if not styles[preset.name] then
      styles[preset.name] = preset.build()
    end
  end
end

-- Convierte la parte visual de un perfil de la versión 1 en un estilo y la quita del perfil.
local MOVED_TO_LAYOUT = { "width", "height", "spacing", "columns", "unitsPerColumn", "growth", "sortBy" }
local MOVED_TO_BAR = { "texture", "colorMode", "outOfRangeAlpha" }

function StyleData.ExtractVersion1Style(profile)
  local style = StyleData.DefaultStyle()
  local frames = type(profile.frames) == "table" and profile.frames or {}
  local auras = type(profile.auras) == "table" and profile.auras or {}
  for _, key in ipairs(MOVED_TO_LAYOUT) do
    if frames[key] ~= nil then
      style.layout[key] = frames[key]
    end
    frames[key] = nil
  end
  for _, key in ipairs(MOVED_TO_BAR) do
    if frames[key] ~= nil then
      style.bar[key] = frames[key]
    end
    frames[key] = nil
  end
  if frames.healthText ~= nil then
    style.text.health.mode = frames.healthText
  end
  frames.healthText = nil
  if type(auras.iconSize) == "number" then
    style.auras.hots.iconSize, style.auras.debuffs.iconSize = auras.iconSize, auras.iconSize
  end
  auras.iconSize = nil
  if type(auras.dispelColors) == "table" then
    for dispelType, color in pairs(auras.dispelColors) do
      style.auras.dispelColors[dispelType] = color
    end
  end
  auras.dispelColors = nil
  return StyleData.NormalizeStyle(style, {})
end
