-- Apartado "power" de los perfiles de ArsilusDB: qué barras de recurso del jugador se ven debajo de su marco
-- (playerBars), valores de serie, normalización y validación estricta. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database

local Database = {}
ns.Database = Database

-- Las barras, en el orden en que se apilan debajo del marco de jugador.
Database.BAR_KEYS = { "mana", "energy", "rage" }

-- Cuándo se ve una barra marcada: NOT_CURRENT, solo cuando no es el recurso de ahora (el maná del druida en gato u
-- oso); ALWAYS, siempre que el personaje tenga ese recurso.
Database.WHEN = { NOT_CURRENT = true, ALWAYS = true }

Database.ENUMS = { when = Database.WHEN }
-- Alto de cada barra y desplazamiento de las barras desde su sitio de serie, en píxeles.
Database.RANGES = { height = { 4, 20 }, offsetX = { -300, 300 }, offsetY = { -300, 300 } }

-- Reglas de FillDefaults del núcleo para este apartado.
Database.RULES = {
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
  ranges = Database.RANGES,
}

-- De serie solo el maná, cuando no es el recurso de ahora: es lo que falta en el marco de Blizzard (Forever no carga
-- AlternatePowerBar). height: alto de cada barra; text: el % y el valor en sus extremos ("35%" y "1884"); smooth: la barra se
-- desliza hasta el valor nuevo en vez de saltar; offsetX/offsetY: cuánto se mueven las barras desde su sitio de serie
-- (debajo del marco de jugador y de los puntos de combo; X a la derecha, Y hacia arriba).
function Database.DefaultPlayerBars()
  return {
    mana = { show = true, when = "NOT_CURRENT" },
    energy = { show = false, when = "NOT_CURRENT" },
    rage = { show = false, when = "NOT_CURRENT" },
    height = 10,
    text = true,
    smooth = true,
    offsetX = 0,
    offsetY = 0,
  }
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
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    migrations = {},
  })
end
