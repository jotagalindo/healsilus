-- /ars diag: qué APIs existen en este cliente, el estado de cada módulo y del traspaso, las líneas de cada
-- módulo (Diagnostics.AddLines), los datos corregidos y los errores guardados.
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
  -- La misma que usa Profiles.ActiveSpecGroup.
  { "C_SpecializationInfo.GetActiveSpecGroup", function() return ns.Profiles.SpecGroupFunction() end },
  { "MenuUtil.CreateContextMenu", function() return MenuUtil and MenuUtil.CreateContextMenu end },
  { "Settings.RegisterCanvasLayoutCategory", function() return Settings and Settings.RegisterCanvasLayoutCategory end },
  { "C_EventUtils.IsEventValid", function() return C_EventUtils and C_EventUtils.IsEventValid end },
  { "RegisterStateDriver", function() return RegisterStateDriver end },
}

local EVENT_CHECKS = {
  "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "UNIT_IN_RANGE_UPDATE",
  "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_THREAT_SITUATION_UPDATE",
}

-- La palabra de "existe" o "falta" de todas las líneas (también las de los módulos).
function Diagnostics.Status(present)
  return present and L.DIAG_OK or L.DIAG_MISSING
end

-- Línea de un módulo cargado: encendido o apagado en este personaje. Si su apartado de los perfiles no se pudo
-- preparar en esta sesión (Database.failed; no Database.IsReady, porque Bolsas no tiene apartado), dice que no
-- funciona en esta sesión: el módulo se queda apagado hasta la próxima y el error sale al final de /ars diag. Si
-- su último cambio se guardó pero falló al aplicarse (Modules.notApplied), lo añade. forTooltip: textos cortos que
-- remiten a /ars diag (tooltip del minimapa) en vez de a los errores de debajo. Devuelve la línea y si el módulo
-- funciona ahora (encendido, preparado y con su último cambio aplicado).
function Diagnostics.ModuleLine(key, forTooltip)
  local enabled, failed, notApplied = ns.Modules.IsEnabled(key), ns.Database.failed[key], ns.Modules.notApplied[key]
  local state = enabled and L.MODULE_ON or L.MODULE_OFF
  local template = L.DIAG_MODULE
  if failed then
    template = forTooltip and L.MINIMAP_MODULE_NOT_RUNNING or L.DIAG_MODULE_NOT_RUNNING
  end
  local line = string.format(template, ns.Modules.Label(key), state)
  if notApplied then
    line = line .. " · " .. (forTooltip and L.MINIMAP_MODULE_NOT_APPLIED or L.DIAG_MODULE_NOT_APPLIED)
  end
  return line, enabled and not failed and not notApplied
end

-- Una línea por módulo cargado (ModuleLine) y, aparte, una por cada apartado que falló sin módulo registrado con
-- su clave.
function Diagnostics.ModuleLines()
  local lines, failed = {}, ns.Database.failed
  for _, key in ipairs(ns.Modules.KeyList()) do
    lines[#lines + 1] = Diagnostics.ModuleLine(key)
  end
  for _, name in ipairs(ns.Database.sectionOrder) do
    if failed[name] and not ns.Modules.registered[name] then
      lines[#lines + 1] = string.format(L.DIAG_SECTION_FAILED, name)
    end
  end
  return lines
end

-- De dónde se trajo la configuración y qué módulos ya trajeron su parte; nil si no hubo traspaso o si ArsilusDB
-- no llegó a cargarse (Database:Initialize falló: /ars diag sigue hasta los errores).
function Diagnostics.HandoverLine()
  local db = ns.Database.db
  if not db or not db.migratedFrom then
    return nil
  end
  local imported = {}
  for name in pairs(db.legacyImported) do
    imported[#imported + 1] = name
  end
  table.sort(imported)
  local done = #imported > 0 and table.concat(imported, ", ") or L.DIAG_NONE
  return string.format(L.DIAG_HANDOVER, db.migratedFrom, done)
end

-- Líneas de los módulos (Curación, Tanque, Bolsas): { key = clave del módulo, lines = función que devuelve una
-- lista de textos }. Si una falla, se anota con la clave de su módulo ("Diagnostics:tank") y el resto de /ars diag
-- sigue.
Diagnostics.providers = {}

function Diagnostics.AddLines(key, lines)
  Diagnostics.providers[#Diagnostics.providers + 1] = { key = key, lines = lines }
end

function Diagnostics:RunProviders()
  for _, provider in ipairs(self.providers) do
    local ok, lines = ns.Protect("Diagnostics:" .. tostring(provider.key), provider.lines)
    if ok and type(lines) == "table" then
      for _, line in ipairs(lines) do
        ns.Print(line)
      end
    end
  end
end

-- Funciona también sin ArsilusDB (si Database:Initialize falló): así se llega a la lista de errores.
function Diagnostics:Run()
  local version, build, _, interface = GetBuildInfo()
  ns.Print(string.format(L.DIAG_HEADER, ns.version, tostring(version), tostring(build), tostring(interface)))
  for _, check in ipairs(API_CHECKS) do
    ns.Print(check[1] .. ": " .. Diagnostics.Status(check[2]() ~= nil))
  end
  for _, event in ipairs(EVENT_CHECKS) do
    ns.Print(string.format(L.DIAG_EVENT, event, Diagnostics.Status(ns.IsEventValid(event))))
  end
  for _, line in ipairs(Diagnostics.ModuleLines()) do
    ns.Print(line)
  end
  local handoverLine = Diagnostics.HandoverLine()
  if handoverLine then
    ns.Print(handoverLine)
  end
  ns.Print(string.format(L.DIAG_PROFILE, tostring(ns.Profiles.source), ns.CombatQueue:Count()))
  self:RunProviders()
  -- Separadas con "; ": algunas correcciones son frases con comas (los avisos del traspaso de cada apartado).
  if #ns.Database.fixes > 0 then
    ns.Print(string.format(L.DIAG_FIXES, table.concat(ns.Database.fixes, "; ")))
  end
  if #self.errors == 0 then
    ns.Print(L.DIAG_NO_ERRORS)
    return
  end
  for position, entry in ipairs(self.errors) do
    ns.Print(string.format("%d. %s: %s", position, entry.context, entry.message))
  end
end
