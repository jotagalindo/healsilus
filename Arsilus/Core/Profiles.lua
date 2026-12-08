-- Perfiles: elige el activo (especialización → PJ → clase → serie) y gestiona copiar, restablecer, sustituir
-- e importar. Un perfil es una tabla de ArsilusDB con un apartado por módulo; cada módulo lo ve a través de
-- su vista (View), cuyo .active es solo su apartado. La configuración edita esas tablas directamente.
-- Solo se crean o cambian los apartados listos en esta sesión (Database.IsReady): los de módulos sin cargar o
-- que fallaron al prepararse se quedan como estaban guardados.
local _, ns = ...

local Profiles = { active = nil, source = nil, characterKey = nil, classToken = nil, views = {} }
ns.Profiles = Profiles

-- La función del cliente que da el grupo de especialización activo: C_SpecializationInfo.GetActiveSpecGroup, la
-- única que tiene Forever (GetActiveTalentGroup y GetActiveSpecGroup sueltas no existen). nil si este cliente no la
-- tiene; /ars diag comprueba esta misma.
function Profiles.SpecGroupFunction()
  return C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
end

-- Grupo de especialización activo. Sin la función del cliente, 1 (un solo grupo): /ars diag dice que falta.
function Profiles.ActiveSpecGroup()
  local getActiveSpecGroup = Profiles.SpecGroupFunction()
  if not getActiveSpecGroup then
    return 1
  end
  return getActiveSpecGroup()
end

function Profiles.CreateClassDefault(classToken)
  return ns.Database.NewProfile(classToken)
end

function Profiles.Resolve(db, characterKey, classToken, specIndex)
  local character = db.characters[characterKey]
  if character then
    if character.useSpecProfiles and character.specs[specIndex] then
      return character.specs[specIndex], "spec"
    end
    if character.useClassProfile == false and character.own then
      return character.own, "character"
    end
  end
  local classProfile = db.classProfiles[classToken]
  if not classProfile then
    classProfile = Profiles.CreateClassDefault(classToken)
    db.classProfiles[classToken] = classProfile
  end
  return classProfile, "class"
end

-- Con "Perfil distinto por especialización", una especialización que aún no tiene perfil estrena uno: copia del de
-- otra especialización de este personaje (la de número más bajo) o, si no tiene ninguna, del que usaría sin la
-- casilla (el propio o el de la clase). Así lo que se cambia en ella nunca cambia el perfil de la clase, que
-- comparten todos los personajes de esa clase. Devuelve true si lo creó.
function Profiles.EnsureSpecProfile(db, characterKey, classToken, specIndex)
  local character = db.characters[characterKey]
  if not character or not character.useSpecProfiles or character.specs[specIndex] then
    return false
  end
  local source, lowest = nil, nil
  for index, profile in pairs(character.specs) do
    if lowest == nil or index < lowest then
      lowest, source = index, profile
    end
  end
  if source == nil then
    source = Profiles.Resolve(db, characterKey, classToken, specIndex)
  end
  character.specs[specIndex] = ns.DeepCopy(source)
  return true
end

function Profiles:Initialize()
  local db = ns.Database.db
  self.characterKey = ns.CharacterKey()
  local _, classToken = UnitClass("player")
  self.classToken = classToken
  local character = db.characters[self.characterKey]
  if not character then
    character = { class = classToken, useClassProfile = true, useSpecProfiles = false, specs = {}, disabledModules = {} }
    db.characters[self.characterKey] = character
  end
  character.class = classToken
  self:Refresh(true)
end

function Profiles:Character()
  return ns.Database.db.characters[self.characterKey]
end

-- Elige el perfil activo (antes da perfil a la especialización activa si le toca, EnsureSpecProfile) y pone al día
-- las vistas siempre (también sin cambio de perfil: así una vista recoge un
-- apartado registrado más tarde); PROFILE_CHANGED solo se anuncia si cambió el perfil o se fuerza. El aviso va
-- protegido: un módulo que falla con el perfil nuevo se anota y no deja sin aviso a los demás ni corta el
-- arranque.
function Profiles:Refresh(force)
  local db, group = ns.Database.db, Profiles.ActiveSpecGroup()
  Profiles.EnsureSpecProfile(db, self.characterKey, self.classToken, group)
  local profile, source = Profiles.Resolve(db, self.characterKey, self.classToken, group)
  ns.Database.EnsureSections(profile, self.classToken)
  local changed = force or profile ~= self.active or source ~= self.source
  self.active, self.source = profile, source
  self:UpdateViews()
  if changed then
    ns.Events:FireProtected("PROFILE_CHANGED", profile, source)
  end
  return profile, source
end

-- Deja en profile los apartados no listos tal como estaban en previous: los que previous tenía, con su misma
-- tabla, y los que no tenía, fuera. Uno que falló sigue en su versión guardada: una parte nueva o cambiada se
-- volvería a migrar en la próxima sesión.
local function KeepSectionsNotReady(profile, previous)
  for name, part in pairs(previous) do
    if not ns.Database.IsReady(name) then
      profile[name] = part
    end
  end
  for name in pairs(profile) do
    if previous[name] == nil and not ns.Database.IsReady(name) then
      profile[name] = nil
    end
  end
end

-- Sustituye el perfil guardado en el hueco activo (especialización, PJ o clase). Los apartados que no están
-- listos en esta sesión se quedan como estaban en el perfil activo (KeepSectionsNotReady).
function Profiles:ReplaceActive(profile)
  KeepSectionsNotReady(profile, self.active)
  local character = self:Character()
  if self.source == "spec" then
    character.specs[Profiles.ActiveSpecGroup()] = profile
  elseif self.source == "character" then
    character.own = profile
  else
    ns.Database.db.classProfiles[self.classToken] = profile
  end
  self:Refresh(true)
end

function Profiles:ResetActive()
  self:ReplaceActive(Profiles.CreateClassDefault(self.classToken))
end

function Profiles:CopyFrom(sourceProfile)
  self:ReplaceActive(ns.DeepCopy(sourceProfile))
end

-- Apartados importados (Serializer.Import) sobre una copia del perfil activo: los apartados de módulos que
-- no venían en el texto, o que no están cargados, se quedan como estaban. Serializer.Import solo devuelve
-- apartados listos; uno que no lo esté es un error de quien llama y no cambia nada.
function Profiles:ImportSections(sections)
  for name in pairs(sections) do
    if not ns.Database.IsReady(name) then
      error("Arsilus: section " .. tostring(name) .. " is not ready to import")
    end
  end
  local merged = ns.DeepCopy(self.active)
  for name, section in pairs(sections) do
    merged[name] = section
  end
  self:ReplaceActive(merged)
end

-- Lo que ve en .active la vista del apartado name: su parte del perfil activo, o false sin perfil o con el
-- apartado no listo (sin registrar, o falló al prepararse y sus datos siguen en la versión guardada). false y
-- no nil: con nil, la vista (Extend) dejaría ver el perfil entero de Profiles.active.
local function ViewedSection(name)
  local active = Profiles.active
  -- EnsureSections siempre deja una tabla en los apartados listos: comprobar el tipo solo protege de algo que no
  -- sea una tabla escrito directamente en un perfil.
  if active and ns.Database.IsReady(name) and type(active[name]) == "table" then
    return active[name]
  end
  return false
end

-- Vista de un módulo: .active es su apartado del perfil activo (ViewedSection) y lo demás (source,
-- Character, ActiveSpecGroup, ReplaceActive…) es lo de Profiles. Una por apartado. Los módulos registran su
-- apartado al cargarse sus ficheros, antes de PLAYER_LOGIN; uno registrado más tarde se ve desde el siguiente
-- Refresh.
function Profiles:View(name)
  local view = self.views[name]
  if not view then
    view = ns.Extend(Profiles, { section = name, active = ViewedSection(name) })
    self.views[name] = view
  end
  return view
end

function Profiles:UpdateViews()
  for name, view in pairs(self.views) do
    view.active = ViewedSection(name)
  end
end

function Profiles:SetUseClassProfile(enabled)
  local character = self:Character()
  character.useClassProfile = enabled
  if not enabled and not character.own then
    local classProfile = ns.Database.db.classProfiles[self.classToken] or Profiles.CreateClassDefault(self.classToken)
    character.own = ns.DeepCopy(classProfile)
  end
  self:Refresh()
end

-- Al marcarla, la especialización activa estrena perfil si no tiene (EnsureSpecProfile, desde Refresh).
function Profiles:SetUseSpecProfiles(enabled)
  self:Character().useSpecProfiles = enabled
  self:Refresh()
end

local function SourceSortKey(source)
  return source.kind .. ":" .. (source.classToken or source.characterKey or "") .. ":" .. tostring(source.specIndex or 0)
end

-- Recorre todos los perfiles guardados: el de cada clase y, de cada personaje, el propio y los de especialización.
-- visit(entrada, clase): entrada lleva kind ("class", "character" o "spec"), classToken (solo la de clase),
-- characterKey, specIndex y profile; clase es la del perfil (la de clase o la del personaje; nil si no se sabe).
local function EachSaved(visit)
  local db = ns.Database.db
  for classToken, profile in pairs(db.classProfiles) do
    visit({ kind = "class", classToken = classToken, profile = profile }, classToken)
  end
  for characterKey, character in pairs(db.characters) do
    if character.own then
      visit({ kind = "character", characterKey = characterKey, profile = character.own }, character.class)
    end
    for specIndex, profile in pairs(character.specs) do
      visit({ kind = "spec", characterKey = characterKey, specIndex = specIndex, profile = profile }, character.class)
    end
  end
end

-- Todos los perfiles guardados salvo el activo: sirven de origen para "Copiar desde…".
function Profiles:ListCopySources()
  local sources = {}
  EachSaved(function(source)
    if source.profile ~= self.active then
      sources[#sources + 1] = source
    end
  end)
  table.sort(sources, function(left, right)
    return SourceSortKey(left) < SourceSortKey(right)
  end)
  return sources
end

-- Clases con algún perfil guardado (de clase, propio o de especialización), por orden de su código.
function Profiles:SavedClasses()
  local seen, classes = {}, {}
  EachSaved(function(_, classToken)
    if classToken ~= nil and not seen[classToken] then
      seen[classToken] = true
      classes[#classes + 1] = classToken
    end
  end)
  table.sort(classes)
  return classes
end

-- Orden de la lista de una clase: su perfil de clase y luego, por personaje, el propio y sus especializaciones.
local function SavedSortKey(entry)
  if entry.kind == "class" then
    return ""
  end
  return entry.characterKey .. ":" .. string.format("%03d", entry.specIndex or 0)
end

-- Perfiles guardados de la clase classToken (SavedSortKey); el que se usa ahora lleva active = true.
function Profiles:ListSaved(classToken)
  local entries = {}
  EachSaved(function(entry, entryClass)
    if entryClass == classToken then
      entry.active = entry.profile == self.active
      entries[#entries + 1] = entry
    end
  end)
  table.sort(entries, function(left, right)
    return SavedSortKey(left) < SavedSortKey(right)
  end)
  return entries
end
