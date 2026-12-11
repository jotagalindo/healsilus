-- Buffs que faltan: las auras solo se leen cuando el cliente lo permite (fuera de combate y sin auras
-- secretas, ver ns.CanReadAuras) y de unidades a la vista. Con las auras secretas fuera de combate
-- (partida PvP) solo se leen los buffs que el juego marca como nunca secretos (ver ReadableWatched).
-- Mientras no se puede, el último resultado se queda congelado si sigue siendo de la misma persona (ver
-- KeepOrForget). Lo lleva quien tiene un buff con su nombre, sea del rango y de quien sea (ver ReadPresent).
local _, ns = ...

local MissingBuffs = { dirty = {}, flushScheduled = false, resolved = {} }
ns.MissingBuffs = MissingBuffs

local FLUSH_DELAY = 0.5
-- Tope de buffs por unidad que se miran: el cliente da nil tras el último, mucho antes.
local MAX_BUFFS = 255

local function AppliesTo(targets, who)
  return targets == "ALL"
    or (targets == "TANKS" and who.tank == true)
    or (targets == "HEALERS" and who.healer == true)
    or (targets == "SELF" and who.self == true)
end

-- watched: { { label, names = {...}, targets } }; auraPresent(name) → boolean;
-- who: { tank = bool, healer = bool, self = bool } de la unidad que se revisa.
function MissingBuffs.Compute(watched, auraPresent, who)
  local missing = {}
  for _, entry in ipairs(watched) do
    if AppliesTo(entry.targets, who) then
      local present = false
      for _, name in ipairs(entry.names) do
        if auraPresent(name) then
          present = true
          break
        end
      end
      if not present then
        missing[#missing + 1] = entry.label
      end
    end
  end
  return missing
end

function MissingBuffs:Resolve()
  local resolved = {}
  local buffs = ns.Profiles.active and ns.Profiles.active.buffs
  if buffs and buffs.enabled then
    for _, entry in ipairs(buffs.watched) do
      local name = ns.Spells:GetName(entry.spellID)
      if name then
        local names = { name }
        local groupName = entry.groupSpellID and ns.Spells:GetName(entry.groupSpellID)
        if groupName then
          names[#names + 1] = groupName
        end
        resolved[#resolved + 1] = { label = name, names = names, targets = entry.targets, icon = ns.Spells:GetIcon(entry.spellID) }
      end
    end
  end
  self.resolved = resolved
  self.neverSecret = nil
  self.cover = self:CoverInfo()
  return resolved
end

-- Buff que se vigila "a la manera nativa" en una partida PvP: el primero que va para todos (la Marca),
-- con todos los rangos suyos y de su versión de grupo, para el contenedor que la dibuja encima de la marca
-- (Auras/Containers.lua). nil si no se vigila ninguno para todos.
function MissingBuffs:CoverInfo()
  local buffs = ns.Profiles.active and ns.Profiles.active.buffs
  if not buffs or not buffs.enabled then
    return nil
  end
  for _, entry in ipairs(buffs.watched) do
    local name = ns.Spells:GetName(entry.spellID)
    if entry.targets == "ALL" and name then
      local spellIDs = { [entry.spellID] = true }
      if entry.groupSpellID then
        spellIDs[entry.groupSpellID] = true
      end
      local groupLabel = entry.groupSpellID and ns.Spells:GetName(entry.groupSpellID) or nil
      return {
        label = name, groupLabel = groupLabel, icon = ns.Spells:GetIcon(entry.spellID),
        spellIDs = ns.Spells:ExpandRanks(spellIDs),
      }
    end
  end
  return nil
end

function MissingBuffs.CanRead()
  return ns.CanReadAuras() and C_UnitAuras.GetAuraDataByIndex ~= nil
end

-- En una partida PvP las auras son secretas toda la partida, también fuera de combate, y de un aura
-- secreta no se puede leer el nombre: no se distingue "lo lleva" de "no lo lleva". Solo se puede leer un buff que el juego marca como nunca secreto. Si el juego rechaza la
-- pregunta, se anota en /ars diag y el buff cuenta como secreto.
function MissingBuffs.SpellNeverSecret(name)
  local check = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
  if not check then
    return false
  end
  local ok, secret = ns.Protect("MissingBuffs.ShouldSpellAuraBeSecret", check, name)
  if not ok then
    return false
  end
  return not ns.IsSecret(secret) and secret == false
end

-- Un buff vigilado se lee con las auras secretas solo si todas sus versiones (la Marca y el Don) son
-- nunca secretas: si el Don pudiera ocultarse, quien lo lleva saldría como que le falta la Marca.
local function EntryNeverSecret(entry)
  for _, name in ipairs(entry.names) do
    if not MissingBuffs.SpellNeverSecret(name) then
      return false
    end
  end
  return true
end

-- Qué buffs vigilados se pueden leer aunque las auras sean secretas, para /ars diag.
function MissingBuffs:AlwaysReadable()
  local list = {}
  for _, entry in ipairs(self.resolved) do
    list[#list + 1] = { label = entry.label, readable = EntryNeverSecret(entry) }
  end
  return list
end

-- Los vigilados cuyas versiones son todas nunca secretas, o false si ninguno. Se pregunta al cliente una vez por
-- cada lista de vigilados (Resolve la olvida) y por cada cambio de restricciones (una partida PvP que empieza o
-- acaba): en una partida, fuera de combate, ReadableWatched se mira con cada aviso de aura de cada barra.
function MissingBuffs:NeverSecretWatched()
  if self.neverSecret == nil then
    local readable = {}
    for _, entry in ipairs(self.resolved) do
      if EntryNeverSecret(entry) then
        readable[#readable + 1] = entry
      end
    end
    self.neverSecret = #readable > 0 and readable or false
  end
  return self.neverSecret or nil
end

-- Los buffs vigilados que se pueden leer ahora: todos si las auras se leen; con las auras secretas fuera
-- de combate (partida PvP), solo los nunca secretos; nil si no se puede leer ninguno (en combate, nunca).
function MissingBuffs:ReadableWatched()
  if MissingBuffs.CanRead() then
    return self.resolved
  end
  if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex or InCombatLockdown() then
    return nil
  end
  return self:NeverSecretWatched()
end

-- Modo nativo (partida PvP con la Marca secreta): fuera de combate y con las auras secretas, la marca sale
-- en todas las barras a la vista y un contenedor nativo dibuja encima la Marca de quien la lleva, así que
-- solo se ve en quien no la tiene. El módulo no sabe a quién le falta: no hay color de barra, ni tooltip,
-- ni override de clics (cualquier clic pondría la Marca a todos y no se podría curar). Los clics propios
-- "Poner el buff que falta" y "su versión de grupo" sí la ponen en cualquier barra (ver NativeSpells).
function MissingBuffs:NativeMode()
  if self.cover == nil or MissingBuffs.InCombat() then
    return false
  end
  if not C_Secrets or not C_Secrets.ShouldAurasBeSecret or C_Secrets.ShouldAurasBeSecret() ~= true then
    return false
  end
  return ns.Containers:IsSupported() == true
end

-- Rol, tanque y "¿es verdad?" a prueba de secretos: compartidos con el aggro de las placas (Core/Init.lua).
local IsSet, Role, IsTank = ns.IsSet, ns.ReadableRole, ns.IsTank

-- Tras cambiar lo que le falta a una barra, el override de clics decide si cualquier clic pone el buff.
local function UpdateOverride(button)
  ns.DispelOverride:Evaluate(button)
end

-- Hechizo del clic "Poner el buff que falta" (y del override de buff): el primer buff que le falta. nil si
-- no le falta ninguno. La macro la arma ClickCast con las opciones de clic.
function MissingBuffs.BuffSpellFor(missing)
  return missing and missing[1] or nil
end

-- Hechizo del clic "Poner la versión de grupo": la versión de grupo del primer buff que le falta (el Don
-- de lo Salvaje si falta la Marca) o, si ese buff no tiene, el buff normal. nil si no le falta ninguno.
function MissingBuffs.GroupSpellFor(missing)
  if not missing or not missing[1] then
    return nil
  end
  return MissingBuffs:GroupNameOf(missing[1]) or missing[1]
end

-- Hechizos de los clics de buff con la marca nativa: el módulo no sabe a quién le falta, así que en todas las
-- barras con la marca el clic normal pone el buff vigilado (la Marca) y el de grupo su versión de grupo.
function MissingBuffs.NativeSpells(cover)
  return cover.label, cover.groupLabel or cover.label
end

-- Los buffs solo se vigilan fuera de combate: en combate no hay marca, ni color, ni línea en el tooltip.
-- El estado sale de CombatQueue, que lo cambia antes de avisar: al salir de combate, RefreshAll ya ve
-- "fuera de combate" aunque UnitButton (que va después en el TOC) aún no haya recibido el aviso.
function MissingBuffs.InCombat()
  return ns.CombatQueue:InCombat()
end

function MissingBuffs:Render(button)
  local missing = button.healsilusMissing
  local inCombat = MissingBuffs.InCombat()
  local native = button.healsilusMissingNative == true and self.cover ~= nil and not inCombat
  local shown = missing ~= nil and #missing > 0 and not inCombat
  local icon = shown and MissingBuffs:IconOf(missing[1]) or nil
  if native then
    shown, icon = true, self.cover.icon
  end
  ns.UnitButton.ShowMissing(button.healsilus, shown, icon, native)
  ns.Containers:ShowCover(button, native)
  if native then
    ns.ClickCast:SetBuffSpells(button, MissingBuffs.NativeSpells(self.cover))
  else
    ns.ClickCast:SetBuffSpells(button, MissingBuffs.BuffSpellFor(missing), MissingBuffs.GroupSpellFor(missing))
  end
  if button.unit then
    ns.UnitButton:UpdateColor(button)
  end
end

-- Icono del buff vigilado con ese nombre (el primero que falta se muestra en la barra).
function MissingBuffs:IconOf(label)
  for _, entry in ipairs(self.resolved) do
    if entry.label == label then
      return entry.icon
    end
  end
  return nil
end

-- Nombre de la versión de grupo del buff vigilado con ese nombre; nil si no tiene (o no la conoces).
function MissingBuffs:GroupNameOf(label)
  for _, entry in ipairs(self.resolved) do
    if entry.label == label then
      return entry.names[2]
    end
  end
  return nil
end

function MissingBuffs:Clear(button)
  button.healsilusMissing = nil
  button.healsilusMissingNative = nil
  button.healsilusMissingUnit = nil
  button.healsilusMissingRoster = nil
  self:Render(button)
  UpdateOverride(button)
end

-- Lo que se guarda en una barra vale para la unidad y la banda con las que se leyó: en una banda el mismo
-- token (raid3) pasa a ser otra persona cuando cambia el grupo, y las barras de las cabeceras cambian de
-- token. Cada cambio de grupo o de zona sube rosterVersion.
MissingBuffs.rosterVersion = 0

local function NewRoster()
  MissingBuffs.rosterVersion = MissingBuffs.rosterVersion + 1
end
ns.Events:RegisterGameEvent("GROUP_ROSTER_UPDATE", NewRoster)
ns.Events:RegisterGameEvent("PLAYER_ENTERING_WORLD", NewRoster)

-- Cuando no se puede leer (combate, auras secretas, unidad lejos), el resultado anterior se queda solo si
-- sigue siendo de la misma persona; si no, la barra se queda sin aviso hasta que se pueda leer.
function MissingBuffs:KeepOrForget(button)
  -- La marca nativa solo vale mientras se puede pintar (fuera de combate, unidad a la vista).
  if button.healsilusMissingNative then
    button.healsilusMissingNative = nil
    self:Render(button)
  end
  if button.healsilusMissing == nil then
    return
  end
  if button.healsilusMissingUnit ~= button.unit or button.healsilusMissingRoster ~= self.rosterVersion then
    self:Clear(button)
  end
end

-- Una unidad lejos (en un campo de batalla, en otra base) no está "a la vista": el cliente no tiene sus
-- auras y no da ninguna aunque lleve el buff. Si no se sabe (secreto), tampoco.
function MissingBuffs.IsVisible(unit)
  if not UnitIsVisible then
    return true
  end
  return ns.IsSet(UnitIsVisible(unit))
end

-- El aviso de que un buff se acaba solo vale para uno que pusiste tú. El de otro jugador puede ser de un rango
-- más alto que el tuyo o de su versión de grupo, y el juego no deja ponerle el tuyo encima ("ya tiene un hechizo
-- más poderoso"): mientras lo lleve, no le falta, le quede lo que le quede. Como HealBot en vanilla, que solo
-- mira el tiempo de los buffs del jugador. Si el cliente da secreto quién lo puso, cuenta como de otro.
function MissingBuffs.IsOwnAura(aura)
  local own = aura.isFromPlayerOrPlayerPet
  return not ns.IsSecret(own) and own == true
end

-- Si un buff que lleva cuenta como puesto: el de otro jugador siempre (ver IsOwnAura); el tuyo, si no tiene fin, si
-- no se sabe cuándo se acaba o si le quedan más de refreshSeconds.
function MissingBuffs.Counts(aura, refreshSeconds)
  local expirationTime = aura.expirationTime
  if refreshSeconds <= 0 or not MissingBuffs.IsOwnAura(aura) or ns.IsSecret(expirationTime) or not expirationTime
    or expirationTime == 0 then
    return true
  end
  return expirationTime - GetTime() > refreshSeconds
end

-- Nombre de un buff para compararlo: en español la Marca se llama "Marca de lo salvaje" en sus rangos de siempre y
-- "Marca de lo Salvaje" en las versiones de Forever, y para el juego son la misma. string.lower solo cambia las
-- letras sin acento, igual en los dos lados.
function MissingBuffs.NameKey(name)
  return string.lower(name)
end

-- Los buffs que lleva la unidad, por NameKey: true si alguno con ese nombre cuenta (Counts), false si solo los hay
-- tuyos a punto de acabarse. Se recorren todos, como HealBot (Healbot_Aura.lua), y vale el nombre: el juego no deja
-- poner tu buff encima de otro rango o de otra versión del mismo, que tienen otro ID. Buscarlo por su nombre
-- (GetAuraDataBySpellName) no encontraba la Espinas de rango 6 (9910) que otro druida le había puesto al tanque: solo
-- da con la del hechizo que conoces. Un aura de la que el cliente no deja leer el nombre puede ser cualquiera y se
-- salta. Devuelve además true si el cliente da secreta un aura entera: entonces no se sabe nada.
function MissingBuffs.ReadPresent(unit, refreshSeconds)
  local present = {}
  for position = 1, MAX_BUFFS do
    local aura = C_UnitAuras.GetAuraDataByIndex(unit, position, "HELPFUL")
    if aura == nil then
      break
    end
    if ns.IsSecret(aura) then
      return present, true
    end
    local name = aura.name
    if type(name) == "string" and not ns.IsSecret(name) then
      local key = MissingBuffs.NameKey(name)
      present[key] = present[key] == true or MissingBuffs.Counts(aura, refreshSeconds)
    end
  end
  return present, false
end

-- Cómo acabó el último intento de leer los buffs de cada barra, para /ars diag (HealingDiagnostics.AuraReadsLine):
-- READ (leídos), FAR (unidad fuera de la vista), SECRET (el cliente devolvió un aura secreta), BLOCKED (no
-- se podía leer: combate, auras secretas o estado secreto), NATIVE (marca nativa en una partida PvP, ver
-- NativeMode) o nil (sin unidad, muerta o desconectada).
MissingBuffs.READ_OUTCOMES = { "READ", "FAR", "SECRET", "BLOCKED", "NATIVE" }

function MissingBuffs:Evaluate(button)
  if not button.healsilus then
    return
  end
  local unit = button.unit
  if #self.resolved == 0 or not unit then
    button.healsilusBuffRead = nil
    self:Clear(button)
    return
  end
  local watched = self:ReadableWatched()
  local native = not watched and self:NativeMode()
  if not watched and not native then
    button.healsilusBuffRead = "BLOCKED"
    self:KeepOrForget(button)
    return
  end
  local connected = UnitIsConnected(unit)
  local dead = UnitIsDeadOrGhost(unit)
  if ns.IsSecret(connected) or ns.IsSecret(dead) then
    button.healsilusBuffRead = "BLOCKED"
    self:KeepOrForget(button)
    return
  end
  if not UnitExists(unit) or not connected or dead then
    button.healsilusBuffRead = nil
    self:Clear(button)
    return
  end
  if not MissingBuffs.IsVisible(unit) then
    button.healsilusBuffRead = "FAR"
    self:KeepOrForget(button)
    return
  end
  if native then
    button.healsilusBuffRead = "NATIVE"
    button.healsilusMissing = nil
    button.healsilusMissingUnit = nil
    button.healsilusMissingRoster = nil
    button.healsilusMissingNative = true
    self:Render(button)
    UpdateOverride(button)
    return
  end
  -- Fuera de combate los datos de auras suelen ser legibles: se puede mirar cuánto le queda al buff.
  -- Si el cliente aun así devuelve un secreto, el resultado anterior se queda como estaba.
  local present, unreadable = MissingBuffs.ReadPresent(unit, ns.Profiles.active.buffs.refreshBelow * 60)
  local function AuraPresent(name)
    return present[MissingBuffs.NameKey(name)] == true
  end
  local who = {
    tank = IsTank(unit),
    healer = Role(unit) == "HEALER",
    self = UnitIsUnit ~= nil and IsSet(UnitIsUnit(unit, "player")),
  }
  local missing = MissingBuffs.Compute(watched, AuraPresent, who)
  if unreadable then
    button.healsilusBuffRead = "SECRET"
    self:KeepOrForget(button)
    return
  end
  button.healsilusBuffRead = "READ"
  button.healsilusMissingNative = nil
  button.healsilusMissing = missing
  button.healsilusMissingUnit = unit
  button.healsilusMissingRoster = self.rosterVersion
  self:Render(button)
  UpdateOverride(button)
end

function MissingBuffs:Flush()
  self.flushScheduled = false
  local dirty = self.dirty
  self.dirty = {}
  for button in pairs(dirty) do
    self:Evaluate(button)
  end
end

local function FlushDirty()
  MissingBuffs:Flush()
end

function MissingBuffs:MarkDirty(button)
  if not self:ReadableWatched() and not self:NativeMode() then
    return
  end
  self.dirty[button] = true
  if self.flushScheduled then
    return
  end
  self.flushScheduled = true
  C_Timer.After(FLUSH_DELAY, FlushDirty)
end

function MissingBuffs:RefreshAll()
  self:Resolve()
  for button in pairs(ns.UnitButton.buttons) do
    self:Evaluate(button)
  end
end

local function RefreshAll()
  MissingBuffs:RefreshAll()
end

-- PLAYER_REGEN_DISABLED llega antes del bloqueo: se quitan las marcas; al salir, RefreshAll las repone.
function MissingBuffs:HideAllMarks()
  for button in pairs(ns.UnitButton.buttons) do
    if button.healsilus then
      ns.UnitButton.ShowMissing(button.healsilus, false)
      ns.Containers:ShowCover(button, false)
    end
  end
end
ns.Events:Register("COMBAT_STARTED", function()
  MissingBuffs:HideAllMarks()
end)
ns.Events:Register("PROFILE_CHANGED", RefreshAll)
ns.Events:Register("SPELLBOOK_UPDATED", RefreshAll)
ns.Events:Register("COMBAT_ENDED", RefreshAll)
ns.Events:Register("CLICKS_APPLIED", RefreshAll)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "buffs" then
    RefreshAll()
  end
end)
-- Cambios de grupo y de zona (al entrar o salir de una instancia cambia qué se puede leer). En una banda
-- llegan muchos avisos seguidos: los que llegan antes del repaso ya programado se cubren con ese repaso,
-- que lee el estado del momento en que se hace.
local function RefreshScheduled()
  MissingBuffs.refreshScheduled = false
  if ns.Profiles.active then
    MissingBuffs:RefreshAll()
  end
end

local function RefreshSoon()
  if MissingBuffs.refreshScheduled then
    return
  end
  MissingBuffs.refreshScheduled = true
  C_Timer.After(FLUSH_DELAY, RefreshScheduled)
end
ns.Events:RegisterGameEvent("GROUP_ROSTER_UPDATE", RefreshSoon)
ns.Events:RegisterGameEvent("PLAYER_ENTERING_WORLD", RefreshSoon)
-- Empieza o acaba una partida PvP (o un encuentro): cambia qué se puede leer y si va la marca nativa; lo que el
-- cliente dijo de cada buff (NeverSecretWatched) se vuelve a preguntar.
ns.Events:RegisterGameEvent("ADDON_RESTRICTION_STATE_CHANGED", function()
  MissingBuffs.neverSecret = nil
  RefreshSoon()
end)
