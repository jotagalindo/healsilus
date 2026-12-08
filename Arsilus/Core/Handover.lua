-- Traspaso desde Healsilus. La primera vez que se crea ArsilusDB, si existe HealsilusDB (lo carga el addon de
-- transición Healsilus), el núcleo copia personajes, minimapa y depuración (ImportCore). Cada módulo, la
-- primera vez que se carga (ese día o en otra sesión), trae su parte (ImportSection). HealsilusDB nunca se
-- cambia ni se borra.
local _, ns = ...

-- LEGACY_SECTION_VERSION: versión del apartado de un módulo recién traído de Healsilus; sus migraciones lo
-- llevan desde ahí a la actual.
local Handover = { SOURCE = "HealsilusDB", LEGACY_SECTION_VERSION = 1 }
ns.Handover = Handover

-- De qué apartado es cada campo de un perfil de Healsilus.
Handover.PROFILE_OWNERS = {
  bindings = "healing", clicks = "healing", frames = "healing", auras = "healing", buffs = "healing",
  styleRules = "healing", plates = "tank",
}

-- Última versión de HealsilusDB: los pasos antiguos de cada módulo (UpgradeLegacy) llevan su copia hasta ella.
Handover.LEGACY_VERSION = 8

-- Casillas de las placas en frames hasta la versión 7 (texto de la placa → casilla). En la 8 pasaron a plates.
Handover.PLATE_FLAGS = { health = "healthOnPlates", threat = "threatOnPlates", target = "plateLooseWarning" }

local function TableOr(value)
  return type(value) == "table" and value or {}
end

-- HealsilusDB si el cliente lo ha cargado; nil si no.
function Handover.Legacy()
  if type(HealsilusDB) == "table" then
    return HealsilusDB
  end
  return nil
end

-- visit(perfil) por cada perfil de HealsilusDB (de clase, propio y por especialización) que es una tabla. Lo
-- usan los pasos antiguos de cada módulo (UpgradeLegacy) sobre su copia.
function Handover.EachLegacyProfile(legacy, visit)
  for _, profile in pairs(TableOr(legacy.classProfiles)) do
    if type(profile) == "table" then
      visit(profile)
    end
  end
  for _, character in pairs(TableOr(legacy.characters)) do
    if type(character) == "table" then
      if type(character.own) == "table" then
        visit(character.own)
      end
      for _, profile in pairs(TableOr(character.specs)) do
        if type(profile) == "table" then
          visit(profile)
        end
      end
    end
  end
end

-- Al crear ArsilusDB: los personajes (clase, opciones de perfil y un hueco vacío por cada perfil propio o de
-- especialización), los que tenían Healsilus apagado (su curación queda apagada), el minimapa y la depuración.
-- Lo demás lo normaliza Database:Initialize. Devuelve true si había algo que traspasar.
function Handover.ImportCore(db)
  local legacy = Handover.Legacy()
  if not legacy then
    return false
  end
  db.classProfiles, db.characters = {}, {}
  for classToken, profile in pairs(TableOr(legacy.classProfiles)) do
    if type(classToken) == "string" and type(profile) == "table" then
      db.classProfiles[classToken] = {}
    end
  end
  for characterKey, character in pairs(TableOr(legacy.characters)) do
    if type(characterKey) == "string" and type(character) == "table" then
      local copy = {
        class = character.class, useClassProfile = character.useClassProfile,
        useSpecProfiles = character.useSpecProfiles, specs = {}, disabledModules = {},
      }
      if type(character.own) == "table" then
        copy.own = {}
      end
      for specIndex, profile in pairs(TableOr(character.specs)) do
        if type(profile) == "table" then
          copy.specs[specIndex] = {}
        end
      end
      db.characters[characterKey] = copy
    end
  end
  for characterKey, disabled in pairs(TableOr(legacy.disabledCharacters)) do
    if type(characterKey) == "string" and disabled == true then
      local character = db.characters[characterKey] or { specs = {}, disabledModules = {} }
      character.disabledModules.healing = true
      db.characters[characterKey] = character
    end
  end
  local minimap = TableOr(legacy.minimap)
  db.global = { core = { minimap = { angle = minimap.angle, hide = minimap.hide }, debug = legacy.debug } }
  db.migratedFrom = Handover.SOURCE
  return true
end

-- La parte de un perfil de Healsilus que es del apartado name.
function Handover.PartOf(flat, name)
  local part = {}
  for key, value in pairs(flat) do
    if Handover.PROFILE_OWNERS[key] == name then
      part[key] = value
    end
  end
  return part
end

-- Primera carga del módulo name tras un traspaso: pone al día una copia de HealsilusDB con sus pasos antiguos
-- (spec.legacy.upgrade), deja su parte en cada hueco de perfil que preparó ImportCore y su parte de la cuenta
-- (spec.legacy.global). Los pasos del módulo, que pueden fallar, van antes de escribir nada en db: si uno
-- falla no queda nada traído a medias y se vuelve a intentar en la próxima sesión. Devuelve false si
-- HealsilusDB ya no está (el addon de transición se quitó).
function Handover.ImportSection(db, name, spec)
  local legacy = Handover.Legacy()
  if not legacy then
    return false
  end
  local copy = ns.DeepCopy(legacy)
  spec.legacy.upgrade(copy)
  local global = spec.global and spec.legacy.global and spec.legacy.global(copy)
  local function Place(target, source)
    if type(target) == "table" and type(source) == "table" then
      target[name] = Handover.PartOf(source, name)
    end
  end
  for classToken, profile in pairs(TableOr(copy.classProfiles)) do
    Place(db.classProfiles[classToken], profile)
  end
  for characterKey, character in pairs(TableOr(copy.characters)) do
    local target = db.characters[characterKey]
    if type(target) == "table" and type(character) == "table" then
      Place(target.own, character.own)
      for specIndex, profile in pairs(TableOr(character.specs)) do
        Place(target.specs[specIndex], profile)
      end
    end
  end
  if global then
    db.global[name] = global
  end
  db.sectionVersions[name] = Handover.LEGACY_SECTION_VERSION
  db.legacyImported[name] = true
  return true
end

-- Versión de HealsilusDB que se supone en un texto HS2:, que no la lleva (Healsilus 0.0.2–0.0.5 exportaba desde
-- las versiones 6 a 8). Con la 7 solo se aplica el paso de la 7 a la 8: pasa a plates las casillas de las placas
-- que había en frames, que ninguna versión publicada guardó (solo las de desarrollo de la 0.0.5); en los textos de
-- las versiones publicadas no cambia nada. El de la 6 a la 7 no se aplica, porque deshace elecciones que siguen
-- valiendo en la 8 (4 HoTs pasan a 3).
Handover.PROFILE_TEXT_VERSION = 7

-- Hueco del perfil del texto en la copia de HealsilusDB que reciben los pasos antiguos.
local PROFILE_TEXT_SLOT = "IMPORTED"

-- Perfil de Healsilus (texto HS2:) repartido por apartados: { healing = {...}, tank = {...} }, solo los que
-- tienen algo. Como en ImportSection, cada apartado con pasos antiguos (specs[nombre].legacy.upgrade) los aplica
-- a su propia copia del perfil entero antes de tomar su parte: un módulo puede sacarla de campos de otro (las
-- placas del tanque, de frames). flat no se cambia. nil y el nombre del campo si alguno no es de ningún apartado.
function Handover.SplitProfile(flat, specs)
  for key in pairs(flat) do
    if not Handover.PROFILE_OWNERS[key] then
      return nil, tostring(key)
    end
  end
  local sections, visited = {}, {}
  for _, name in pairs(Handover.PROFILE_OWNERS) do
    if not visited[name] then
      visited[name] = true
      local source = flat
      local spec = specs[name]
      if spec and spec.legacy then
        local copy = {
          version = Handover.PROFILE_TEXT_VERSION, classProfiles = { [PROFILE_TEXT_SLOT] = ns.DeepCopy(flat) },
        }
        spec.legacy.upgrade(copy)
        source = copy.classProfiles[PROFILE_TEXT_SLOT]
      end
      local part = Handover.PartOf(source, name)
      if next(part) ~= nil then
        sections[name] = part
      end
    end
  end
  return sections
end
