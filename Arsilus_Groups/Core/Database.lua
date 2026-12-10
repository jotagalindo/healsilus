-- Apartado "groups" de los perfiles de ArsilusDB: el filtro por clase de Buscar grupo (finder), valores de serie,
-- normalización y validación estricta. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database

local Database = {}
ns.Database = Database

-- Las nueve clases de vanilla, en el orden del menú, y PLAYER: la clase del personaje que juega.
Database.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
Database.PLAYER_CLASS = "PLAYER"
Database.CLASS_VALUES = { [Database.PLAYER_CLASS] = true }
for _, classFile in ipairs(Database.CLASSES) do
  Database.CLASS_VALUES[classFile] = true
end

-- Qué se hace con lo que lleva esa clase: HIDE, se quita de la lista; MARK, se queda atenuado y con el icono.
Database.MODES = { HIDE = true, MARK = true }

Database.ENUMS = { class = Database.CLASS_VALUES, mode = Database.MODES }

-- Reglas de FillDefaults y CheckFields del núcleo para este apartado.
Database.RULES = {
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
}

-- De serie el filtro apagado, con la clase del personaje y ocultando.
function Database.DefaultFinder()
  return { filter = false, class = Database.PLAYER_CLASS, mode = "HIDE" }
end

function Database.DefaultProfile()
  return { finder = Database.DefaultFinder() }
end

-- Completa lo que falta, corrige lo que no vale y quita lo que ya no existe.
function Database.NormalizeProfile(profile, fixes)
  local defaults = Database.DefaultProfile()
  CoreDatabase.FillDefaults(profile, defaults, "", fixes, Database.RULES)
  CoreDatabase.RemoveUnknownFields(profile, defaults, "", fixes)
  return profile
end

-- Validación estricta para apartados importados (Database.CheckFields del núcleo): cualquier campo desconocido, mal
-- tipado o con un valor que no existe rechaza todo. Devuelve true, o false y la ruta del primer campo que falla.
function Database.ValidateProfile(profile)
  return CoreDatabase.CheckFields(profile, Database.DefaultProfile(), Database.RULES, "")
end

-- El apartado "groups" en el núcleo: sin parte de la cuenta, sin perfil de clase propio y sin nada que traer de
-- Healsilus (no existía).
function Database.Register()
  CoreDatabase.RegisterSection("groups", {
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    migrations = {},
  })
end
