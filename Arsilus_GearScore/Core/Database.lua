-- Apartado "gearscore" de los perfiles de ArsilusDB: dónde se ven el GearScore y el nivel de objeto medio (gear),
-- valores de serie, normalización y validación estricta. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database

local Database = {}
ns.Database = Database

-- Solo casillas: ni enumeraciones ni rangos.
Database.RULES = {}

-- De serie, todo encendido:
--   players: el tooltip de los jugadores (tú y los que se inspeccionan);
--   items: el tooltip de los objetos que se equipan;
--   character: la hoja de personaje;
--   inspect: la ventana de inspeccionar de Blizzard;
--   itemLevel: el nivel de objeto medio al lado del GearScore en los cuatro;
--   autoInspect: inspeccionar solo (fuera de combate) a quien pasa por el tooltip.
function Database.DefaultGear()
  return { players = true, items = true, character = true, inspect = true, itemLevel = true, autoInspect = true }
end

function Database.DefaultProfile()
  return { gear = Database.DefaultGear() }
end

-- Completa lo que falta, corrige lo que no vale y quita lo que ya no existe.
function Database.NormalizeProfile(profile, fixes)
  local defaults = Database.DefaultProfile()
  CoreDatabase.FillDefaults(profile, defaults, "", fixes, Database.RULES)
  CoreDatabase.RemoveUnknownFields(profile, defaults, "", fixes)
  return profile
end

-- Validación estricta para apartados importados (Database.CheckFields del núcleo): cualquier campo desconocido o mal
-- tipado rechaza todo. Devuelve true, o false y la ruta del primer campo que falla.
function Database.ValidateProfile(profile)
  return CoreDatabase.CheckFields(profile, Database.DefaultProfile(), Database.RULES, "")
end

-- El apartado "gearscore" en el núcleo: sin parte de la cuenta, sin perfil de clase propio y sin nada que traer de
-- Healsilus (no existía).
function Database.Register()
  CoreDatabase.RegisterSection("gearscore", {
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    migrations = {},
  })
end
