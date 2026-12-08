-- Apartado "tank" de los perfiles de ArsilusDB: los textos de las placas de nombre (plates). Valores de serie,
-- normalización, validación estricta y el traspaso desde Healsilus. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database
local Handover = ns.Core.Handover

local Database = {}
ns.Database = Database

-- Textos en las placas (Frames/NamePlateThreat.lua), los tres a la vista de serie: health, el % de vida en
-- todas; threat, tu % de amenaza en la de cada enemigo; target, a quién pega el mob ("» Nombre"). position es
-- uno de los nueve puntos de la barra de vida, un lado por fuera (ABOVE, BELOW, OUTSIDE_LEFT, OUTSIDE_RIGHT) o
-- justo encima del recuadro del nivel (ABOVE_LEVEL); x e y, el desplazamiento desde ahí; size, el tamaño de la
-- letra; background, un fondo oscuro detrás para leerlo mejor. target lleva además a quién se nombra: onTank (al
-- que tiene el rol de tanque), onOthers (a los demás del grupo) y onMe (a ti); de serie, solo a los demás.
-- De serie, como lo tiene el usuario: la vida en el centro sin fondo, tu % justo encima del nivel (3 px más arriba)
-- y el nombre debajo de la barra (4 px más abajo), los dos con fondo.
Database.PLATE_TEXTS = { "health", "threat", "target" }

Database.PLATE_POSITIONS = { ABOVE_LEVEL = true }
for value in pairs(CoreDatabase.POSITIONS) do
  Database.PLATE_POSITIONS[value] = true
end

-- Valores permitidos por nombre de campo y rangos: en este apartado position solo existe dentro de cada texto.
Database.ENUMS = { position = Database.PLATE_POSITIONS }
Database.RANGES = CoreDatabase.TEXT_RANGES

-- Reglas de FillDefaults del núcleo para este apartado.
Database.RULES = {
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
  ranges = Database.RANGES,
}

function Database.DefaultPlates()
  return {
    health = { show = true, position = "CENTER", x = 0, y = 0, size = 10, background = false },
    threat = { show = true, position = "ABOVE_LEVEL", x = 0, y = 3, size = 10, background = true },
    target = {
      show = true, position = "BELOW", x = 0, y = -4, size = 10, background = true,
      onTank = false, onOthers = true, onMe = false,
    },
  }
end

function Database.DefaultProfile()
  return { plates = Database.DefaultPlates() }
end

-- Placas guardadas por la versión 8 en desarrollo de Healsilus: cada texto tenía point (solo los nueve puntos
-- de dentro de la barra) en vez de position. Se pasa a position, salvo en target: el nombre de a quién pega el
-- mob iba dentro, a la izquierda, y el usuario lo quiere fuera, así que toma la posición de serie.
function Database.UpgradePlateTexts(plates)
  if type(plates) ~= "table" then
    return
  end
  for textKey, text in pairs(plates) do
    if type(text) == "table" and text.point ~= nil then
      if text.position == nil and textKey ~= "target" then
        text.position = text.point
      end
      text.point = nil
    end
  end
end

-- Quita de plates lo que ya no existe: textos y campos desconocidos dentro de cada texto.
function Database.RemoveUnknownPlateFields(plates, fixes)
  local defaults = Database.DefaultPlates()
  for textKey, text in pairs(plates) do
    local textDefaults = defaults[textKey]
    if textDefaults == nil then
      plates[textKey] = nil
      fixes[#fixes + 1] = "plates." .. tostring(textKey)
    else
      for field in pairs(text) do
        if textDefaults[field] == nil then
          text[field] = nil
          fixes[#fixes + 1] = "plates." .. tostring(textKey) .. "." .. tostring(field)
        end
      end
    end
  end
end

function Database.NormalizeProfile(profile, fixes)
  Database.UpgradePlateTexts(profile.plates)
  CoreDatabase.FillDefaults(profile, Database.DefaultProfile(), "", fixes, Database.RULES)
  Database.RemoveUnknownPlateFields(profile.plates, fixes)
  return profile
end

-- Validación estricta para apartados importados (Database.CheckFields del núcleo): cualquier texto o campo
-- desconocido, mal tipado o con una posición que no existe rechaza todo. Devuelve true, o false y la ruta del
-- primer campo que falla.
function Database.ValidateProfile(profile)
  return CoreDatabase.CheckFields(profile, Database.DefaultProfile(), Database.RULES, "")
end

-- Copia de los datos de Healsilus (Handover.SOURCE, en Handover.ImportSection) o perfil de un texto HS2
-- (Handover.SplitProfile) puesta al día en lo que toca al tanque. En las compilaciones de desarrollo de la 0.0.5
-- (versión 7) las tres casillas de las placas estaban en frames (Handover.PLATE_FLAGS); pasan a plates con lo que
-- el usuario tenía marcado. Un perfil sin ninguna de esas casillas no gana plates: así un texto de la 0.0.2 a la
-- 0.0.4, que no trae nada del tanque, no trae apartado del tanque y no pisa el tuyo al importarlo. Lo demás lo pone
-- NormalizeProfile. Sin versión o con una más nueva no se toca (la curación anota la más nueva en /ars diag).
function Database.UpgradeLegacy(copy)
  if type(copy.version) ~= "number" or copy.version >= Handover.LEGACY_VERSION then
    return
  end
  Handover.EachLegacyProfile(copy, function(profile)
    if type(profile.frames) ~= "table" then
      return
    end
    local plates = type(profile.plates) == "table" and profile.plates or {}
    local found = false
    for textKey, flag in pairs(Handover.PLATE_FLAGS) do
      local shown = profile.frames[flag]
      if type(shown) == "boolean" then
        if type(plates[textKey]) ~= "table" then
          plates[textKey] = {}
        end
        plates[textKey].show = shown
        found = true
      end
    end
    if found then
      profile.plates = plates
    end
  end)
end

-- El apartado "tank" en el núcleo: sin parte de la cuenta y sin perfil de clase propio.
function Database.Register()
  CoreDatabase.RegisterSection("tank", {
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    migrations = {},
    legacy = { upgrade = Database.UpgradeLegacy },
  })
end
