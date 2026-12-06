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

-- Perfil de Healsilus (texto HS2:) repartido por apartados: { healing = {...}, tank = {...} }. nil y el
-- nombre del campo si alguno no es de ningún apartado.
function Handover.SplitProfile(flat)
  local sections = {}
  for key, value in pairs(flat) do
    local owner = Handover.PROFILE_OWNERS[key]
    if not owner then
      return nil, tostring(key)
    end
    sections[owner] = sections[owner] or {}
    sections[owner][key] = value
  end
  return sections
end
