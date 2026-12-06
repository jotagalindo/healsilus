-- Override de clics (como el SmartCast de HealBot, opcional), fuera de combate:
--  · resurrección: si la unidad está muerta, cualquier clic lanza tu hechizo de resurrección.
--  · dispel: si una barra tiene un debuff que puedes quitar, cualquier clic lanza el hechizo que lo quita.
--  · buff: si a una barra le falta uno de tus buffs vigilados, cualquier clic se lo pone.
-- Manda la resurrección, luego el dispel y luego el buff. En combate no se pueden leer auras ni cambiar
-- clics: al empezar el combate todos los clics vuelven a lo normal.
local _, ns = ...

local DispelOverride = { dirty = {}, flushScheduled = false }
ns.DispelOverride = DispelOverride

local FLUSH_DELAY = 0.3
local MAX_DEBUFFS = 40

-- Hechizo de resurrección de fuera de combate de cada clase (rango 1: se lanza el rango más alto
-- aprendido); vale el primero que conozcas. El druida usa Revivir (en Forever lo tiene: 437138, el de
-- HealBot para Forever, o 50769, el de las versiones modernas). **Nunca Renacer**: es la resurrección de
-- combate (reactivo y 30 min de espera) y no se gasta con cualquier clic; se lanza con su clic propio.
DispelOverride.RESURRECT_SPELLS = {
  PRIEST = { 2006 }, -- Resurrección
  PALADIN = { 7328 }, -- Redención
  SHAMAN = { 2008 }, -- Espíritu ancestral
  DRUID = { 437138, 50769 }, -- Revivir
}

-- Tu hechizo de resurrección de fuera de combate si lo has aprendido; nil si tu clase no tiene o aún no
-- lo conoces.
function DispelOverride.ResurrectSpell()
  local _, classToken = UnitClass("player")
  local spellIDs = classToken and DispelOverride.RESURRECT_SPELLS[classToken]
  for _, spellID in ipairs(spellIDs or {}) do
    if ns.Spells:IsKnown(spellID) then
      return (ns.Spells:CastString(spellID))
    end
  end
  return nil
end

function DispelOverride.CanRead()
  return ns.CanReadAuras() and C_UnitAuras.GetAuraDataByIndex ~= nil
end

-- Tipos de todos los debuffs de la unidad, como conjunto { Curse = true, ... }. Se leen todos ("HARMFUL")
-- en vez de fiarse del filtro "RAID", que en el cliente de Forever no siempre deja solo los que puedes
-- quitar: CureFor ya descarta los tipos para los que no conoces ningún hechizo.
-- nil si el cliente devuelve las auras como secretos: entonces no se sabe nada.
function DispelOverride.DebuffTypes(unit)
  local types = {}
  for position = 1, MAX_DEBUFFS do
    local aura = C_UnitAuras.GetAuraDataByIndex(unit, position, "HARMFUL")
    if ns.IsSecret(aura) then
      return nil
    end
    if not aura then
      break
    end
    local dispelName = aura.dispelName
    if dispelName and not ns.IsSecret(dispelName) then
      types[dispelName] = true
    end
  end
  return types
end

-- Hechizo para quitar el primer tipo presente (orden de la pestaña Debuffs): el asignado a ese tipo
-- o, si no hay clic para él, el primero que conoces. nil si no puedes quitar ninguno.
function DispelOverride.CureFor(types, bindings)
  local clicks = ns.Dispels.ClicksFor(bindings)
  for _, dispelType in ipairs(ns.Database.DISPEL_TYPES) do
    if types[dispelType] then
      local key = clicks[dispelType][1]
      local cure = key and ns.ClickCast.ResolveSpell(bindings[key])
      if not cure then
        local known = ns.Dispels.KnownSpellsFor(dispelType)[1]
        cure = known and (ns.Spells:CastString(known.spellID))
      end
      if cure then
        return cure
      end
    end
  end
  return nil
end

-- Buff que pone el override de buff: el primero que le falta a la barra (Auras/MissingBuffs.lua).
function DispelOverride.BuffFor(missing)
  return missing and missing[1] or nil
end

-- groupCastString: lo que lanzan los clics "Poner la versión de grupo" (solo con el override de buff).
local function Apply(button, castString, groupCastString)
  if castString ~= button.healsilusOverride or groupCastString ~= button.healsilusOverrideGroup then
    ns.ClickCast:SetDispelOverride(button, castString, groupCastString)
  end
end

function DispelOverride:Evaluate(button)
  local profile = ns.Profiles.active
  local clicks = profile and profile.clicks
  if not clicks or not (clicks.dispelOverride or clicks.buffOverride or clicks.resurrectOverride) or not button.unit then
    if button.healsilusOverride then
      ns.ClickCast:SetDispelOverride(button, nil)
    end
    return
  end
  if not DispelOverride.CanRead() then
    return
  end
  -- healsilusState lo pone UnitButton:ReadStatus solo con el estado legible ("DEAD", "OFFLINE" o nil).
  if clicks.resurrectOverride and button.healsilusState == "DEAD" then
    local resurrect = DispelOverride.ResurrectSpell()
    if resurrect then
      Apply(button, resurrect)
      return
    end
  end
  local castString
  if clicks.dispelOverride then
    local types = DispelOverride.DebuffTypes(button.unit)
    if not types then
      return
    end
    castString = DispelOverride.CureFor(types, profile.bindings)
  end
  local groupCastString
  if not castString and clicks.buffOverride then
    castString = DispelOverride.BuffFor(button.healsilusMissing)
    groupCastString = castString and ns.MissingBuffs.GroupSpellFor(button.healsilusMissing)
  end
  Apply(button, castString, groupCastString)
end

function DispelOverride:Flush()
  self.flushScheduled = false
  local dirty = self.dirty
  self.dirty = {}
  for button in pairs(dirty) do
    self:Evaluate(button)
  end
end

local function FlushDirty()
  DispelOverride:Flush()
end

function DispelOverride:MarkDirty(button)
  if not DispelOverride.CanRead() then
    return
  end
  self.dirty[button] = true
  if self.flushScheduled then
    return
  end
  self.flushScheduled = true
  C_Timer.After(FLUSH_DELAY, FlushDirty)
end

function DispelOverride:RefreshAll()
  if not ns.UnitButton then
    return
  end
  for button in pairs(ns.UnitButton.buttons) do
    self:Evaluate(button)
  end
end

-- PLAYER_REGEN_DISABLED llega justo antes del bloqueo de combate: aún se pueden devolver los clics.
function DispelOverride:RestoreAll()
  if not ns.UnitButton then
    return
  end
  for button in pairs(ns.UnitButton.buttons) do
    if button.healsilusOverride then
      ns.ClickCast:SetDispelOverride(button, nil)
    end
  end
end

ns.Events:Register("COMBAT_STARTED", function()
  DispelOverride:RestoreAll()
end)

local function RefreshAll()
  DispelOverride:RefreshAll()
end
ns.Events:Register("COMBAT_ENDED", RefreshAll)
ns.Events:Register("CLICKS_APPLIED", RefreshAll)
ns.Events:Register("SPELLBOOK_UPDATED", RefreshAll)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "clicks" or section == "bindings" then
    RefreshAll()
  end
end)
