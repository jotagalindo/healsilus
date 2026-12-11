-- Apartado "healing" de los perfiles de ArsilusDB (bindings, clicks, frames, auras, buffs, styleRules) y la parte
-- de la cuenta de la curación (ArsilusDB.global.healing: estilos, plantillas, posiciones de los bloques y modo
-- mover): valores de serie, normalización, validación estricta y el traspaso desde Healsilus. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database
local Handover = ns.Core.Handover
local IsPositiveInteger = CoreDatabase.IsPositiveInteger

-- db: la parte de la cuenta de la curación desde que el núcleo la prepara (NormalizeGlobal). fixes: la lista del
-- núcleo (/ars diag). LEGACY_STEPS: los pasos de los datos de Healsilus de la versión n a la n + 1 en lo que toca a
-- la curación.
local Database = { fixes = CoreDatabase.fixes, db = nil, LEGACY_STEPS = {} }
ns.Database = Database

-- Colecciones cuyo contenido decide el usuario: nunca se mezclan con los valores por defecto.
Database.OPAQUE_KEYS = { bindings = true, hotSpellIDs = true, watched = true }

-- Valores permitidos por nombre de campo (perfil y estilos, ver Core/StyleData.lua).
Database.ENUMS = {
  sortBy = { GROUP = true, CLASS = true, ROLE = true },
  growth = { DOWN = true, RIGHT = true },
  colorMode = { CLASS = true, HEALTH = true },
  mode = { NONE = true, DEFICIT = true, PERCENT = true, CURRENT = true, CURRENT_MAX = true, CURRENT_PERCENT = true },
  outline = { NONE = true, OUTLINE = true, THICKOUTLINE = true },
  point = CoreDatabase.ANCHOR_POINTS,
  -- Iconos de auras: uno de los nueve puntos dentro de la barra o un lado por fuera (Auras/Containers.lua).
  position = CoreDatabase.POSITIONS,
  grow = { LEFT = true, RIGHT = true },
  dispelMode = { RING = true, BAR = true, BOTH = true },
}

Database.WATCH_TARGETS = { ALL = true, TANKS = true, HEALERS = true, SELF = true }

Database.RANGES = {
  width = { 40, 300 },
  height = { 16, 80 },
  spacing = { 0, 20 },
  columns = { 1, 8 },
  unitsPerColumn = { 1, 40 },
  outOfRangeAlpha = { 0.1, 1 },
  hotsMax = { 0, 8 },
  debuffsMax = { 0, 6 },
  iconSize = { 8, 32 },
  -- Minutos restantes por debajo de los cuales un buff vigilado cuenta como que falta (0 = no avisar).
  refreshBelow = { 0, 60 },
  -- Distancia (px) a la que un bloque soltado se pega a otro (0 = sin imán).
  snapDistance = { 0, 40 },
  -- Ancho máximo del nombre (fracción del ancho útil de la barra).
  widthPct = { 0.3, 1 },
  -- Opacidad de la barra con la vida llena (1 = igual que el resto).
  fullHealthAlpha = { 0.05, 1 },
  -- Canales de color (dispel, fondo y curva de vida de los estilos).
  r = { 0, 1 },
  g = { 0, 1 },
  b = { 0, 1 },
  a = { 0, 1 },
  -- Alto (px) de la barra de maná/energía de los estilos.
  thickness = { 2, 12 },
  -- Umbrales de la curva de vida (fracción de vida).
  injuredAt = { 0.02, 1 },
  criticalAt = { 0, 0.98 },
}
-- Textos de los estilos: los mismos rangos que todos los textos de los módulos.
for key, range in pairs(CoreDatabase.TEXT_RANGES) do
  Database.RANGES[key] = range
end

-- Tipos de debuff que se pueden quitar, en el orden en que se muestran en la pestaña Debuffs.
Database.DISPEL_TYPES = { "Magic", "Curse", "Poison", "Disease" }

local COLOR_FIELDS = { r = true, g = true, b = true }

function Database.DefaultDispelColors()
  return {
    Magic = { r = 0.2, g = 0.6, b = 1 },
    Curse = { r = 0.6, g = 0, b = 1 },
    Poison = { r = 0, g = 0.6, b = 0 },
    Disease = { r = 0.6, g = 0.4, b = 0 },
  }
end

local BINDING_FIELDS = {
  spell = { kind = true, spellID = true, rank = true, byLevel = true, fallbackSpellID = true },
  macro = { kind = true, text = true },
  target = { kind = true },
  menu = { kind = true },
  -- Lanza sobre esa barra el primer buff vigilado que le falta (se decide fuera de combate).
  buff = { kind = true },
  -- Igual, pero con su versión de grupo (el Don de lo Salvaje si falta la Marca).
  buffGroup = { kind = true },
}

local WATCHED_FIELDS = { spellID = true, groupSpellID = true, targets = true }

local MAX_MACRO_LENGTH = 1023

-- Modo mover (UI/MoveMode.lua): rejilla, su tamaño en píxeles, pegar a ella y miembros de ejemplo.
Database.GRID_SIZES = { 16, 32, 64 }
Database.FILL_COUNTS = { 5, 10, 20, 40 }

function Database.DefaultMoveMode()
  return { grid = true, gridSize = 32, snapToGrid = true, fill = 5 }
end

local function IsListed(list, value)
  for _, entry in ipairs(list) do
    if entry == value then
      return true
    end
  end
  return false
end

-- Qué estilo usa el perfil en cada situación (los nombres son los de los estilos de serie): "Healsilus"
-- (disposición "Sanador") en todas, también en las bandas de 20 y 40. "Compacto banda" sigue instalado para quien lo
-- elija. Solo cuenta para los perfiles nuevos: en los guardados, FillDefaults solo rellena una situación que falte.
function Database.DefaultStyleRules()
  local name = ns.L.STYLE_DEFAULT_NAME
  return { solo = name, party = name, raid10 = name, raid20 = name, raid40 = name }
end

function Database.DefaultProfile()
  return {
    bindings = {},
    -- targetOnClick: además de lanzar, selecciona la unidad. avoidBlueCursor: cancela el cursor azul
    -- si el hechizo no se puede lanzar sobre ella. Ambas convierten el hechizo en una macro con la unidad de
    -- la barra ([@party1]; Frames/ClickCast.lua), que la selecciona aunque esté fuera de alcance.
    -- dispelOverride (activado de serie): fuera de combate, cualquier clic sobre una barra con un debuff
    -- que puedes quitar lo quita.
    -- buffOverride (activado de serie): fuera de combate, cualquier clic sobre una barra a la que le falta
    -- un buff vigilado se lo pone. En combate los clics hacen lo de siempre.
    -- resurrectOverride (activado de serie): fuera de combate, cualquier clic sobre una barra de alguien
    -- muerto lanza tu hechizo de resurrección de fuera de combate (druida: Revivir, nunca Renacer).
    clicks = {
      targetOnClick = false, avoidBlueCursor = false, dispelOverride = true, buffOverride = true, resurrectOverride = true,
    },
    -- Lo visual (tamaño, textura, textos, iconos, colores) vive en los estilos (Core/StyleData.lua);
    -- el perfil decide cuándo se ven los marcos y qué estilo usar en cada situación.
    frames = {
      showMain = true, showSolo = true, showInParty = true, showInRaid = true,
      moveTogether = false, snapDistance = 12,
      showTanks = true, showPets = false, showTarget = true, showFocus = true,
      hideBlizzard = true, locked = true, castOnDown = false,
    },
    -- hotsMax 3 y debuffsMax 2: los que caben sin pisar nada en las disposiciones de serie.
    auras = {
      hotsEnabled = true, hotsMax = 3, hotSpellIDs = {},
      debuffsEnabled = true, debuffsMax = 2, debuffsDispellableOnly = true,
    },
    buffs = {
      enabled = true, watched = {},
      colorBar = true, barColor = { r = 0.94, g = 0.62, b = 0.15 }, refreshBelow = 0,
    },
    styleRules = Database.DefaultStyleRules(),
  }
end

local function HasOnlyFields(record, allowed)
  for key in pairs(record) do
    if not allowed[key] then
      return false
    end
  end
  return true
end

local BINDING_KEYS = {}
for _, prefix in ipairs(ns.BINDING_PREFIXES) do
  for _, button in ipairs(ns.MOUSE_BUTTONS) do
    BINDING_KEYS[prefix .. button] = true
  end
end

function Database.IsValidBindingKey(key)
  return BINDING_KEYS[key] == true
end

function Database.IsValidBinding(binding)
  if type(binding) ~= "table" then
    return false
  end
  local allowed = BINDING_FIELDS[binding.kind]
  if not allowed or not HasOnlyFields(binding, allowed) then
    return false
  end
  if binding.kind == "spell" then
    return IsPositiveInteger(binding.spellID)
      and (binding.rank == nil or IsPositiveInteger(binding.rank))
      -- byLevel: el rango sale del nivel de cada barra (Frames/ClickCast.lua); con un rango fijo no tiene sentido.
      and (binding.byLevel == nil or (binding.byLevel == true and binding.rank == nil))
      and (binding.fallbackSpellID == nil or IsPositiveInteger(binding.fallbackSpellID))
  elseif binding.kind == "macro" then
    return type(binding.text) == "string" and #binding.text > 0 and #binding.text <= MAX_MACRO_LENGTH
  end
  return true
end

function Database.IsValidWatched(entry)
  return type(entry) == "table"
    and HasOnlyFields(entry, WATCHED_FIELDS)
    and IsPositiveInteger(entry.spellID)
    and (entry.groupSpellID == nil or IsPositiveInteger(entry.groupSpellID))
    and Database.WATCH_TARGETS[entry.targets] == true
end

-- Reglas de FillDefaults para el apartado y los estilos (Core/StyleData.lua): colecciones del usuario, valores
-- permitidos por nombre de campo y rangos.
Database.RULES = {
  opaque = Database.OPAQUE_KEYS,
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
  ranges = Database.RANGES,
}

-- Reglas de la validación estricta (ValidateProfile): las de arriba, y el color de la barra entero, que lo revisa
-- IsValidColor y da su ruta ("buffs.barColor") en vez de la de un canal.
local VALIDATION_OPAQUE = { barColor = true }
for key in pairs(Database.OPAQUE_KEYS) do
  VALIDATION_OPAQUE[key] = true
end
Database.VALIDATION_RULES = { opaque = VALIDATION_OPAQUE, enumFor = Database.RULES.enumFor, ranges = Database.RANGES }

-- Completa 'target' con 'defaults' sin tocar lo que el usuario ya tiene bien; cada campo corregido se añade a
-- 'fixes' con su ruta (p. ej. "frames.showTanks").
function Database.FillDefaults(target, defaults, path, fixes)
  CoreDatabase.FillDefaults(target, defaults, path, fixes, Database.RULES)
end

function Database.NormalizeProfile(profile, fixes)
  Database.FillDefaults(profile, Database.DefaultProfile(), "", fixes)
  for key, binding in pairs(profile.bindings) do
    if not Database.IsValidBindingKey(key) or not Database.IsValidBinding(binding) then
      profile.bindings[key] = nil
      fixes[#fixes + 1] = "bindings." .. tostring(key)
    end
  end
  for spellID, enabled in pairs(profile.auras.hotSpellIDs) do
    if not IsPositiveInteger(spellID) or enabled ~= true then
      profile.auras.hotSpellIDs[spellID] = nil
      fixes[#fixes + 1] = "auras.hotSpellIDs." .. tostring(spellID)
    end
  end
  local watched = {}
  for position, entry in ipairs(profile.buffs.watched) do
    if Database.IsValidWatched(entry) then
      watched[#watched + 1] = entry
    else
      fixes[#fixes + 1] = "buffs.watched." .. position
    end
  end
  profile.buffs.watched = watched
  for context in pairs(profile.styleRules) do
    if Database.DefaultStyleRules()[context] == nil then
      profile.styleRules[context] = nil
      fixes[#fixes + 1] = "styleRules." .. tostring(context)
    end
  end
  return profile
end

function Database.IsValidColor(color)
  if type(color) ~= "table" or not HasOnlyFields(color, COLOR_FIELDS) then
    return false
  end
  for field in pairs(COLOR_FIELDS) do
    local channel = color[field]
    if type(channel) ~= "number" or channel < 0 or channel > 1 then
      return false
    end
  end
  return true
end

-- Validación estricta para perfiles importados: cualquier campo desconocido o mal tipado rechaza todo
-- (Database.CheckFields del núcleo, que deja para aquí el contenido de las colecciones del usuario y el rango de
-- los colores). Devuelve true, o false y la ruta del primer campo que falla.
function Database.ValidateProfile(profile)
  local valid, failedPath = CoreDatabase.CheckFields(profile, Database.DefaultProfile(), Database.VALIDATION_RULES, "")
  if not valid then
    return false, failedPath
  end
  for key, binding in pairs(profile.bindings or {}) do
    if not Database.IsValidBindingKey(key) or not Database.IsValidBinding(binding) then
      return false, "bindings." .. tostring(key)
    end
  end
  if profile.auras and profile.auras.hotSpellIDs then
    for spellID, enabled in pairs(profile.auras.hotSpellIDs) do
      if not IsPositiveInteger(spellID) or enabled ~= true then
        return false, "auras.hotSpellIDs"
      end
    end
  end
  if profile.buffs and profile.buffs.barColor ~= nil and not Database.IsValidColor(profile.buffs.barColor) then
    return false, "buffs.barColor"
  end
  if profile.buffs and profile.buffs.watched then
    for position, entry in pairs(profile.buffs.watched) do
      if not IsPositiveInteger(position) or not Database.IsValidWatched(entry) then
        return false, "buffs.watched." .. tostring(position)
      end
    end
  end
  return true
end

-- Versión 1 → 2: la parte visual de cada perfil pasa a un estilo con nombre ("My style", "My style 2"...).
-- Perfiles con el mismo aspecto comparten estilo; el perfil se queda con una regla que lo usa siempre.
local function SameValue(left, right)
  if type(left) ~= type(right) then
    return false
  end
  if type(left) ~= "table" then
    return left == right
  end
  for key, value in pairs(left) do
    if not SameValue(value, right[key]) then
      return false
    end
  end
  for key in pairs(right) do
    if left[key] == nil then
      return false
    end
  end
  return true
end

Database.LEGACY_STEPS[1] = function(db)
  db.styles = type(db.styles) == "table" and db.styles or {}
  local migrated = {}
  Handover.EachLegacyProfile(db, function(profile)
    if type(profile) ~= "table" then
      return
    end
    local style = ns.StyleData.ExtractVersion1Style(profile)
    local name
    for _, entry in ipairs(migrated) do
      if SameValue(entry.style, style) then
        name = entry.name
      end
    end
    if not name then
      name = #migrated == 0 and ns.L.STYLE_MIGRATED_NAME or (ns.L.STYLE_MIGRATED_NAME .. " " .. (#migrated + 1))
      migrated[#migrated + 1] = { name = name, style = style }
      db.styles[name] = style
    end
    local rules = {}
    for context in pairs(Database.DefaultStyleRules()) do
      rules[context] = name
    end
    profile.styleRules = rules
  end)
end

-- Versión 2 → 3: el clic que pone el buff que falta pasa a estar activado de serie. Los perfiles
-- guardados lo tenían a false solo porque era el valor por defecto anterior, así que se activa.
Database.LEGACY_STEPS[2] = function(db)
  Handover.EachLegacyProfile(db, function(profile)
    if type(profile) == "table" and type(profile.clicks) == "table" then
      profile.clicks.buffOverride = true
    end
  end)
end

-- Versión 3 → 4: lo mismo con el clic que quita el debuff (override de dispel), ahora activado de serie.
Database.LEGACY_STEPS[3] = function(db)
  Handover.EachLegacyProfile(db, function(profile)
    if type(profile) == "table" and type(profile.clicks) == "table" then
      profile.clicks.dispelOverride = true
    end
  end)
end

-- Versión 4 → 5: al cambiar la posición de un texto a "Centro" (o Arriba/Abajo, Izquierda/Derecha) se
-- quedaba el margen de la esquina anterior (4, -3) y el texto salía descentrado. Se quita ese sobrante.
Database.LEGACY_STEPS[4] = function(db)
  for _, style in pairs(type(db.styles) == "table" and db.styles or {}) do
    if type(style) == "table" and type(style.text) == "table" then
      for _, key in ipairs({ "name", "health", "status" }) do
        ns.StyleData.RecenterLeftovers(style.text[key])
      end
    end
  end
end

-- Versión 5 → 6: HoTs y debuffs pasan de una esquina y un tamaño común a su propio grupo (posición,
-- desplazamiento, tamaño y dirección); el aviso de buff que falta también se puede colocar.
Database.LEGACY_STEPS[5] = function(db)
  for _, style in pairs(type(db.styles) == "table" and db.styles or {}) do
    if type(style) == "table" then
      ns.StyleData.UpgradeAuras(style)
    end
  end
end

-- Versión 6 → 7: los estilos de serie "Healsilus" y "Compacto banda" pasan a llevar las disposiciones
-- "Sanador" y "Banda compacta"; las bandas de 20 usan "Compacto banda" y se ven 3 HoTs (los que caben en
-- esas disposiciones). Solo cambian tamaños y posiciones: colores, texturas y fuentes se quedan. Una regla
-- o un número de HoTs distinto del valor de serie anterior es una elección del usuario y se respeta. Lo que haya
-- que reparar en esos estilos se anota en /ars diag (después ya están bien y no se vuelve a anotar).
Database.LEGACY_STEPS[6] = function(db)
  local L = ns.L
  local styles = type(db.styles) == "table" and db.styles or {}
  for name, key in pairs({ [L.STYLE_DEFAULT_NAME] = "healer", [L.STYLE_COMPACT_NAME] = "raid" }) do
    local style = styles[name]
    if type(style) == "table" then
      ns.StyleData.NormalizeStyle(style, Database.fixes)
      ns.StyleData.ApplyLayoutShape(style, key)
    end
  end
  local hasCompact = type(styles[L.STYLE_COMPACT_NAME]) == "table"
  Handover.EachLegacyProfile(db, function(profile)
    if type(profile) ~= "table" then
      return
    end
    local rules = profile.styleRules
    if hasCompact and type(rules) == "table" and rules.raid20 == L.STYLE_DEFAULT_NAME then
      rules.raid20 = L.STYLE_COMPACT_NAME
    end
    if type(profile.auras) == "table" and profile.auras.hotsMax == 4 then
      profile.auras.hotsMax = 3
    end
  end)
end

-- Versión 7 → 8: las tres casillas de las placas salen de frames. Tanque las convierte en su apartado cuando trae
-- su parte; aquí solo se quitan.
Database.LEGACY_STEPS[7] = function(db)
  Handover.EachLegacyProfile(db, function(profile)
    if type(profile.frames) == "table" then
      for _, flag in pairs(Handover.PLATE_FLAGS) do
        profile.frames[flag] = nil
      end
    end
  end)
end

-- Copia de los datos de Healsilus (Handover.SOURCE) llevada a su última versión en lo que toca a la curación
-- (Handover.ImportSection y los textos HS2:). Sin versión se toma como de la última, igual que hacía Healsilus; una
-- más nueva no se toca (se anota en /ars diag).
function Database.UpgradeLegacy(copy)
  if type(copy.version) ~= "number" then
    return
  end
  if copy.version > Handover.LEGACY_VERSION then
    Database.fixes[#Database.fixes + 1] = Handover.SOURCE .. " version " .. copy.version .. " is newer than this addon"
    return
  end
  for version = copy.version, Handover.LEGACY_VERSION - 1 do
    local step = Database.LEGACY_STEPS[version]
    if not step then
      error("Arsilus: no legacy step from version " .. version)
    end
    step(copy)
  end
  copy.version = Handover.LEGACY_VERSION
end

-- Lo de la cuenta que la curación trae de Healsilus (ya puesto al día): estilos, plantillas, posiciones de los
-- bloques y modo mover. Lo normaliza NormalizeGlobal.
function Database.LegacyGlobal(copy)
  return {
    styles = copy.styles, barLayouts = copy.barLayouts, framePositions = copy.framePositions,
    moveMode = copy.moveMode, presetsInstalled = copy.presetsInstalled,
  }
end

-- La parte de la cuenta de la curación (ArsilusDB.global.healing). Los estilos de serie se instalan una sola vez
-- (si luego borras uno, no vuelve).
function Database.NormalizeGlobal(global, fixes)
  if type(global.framePositions) ~= "table" then
    global.framePositions = {}
  end
  local moveDefaults = Database.DefaultMoveMode()
  if type(global.moveMode) ~= "table" then
    global.moveMode = moveDefaults
  end
  for _, key in ipairs({ "grid", "snapToGrid" }) do
    if type(global.moveMode[key]) ~= "boolean" then
      global.moveMode[key] = moveDefaults[key]
    end
  end
  if not IsListed(Database.GRID_SIZES, global.moveMode.gridSize) then
    global.moveMode.gridSize = moveDefaults.gridSize
  end
  if not IsListed(Database.FILL_COUNTS, global.moveMode.fill) then
    global.moveMode.fill = moveDefaults.fill
  end
  if type(global.styles) ~= "table" then
    global.styles = {}
  end
  if global.presetsInstalled ~= true then
    ns.StyleData.InstallPresets(global.styles)
    global.presetsInstalled = true
  end
  -- Plantillas de disposición guardadas (Core/BarLayouts.lua).
  if type(global.barLayouts) ~= "table" then
    global.barLayouts = {}
  end
  ns.BarLayouts.Normalize(global.barLayouts, fixes)
  for name, style in pairs(global.styles) do
    if type(style) == "table" and ns.StyleData.IsValidName(name) then
      ns.StyleData.NormalizeStyle(style, fixes)
    else
      global.styles[name] = nil
      fixes[#fixes + 1] = "styles." .. tostring(name)
    end
  end
  Database.db = global
  return global
end

-- visit(apartado) por cada perfil guardado con apartado de curación (renombrar o borrar un estilo cambia sus
-- reglas en todos).
function Database.EachStoredProfile(visit)
  CoreDatabase.EachProfile(CoreDatabase.db, function(profile)
    if type(profile.healing) == "table" then
      visit(profile.healing)
    end
  end)
end

-- El apartado "healing" en el núcleo. El perfil de serie de una clase sale de ns.ClassDefaults (el del druida,
-- Data/Druid.lua); las demás clases, el de serie.
function Database.Register()
  CoreDatabase.RegisterSection("healing", {
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      classDefault = function(classToken)
        local factory = ns.ClassDefaults[classToken]
        return factory and factory() or nil
      end,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    global = { normalize = Database.NormalizeGlobal },
    migrations = {},
    legacy = { upgrade = Database.UpgradeLegacy, global = Database.LegacyGlobal },
  })
end
