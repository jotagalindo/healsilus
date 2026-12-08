local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, { "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua" }).healing
  return ns, environment
end

describe("Database.NormalizeProfile", function()
  it("fills an empty table with the complete default profile", function()
    local ns = LoadDatabase()
    local profile = ns.Database.NormalizeProfile({}, {})
    assertEquals(profile, ns.Database.DefaultProfile())
  end)

  it("replaces values of the wrong type and records the field", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({ frames = { showTanks = "yes" } }, fixes)
    assertEquals(profile.frames.showTanks, true)
    assertEquals(fixes, { "frames.showTanks" })
  end)

  it("clamps numbers to their range", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({ auras = { hotsMax = 50, debuffsMax = -2 } }, fixes)
    assertEquals(profile.auras.hotsMax, 8)
    assertEquals(profile.auras.debuffsMax, 0)
    table.sort(fixes)
    assertEquals(fixes, { "auras.debuffsMax", "auras.hotsMax" })
  end)

  it("never merges defaults into user-owned collections", function()
    local ns = LoadDatabase()
    local profile = ns.Database.NormalizeProfile({ auras = { hotSpellIDs = {} }, buffs = { watched = {} } }, {})
    assertEquals(profile.auras.hotSpellIDs, {})
    assertEquals(profile.buffs.watched, {})
  end)

  it("drops invalid bindings, hot entries and watched buffs but keeps valid ones", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      bindings = {
        ["1"] = { kind = "spell", spellID = 774 },
        ["shift-2"] = { kind = "macro", text = "/cast [@mouseover] Innervate" },
        ["meta-1"] = { kind = "target" },
        ["2"] = { kind = "spell", spellID = -3 },
        ["3"] = { kind = "spell", spellID = 774, extra = true },
      },
      auras = { hotSpellIDs = { [774] = true, [1.5] = true } },
      buffs = { watched = { { spellID = 1126, targets = "ALL" }, { spellID = 467, targets = "PETS" } } },
    }, fixes)
    assertEquals(profile.bindings, {
      ["1"] = { kind = "spell", spellID = 774 },
      ["shift-2"] = { kind = "macro", text = "/cast [@mouseover] Innervate" },
    })
    assertEquals(profile.auras.hotSpellIDs, { [774] = true })
    assertEquals(profile.buffs.watched, { { spellID = 1126, targets = "ALL" } })
    assertEquals(#fixes, 5)
  end)

  it("defaults buff warnings to coloring the bar, without an expiry warning", function()
    local ns = LoadDatabase()
    local buffs = ns.Database.DefaultProfile().buffs
    assertEquals(buffs.colorBar, true)
    assertEquals(buffs.barColor, { r = 0.94, g = 0.62, b = 0.15 })
    assertEquals(buffs.refreshBelow, 0)
    assertTrue(ns.Database.IsValidBinding({ kind = "buff" }))
    assertFalse(ns.Database.IsValidBinding({ kind = "buff", spellID = 1 }))
    local valid, field = ns.Database.ValidateProfile({ buffs = { barColor = { r = 2, g = 0, b = 0 } } })
    assertFalse(valid)
    assertEquals(field, "buffs.barColor")
  end)

  it("names the whole bar color when an imported one has an unknown or a wrong channel", function()
    local ns = LoadDatabase()
    for _, color in ipairs({ { r = 1, g = 1, b = 1, a = 1 }, { r = "x", g = 1, b = 1 } }) do
      assertEquals({ ns.Database.ValidateProfile({ buffs = { barColor = color } }) }, { false, "buffs.barColor" })
    end
  end)

  it("defaults click options to plain casting", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile().clicks, {
      targetOnClick = false, avoidBlueCursor = false, dispelOverride = true, buffOverride = true, resurrectOverride = true,
    })
    local valid, field = ns.Database.ValidateProfile({ clicks = { targetOnClick = "yes" } })
    assertFalse(valid)
    assertEquals(field, "clicks.targetOnClick")
  end)

  it("limits the style texts with the core text ranges", function()
    local ns = LoadDatabase()
    for key, range in pairs(ns.Core.Database.TEXT_RANGES) do
      assertTrue(ns.Database.RANGES[key] == range, key)
    end
  end)

  it("does not accept the nameplate-only position for aura icons", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.ENUMS.position.ABOVE_LEVEL, nil)
    assertTrue(ns.Database.ENUMS.position.OUTSIDE_LEFT)
    assertEquals(ns.Database.DefaultProfile().plates, nil)
  end)

  it("gives every dispel type a default color", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultDispelColors(), {
      Magic = { r = 0.2, g = 0.6, b = 1 },
      Curse = { r = 0.6, g = 0, b = 1 },
      Poison = { r = 0, g = 0.6, b = 0 },
      Disease = { r = 0.6, g = 0.4, b = 0 },
    })
  end)

  it("repairs dispel colors: clamps channels, restores broken types and drops unknown ones", function()
    local ns = LoadDatabase()
    local fixes = {}
    local style = ns.StyleData.NormalizeStyle({
      auras = { dispelColors = { Curse = { r = 2, g = 0, b = 1, a = 1 }, Magic = "red", Bleed = { r = 1, g = 0, b = 0 } } },
    }, fixes)
    assertEquals(style.auras.dispelColors.Curse, { r = 1, g = 0, b = 1 })
    assertEquals(style.auras.dispelColors.Magic, { r = 0.2, g = 0.6, b = 1 })
    assertEquals(style.auras.dispelColors.Bleed, nil)
    table.sort(fixes)
    assertEquals(fixes, {
      "style.auras.dispelColors.Bleed", "style.auras.dispelColors.Curse.a", "style.auras.dispelColors.Curse.r",
      "style.auras.dispelColors.Magic",
    })
  end)
end)

describe("Database.ValidateProfile", function()
  it("rejects unknown dispel types and malformed colors", function()
    local ns = LoadDatabase()
    local cases = {
      { { auras = { dispelColors = { Bleed = { r = 1, g = 1, b = 1 } } } }, "style.auras.dispelColors.Bleed" },
      { { auras = { dispelColors = { Curse = { r = 1, g = 1, b = 3 } } } }, "style.auras.dispelColors.Curse.b" },
    }
    for _, case in ipairs(cases) do
      local valid, field = ns.StyleData.ValidateStyle(case[1])
      assertFalse(valid, case[2])
      assertEquals(field, case[2])
    end
    assertTrue(ns.StyleData.ValidateStyle({ auras = { dispelColors = { Poison = { r = 0, g = 1, b = 0 } } } }))
  end)

  it("accepts the default profile and partial profiles", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile(ns.Database.DefaultProfile()))
    assertTrue(ns.Database.ValidateProfile({ frames = { showTanks = false } }))
  end)

  it("rejects unknown fields and names them", function()
    local ns = LoadDatabase()
    local valid, field = ns.Database.ValidateProfile({ frames = { colour = "red" } })
    assertFalse(valid)
    assertEquals(field, "frames.colour")
    valid, field = ns.Database.ValidateProfile({ scripts = {} })
    assertFalse(valid)
    assertEquals(field, "scripts")
  end)

  it("rejects wrong types, bad enums, bad bindings and bad buffs", function()
    local ns = LoadDatabase()
    local cases = {
      { { frames = { showTanks = "x" } }, "frames.showTanks" },
      { { frames = { width = 90 } }, "frames.width" },
      { { bindings = { ["1"] = { kind = "spell" } } }, "bindings.1" },
      { { bindings = { ["meta-1"] = { kind = "target" } } }, "bindings.meta-1" },
      { { auras = { hotSpellIDs = { [774] = "yes" } } }, "auras.hotSpellIDs" },
      { { buffs = { watched = { { spellID = 1126, targets = "PETS" } } } }, "buffs.watched.1" },
      { { plates = {} }, "plates" },
      { { frames = { healthOnPlates = true } }, "frames.healthOnPlates" },
      { "not a table", "profile" },
    }
    for _, case in ipairs(cases) do
      local valid, field = ns.Database.ValidateProfile(case[1])
      assertFalse(valid, "case " .. case[2])
      assertEquals(field, case[2])
    end
  end)
end)

local HEALING_FILES = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
  "Arsilus_Healing/Core/BarLayouts.lua",
}

local function StartHealing(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, HEALING_FILES)
  local db = SavedData.StartHealing(environment, addons, saved)
  return addons, environment, db
end

describe("Healing section", function()
  it("gives every class profile the druid defaults through the core", function()
    local addons = StartHealing()
    addons.core.Profiles:Initialize()
    local section = addons.healing.Profiles.active
    assertEquals(section.bindings["1"], { kind = "spell", spellID = 5185 })
    assertTrue(addons.core.Profiles.active.healing == section)
  end)

  it("gives the classes without their own defaults the default section", function()
    local addons = StartHealing()
    local Database = addons.healing.Database
    assertEquals(addons.core.Database.NewSection("healing", "PRIEST"), Database.NormalizeProfile(Database.DefaultProfile(), {}))
  end)

  it("normalizes its part of stored profiles and leaves the other sections alone", function()
    local _, environment = StartHealing({
      arsilus = {
        sectionVersions = { healing = 1 },
        classProfiles = { DRUID = { healing = { frames = { showTanks = false } }, tank = { kept = true } } },
        characters = { ["Arsilus-Bah"] = { class = "DRUID", own = { healing = { bindings = {} } }, specs = { [2] = {} } } },
      },
    })
    local stored = environment.ArsilusDB
    assertEquals(stored.classProfiles.DRUID.healing.frames.showTanks, false)
    assertEquals(stored.classProfiles.DRUID.healing.frames.showFocus, true)
    assertEquals(stored.classProfiles.DRUID.tank, { kept = true })
    assertEquals(stored.characters["Arsilus-Bah"].own.healing.frames.showTanks, true)
    assertEquals(stored.characters["Arsilus-Bah"].specs[2].healing.styleRules.solo, "Healsilus")
  end)

  it("keeps its account part: styles with the presets, layouts, frame positions and move mode", function()
    local addons, environment, db = StartHealing()
    assertTrue(db == environment.ArsilusDB.global.healing)
    assertTrue(addons.healing.Database.db == db)
    assertTrue(db.styles["Healsilus"] ~= nil)
    assertTrue(db.presetsInstalled)
    assertEquals(db.framePositions, {})
    assertEquals(db.barLayouts, {})
    assertEquals(db.moveMode, addons.healing.Database.DefaultMoveMode())
  end)

  it("repairs its account part and does not install the presets again", function()
    local _, _, db = StartHealing({
      arsilus = {
        sectionVersions = { healing = 1 },
        global = {
          healing = {
            framePositions = "left", moveMode = { grid = "yes", gridSize = 20, snapToGrid = false, fill = 7 },
            styles = { Mine = { bar = { outOfRangeAlpha = 0.4 } }, [""] = {}, Broken = 3 }, presetsInstalled = true,
            barLayouts = { Bad = { nothing = true } },
          },
        },
      },
    })
    assertEquals(db.framePositions, {})
    assertEquals(db.moveMode, { grid = true, gridSize = 32, snapToGrid = false, fill = 5 })
    assertEquals(db.styles.Mine.bar.outOfRangeAlpha, 0.4)
    assertEquals(db.styles.Healsilus, nil)
    assertEquals(db.styles[""], nil)
    assertEquals(db.styles.Broken, nil)
    assertEquals(db.barLayouts, {})
  end)

  it("brings the healing part of Healsilus profiles of version 2 with their old steps", function()
    local _, environment = StartHealing({
      healsilus = {
        version = 2,
        classProfiles = { DRUID = { clicks = { buffOverride = false, dispelOverride = false } } },
        characters = {
          ["Arsilus-Bah"] = { class = "DRUID", own = { clicks = { buffOverride = false } }, specs = { [1] = { clicks = {} } } },
        },
      },
    })
    local stored = environment.ArsilusDB
    assertEquals(stored.sectionVersions.healing, 1)
    assertTrue(stored.classProfiles.DRUID.healing.clicks.buffOverride)
    assertTrue(stored.classProfiles.DRUID.healing.clicks.dispelOverride)
    assertTrue(stored.characters["Arsilus-Bah"].own.healing.clicks.buffOverride)
    assertTrue(stored.characters["Arsilus-Bah"].specs[1].healing.clicks.buffOverride)
  end)

  it("turns the dispel click on in profiles saved by version 3", function()
    local _, environment = StartHealing({
      healsilus = { version = 3, classProfiles = { DRUID = { clicks = { dispelOverride = false, buffOverride = false } } } },
    })
    local clicks = environment.ArsilusDB.classProfiles.DRUID.healing.clicks
    assertTrue(clicks.dispelOverride)
    assertFalse(clicks.buffOverride)
  end)

  it("drops the nameplate checkboxes of version 7 from frames and keeps the rest", function()
    local addons, environment = StartHealing({
      healsilus = {
        version = 7,
        classProfiles = { DRUID = { frames = { showTanks = false, healthOnPlates = false, threatOnPlates = true } } },
      },
    })
    local healing = environment.ArsilusDB.classProfiles.DRUID.healing
    assertEquals(healing.frames.healthOnPlates, nil)
    assertEquals(healing.frames.threatOnPlates, nil)
    assertFalse(healing.frames.showTanks)
    assertEquals(healing.plates, nil)
    assertTrue(addons.healing.Database.ValidateProfile(healing))
  end)

  it("brings the account part of Healsilus: positions, move mode, styles and saved layouts", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, HEALING_FILES)
    local healing = addons.healing
    local mine = healing.StyleData.DefaultStyle()
    mine.layout.width = 200
    -- El usuario borró "Compact raid": con los estilos de serie ya instalados, no vuelve.
    local db = SavedData.StartHealing(environment, addons, {
      healsilus = {
        version = 8, framePositions = { party = { "BOTTOMLEFT", 10, 20 } },
        moveMode = { grid = false, gridSize = 16, snapToGrid = false, fill = 10 },
        styles = { Healsilus = healing.StyleData.HealsilusStyle(), Mine = mine }, presetsInstalled = true,
        barLayouts = { Raid = healing.BarLayouts.Preset("raid") },
      },
    })
    assertEquals(db.framePositions.party, { "BOTTOMLEFT", 10, 20 })
    assertEquals(db.moveMode, { grid = false, gridSize = 16, snapToGrid = false, fill = 10 })
    assertEquals(db.styles.Mine.layout.width, 200)
    assertEquals(db.styles["Compact raid"], nil)
    assertTrue(db.presetsInstalled)
    assertEquals(db.barLayouts.Raid, healing.BarLayouts.Preset("raid"))
  end)

  it("installs the presets when Healsilus never did", function()
    local _, _, db = StartHealing({ healsilus = { version = 8, styles = {} } })
    assertTrue(db.styles["Healsilus"] ~= nil and db.styles["Compact raid"] ~= nil)
  end)

  it("runs the old steps in order, refuses a missing one and leaves newer data alone", function()
    local addons = StartHealing()
    local Database = addons.healing.Database
    local steps = {}
    local sixth, seventh = Database.LEGACY_STEPS[6], Database.LEGACY_STEPS[7]
    Database.LEGACY_STEPS[6] = function(copy)
      steps[#steps + 1] = "6 to 7 from " .. copy.version
    end
    Database.LEGACY_STEPS[7] = function()
      steps[#steps + 1] = "7 to 8"
    end
    local old = { version = 6 }
    Database.UpgradeLegacy(old)
    Database.LEGACY_STEPS[6], Database.LEGACY_STEPS[7] = sixth, seventh
    assertEquals(steps, { "6 to 7 from 6", "7 to 8" })
    assertEquals(old.version, 8)
    local missing = { version = 0 }
    Harness.assertError(function()
      Database.UpgradeLegacy(missing)
    end, "no legacy step from version 0")
    local newer = { version = 9, frames = {} }
    Database.UpgradeLegacy(newer)
    assertEquals(newer, { version = 9, frames = {} })
    assertEquals(Database.fixes[#Database.fixes], "HealsilusDB version 9 is newer than this addon")
    local unversioned = { classProfiles = { DRUID = { clicks = { buffOverride = false } } } }
    Database.UpgradeLegacy(unversioned)
    assertFalse(unversioned.classProfiles.DRUID.clicks.buffOverride)
    assertEquals(unversioned.version, nil)
  end)

  it("visits the healing section of every stored profile", function()
    local addons, environment = StartHealing({
      arsilus = {
        classProfiles = { DRUID = {}, PRIEST = {} },
        characters = { ["Arsilus-Bah"] = { class = "DRUID", own = {}, specs = { [1] = {} } } },
      },
    })
    local seen = 0
    addons.healing.Database.EachStoredProfile(function(section)
      assertTrue(section.frames ~= nil)
      seen = seen + 1
    end)
    assertEquals(seen, 4)
    assertTrue(environment.ArsilusDB.classProfiles.PRIEST.healing ~= nil)
  end)
end)
