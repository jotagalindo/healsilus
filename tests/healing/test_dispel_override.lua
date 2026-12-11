local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua",
  "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus_Healing/Data/Dispels.lua", "Arsilus_Healing/Frames/ClickCast.lua",
  "Arsilus_Healing/Auras/MissingBuffs.lua", "Arsilus_Healing/Auras/DispelOverride.lua",
}

local function LoadOverride()
  local environment = Stubs.NewEnvironment({
    spells = {
      [5185] = { name = "Toque de sanación" },
      [2782] = { name = "Quitar maldición" },
      [2893] = { name = "Suprimir veneno" },
      [8946] = { name = "Curar envenenamiento" },
      [774] = { name = "Rejuvenecimiento" },
      [1126] = { name = "Marca de lo Salvaje" },
      [21849] = { name = "Don de lo Salvaje" },
      [20484] = { name = "Renacer" },
      [2006] = { name = "Resurrección" },
      [437138] = { name = "Revivir" },
    },
    spellbook = {
      { spellID = 5185, name = "Toque de sanación", subName = "" },
      { spellID = 2782, name = "Quitar maldición", subName = "" },
      { spellID = 8946, name = "Curar envenenamiento", subName = "" },
      { spellID = 20484, name = "Renacer", subName = "Rango 1" },
      { spellID = 2006, name = "Resurrección", subName = "Rango 1" },
      { spellID = 437138, name = "Revivir", subName = "" },
    },
  })
  local debuffs = { party1 = {} }
  local buffs = { party1 = {} }
  environment.C_UnitAuras = {
    -- Se piden todos los debuffs ("HARMFUL"): el addon decide cuáles puedes quitar. Los buffs ("HELPFUL") los recorre
    -- MissingBuffs: buffs[unidad][nombre] = true, en orden de nombre.
    GetAuraDataByIndex = function(unit, position, filter)
      if filter == "HELPFUL" then
        local names = {}
        for name in pairs(buffs[unit] or {}) do
          names[#names + 1] = name
        end
        table.sort(names)
        return names[position] and { name = names[position], expirationTime = 0 } or nil
      end
      assert(filter == "HARMFUL", "unexpected filter " .. tostring(filter))
      local dispelName = debuffs[unit] and debuffs[unit][position]
      return dispelName and { dispelName = dispelName } or nil
    end,
  }
  environment.UnitExists = function()
    return true
  end
  environment.UnitIsConnected = function()
    return true
  end
  environment.UnitIsDeadOrGhost = function()
    return false
  end
  environment.UnitGroupRolesAssigned = function()
    return "DAMAGER"
  end
  environment.UnitIsUnit = function(unit, other)
    return unit == other
  end
  local ns = Loader.LoadAddons(environment, FILES).healing
  ns.Spells:Scan()
  ns.Profiles = { active = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {}) }
  -- Los clics de buff y de dispel vienen activados de serie; cada prueba enciende el que necesita.
  ns.Profiles.active.clicks.buffOverride = false
  ns.Profiles.active.clicks.dispelOverride = false
  ns.Profiles.active.clicks.resurrectOverride = false
  ns.UnitButton = { buttons = {}, UpdateColor = function() end, ShowMissing = function(visual, shown, icon)
    visual.missingMark:SetShown(shown)
    visual.missingMark.icon = icon
  end }
  -- Contenedores de auras (Auras/Containers.lua, no cargado aquí): el cliente no los admite.
  ns.Containers = { IsSupported = function()
    return false
  end, ShowCover = function() end }
  ns.Headers = { list = {} }
  -- Solo vigila Marca de lo Salvaje (con Don de lo Salvaje como versión de grupo) para todos.
  ns.Profiles.active.buffs.watched = { { spellID = 1126, groupSpellID = 21849, targets = "ALL" } }
  ns.MissingBuffs:Resolve()
  return ns, environment, debuffs, buffs
end

local function FakeSecureButton(unit)
  local mark = { shown = false }
  function mark:SetShown(shown)
    self.shown = shown
  end
  local button = { unit = unit, attributes = {}, healsilus = { missingMark = mark } }
  function button:SetAttribute(name, value)
    self.attributes[name] = value
  end
  function button:GetAttribute(name)
    return self.attributes[name]
  end
  return button
end

describe("DispelOverride.CureFor", function()
  it("uses the spell assigned to the type, or the first known cure", function()
    local ns = LoadOverride()
    local bindings = ns.Profiles.active.bindings
    assertEquals(ns.DispelOverride.CureFor({ Curse = true }, bindings), "Quitar maldición")
    -- Veneno: el clic asignado es Suprimir veneno (no aprendido) con Curar envenenamiento de reserva.
    assertEquals(ns.DispelOverride.CureFor({ Poison = true }, bindings), "Curar envenenamiento")
    bindings["shift-2"] = nil
    assertEquals(ns.DispelOverride.CureFor({ Curse = true }, bindings), "Quitar maldición")
    assertNil(ns.DispelOverride.CureFor({ Magic = true }, bindings))
    assertNil(ns.DispelOverride.CureFor({}, bindings))
  end)
end)

describe("ClickCast dispel override", function()
  it("makes every click cast the cure and restores the normal clicks afterwards", function()
    local ns = LoadOverride()
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    assertEquals(button.attributes.spell1, "Toque de sanación")
    assertTrue(ns.ClickCast:SetDispelOverride(button, "Quitar maldición"))
    for _, prefix in ipairs(ns.BINDING_PREFIXES) do
      for _, mouseButton in ipairs(ns.MOUSE_BUTTONS) do
        assertEquals(button.attributes[prefix .. "type" .. mouseButton], "spell")
        assertEquals(button.attributes[prefix .. "spell" .. mouseButton], "Quitar maldición")
      end
    end
    assertTrue(ns.ClickCast:SetDispelOverride(button, nil))
    assertEquals(button.attributes.spell1, "Toque de sanación")
    assertEquals(button.attributes.type3, "target")
    assertNil(button.attributes["alt-spell4"])
    assertNil(button.healsilusOverride)
  end)

  it("uses the click options macro when targeting or the blue cursor option is on", function()
    local ns = LoadOverride()
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.Profiles.active.clicks.avoidBlueCursor = true
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.ClickCast:SetDispelOverride(button, "Quitar maldición")
    assertEquals(button.attributes.type1, "macro")
    assertEquals(button.attributes.macrotext1, "/cast [@mouseover] Quitar maldición\n/stopspelltarget")
  end)

  it("never touches clicks in combat", function()
    local ns, environment = LoadOverride()
    local button = FakeSecureButton("party1")
    ns.ClickCast:Apply(ns.Profiles.active)
    environment.__state.inCombat = true
    assertFalse(ns.ClickCast:SetDispelOverride(button, "Quitar maldición"))
    assertNil(button.attributes.spell1)
  end)
end)

describe("DispelOverride", function()
  it("does nothing unless the option is on", function()
    local ns, _, debuffs = LoadOverride()
    local button = FakeSecureButton("party1")
    ns.ClickCast:Apply(ns.Profiles.active)
    debuffs.party1 = { "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
  end)

  it("overrides the clicks of a bar while it has a debuff you can remove", function()
    local ns, _, debuffs = LoadOverride()
    ns.Profiles.active.clicks.dispelOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    debuffs.party1 = { "Magic", "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
    assertEquals(button.attributes.spell1, "Quitar maldición")
    debuffs.party1 = {}
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
  end)

  it("gives every bar its normal clicks back when combat starts", function()
    local ns, environment, debuffs = LoadOverride()
    ns.Profiles.active.clicks.dispelOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    debuffs.party1 = { "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.attributes.spell1, "Quitar maldición")
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
    environment.__state.inCombat = true
    debuffs.party1 = { "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
  end)
end)

describe("Buff override", function()
  it("makes every click cast the missing buff out of combat and gives the clicks back once it is on", function()
    local ns, _, _, buffs = LoadOverride()
    ns.Profiles.active.clicks.buffOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.healsilusMissing, { "Marca de lo Salvaje" })
    assertEquals(button.healsilusOverride, "Marca de lo Salvaje")
    assertEquals(button.attributes.spell1, "Marca de lo Salvaje")
    assertEquals(button.attributes["ctrl-spell2"], "Marca de lo Salvaje")
    buffs.party1 = { ["Don de lo Salvaje"] = true }
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.healsilusMissing, {})
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
  end)

  it("lets the 'group version' click cast the group buff while every other click casts the buff", function()
    local ns, _, _, buffs = LoadOverride()
    ns.Profiles.active.clicks.buffOverride = true
    ns.Profiles.active.bindings["shift-1"] = { kind = "buffGroup" }
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.attributes.spell1, "Marca de lo Salvaje")
    assertEquals(button.attributes["shift-spell1"], "Don de lo Salvaje")
    assertEquals(button.attributes["ctrl-spell1"], "Marca de lo Salvaje")
    assertEquals(button.healsilusOverrideGroup, "Don de lo Salvaje")
    buffs.party1 = { ["Marca de lo Salvaje"] = true }
    ns.MissingBuffs:Evaluate(button)
    assertNil(button.healsilusOverride)
    assertNil(button.healsilusOverrideGroup)
    assertEquals(button.attributes["shift-type1"], "macro")
  end)

  it("is on by default in new profiles", function()
    local ns = LoadOverride()
    assertTrue(ns.Database.DefaultProfile().clicks.buffOverride)
    assertTrue(ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {}).clicks.buffOverride)
    assertTrue(ns.Database.DefaultProfile().clicks.dispelOverride)
    assertTrue(ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {}).clicks.dispelOverride)
  end)

  it("cures poison with a plain click while the druid profile is fresh", function()
    local ns, _, debuffs = LoadOverride()
    ns.Profiles.active = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {})
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    debuffs.party1 = { "Magic", "Poison" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.attributes.spell1, "Curar envenenamiento")
    assertEquals(button.attributes["shift-spell3"], "Curar envenenamiento")
  end)

  it("does nothing while the option is off", function()
    local ns = LoadOverride()
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.healsilusMissing, { "Marca de lo Salvaje" })
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
  end)

  it("lets the dispel win when the bar also has a debuff you can remove", function()
    local ns, _, debuffs = LoadOverride()
    ns.Profiles.active.clicks.buffOverride = true
    ns.Profiles.active.clicks.dispelOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    debuffs.party1 = { "Curse" }
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
    debuffs.party1 = {}
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Marca de lo Salvaje")
  end)

  it("restores the normal clicks when combat starts and never casts buffs in combat", function()
    local ns, environment = LoadOverride()
    ns.Profiles.active.clicks.buffOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.attributes.spell1, "Marca de lo Salvaje")
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
  end)

  it("works on a client build with secret restrictions while auras are readable", function()
    local ns, environment = LoadOverride()
    environment.C_Secrets = {
      HasSecretRestrictions = function()
        return true
      end,
      ShouldAurasBeSecret = function()
        return false
      end,
    }
    ns.Profiles.active.clicks.buffOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    ns.MissingBuffs:Evaluate(button)
    assertEquals(button.healsilusOverride, "Marca de lo Salvaje")
  end)
end)

describe("Resurrect override", function()
  -- Las pruebas de resucitar van con un sacerdote: el druida no tiene resurrección fuera de combate.
  local function AsPriest(environment)
    environment.__state.classToken = "PRIEST"
  end

  local function DeadButton(ns)
    local button = FakeSecureButton("party1")
    button.healsilusState = "DEAD"
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    return button
  end

  it("makes every click on a dead bar cast your resurrection out of combat", function()
    local ns, environment = LoadOverride()
    AsPriest(environment)
    ns.Profiles.active.clicks.resurrectOverride = true
    local button = DeadButton(ns)
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Resurrección")
    assertEquals(button.attributes.spell1, "Resurrección")
    assertEquals(button.attributes["alt-ctrl-shift-spell5"], "Resurrección")
    button.healsilusState = nil
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
  end)

  -- Renacer es la resurrección de combate del druida (reactivo y 30 min de espera): nunca con cualquier
  -- clic. Fuera de combate, el druida resucita con Revivir; si no lo conoce, sus clics no cambian.
  it("makes a druid revive with Revive and never with Rebirth", function()
    local ns = LoadOverride()
    ns.Profiles.active.clicks.resurrectOverride = true
    local button = DeadButton(ns)
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Revivir")
    assertEquals(button.attributes.spell1, "Revivir")
  end)

  it("leaves a druid's clicks alone when Revive is not known, without falling back to Rebirth", function()
    local ns, _, debuffs = LoadOverride()
    ns.Spells.byName["Revivir"] = nil
    local clicks = ns.Profiles.active.clicks
    clicks.resurrectOverride, clicks.dispelOverride = true, true
    local button = DeadButton(ns)
    assertNil(ns.DispelOverride.ResurrectSpell())
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
    debuffs.party1 = { "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
  end)

  it("wins over the dispel and the missing buff", function()
    local ns, environment, debuffs = LoadOverride()
    AsPriest(environment)
    local clicks = ns.Profiles.active.clicks
    clicks.resurrectOverride, clicks.dispelOverride, clicks.buffOverride = true, true, true
    local button = DeadButton(ns)
    debuffs.party1 = { "Curse" }
    button.healsilusMissing = { "Marca de lo Salvaje" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Resurrección")
  end)

  it("keeps the other overrides when you know no resurrection or the option is off", function()
    local ns, environment, debuffs = LoadOverride()
    local clicks = ns.Profiles.active.clicks
    clicks.dispelOverride = true
    local button = DeadButton(ns)
    debuffs.party1 = { "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
    clicks.resurrectOverride = true
    environment.__state.classToken = "WARRIOR"
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
    assertNil(ns.DispelOverride.ResurrectSpell())
  end)

  it("needs the resurrection in your spellbook", function()
    local ns, environment = LoadOverride()
    AsPriest(environment)
    ns.Spells.byName["Resurrección"] = nil
    assertNil(ns.DispelOverride.ResurrectSpell())
    ns.Profiles.active.clicks.resurrectOverride = true
    local button = DeadButton(ns)
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
  end)

  it("never changes clicks in combat", function()
    local ns, environment = LoadOverride()
    local button = DeadButton(ns)
    environment.__state.inCombat = true
    ns.Profiles.active.clicks.resurrectOverride = true
    ns.DispelOverride:Evaluate(button)
    assertNil(button.healsilusOverride)
    assertEquals(button.attributes.spell1, "Toque de sanación")
  end)

  it("is on by default", function()
    local ns = LoadOverride()
    assertTrue(ns.Database.DefaultProfile().clicks.resurrectOverride)
    assertTrue(ns.Database.NormalizeProfile({ clicks = { dispelOverride = false } }, {}).clicks.resurrectOverride)
  end)
end)

describe("DispelOverride with secret auras", function()
  it("keeps the current clicks when the debuff list comes back secret", function()
    local ns, environment, debuffs = LoadOverride()
    ns.Profiles.active.clicks.dispelOverride = true
    local button = FakeSecureButton("party1")
    ns.UnitButton.buttons[button] = true
    ns.ClickCast:Apply(ns.Profiles.active)
    debuffs.party1 = { "Curse" }
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
    environment.C_UnitAuras.GetAuraDataByIndex = function()
      return Stubs.MakeSecret()
    end
    assertNil(ns.DispelOverride.DebuffTypes("party1"))
    ns.DispelOverride:Evaluate(button)
    assertEquals(button.healsilusOverride, "Quitar maldición")
  end)

  it("stops reading auras while the client says they are secret", function()
    local ns, environment = LoadOverride()
    assertTrue(ns.DispelOverride.CanRead())
    environment.C_Secrets = {
      ShouldAurasBeSecret = function()
        return true
      end,
    }
    assertFalse(ns.DispelOverride.CanRead())
  end)
end)
