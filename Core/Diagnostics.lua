-- /hs diag: qué APIs existen en este cliente, autopruebas, IDs de hechizo sin resolver y errores guardados.
-- Sirve para comprobar en el juego los puntos del diseño que no se pueden verificar fuera de él.
local _, ns = ...
local L = ns.L

local Diagnostics = ns.Diagnostics

local API_CHECKS = {
  { "CreateUnitHealPredictionCalculator", function() return CreateUnitHealPredictionCalculator end },
  { "UnitGetDetailedHealPrediction", function() return UnitGetDetailedHealPrediction end },
  { "UnitHealthPercent", function() return UnitHealthPercent end },
  { "UnitHealthMissing", function() return UnitHealthMissing end },
  { "AbbreviateLargeNumbers", function() return AbbreviateLargeNumbers end },
  { "C_CurveUtil.CreateColorCurve", function() return C_CurveUtil and C_CurveUtil.CreateColorCurve end },
  { "issecretvalue", function() return issecretvalue end },
  { "C_UnitAuras.GetAuraDataBySpellName", function() return C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName end },
  { "C_Secrets.ShouldAurasBeSecret", function() return C_Secrets and C_Secrets.ShouldAurasBeSecret end },
  { "C_SpellBook.GetSpellBookItemInfo", function() return C_SpellBook and C_SpellBook.GetSpellBookItemInfo end },
  { "C_SpecializationInfo.GetActiveSpecGroup", function() return C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup end },
  { "GetActiveTalentGroup", function() return GetActiveTalentGroup end },
  { "MenuUtil.CreateContextMenu", function() return MenuUtil and MenuUtil.CreateContextMenu end },
  { "Settings.RegisterCanvasLayoutCategory", function() return Settings and Settings.RegisterCanvasLayoutCategory end },
  { "C_EventUtils.IsEventValid", function() return C_EventUtils and C_EventUtils.IsEventValid end },
  { "RegisterStateDriver", function() return RegisterStateDriver end },
}

local EVENT_CHECKS = {
  "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "UNIT_IN_RANGE_UPDATE",
  "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_THREAT_SITUATION_UPDATE",
}

local function Status(present)
  return present and L.DIAG_OK or L.DIAG_MISSING
end

-- IDs usados por el perfil (y por el perfil de serie del druida y la resurrección de tu clase) que el
-- cliente no reconoce.
function Diagnostics.UnresolvedSpells(profile)
  local spellIDs = {}
  for _, spellID in pairs(ns.DRUID_SPELLS) do
    spellIDs[spellID] = true
  end
  -- La resurrección de tu clase puede tener varios IDs (el Revivir del druida): solo falta si no se
  -- reconoce ninguno, y entonces se nombra el primero.
  local _, classToken = UnitClass("player")
  local resurrect = classToken and ns.DispelOverride.RESURRECT_SPELLS[classToken]
  if resurrect and resurrect[1] then
    local known = false
    for _, spellID in ipairs(resurrect) do
      known = known or ns.Spells:GetName(spellID) ~= nil
    end
    if not known then
      spellIDs[resurrect[1]] = true
    end
  end
  for _, binding in pairs(profile.bindings) do
    if binding.kind == "spell" then
      spellIDs[binding.spellID] = true
      if binding.fallbackSpellID then
        spellIDs[binding.fallbackSpellID] = true
      end
    end
  end
  for spellID in pairs(profile.auras.hotSpellIDs) do
    spellIDs[spellID] = true
  end
  for _, entry in ipairs(profile.buffs.watched) do
    spellIDs[entry.spellID] = true
    if entry.groupSpellID then
      spellIDs[entry.groupSpellID] = true
    end
  end
  local missing = {}
  for spellID in pairs(spellIDs) do
    if not ns.Spells:GetName(spellID) then
      missing[#missing + 1] = tostring(spellID)
    end
  end
  table.sort(missing)
  return missing
end

-- Por qué una barra no toma el color de "le falta un buff": ¿se pueden leer las auras ahora mismo,
-- cuántos buffs se vigilan y a cuántas barras les falta alguno?
function Diagnostics.AurasLine()
  local bars = 0
  for button in pairs(ns.UnitButton.buttons) do
    if button.healsilusMissing and #button.healsilusMissing > 0 then
      bars = bars + 1
    end
  end
  local readable = ns.MissingBuffs.CanRead() and L.DIAG_YES or L.DIAG_NO
  return string.format(L.DIAG_AURAS, readable, #ns.MissingBuffs.resolved, bars)
end

-- Cómo acabó la última lectura de buffs de cada barra con unidad (MissingBuffs:Evaluate): leída, unidad
-- fuera de la vista, aura secreta o sin poder leer. Distingue en un campo de batalla "lejos" de "secreto".
function Diagnostics.AuraReadsLine()
  local counts = {}
  for _, outcome in ipairs(ns.MissingBuffs.READ_OUTCOMES) do
    counts[outcome] = 0
  end
  for button in pairs(ns.UnitButton.buttons) do
    local outcome = button.unit and button.healsilusBuffRead
    if outcome and counts[outcome] then
      counts[outcome] = counts[outcome] + 1
    end
  end
  return string.format(L.DIAG_AURA_READS, counts.READ, counts.FAR, counts.SECRET, counts.BLOCKED, counts.NATIVE or 0)
end

-- En una partida PvP las auras son secretas toda la partida: solo los buffs que el juego marca como
-- nunca secretos se pueden vigilar ahí. Esta línea dice cuáles.
function Diagnostics.NeverSecretBuffsLine()
  local parts = {}
  for _, entry in ipairs(ns.MissingBuffs:AlwaysReadable()) do
    parts[#parts + 1] = entry.label .. ": " .. (entry.readable and L.DIAG_YES or L.DIAG_NO)
  end
  if #parts == 0 then
    return nil
  end
  return string.format(L.DIAG_NEVER_SECRET_BUFFS, table.concat(parts, " · "))
end

-- Si la amenaza llega como secreto no se puede pintar el aggro (borde y puntos rojos).
function Diagnostics.ThreatLine()
  local readable = not (C_Secrets and C_Secrets.ShouldUnitThreatStateBeSecret
    and C_Secrets.ShouldUnitThreatStateBeSecret("player") == true)
  return string.format(L.DIAG_THREAT, readable and L.DIAG_YES or L.DIAG_NO)
end

-- Textos en las placas: ¿está activada alguna casilla, cuántas placas de enemigo hay a la vista y, en el
-- último combate (también las de mobs ya muertos), en cuántas placas de enemigo y cómo llegó tu % de
-- amenaza en ellas (legible, secreto, vacío o sin repasar)?
function Diagnostics.PlatesLine()
  local plates = ns.Profiles.active.plates
  local enabled = plates.health.show or plates.threat.show or plates.target.show
  local summary = ns.NamePlateThreat:ReadSummary()
  local total = summary.readable + summary.secret + summary.none + summary.unread
  return string.format(L.DIAG_PLATES, enabled and L.DIAG_YES or L.DIAG_NO, ns.NamePlateThreat:EnemyCount(),
    total, summary.readable, summary.secret, summary.none, summary.unread)
end

-- Placas de enemigo que aparecieron con el combate ya empezado (mobs que se suman a la pelea): cómo llegó
-- tu % en ellas, cuántas placas tuvo que recoger o soltar el repaso porque no llegó su aviso y en cuántas
-- placas tu % se escribió sin sitio en pantalla. Dice en cuál de esos pasos se pierde el % de un mob nuevo.
function Diagnostics.PlateJoinLine()
  local summary, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
  local total = summary.readable + summary.secret + summary.none + summary.unread
  return string.format(L.DIAG_PLATES_JOINED, total, summary.readable, summary.secret, summary.none, summary.unread,
    recovered, unplaced)
end

-- Si algún texto de las placas va encima del recuadro del nivel: en cuántas placas se encontró ese
-- recuadro. nil si no se ha buscado en ninguna.
function Diagnostics.PlateLevelLine()
  local found, searched = ns.NamePlateThreat:LevelSummary()
  if searched == 0 then
    return nil
  end
  return string.format(L.DIAG_PLATE_LEVEL, found, searched)
end

-- Líneas de los módulos (Healsilus Bags): cada función devuelve una lista de textos. Si una falla, se
-- anota y el resto de /hs diag sigue.
Diagnostics.providers = {}

function Diagnostics.AddLines(provider)
  Diagnostics.providers[#Diagnostics.providers + 1] = provider
end

function Diagnostics:RunProviders()
  for _, provider in ipairs(self.providers) do
    local ok, lines = pcall(provider)
    if not ok then
      ns.RecordError("Diagnostics:module", lines)
    elseif type(lines) == "table" then
      for _, line in ipairs(lines) do
        ns.Print(line)
      end
    end
  end
end

function Diagnostics:Run()
  local version, build, _, interface = GetBuildInfo()
  ns.Print(string.format(L.DIAG_HEADER, ns.version, tostring(version), tostring(build), tostring(interface)))
  for _, check in ipairs(API_CHECKS) do
    ns.Print(check[1] .. ": " .. Status(check[2]() ~= nil))
  end
  for _, event in ipairs(EVENT_CHECKS) do
    ns.Print(string.format(L.DIAG_EVENT, event, Status(ns.IsEventValid(event))))
  end
  ns.Print(string.format(L.DIAG_AURA_CONTAINER, Status(ns.Containers:IsSupported())))
  ns.Print(string.format(L.DIAG_ALPHA_BOOLEAN, Status(ns.UnitButton.alphaFromBooleanWorks)))
  if ns.MissingBuffs then
    ns.Print(Diagnostics.AurasLine())
    ns.Print(Diagnostics.AuraReadsLine())
    local neverSecretLine = Diagnostics.NeverSecretBuffsLine()
    if neverSecretLine then
      ns.Print(neverSecretLine)
    end
  end
  ns.Print(Diagnostics.ThreatLine())
  if ns.NamePlateThreat then
    ns.Print(Diagnostics.PlatesLine())
    ns.Print(Diagnostics.PlateJoinLine())
    local levelLine = Diagnostics.PlateLevelLine()
    if levelLine then
      ns.Print(levelLine)
    end
  end
  local missing = Diagnostics.UnresolvedSpells(ns.Profiles.active)
  if #missing == 0 then
    ns.Print(L.DIAG_SPELLS_OK)
  else
    ns.Print(string.format(L.DIAG_SPELLS_MISSING, table.concat(missing, ", ")))
  end
  for _, header in ipairs(ns.Headers.list) do
    ns.Print(string.format(L.DIAG_HEADER_BUTTONS, header.healsilusKind, ns.Headers:CountButtons(header)))
  end
  ns.Print(string.format(L.DIAG_PROFILE, tostring(ns.Profiles.source), ns.CombatQueue:Count()))
  if ns.Styles then
    ns.Print(string.format(L.DIAG_STYLE, tostring(ns.Styles.activeName), tostring(ns.Styles.context)))
  end
  self:RunProviders()
  if #ns.Database.fixes > 0 then
    ns.Print(string.format(L.DIAG_FIXES, table.concat(ns.Database.fixes, ", ")))
  end
  if #self.errors == 0 then
    ns.Print(L.DIAG_NO_ERRORS)
    return
  end
  for position, entry in ipairs(self.errors) do
    ns.Print(string.format("%d. %s: %s", position, entry.context, entry.message))
  end
end
