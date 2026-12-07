-- Líneas de la curación en /ars diag: contenedores de auras, alpha por booleano, lectura de auras y de amenaza,
-- hechizos sin resolver, botones de cada cabecera y estilo activo.
local _, ns = ...
local L = ns.L

local HealingDiagnostics = {}
ns.HealingDiagnostics = HealingDiagnostics

-- IDs usados por el perfil (y por el perfil de serie del druida y la resurrección de tu clase) que el
-- cliente no reconoce.
function HealingDiagnostics.UnresolvedSpells(profile)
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
function HealingDiagnostics.AurasLine()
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
function HealingDiagnostics.AuraReadsLine()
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
function HealingDiagnostics.NeverSecretBuffsLine()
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
function HealingDiagnostics.ThreatLine()
  local readable = not (C_Secrets and C_Secrets.ShouldUnitThreatStateBeSecret
    and C_Secrets.ShouldUnitThreatStateBeSecret("player") == true)
  return string.format(L.DIAG_THREAT, readable and L.DIAG_YES or L.DIAG_NO)
end

-- Sin perfil de curación (su apartado no se pudo preparar en esta sesión: lo dice la línea del módulo) no hay
-- hechizos que comprobar; el resto de líneas sale igual.
function HealingDiagnostics.Lines()
  local Status = ns.Diagnostics.Status
  local lines = {
    string.format(L.DIAG_AURA_CONTAINER, Status(ns.Containers:IsSupported())),
    string.format(L.DIAG_ALPHA_BOOLEAN, Status(ns.UnitButton.alphaFromBooleanWorks)),
  }
  if ns.MissingBuffs then
    lines[#lines + 1] = HealingDiagnostics.AurasLine()
    lines[#lines + 1] = HealingDiagnostics.AuraReadsLine()
    local neverSecretLine = HealingDiagnostics.NeverSecretBuffsLine()
    if neverSecretLine then
      lines[#lines + 1] = neverSecretLine
    end
  end
  lines[#lines + 1] = HealingDiagnostics.ThreatLine()
  if ns.Profiles.active then
    local missing = HealingDiagnostics.UnresolvedSpells(ns.Profiles.active)
    if #missing == 0 then
      lines[#lines + 1] = L.DIAG_SPELLS_OK
    else
      lines[#lines + 1] = string.format(L.DIAG_SPELLS_MISSING, table.concat(missing, ", "))
    end
  end
  for _, header in ipairs(ns.Headers.list) do
    lines[#lines + 1] = string.format(L.DIAG_HEADER_BUTTONS, header.healsilusKind, ns.Headers:CountButtons(header))
  end
  if ns.Styles then
    lines[#lines + 1] = string.format(L.DIAG_STYLE, tostring(ns.Styles.activeName), tostring(ns.Styles.context))
  end
  return lines
end

ns.Diagnostics.AddLines("healing", HealingDiagnostics.Lines)
