-- Datos guardados del núcleo (ArsilusDB): perfiles por clase, personaje y especialización, cada uno con un
-- apartado por módulo (Database.RegisterSection), y lo común de la cuenta (botón del minimapa y depuración).
-- Sin APIs de WoW: todo se prueba fuera del juego.
local _, ns = ...

-- failed: apartados que no se pudieron preparar en esta sesión (nombre → true); se vacía en cada Initialize.
local Database = { CURRENT_VERSION = 1, sections = {}, sectionOrder = {}, failed = {}, fixes = {}, db = nil }
ns.Database = Database

Database.DEFAULT_MINIMAP_ANGLE = 225
-- Estilos generales de las ventanas (UI/Theme.lua registra uno por clave) y el de serie.
Database.THEME_KEYS = { flat = true, vanilla = true }
Database.DEFAULT_THEME = "flat"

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

-- Rangos de los textos que colocan los módulos (textos de los estilos de Curación y de las placas de Tanque):
-- tamaño de la letra y desplazamiento desde su punto.
Database.TEXT_RANGES = { size = { 6, 24 }, x = { -60, 60 }, y = { -60, 60 } }

function Database.IsPositiveInteger(value)
  return type(value) == "number" and value > 0 and value % 1 == 0
end

-- Completa target con defaults sin tocar lo que el usuario ya tiene bien, y anota en fixes la ruta de cada
-- campo corregido ("frames.showTanks"). rules: opaque (claves cuyo contenido decide el usuario y nunca se
-- mezcla), enumFor(clave, ruta) (valores permitidos o nil) y ranges[clave] = { mínimo, máximo }; sin rules,
-- solo tipos. Un número NaN no vale nada (ni se puede comparar con un rango): vuelve al valor de serie.
function Database.FillDefaults(target, defaults, path, fixes, rules)
  rules = rules or {}
  for key, defaultValue in pairs(defaults) do
    local current = target[key]
    local fieldPath = path == "" and tostring(key) or (path .. "." .. tostring(key))
    if current == nil then
      target[key] = ns.DeepCopy(defaultValue)
    elseif type(current) ~= type(defaultValue) or current ~= current then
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

-- Validación estricta de lo importado (la de cada apartado, profile.validate): cada campo de values debe existir
-- en defaults con su mismo tipo y, si rules.enumFor(clave, ruta) da valores permitidos, ser uno de ellos; las
-- tablas se revisan por dentro, salvo las de rules.opaque (su contenido lo revisa el módulo). Nada se corrige ni se
-- anota: o vale todo o se rechaza. path: la ruta de values ("" en la raíz del apartado, que en la respuesta se llama
-- "profile"). Devuelve true, o false y la ruta del primer campo que falla.
function Database.CheckFields(values, defaults, rules, path)
  if type(values) ~= "table" then
    return false, path == "" and "profile" or path
  end
  rules = rules or {}
  for key, value in pairs(values) do
    local fieldPath = path == "" and tostring(key) or (path .. "." .. tostring(key))
    local defaultValue = defaults[key]
    if defaultValue == nil or type(value) ~= type(defaultValue) then
      return false, fieldPath
    end
    if type(value) == "table" then
      if not (rules.opaque and rules.opaque[key]) then
        local valid, failedPath = Database.CheckFields(value, defaultValue, rules, fieldPath)
        if not valid then
          return false, failedPath
        end
      end
    else
      local allowed = rules.enumFor and rules.enumFor(key, fieldPath)
      if allowed and not allowed[value] then
        return false, fieldPath
      end
    end
  end
  return true
end

-- Quita de values lo que ya no existe en defaults, también dentro de sus tablas, y anota la ruta de cada campo quitado
-- en fixes. Para después de FillDefaults (que ya dejó con su tipo lo que sí existe). path: la ruta de values ("" en
-- la raíz del apartado).
function Database.RemoveUnknownFields(values, defaults, path, fixes)
  for key, value in pairs(values) do
    local fieldPath = path == "" and tostring(key) or (path .. "." .. tostring(key))
    local defaultValue = defaults[key]
    if defaultValue == nil then
      values[key] = nil
      fixes[#fixes + 1] = fieldPath
    elseif type(value) == "table" and type(defaultValue) == "table" then
      Database.RemoveUnknownFields(value, defaultValue, fieldPath, fixes)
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
-- { upgrade, global } (traspaso desde Healsilus). Las migraciones de la cuenta van primero, todas;
-- después, cada perfil recibe profile(apartado, cuenta) con la parte de la cuenta ya en la versión final
-- (nil si el apartado no tiene). Si ArsilusDB ya está cargado se prepara al momento. Devuelve
-- Database.IsReady(name): false también si ArsilusDB aún no está cargado (lo prepara Initialize; el módulo lo
-- comprueba después con IsReady).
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
  return Database.IsReady(name)
end

-- true si ArsilusDB está cargado y el apartado name, registrado, se preparó bien en esta sesión. Un módulo
-- cuyo apartado no está listo se queda apagado: sus datos guardados no se tocan hasta la próxima sesión.
function Database.IsReady(name)
  return Database.db ~= nil and Database.sections[name] ~= nil and not Database.failed[name]
end

-- Apartado name de serie para un perfil de esa clase (la de la clase si el módulo tiene una), normalizado.
function Database.NewSection(name, classToken)
  local profileSpec = Database.sections[name].profile
  local section = (profileSpec.classDefault and profileSpec.classDefault(classToken)) or profileSpec.defaults()
  return profileSpec.normalize(section, {})
end

-- ¿Lleva el apartado name parte en cada perfil y se puede crear ahora? Uno que falló al prepararse no: su
-- versión guardada sigue siendo la antigua, y una parte nueva (ya en la actual) se migraría otra vez en la
-- próxima sesión.
local function BuildsProfiles(name)
  return Database.sections[name].profile ~= nil and not Database.failed[name]
end

-- Perfil nuevo con todos los apartados registrados que están listos.
function Database.NewProfile(classToken)
  local profile = {}
  for _, name in ipairs(Database.sectionOrder) do
    if BuildsProfiles(name) then
      profile[name] = Database.NewSection(name, classToken)
    end
  end
  return profile
end

-- Pone de serie los apartados registrados y listos que le falten a un perfil. Devuelve el mismo perfil.
function Database.EnsureSections(profile, classToken)
  for _, name in ipairs(Database.sectionOrder) do
    if BuildsProfiles(name) and type(profile[name]) ~= "table" then
      profile[name] = Database.NewSection(name, classToken)
    end
  end
  return profile
end

-- Lleva datos del apartado name (kind: "profile" o "global") de la versión from a la actual con sus
-- migraciones; los pasos de perfil reciben además global, la parte de la cuenta ya en la versión final. Una
-- versión sin migración es un error.
function Database.UpgradeSection(name, kind, data, from, global)
  local spec = Database.sections[name]
  for version = from, spec.version - 1 do
    local step = spec.migrations and spec.migrations[version]
    if not step then
      error("Arsilus: section " .. tostring(name) .. " has no migration from version " .. version)
    end
    if step[kind] then
      step[kind](data, global)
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
-- los ya migrados lo serían dos veces. La cuenta va primero y sus pasos de perfil la reciben ya migrada.
function Database:UpgradeStored(name, from)
  local spec, db = self.sections[name], self.db
  local upgradedGlobal
  if spec.global and type(db.global[name]) == "table" then
    upgradedGlobal = ns.DeepCopy(db.global[name])
    Database.UpgradeSection(name, "global", upgradedGlobal, from)
  end
  local sections, upgraded = {}, {}
  if spec.profile then
    Database.EachProfile(db, function(profile)
      if type(profile[name]) == "table" then
        sections[#sections + 1] = profile[name]
      end
    end)
  end
  for position, section in ipairs(sections) do
    upgraded[position] = ns.DeepCopy(section)
    Database.UpgradeSection(name, "profile", upgraded[position], from, upgradedGlobal)
  end
  if upgradedGlobal then
    ReplaceContents(db.global[name], upgradedGlobal)
  end
  for position, section in ipairs(sections) do
    ReplaceContents(section, upgraded[position])
  end
end

-- Prepara el apartado name: lo trae de Healsilus si es su primera carga tras un traspaso (nunca dos veces:
-- legacyImported lo recuerda aunque se pierda su versión), lo lleva a su versión, normaliza su parte de la
-- cuenta y la de cada perfil (de serie donde falte). Datos de una versión más nueva también se normalizan
-- (el módulo necesita valores que entienda), y se avisa de lo que eso puede haber deshecho.
function Database:PrepareSection(name)
  local spec, db, fixes = self.sections[name], self.db, self.fixes
  local versions = db.sectionVersions
  if versions[name] == nil and not db.legacyImported[name] and db.migratedFrom == ns.Handover.SOURCE
    and spec.legacy then
    if not ns.Handover.ImportSection(db, name, spec) then
      fixes[#fixes + 1] = string.format("section %s: %s not loaded, Healsilus settings not brought over",
        name, ns.Handover.SOURCE)
    end
  end
  local stored = versions[name] or spec.version
  if stored > spec.version then
    fixes[#fixes + 1] = string.format(
      "section %s version %d is newer than this addon: settings only that version allows may have been reset",
      name, stored)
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

-- PrepareSection protegido: un módulo roto se anota en /ars diag, queda en failed (sin partes nuevas en esta
-- sesión, ver BuildsProfiles) y no impide preparar los demás. Devuelve si salió bien.
function Database:InitializeSection(name)
  local ok = ns.Protect("Database:" .. tostring(name), self.PrepareSection, self, name)
  self.failed[name] = (not ok) or nil
  return ok
end

-- disabledModules: módulos apagados en este personaje (Core/Modules.lua), clave → true. specNames: nombre de la rama
-- de talentos con más puntos de cada especialización (Profiles:UpdateSpecNames), número → texto.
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
  if type(character.specNames) ~= "table" then
    character.specNames = {}
  end
  for specIndex, name in pairs(character.specNames) do
    if not Database.IsPositiveInteger(specIndex) or type(name) ~= "string" then
      character.specNames[specIndex] = nil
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

-- Lo del núcleo en la cuenta: el botón del minimapa (ángulo y si está oculto), la depuración y el estilo general. Un
-- estilo que no existe (de una versión más nueva, o escrito a mano) vuelve al de serie y se anota.
local function NormalizeCore(global, fixes)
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
  if not Database.THEME_KEYS[core.theme] then
    if core.theme ~= nil then
      fixes[#fixes + 1] = "core.theme"
    end
    core.theme = Database.DEFAULT_THEME
  end
end

-- ADDON_LOADED: el cliente ya ha cargado ArsilusDB (y HealsilusDB, si el addon de transición está). El
-- ArsilusDB nuevo se guarda en el global solo después del traspaso: si este falla, no queda uno a medias y la
-- próxima sesión lo vuelve a intentar.
function Database:Initialize()
  self.failed = {}
  if type(ArsilusDB) ~= "table" then
    local created = { version = Database.CURRENT_VERSION }
    ns.Handover.ImportCore(created)
    ArsilusDB = created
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
  NormalizeCore(db.global, fixes)
  self.db = db
  for _, name in ipairs(self.sectionOrder) do
    self:InitializeSection(name)
  end
  return db
end
