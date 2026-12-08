-- Perfiles: elige el activo (especialización → PJ → clase → serie) y gestiona copiar, restablecer, sustituir
-- e importar. Un perfil es una tabla de ArsilusDB con un apartado por módulo; cada módulo lo ve a través de
-- su vista (View), cuyo .active es solo su apartado. La configuración edita esas tablas directamente: el perfil
-- editado (Editing), que es el activo salvo que se elija otro de tu clase en la pestaña Perfiles (Edit); su apartado
-- es .editing en cada vista. Cada especialización lleva el nombre de la rama de talentos con más puntos.
-- Solo se crean o cambian los apartados listos en esta sesión (Database.IsReady): los de módulos sin cargar o
-- que fallaron al prepararse se quedan como estaban guardados.
local _, ns = ...

local Profiles = { active = nil, source = nil, edited = nil, characterKey = nil, classToken = nil, views = {} }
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

-- Nombre de la rama de talentos con más puntos del grupo de especialización group, como las cabeceras de las ramas
-- de la ventana de talentos de Forever (Blizzard_PlayerSpells/Camelot/ClassTalents): la configuración del grupo
-- (GetCombatConfigIDForSpecGroup), su árbol, los grupos de nodos del árbol (una rama cada uno, con su nombre) y los
-- puntos gastados en cada uno (GetGroupCurrencyInfo). Vale también para el grupo que no está activo. Devuelve el
-- nombre, false si no hay puntos en ninguna rama, o nil si este cliente no lo dice (sin esas APIs o con secretos).
function Profiles.ReadSpecName(group)
  local SpecializationInfo, Traits, IsSecret = C_SpecializationInfo, C_Traits, ns.IsSecret
  if not (SpecializationInfo and SpecializationInfo.GetCombatConfigIDForSpecGroup and Traits and Traits.GetConfigInfo
    and Traits.GetGroupDisplayInfoByTreeID and Traits.GetGroupCurrencyInfo) then
    return nil
  end
  local configID = SpecializationInfo.GetCombatConfigIDForSpecGroup(group)
  if configID == nil or IsSecret(configID) then
    return nil
  end
  local config = Traits.GetConfigInfo(configID)
  local treeID = config and config.treeIDs and config.treeIDs[1]
  if treeID == nil or IsSecret(treeID) then
    return nil
  end
  local groupIDs, names = {}, {}
  for _, display in ipairs(Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do
    groupIDs[#groupIDs + 1] = display.groupID
    names[display.groupID] = display.displayName
  end
  local best, bestSpent = false, 0
  for _, info in ipairs(Traits.GetGroupCurrencyInfo(configID, groupIDs) or {}) do
    local currency = info.currencyInfos and info.currencyInfos[1]
    local spent = currency and currency.spent
    local name = names[info.traitNodeGroupID]
    if type(spent) == "number" and not IsSecret(spent) and spent > bestSpent and type(name) == "string" then
      best, bestSpent = name, spent
    end
  end
  return best
end

-- Grupos de especialización del personaje: GetNumSpecGroups (2 con la doble especialización); 1 sin ella.
function Profiles.SpecGroupCount()
  local count = GetNumSpecGroups and GetNumSpecGroups() or 1
  if type(count) ~= "number" or ns.IsSecret(count) or count < 1 then
    return 1
  end
  return count
end

-- Guarda en el personaje (specNames) el nombre de la rama de cada grupo que el cliente dice: así sale también en los
-- perfiles de tus otros personajes y en el grupo que no está activo. Sin puntos en ninguna rama se olvida; si el
-- cliente no lo dice, se queda el último sabido. Un fallo de las APIs se anota una vez en /ars diag.
function Profiles:UpdateSpecNames()
  local character = self:Character()
  if not character then
    return
  end
  for group = 1, Profiles.SpecGroupCount() do
    local ok, name = ns.ProtectOnce("Profiles:SpecName", Profiles.ReadSpecName, group)
    if ok and name ~= nil then
      character.specNames[group] = name or nil
    end
  end
end

-- Nombre guardado de la rama del grupo specIndex de un personaje, o nil.
function Profiles.SpecName(characterKey, specIndex)
  local character = ns.Database.db and ns.Database.db.characters[characterKey]
  return character and character.specNames and character.specNames[specIndex] or nil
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
    character = {
      class = classToken, useClassProfile = true, useSpecProfiles = false, specs = {}, specNames = {},
      disabledModules = {},
    }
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
  self:UpdateSpecNames()
  Profiles.EnsureSpecProfile(db, self.characterKey, self.classToken, group)
  local profile, source = Profiles.Resolve(db, self.characterKey, self.classToken, group)
  ns.Database.EnsureSections(profile, self.classToken)
  local changed = force or profile ~= self.active or source ~= self.source
  self.active, self.source = profile, source
  -- El editado deja de serlo si pasa a ser el activo o ya no está guardado (otro lo sustituyó).
  local editingChanged = false
  if self.edited ~= nil and (self.edited == profile or Profiles.EntryOf(self.edited) == nil) then
    self.edited, editingChanged = nil, true
  end
  self:UpdateViews()
  if changed then
    ns.Events:FireProtected("PROFILE_CHANGED", profile, source)
  elseif editingChanged then
    ns.Events:FireProtected("EDITING_CHANGED", self:Editing())
  end
  return profile, source
end

-- El perfil que enseñan y cambian las pestañas: el elegido con Edit o, si no, el activo.
function Profiles:Editing()
  return self.edited or self.active
end

function Profiles:IsEditingActive()
  return self.edited == nil
end

-- Las pestañas pasan a enseñar y cambiar profile, uno guardado de tu clase, sin dejar de usar el activo: lo que se
-- cambie en él no se aplica a los marcos ni a las placas hasta que sea el activo. El activo (o nil) vuelve a él.
-- Avisa con EDITING_CHANGED.
function Profiles:Edit(profile)
  if profile == self.active then
    profile = nil
  end
  if profile ~= nil then
    local entry, classToken = Profiles.EntryOf(profile)
    if entry == nil or classToken ~= self.classToken then
      error("Arsilus: only a stored profile of your class can be edited")
    end
    ns.Database.EnsureSections(profile, self.classToken)
  end
  if profile == self.edited then
    return
  end
  self.edited = profile
  self:UpdateViews()
  ns.Events:FireProtected("EDITING_CHANGED", self:Editing())
end

-- Edita el perfil de la especialización specIndex de este personaje; si aún no tiene, lo estrena como al cambiar a
-- ella (EnsureSpecProfile). Solo con "Perfil distinto por especialización".
function Profiles:EditSpec(specIndex)
  local db = ns.Database.db
  Profiles.EnsureSpecProfile(db, self.characterKey, self.classToken, specIndex)
  local profile = self:Character().specs[specIndex]
  if profile == nil then
    error("Arsilus: spec profiles are off")
  end
  self:Edit(profile)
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

-- Sustituye el perfil editado (el activo, o el elegido con Edit) en su sitio guardado (especialización, PJ o
-- clase). Los apartados que no están listos en esta sesión se quedan como estaban (KeepSectionsNotReady). Si era el
-- activo, se vuelve a elegir; si no, se sigue editando el nuevo.
function Profiles:ReplaceEditing(profile)
  local previous = self:Editing()
  KeepSectionsNotReady(profile, previous)
  local entry = Profiles.EntryOf(previous)
  if entry == nil then
    error("Arsilus: the edited profile is not stored")
  end
  Profiles.Store(entry, profile)
  if previous == self.active then
    self:Refresh(true)
    return
  end
  ns.Database.EnsureSections(profile, self.classToken)
  self.edited = profile
  self:UpdateViews()
  ns.Events:FireProtected("EDITING_CHANGED", profile)
end

function Profiles:ResetEditing()
  self:ReplaceEditing(Profiles.CreateClassDefault(self.classToken))
end

function Profiles:CopyFrom(sourceProfile)
  self:ReplaceEditing(ns.DeepCopy(sourceProfile))
end

-- Apartados importados (Serializer.Import) sobre una copia del perfil editado: los apartados de módulos que
-- no venían en el texto, o que no están cargados, se quedan como estaban. Serializer.Import solo devuelve
-- apartados listos; uno que no lo esté es un error de quien llama y no cambia nada.
function Profiles:ImportSections(sections)
  for name in pairs(sections) do
    if not ns.Database.IsReady(name) then
      error("Arsilus: section " .. tostring(name) .. " is not ready to import")
    end
  end
  local merged = ns.DeepCopy(self:Editing())
  for name, section in pairs(sections) do
    merged[name] = section
  end
  self:ReplaceEditing(merged)
end

-- Lo que ve la vista del apartado name de profile (el activo en .active, el editado en .editing): su parte, o false
-- sin perfil o con el apartado no listo (sin registrar, o falló al prepararse y sus datos siguen en la versión
-- guardada). false y no nil: con nil, la vista (Extend) dejaría ver el perfil entero de Profiles.
local function ViewedSection(name, profile)
  -- EnsureSections siempre deja una tabla en los apartados listos: comprobar el tipo solo protege de algo que no
  -- sea una tabla escrito directamente en un perfil.
  if profile and ns.Database.IsReady(name) and type(profile[name]) == "table" then
    return profile[name]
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
    view = ns.Extend(Profiles, {
      section = name, active = ViewedSection(name, Profiles.active), editing = ViewedSection(name, Profiles:Editing()),
    })
    self.views[name] = view
  end
  return view
end

function Profiles:UpdateViews()
  local editing = self:Editing()
  for name, view in pairs(self.views) do
    view.active = ViewedSection(name, self.active)
    view.editing = ViewedSection(name, editing)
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

-- Al marcarla, la especialización activa estrena perfil si no tiene (EnsureSpecProfile, desde Refresh). Al
-- desmarcarla, se deja de editar el perfil de otra especialización (Refresh: ya no es el activo, pero sigue guardado,
-- así que se queda; se vuelve al activo aquí).
function Profiles:SetUseSpecProfiles(enabled)
  self:Character().useSpecProfiles = enabled
  if not enabled then
    self.edited = nil
  end
  self:Refresh(not enabled)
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

-- Sitio guardado de profile: su entrada (como las de EachSaved) y la clase de ese sitio, o nil si no está guardado.
function Profiles.EntryOf(profile)
  local found, foundClass
  EachSaved(function(entry, classToken)
    if entry.profile == profile then
      found, foundClass = entry, classToken
    end
  end)
  return found, foundClass
end

-- Pone replacement en el sitio de entry (perfil de clase, propio o de especialización).
function Profiles.Store(entry, replacement)
  local db = ns.Database.db
  if entry.kind == "class" then
    db.classProfiles[entry.classToken] = replacement
  elseif entry.kind == "character" then
    db.characters[entry.characterKey].own = replacement
  else
    db.characters[entry.characterKey].specs[entry.specIndex] = replacement
  end
end

-- Todos los perfiles guardados salvo el editado: sirven de origen para "Copiar desde…".
function Profiles:ListCopySources()
  local sources = {}
  local editing = self:Editing()
  EachSaved(function(source)
    if source.profile ~= editing then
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

-- Perfiles guardados de la clase classToken (SavedSortKey): el que se usa ahora lleva active = true; el que se
-- edita, editing = true; los de tu clase, editable = true. Con "Perfil distinto por especialización", tus
-- especializaciones aún sin perfil salen también (missing = true, sin profile): editarlas las estrena (EditSpec).
function Profiles:ListSaved(classToken)
  local entries = {}
  local editing = self:Editing()
  EachSaved(function(entry, entryClass)
    if entryClass == classToken then
      entry.active = entry.profile == self.active
      entry.editing = entry.profile == editing
      entry.editable = entryClass == self.classToken
      entries[#entries + 1] = entry
    end
  end)
  local character = self:Character()
  if classToken == self.classToken and character and character.useSpecProfiles then
    for specIndex = 1, Profiles.SpecGroupCount() do
      if character.specs[specIndex] == nil then
        entries[#entries + 1] = {
          kind = "spec", characterKey = self.characterKey, specIndex = specIndex, missing = true, editable = true,
        }
      end
    end
  end
  table.sort(entries, function(left, right)
    return SavedSortKey(left) < SavedSortKey(right)
  end)
  return entries
end
