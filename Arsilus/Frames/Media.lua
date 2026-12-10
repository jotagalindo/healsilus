-- Texturas, fuentes y colores compartidos por las barras, la vista previa y las auras.
-- Si otro addon cargó LibSharedMedia (HealBot lo trae), sus texturas y fuentes también se pueden elegir.
local _, ns = ...
local L = ns.L

local Media = {}
ns.Media = Media

Media.TEXTURES = {
  BLIZZARD = "Interface\\TargetingFrame\\UI-StatusBar",
  RAID = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
  FLAT = "Interface\\Buttons\\WHITE8X8",
}
Media.TEXTURE_ORDER = { "BLIZZARD", "RAID", "FLAT" }

-- Fuentes con letras latinas y cirílicas, para ver los nombres de los jugadores rusos. En un cliente que no es ruso,
-- FRIZQT__, MORPHEUS y SKURRI no traen el cirílico: lo traen sus gemelas _CYR (las que usa Blizzard para el alfabeto
-- "russian" en Blizzard_Fonts_Shared de Forever), que son el mismo tipo de letra y también traen tildes y "ñ".
-- ARIALN trae los dos alfabetos.
Media.DEFAULT_FONT = "Fonts\\FRIZQT___CYR.TTF"
Media.FONTS = {
  FRIZQT = "Fonts\\FRIZQT___CYR.TTF",
  ARIALN = "Fonts\\ARIALN.TTF",
  MORPHEUS = "Fonts\\MORPHEUS_CYR.TTF",
  SKURRI = "Fonts\\SKURRI_CYR.TTF",
}
-- Gemela con cirílico de cada fuente del juego que no lo trae, por su ruta en minúsculas (el cliente no distingue
-- mayúsculas en las rutas): LibSharedMedia da "Friz Quadrata TT" como Fonts\FRIZQT__.TTF en un cliente que no es ruso.
Media.CYRILLIC_TWINS = {
  ["fonts\\frizqt__.ttf"] = "Fonts\\FRIZQT___CYR.TTF",
  ["fonts\\morpheus.ttf"] = "Fonts\\MORPHEUS_CYR.TTF",
  ["fonts\\skurri.ttf"] = "Fonts\\SKURRI_CYR.TTF",
}
Media.FONT_ORDER = { "FRIZQT", "ARIALN", "MORPHEUS", "SKURRI" }

Media.PET_COLOR = { r = 0.2, g = 0.8, b = 0.2 }
Media.OFFLINE_COLOR = { r = 0.5, g = 0.5, b = 0.5 }
Media.FALLBACK_COLOR = { r = 0.3, g = 0.7, b = 0.3 }

local function SharedMedia()
  if not LibStub then
    return nil
  end
  return LibStub("LibSharedMedia-3.0", true)
end

local function FromSharedMedia(kind, key)
  local shared = SharedMedia()
  return shared and shared:Fetch(kind, key, true) or nil
end

function Media.Texture(key)
  return Media.TEXTURES[key] or FromSharedMedia("statusbar", key) or Media.TEXTURES.BLIZZARD
end

-- Ruta de la fuente elegida. Una del juego sin cirílico pasa a su gemela con cirílico; las de otros addons (de
-- LibSharedMedia) se quedan como son.
function Media.Font(key)
  local path = Media.FONTS[key] or FromSharedMedia("font", key) or Media.DEFAULT_FONT
  return Media.CYRILLIC_TWINS[string.lower(path)] or path
end

-- Opciones para los desplegables: primero las propias (con nombre traducido) y luego las de LibSharedMedia.
local function Options(order, labels, kind)
  local options, seen = {}, {}
  for _, key in ipairs(order) do
    options[#options + 1] = { value = key, label = labels[key] }
    seen[key] = true
  end
  local shared = SharedMedia()
  if shared then
    local names = shared:List(kind)
    table.sort(names)
    for _, name in ipairs(names) do
      if not seen[name] then
        options[#options + 1] = { value = name, label = name }
      end
    end
  end
  return options
end

function Media.TextureOptions()
  return Options(Media.TEXTURE_ORDER, { BLIZZARD = L.TEXTURE_BLIZZARD, RAID = L.TEXTURE_RAID, FLAT = L.TEXTURE_FLAT }, "statusbar")
end

function Media.FontOptions()
  return Options(Media.FONT_ORDER, { FRIZQT = L.FONT_FRIZQT, ARIALN = L.FONT_ARIALN, MORPHEUS = L.FONT_MORPHEUS, SKURRI = L.FONT_SKURRI }, "font")
end

-- Color de cada clase ya encontrado ({ r, g, b } por clase): no cambia en toda la sesión y C_ClassColor.GetClassColor
-- da un color nuevo en cada llamada (las placas lo piden en cada repaso). El de reserva no se guarda.
local classColors = {}

local function FindClassColor(classToken)
  if C_ClassColor and C_ClassColor.GetClassColor then
    local color = C_ClassColor.GetClassColor(classToken)
    if color then
      return color
    end
  end
  return RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken]
end

function Media.ClassColor(classToken)
  if classToken then
    local known = classColors[classToken]
    if not known then
      local color = FindClassColor(classToken)
      if color then
        known = { color.r, color.g, color.b }
        classColors[classToken] = known
      end
    end
    if known then
      return known[1], known[2], known[3]
    end
  end
  local fallback = Media.FALLBACK_COLOR
  return fallback.r, fallback.g, fallback.b
end

-- Maná más claro que el azul puro de Blizzard (0, 0, 1), que sobre el fondo oscuro apenas contrasta.
-- Gana siempre a PowerBarColor.
Media.MANA_COLOR = { r = 0.3, g = 0.55, b = 1 }

-- Colores por tipo de recurso si el cliente no trae PowerBarColor (Mainline/PowerBarColorUtil.lua de
-- Blizzard_UnitFrame): los mismos que usa Blizzard, salvo el maná.
Media.POWER_COLORS = {
  MANA = Media.MANA_COLOR,
  RAGE = { r = 1, g = 0, b = 0 },
  FOCUS = { r = 1, g = 0.5, b = 0.25 },
  ENERGY = { r = 1, g = 1, b = 0 },
  RUNIC_POWER = { r = 0, g = 0.82, b = 1 },
  LUNAR_POWER = { r = 0.3, g = 0.52, b = 0.9 },
}

-- Color de una barra de recurso ({ r, g, b }) para las barras de la curación y las del jugador. token: "MANA",
-- "RAGE", "ENERGY"… o nil si no se sabe (entonces, color de maná).
function Media.PowerColor(token)
  if token == nil or token == "MANA" then
    return Media.MANA_COLOR
  end
  local color = (PowerBarColor and PowerBarColor[token]) or Media.POWER_COLORS[token]
  return color or Media.MANA_COLOR
end
