local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadStyleData()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, {
    "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus_Healing/Core/BarLayouts.lua",
  })
  return addons.healing, environment, addons
end

describe("StyleData defaults and presets", function()
  it("describes layout, bar, text and auras in the default style", function()
    local ns = LoadStyleData()
    local style = ns.StyleData.DefaultStyle()
    assertEquals(style.layout, { width = 110, height = 34, spacing = 2, columns = 8, unitsPerColumn = 5, growth = "DOWN", sortBy = "GROUP" })
    assertEquals(style.bar.texture, "BLIZZARD")
    assertEquals(style.bar.criticalAt, 0.3)
    assertEquals(style.text.name, { size = 11, outline = "NONE", point = "TOPLEFT", x = 4, y = -3, widthPct = 1 })
    assertEquals(style.text.health.mode, "DEFICIT")
    assertEquals(style.auras.dispelMode, "RING")
    assertEquals(style.auras.dispelColors.Curse, { r = 0.6, g = 0, b = 1 })
  end)

  it("gives styles saved before role icons and aggro dots the new defaults", function()
    local ns = LoadStyleData()
    local saved = ns.StyleData.DefaultStyle()
    saved.role = nil
    saved.aggro = nil
    saved.auras.hots.position = "BELOW"
    assertTrue(ns.StyleData.ValidateStyle(saved))
    local normalized = ns.StyleData.NormalizeStyle(saved, {})
    assertEquals(normalized.role, { show = false, showDamager = true, size = 12, point = "LEFT", x = 3, y = 0 })
    assertEquals(normalized.aggro, { border = true, dots = true, blink = false, size = 8, point = "RIGHT", x = -3, y = 0 })
    assertEquals(normalized.auras.hots.position, "BELOW")
    saved.auras.hots.position = "SOMEWHERE"
    assertFalse(ns.StyleData.ValidateStyle(saved))
  end)

  it("ships four presets that all pass strict validation", function()
    local ns = LoadStyleData()
    local names = {}
    for _, preset in ipairs(ns.StyleData.PRESETS) do
      names[#names + 1] = preset.name
      assertTrue(ns.StyleData.ValidateStyle(preset.build()), preset.name)
    end
    assertEquals(names, { "Healsilus", "Compact raid", "Large party", "Classic" })
  end)

  it("gives Healsilus the healer layout and Compact raid the raid layout", function()
    local ns = LoadStyleData()
    local healsilus = ns.StyleData.PRESETS[1].build()
    assertEquals({ healsilus.layout.width, healsilus.layout.height, healsilus.layout.spacing }, { 140, 52, 4 })
    assertEquals(healsilus.text.name.widthPct, 0.73)
    assertEquals(healsilus.role.show, true)
    assertEquals(healsilus.auras.buffs, { position = "BOTTOMRIGHT", x = -46, y = 0, iconSize = 13, grow = "LEFT" })
    assertEquals(healsilus.bar, ns.StyleData.DefaultStyle().bar)
    local compact = ns.StyleData.PRESETS[2].build()
    assertEquals({ compact.layout.width, compact.layout.height, compact.layout.spacing }, { 90, 36, 4 })
    assertEquals(compact.text.health.mode, "NONE")
    assertEquals(compact.bar.texture, "RAID")
    assertEquals(compact.layout.columns, 8)
    -- Las medidas de serie no se comparten: cambiar un estilo no cambia el siguiente que se cree.
    healsilus.auras.hots.iconSize = 30
    assertEquals(ns.StyleData.HealsilusStyle().auras.hots.iconSize, 14)
    assertEquals(ns.StyleData.LAYOUT_SHAPES.healer.style.auras.hots.iconSize, 14)
  end)

  it("recreates a deleted Healsilus style with the healer layout", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, {
      "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
      "Arsilus_Healing/Core/Styles.lua", "Arsilus_Healing/Core/BarLayouts.lua",
    })
    local ns = addons.healing
    SavedData.StartHealing(environment, addons)
    ns.Database.db.styles["Healsilus"] = nil
    local style = ns.Styles:Resolve({ styleRules = {} }, "solo")
    assertEquals(style.layout.width, 140)
  end)
end)

describe("StyleData normalization and validation", function()
  it("fills missing parts, clamps values and drops unknown keys", function()
    local ns = LoadStyleData()
    local fixes = {}
    local style = ns.StyleData.NormalizeStyle({
      layout = { width = 9000, shape = "round" },
      text = { name = { size = 99, point = "NOWHERE" } },
      auras = { dispelColors = { Bleed = { r = 1, g = 0, b = 0 } } },
    }, fixes)
    assertEquals(style.layout.width, 300)
    assertEquals(style.layout.shape, nil)
    assertEquals(style.text.name.size, 24)
    assertEquals(style.text.name.point, "TOPLEFT")
    assertEquals(style.auras.dispelColors.Bleed, nil)
    assertEquals(style.bar, ns.StyleData.DefaultStyle().bar)
    table.sort(fixes)
    assertEquals(fixes, {
      "style.auras.dispelColors.Bleed", "style.layout.shape", "style.layout.width", "style.text.name.point", "style.text.name.size",
    })
  end)

  it("keeps the health thresholds in order", function()
    local ns = LoadStyleData()
    local style = ns.StyleData.NormalizeStyle({ bar = { criticalAt = 0.7, injuredAt = 0.4 } }, {})
    assertTrue(style.bar.injuredAt > style.bar.criticalAt)
  end)

  it("rejects unknown fields, wrong types and bad values and names them", function()
    local ns = LoadStyleData()
    local cases = {
      { { layout = { width = "wide" } }, "style.layout.width" },
      { { layout = { growth = "UP" } }, "style.layout.growth" },
      { { text = { name = { outline = "GLOW" } } }, "style.text.name.outline" },
      { { auras = { dispelColors = { Bleed = { r = 1, g = 0, b = 0 } } } }, "style.auras.dispelColors.Bleed" },
      { { bar = { background = { r = 1, g = 1, b = 1, a = 3 } } }, "style.bar.background.a" },
      { { sounds = {} }, "style.sounds" },
      { "nope", "style" },
    }
    for _, case in ipairs(cases) do
      local valid, field = ns.StyleData.ValidateStyle(case[1])
      assertFalse(valid, case[2])
      assertEquals(field, case[2])
    end
    assertTrue(ns.StyleData.ValidateStyle({ bar = { texture = "Some LibSharedMedia texture" } }))
  end)

  it("accepts sensible style names only", function()
    local ns = LoadStyleData()
    assertTrue(ns.StyleData.IsValidName("Raid 40"))
    assertFalse(ns.StyleData.IsValidName(""))
    assertFalse(ns.StyleData.IsValidName("   "))
    assertFalse(ns.StyleData.IsValidName(string.rep("x", 41)))
    -- El límite es de letras, no de bytes: 40 letras cirílicas (80 bytes) valen y 41 no.
    assertTrue(ns.StyleData.IsValidName(string.rep("Ж", 40)))
    assertFalse(ns.StyleData.IsValidName(string.rep("Ж", 41)))
    assertFalse(ns.StyleData.IsValidName(7))
  end)
end)

describe("Database version 2", function()
  it("starts new saved data with the four presets and default style rules", function()
    local ns, environment, addons = LoadStyleData()
    local db = SavedData.StartHealing(environment, addons)
    assertEquals(environment.ArsilusDB.sectionVersions.healing, 1)
    assertTrue(db.styles["Healsilus"] ~= nil and db.styles["Compact raid"] ~= nil)
    assertTrue(db.styles["Large party"] ~= nil and db.styles["Classic"] ~= nil)
    assertEquals(ns.Database.DefaultProfile().styleRules, {
      solo = "Healsilus", party = "Healsilus", raid10 = "Healsilus", raid20 = "Healsilus", raid40 = "Healsilus",
    })
  end)

  it("does not reinstall presets the user deleted", function()
    local ns, environment, addons = LoadStyleData()
    SavedData.StartHealing(environment, addons)
    ns.Database.db.styles["Classic"] = nil
    local db = SavedData.StartHealing(environment, addons, { arsilus = environment.ArsilusDB })
    assertEquals(db.styles["Classic"], nil)
  end)

  it("moves version 1 appearance into styles, sharing identical ones", function()
    local _, environment, addons = LoadStyleData()
    local db = SavedData.StartHealing(environment, addons, { healsilus = {
      version = 1,
      classProfiles = {
        DRUID = {
          frames = { width = 90, texture = "RAID", healthText = "PERCENT", showTanks = false, outOfRangeAlpha = 0.5 },
          auras = { iconSize = 18, hotsMax = 3, dispelColors = { Curse = { r = 1, g = 0, b = 0 } } },
        },
      },
      characters = {
        ["Arsilus-Bah"] = {
          class = "DRUID",
          own = {
            frames = { width = 90, texture = "RAID", healthText = "PERCENT", outOfRangeAlpha = 0.5 },
            auras = { iconSize = 18, dispelColors = { Curse = { r = 1, g = 0, b = 0 } } },
          },
          specs = { [2] = { frames = { width = 70 } } },
        },
      },
    } })
    assertEquals(environment.ArsilusDB.sectionVersions.healing, 1)
    local migrated = db.styles["My style"]
    assertEquals(migrated.layout.width, 90)
    assertEquals(migrated.bar.texture, "RAID")
    assertEquals(migrated.bar.outOfRangeAlpha, 0.5)
    assertEquals(migrated.text.health.mode, "PERCENT")
    assertEquals(migrated.auras.hots.iconSize, 18)
    assertEquals(migrated.auras.debuffs.iconSize, 18)
    assertEquals(migrated.auras.dispelColors.Curse, { r = 1, g = 0, b = 0 })
    assertEquals(db.styles["My style 2"].layout.width, 70)
    local stored = environment.ArsilusDB
    local druid = stored.classProfiles.DRUID.healing
    assertEquals(druid.styleRules.raid40, "My style")
    assertEquals(druid.frames.width, nil)
    assertEquals(druid.frames.showTanks, false)
    assertEquals(druid.auras.hotsMax, 3)
    assertEquals(druid.auras.iconSize, nil)
    assertEquals(stored.characters["Arsilus-Bah"].own.healing.styleRules.solo, "My style")
    assertEquals(stored.characters["Arsilus-Bah"].specs[2].healing.styleRules.party, "My style 2")
  end)

  it("rejects imported profiles with unknown style contexts", function()
    local ns = LoadStyleData()
    local valid, field = ns.Database.ValidateProfile({ styleRules = { arena = "Healsilus" } })
    assertFalse(valid)
    assertEquals(field, "styleRules.arena")
  end)
end)

describe("Database version 7", function()
  local function SavedVersion6(ns)
    local healsilus = ns.StyleData.DefaultStyle()
    healsilus.bar.texture, healsilus.bar.colorMode = "RAID", "HEALTH"
    healsilus.role = nil
    local compact = ns.StyleData.DefaultStyle()
    compact.layout.width, compact.layout.columns = 72, 5
    local mine = ns.StyleData.DefaultStyle()
    mine.layout.width = 200
    return {
      version = 6,
      styles = { ["Healsilus"] = healsilus, ["Compact raid"] = compact, Mine = mine },
      classProfiles = {
        DRUID = {
          auras = { hotsMax = 4 },
          styleRules = { solo = "Healsilus", party = "Mine", raid10 = "Healsilus", raid20 = "Healsilus", raid40 = "Compact raid" },
        },
        PRIEST = { auras = { hotsMax = 6 }, styleRules = { raid20 = "Mine" } },
      },
    }
  end

  it("puts the healer and raid layouts on the saved preset styles and keeps their look", function()
    local ns, environment, addons = LoadStyleData()
    local db = SavedData.StartHealing(environment, addons, { healsilus = SavedVersion6(ns) })
    assertEquals(environment.ArsilusDB.sectionVersions.healing, 1)
    local healsilus, compact = db.styles["Healsilus"], db.styles["Compact raid"]
    assertEquals({ healsilus.layout.width, healsilus.layout.height }, { 140, 52 })
    assertEquals(healsilus.role.show, true)
    assertEquals({ healsilus.bar.texture, healsilus.bar.colorMode }, { "RAID", "HEALTH" })
    assertEquals({ compact.layout.width, compact.layout.height, compact.layout.columns }, { 90, 36, 5 })
    assertEquals(db.styles.Mine.layout.width, 200)
    assertEquals(addons.core.Database.fixes, {})
  end)

  it("reports once in /ars diag what it had to repair in a preset style", function()
    local ns, environment, addons = LoadStyleData()
    local saved = SavedVersion6(ns)
    saved.styles["Healsilus"].text.name.outline = "GLOW"
    local db = SavedData.StartHealing(environment, addons, { healsilus = saved })
    assertEquals(db.styles["Healsilus"].text.name.outline, "NONE")
    assertEquals(addons.core.Database.fixes, { "style.text.name.outline" })
  end)

  it("moves 20-player raids to Compact raid and shows three HoTs, unless the user chose otherwise", function()
    local ns, environment, addons = LoadStyleData()
    SavedData.StartHealing(environment, addons, { healsilus = SavedVersion6(ns) })
    local classProfiles = environment.ArsilusDB.classProfiles
    local druid, priest = classProfiles.DRUID.healing, classProfiles.PRIEST.healing
    assertEquals(druid.styleRules.raid20, "Compact raid")
    assertEquals(druid.styleRules.party, "Mine")
    assertEquals(druid.auras.hotsMax, 3)
    assertEquals(priest.styleRules.raid20, "Mine")
    assertEquals(priest.auras.hotsMax, 6)
  end)

  it("leaves 20-player raids alone when the Compact raid style was deleted", function()
    local ns, environment, addons = LoadStyleData()
    local saved = SavedVersion6(ns)
    saved.styles["Compact raid"] = nil
    SavedData.StartHealing(environment, addons, { healsilus = saved })
    assertEquals(environment.ArsilusDB.classProfiles.DRUID.healing.styleRules.raid20, "Healsilus")
  end)
end)

describe("Text positions", function()
  it("keeps texts off the edges and exactly on the centered axis", function()
    local ns = LoadStyleData()
    assertEquals({ ns.StyleData.DefaultOffset("TOPLEFT") }, { 4, -3 })
    assertEquals({ ns.StyleData.DefaultOffset("CENTER") }, { 0, 0 })
    assertEquals({ ns.StyleData.DefaultOffset("TOP") }, { 0, -3 })
    assertEquals({ ns.StyleData.DefaultOffset("RIGHT") }, { -4, 0 })
    assertEquals({ ns.StyleData.DefaultOffset("BOTTOMRIGHT") }, { -4, 3 })
  end)

  it("re-centers texts left off-center by version 4 when moved to the center", function()
    local ns, environment, addons = LoadStyleData()
    local style = ns.StyleData.DefaultStyle()
    style.text.name.point = "CENTER"
    style.text.status = { size = 10, outline = "NONE", point = "TOP", x = 15, y = -3 }
    local centered = ns.StyleData.DefaultStyle()
    centered.text.status = { size = 10, outline = "NONE", point = "CENTER", x = 4, y = -3 }
    local db = SavedData.StartHealing(environment, addons, {
      healsilus = { version = 4, styles = { Mine = style, Centered = centered } },
    })
    assertEquals(environment.ArsilusDB.sectionVersions.healing, 1)
    local name, status = db.styles.Mine.text.name, db.styles.Mine.text.status
    assertEquals({ name.x, name.y }, { 0, 0 })
    -- Un desplazamiento grande es una elección del usuario y se respeta; el eje de arriba no se toca.
    assertEquals({ status.x, status.y }, { 15, -3 })
    assertEquals({ db.styles.Mine.text.health.x, db.styles.Mine.text.health.y }, { 4, 3 })
    assertEquals({ db.styles.Centered.text.status.x, db.styles.Centered.text.status.y }, { 0, 0 })
  end)

  it("starts every style fully opaque at full health", function()
    local ns = LoadStyleData()
    assertEquals(ns.StyleData.DefaultStyle().bar.fullHealthAlpha, 1)
    local style = ns.StyleData.DefaultStyle()
    style.bar.fullHealthAlpha = 0
    ns.StyleData.NormalizeStyle(style, {})
    assertEquals(style.bar.fullHealthAlpha, 0.05)
  end)
end)

describe("Aura groups", function()
  it("turns the old corner and shared icon size into one group per kind", function()
    local ns, environment, addons = LoadStyleData()
    local style = ns.StyleData.DefaultStyle()
    style.auras.hots, style.auras.debuffs, style.auras.buffs = nil, nil, nil
    style.auras.hotsPoint, style.auras.debuffsPoint, style.auras.iconSize = "BELOW", "TOPLEFT", 18
    local db = SavedData.StartHealing(environment, addons, { healsilus = { version = 5, styles = { Old = style } } })
    local auras = db.styles.Old.auras
    assertEquals(auras.hots, { position = "BELOW", x = 0, y = 0, iconSize = 18, grow = "RIGHT" })
    assertEquals(auras.debuffs, { position = "TOPLEFT", x = 0, y = 0, iconSize = 18, grow = "RIGHT" })
    assertEquals(auras.buffs, ns.StyleData.AuraGroup("TOPLEFT", 10))
    assertEquals({ auras.hotsPoint, auras.debuffsPoint, auras.iconSize }, {})
  end)

  it("accepts styles exported before version 6", function()
    local ns = LoadStyleData()
    local style = ns.StyleData.DefaultStyle()
    style.auras.hots, style.auras.debuffs = nil, nil
    style.auras.hotsPoint, style.auras.iconSize = "TOPRIGHT", 12
    ns.StyleData.UpgradeAuras(style)
    assertTrue(ns.StyleData.ValidateStyle(style))
    assertEquals({ style.auras.hots.position, style.auras.hots.grow, style.auras.hots.iconSize }, { "TOPRIGHT", "LEFT", 12 })
  end)
end)
