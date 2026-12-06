-- Datos guardados del núcleo (ArsilusDB): perfiles por clase, personaje y especialización, cada uno con un
-- apartado por módulo (Database.RegisterSection), y lo común de la cuenta (botón del minimapa y depuración).
-- Sin APIs de WoW: todo se prueba fuera del juego.
local _, ns = ...

local Database = { CURRENT_VERSION = 1, sections = {}, sectionOrder = {}, fixes = {}, db = nil }
ns.Database = Database

Database.DEFAULT_MINIMAP_ANGLE = 225

-- Los nueve puntos de un marco y, para lo que se coloca fuera de él (iconos de auras, textos de las placas),
-- sus cuatro lados.
Database.ANCHOR_POINTS = {
  TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
  RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
Database.POSITIONS = { ABOVE = true, BELOW = true, OUTSIDE_LEFT = true, OUTSIDE_RIGHT = true }
for point in pairs(Database.ANCHOR_POINTS) do
  Database.POSITIONS[point] = true
end

function Database.IsPositiveInteger(value)
  return type(value) == "number" and value > 0 and value % 1 == 0
end

-- Completa target con defaults sin tocar lo que el usuario ya tiene bien, y anota en fixes la ruta de cada
-- campo corregido ("frames.showTanks"). rules: opaque (claves cuyo contenido decide el usuario y nunca se
-- mezcla), enumFor(clave, ruta) (valores permitidos o nil) y ranges[clave] = { mínimo, máximo }.
function Database.FillDefaults(target, defaults, path, fixes, rules)
  for key, defaultValue in pairs(defaults) do
    local current = target[key]
    local fieldPath = path == "" and key or (path .. "." .. key)
    if current == nil then
      target[key] = ns.DeepCopy(defaultValue)
    elseif type(current) ~= type(defaultValue) then
      target[key] = ns.DeepCopy(defaultValue)
      fixes[#fixes + 1] = fieldPath
    elseif type(defaultValue) == "table" then
      if not (rules.opaque and rules.opaque[key]) then
        Database.FillDefaults(current, defaultValue, fieldPath, fixes, rules)
      end
    else
      local allowed = rules.enumFor and rules.enumFor(key, fieldPath)
      local range = rules.ranges and rules.ranges[key]
      if allowed and not allowed[current] then
        target[key] = defaultValue
        fixes[#fixes + 1] = fieldPath
      elseif range then
        local clamped = math.min(range[2], math.max(range[1], current))
        if clamped ~= current then
          target[key] = clamped
          fixes[#fixes + 1] = fieldPath
        end
      end
    end
  end
end

-- visit(perfil, clase) por cada perfil guardado: los de clase y los propios y por especialización de cada
-- personaje (con la clase del personaje). Solo tras normalizar los personajes (Initialize).
function Database.EachProfile(db, visit)
  for classToken, profile in pairs(db.classProfiles) do
    visit(profile, classToken)
  end
  for _, character in pairs(db.characters) do
    if character.own then
      visit(character.own, character.class)
    end
    for _, profile in pairs(character.specs) do
      visit(profile, character.class)
    end
  end
end

-- Apartado de un módulo. spec: version, profile = { defaults, classDefault, normalize, validate },
-- global = { normalize }, migrations[n] = { profile, global } (de la versión n a la n + 1) y legacy =
-- { upgrade, global } (traspaso desde Healsilus). Si ArsilusDB ya está cargado se prepara al momento.
function Database.RegisterSection(name, spec)
  if Database.sections[name] then
    error("Arsilus: section " .. tostring(name) .. " registered twice")
  end
  if not Database.IsPositiveInteger(spec.version) then
    error("Arsilus: section " .. tostring(name) .. " needs a positive integer version")
  end
  Database.sections[name] = spec
  Database.sectionOrder[#Database.sectionOrder + 1] = name
  if Database.db then
    Database:InitializeSection(name)
  end
end

-- Apartado name de serie para un perfil de esa clase (la de la clase si el módulo tiene una), normalizado.
function Database.NewSection(name, classToken)
  local profileSpec = Database.sections[name].profile
  local section = (profileSpec.classDefault and profileSpec.classDefault(classToken)) or profileSpec.defaults()
  return profileSpec.normalize(section, {})
end

-- Perfil nuevo con todos los apartados registrados.
function Database.NewProfile(classToken)
  local profile = {}
  for _, name in ipairs(Database.sectionOrder) do
    if Database.sections[name].profile then
      profile[name] = Database.NewSection(name, classToken)
    end
  end
  return profile
end

-- Pone de serie los apartados registrados que le falten a un perfil. Devuelve el mismo perfil.
function Database.EnsureSections(profile, classToken)
  for _, name in ipairs(Database.sectionOrder) do
    if Database.sections[name].profile and type(profile[name]) ~= "table" then
      profile[name] = Database.NewSection(name, classToken)
    end
  end
  return profile
end

-- Lleva datos del apartado name (kind: "profile" o "global") de la versión from a la actual con sus
-- migraciones. Una versión sin migración es un error.
function Database.UpgradeSection(name, kind, data, from)
  local spec = Database.sections[name]
  for version = from, spec.version - 1 do
    local step = spec.migrations and spec.migrations[version]
    if not step then
      error("Arsilus: section " .. tostring(name) .. " has no migration from version " .. version)
    end
    if step[kind] then
      step[kind](data)
    end
  end
end

-- Cambia el contenido de target por el de source sin cambiar la tabla (quien la tenga sigue viéndola).
local function ReplaceContents(target, source)
  for key in pairs(target) do
    target[key] = nil
  end
  for key, value in pairs(source) do
    target[key] = value
  end
end

-- Lleva lo guardado del apartado name (su parte de la cuenta y la de cada perfil) de la versión from a la
-- actual. Todo o nada: las migraciones trabajan sobre copias y solo se guardan si todas salen bien; si no, un
-- paso que falla a medias dejaría unos perfiles migrados y otros no, y al reintentarlo en la próxima sesión
-- los ya migrados lo serían dos veces.
function Database:UpgradeStored(name, from)
  local spec, db = self.sections[name], self.db
  local stored = {}
  if spec.global and type(db.global[name]) == "table" then
    stored[#stored + 1] = { kind = "global", data = db.global[name] }
  end
  if spec.profile then
    Database.EachProfile(db, function(profile)
      if type(profile[name]) == "table" then
        stored[#stored + 1] = { kind = "profile", data = profile[name] }
      end
    end)
  end
  local upgraded = {}
  for position, entry in ipairs(stored) do
    upgraded[position] = ns.DeepCopy(entry.data)
    Database.UpgradeSection(name, entry.kind, upgraded[position], from)
  end
  for position, entry in ipairs(stored) do
    ReplaceContents(entry.data, upgraded[position])
  end
end

-- Prepara el apartado name: lo trae de Healsilus si es su primera carga tras un traspaso, lo lleva a su
-- versión, normaliza su parte de la cuenta y la de cada perfil (de serie donde falte).
function Database:PrepareSection(name)
  local spec, db, fixes = self.sections[name], self.db, self.fixes
  local versions = db.sectionVersions
  if versions[name] == nil and db.migratedFrom == ns.Handover.SOURCE and spec.legacy then
    ns.Handover.ImportSection(db, name, spec)
  end
  local stored = versions[name] or spec.version
  if stored > spec.version then
    fixes[#fixes + 1] = string.format("section %s version %d is newer than this addon", name, stored)
  elseif stored < spec.version then
    self:UpgradeStored(name, stored)
    stored = spec.version
  end
  versions[name] = stored
  if spec.global then
    if type(db.global[name]) ~= "table" then
      db.global[name] = {}
    end
    spec.global.normalize(db.global[name], fixes)
  end
  if spec.profile then
    Database.EachProfile(db, function(profile, classToken)
      if type(profile[name]) == "table" then
        spec.profile.normalize(profile[name], fixes)
      else
        profile[name] = Database.NewSection(name, classToken)
      end
    end)
  end
end

-- PrepareSection protegido: un módulo roto se anota en /ars diag y no impide preparar los demás.
function Database:InitializeSection(name)
  local ok, failure = pcall(self.PrepareSection, self, name)
  if not ok then
    ns.RecordError("Database:" .. tostring(name), failure)
  end
  return ok
end

-- disabledModules: módulos apagados en este personaje (Core/Modules.lua), clave → true.
function Database.NormalizeCharacter(character, fixes)
  if type(character.class) ~= "string" then
    character.class = nil
  end
  if type(character.useClassProfile) ~= "boolean" then
    character.useClassProfile = true
  end
  if type(character.useSpecProfiles) ~= "boolean" then
    character.useSpecProfiles = false
  end
  if character.own ~= nil and type(character.own) ~= "table" then
    character.own = nil
    fixes[#fixes + 1] = "characters.own"
  end
  if type(character.specs) ~= "table" then
    character.specs = {}
  end
  for specIndex, profile in pairs(character.specs) do
    if not Database.IsPositiveInteger(specIndex) or type(profile) ~= "table" then
      character.specs[specIndex] = nil
      fixes[#fixes + 1] = "characters.specs." .. tostring(specIndex)
    end
  end
  if type(character.disabledModules) ~= "table" then
    character.disabledModules = {}
  end
  for key, disabled in pairs(character.disabledModules) do
    if type(key) ~= "string" or disabled ~= true then
      character.disabledModules[key] = nil
    end
  end
end

-- Lo del núcleo en la cuenta: el botón del minimapa (ángulo y si está oculto) y la depuración.
local function NormalizeCore(global)
  if type(global.core) ~= "table" then
    global.core = {}
  end
  local core = global.core
  if type(core.minimap) ~= "table" then
    core.minimap = {}
  end
  if type(core.minimap.angle) ~= "number" then
    core.minimap.angle = Database.DEFAULT_MINIMAP_ANGLE
  end
  if type(core.minimap.hide) ~= "boolean" then
    core.minimap.hide = false
  end
  if type(core.debug) ~= "boolean" then
    core.debug = false
  end
end

-- ADDON_LOADED: el cliente ya ha cargado ArsilusDB (y HealsilusDB, si el addon de transición está).
function Database:Initialize()
  if type(ArsilusDB) ~= "table" then
    ArsilusDB = { version = Database.CURRENT_VERSION }
    ns.Handover.ImportCore(ArsilusDB)
  end
  local db, fixes = ArsilusDB, self.fixes
  if type(db.version) ~= "number" then
    db.version = Database.CURRENT_VERSION
  elseif db.version > Database.CURRENT_VERSION then
    fixes[#fixes + 1] = "version " .. db.version .. " is newer than this addon"
  end
  for _, key in ipairs({ "classProfiles", "characters", "global", "sectionVersions", "legacyImported" }) do
    if type(db[key]) ~= "table" then
      db[key] = {}
    end
  end
  for classToken, profile in pairs(db.classProfiles) do
    if type(profile) ~= "table" then
      db.classProfiles[classToken] = nil
      fixes[#fixes + 1] = "classProfiles." .. tostring(classToken)
    end
  end
  for characterKey, character in pairs(db.characters) do
    if type(character) == "table" then
      Database.NormalizeCharacter(character, fixes)
    else
      db.characters[characterKey] = nil
      fixes[#fixes + 1] = "characters." .. tostring(characterKey)
    end
  end
  for name, version in pairs(db.sectionVersions) do
    if not Database.IsPositiveInteger(version) then
      db.sectionVersions[name] = nil
      fixes[#fixes + 1] = "sectionVersions." .. tostring(name)
    end
  end
  NormalizeCore(db.global)
  self.db = db
  for _, name in ipairs(self.sectionOrder) do
    self:InitializeSection(name)
  end
  return db
end
