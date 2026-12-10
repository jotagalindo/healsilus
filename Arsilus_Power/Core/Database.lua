-- Apartado "power" de los perfiles de ArsilusDB: qué barra de recurso del jugador se ve dentro de su marco
-- (playerBars), valores de serie, normalización, validación estricta y la migración que quita lo que ya no existe.
-- Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database

local Database = {}
ns.Database = Database

-- Las barras, en el orden en que se eligen: en el marco de jugador cabe una, la primera que se vea.
Database.BAR_KEYS = { "mana", "energy", "rage" }

-- Cuándo se ve una barra marcada: NOT_CURRENT, solo cuando no es el recurso de ahora (el maná del druida en gato u
-- oso); ALWAYS, siempre que el personaje tenga ese recurso.
Database.WHEN = { NOT_CURRENT = true, ALWAYS = true }

Database.ENUMS = { when = Database.WHEN }
-- Ningún campo numérico: la barra va en el hueco de Blizzard, con su alto y en su sitio.
Database.RANGES = {}

-- Reglas de FillDefaults del núcleo para este apartado.
Database.RULES = {
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
  ranges = Database.RANGES,
}

-- De serie solo el maná, cuando no es el recurso de ahora: es lo que falta en el marco de Blizzard (su tercera barra,
-- AlternatePowerBar, solo sale con recursos que vanilla no tiene). text: el % y el valor en sus extremos ("35%" y
-- "1884"); smooth: la barra se desliza hasta el valor nuevo en vez de saltar.
function Database.DefaultPlayerBars()
  return {
    mana = { show = true, when = "NOT_CURRENT" },
    energy = { show = false, when = "NOT_CURRENT" },
    rage = { show = false, when = "NOT_CURRENT" },
    text = true,
    smooth = true,
  }
end

-- De la versión 1 a la 2: las barras pasan de ir debajo del marco de jugador a ir dentro, en el hueco de su tercera
-- barra, así que su alto (height) y su desplazamiento (offsetX, offsetY) dejan de existir.
function Database.DropPlacement(section)
  local bars = section.playerBars
  if type(bars) == "table" then
    bars.height, bars.offsetX, bars.offsetY = nil, nil, nil
  end
end

function Database.DefaultProfile()
  return { playerBars = Database.DefaultPlayerBars() }
end

-- Quita lo que ya no existe: campos desconocidos de playerBars y de cada barra.
function Database.RemoveUnknownFields(profile, fixes)
  local defaults = Database.DefaultProfile()
  local function Remove(values, known, path)
    for key, value in pairs(values) do
      local fieldPath = path .. "." .. tostring(key)
      if known[key] == nil then
        values[key] = nil
        fixes[#fixes + 1] = fieldPath
      elseif type(value) == "table" then
        Remove(value, known[key], fieldPath)
      end
    end
  end
  for key, value in pairs(profile) do
    if defaults[key] == nil then
      profile[key] = nil
      fixes[#fixes + 1] = tostring(key)
    else
      Remove(value, defaults[key], tostring(key))
    end
  end
end

function Database.NormalizeProfile(profile, fixes)
  CoreDatabase.FillDefaults(profile, Database.DefaultProfile(), "", fixes, Database.RULES)
  Database.RemoveUnknownFields(profile, fixes)
  return profile
end

-- Validación estricta para apartados importados (Database.CheckFields del núcleo): cualquier campo desconocido, mal
-- tipado o con un valor que no existe rechaza todo. Devuelve true, o false y la ruta del primer campo que falla.
function Database.ValidateProfile(profile)
  return CoreDatabase.CheckFields(profile, Database.DefaultProfile(), Database.RULES, "")
end

-- El apartado "power" en el núcleo: sin parte de la cuenta, sin perfil de clase propio y sin nada que traer de
-- Healsilus (no existía).
function Database.Register()
  CoreDatabase.RegisterSection("power", {
    version = 2,
    profile = {
      defaults = Database.DefaultProfile,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    migrations = { [1] = { profile = Database.DropPlacement } },
  })
end
