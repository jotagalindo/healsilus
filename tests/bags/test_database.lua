local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Database.lua",
  })
  return ns, world
end

describe("Bags database", function()
  it("fills a new database with the defaults", function()
    local ns = Load()
    assertEquals(ns.Database.Normalize(nil), {
      version = 1,
      settings = { replaceBlizzard = true, columns = 10, itemSize = 36, tooltipCounts = true },
      overrides = {}, characters = {}, positions = {},
    })
  end)

  it("keeps valid settings and clamps the numbers to their limits", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      settings = { replaceBlizzard = false, columns = 50, itemSize = 10, tooltipCounts = false },
    })
    assertEquals(data.settings, { replaceBlizzard = false, columns = 20, itemSize = 28, tooltipCounts = false })
    data = ns.Database.Normalize({ settings = { replaceBlizzard = "yes", columns = "ten", itemSize = 40.4 } })
    assertEquals(data.settings, { replaceBlizzard = true, columns = 10, itemSize = 40, tooltipCounts = true })
  end)

  it("drops manual changes to unknown sections or without an item number", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      overrides = { [6948] = "consumables", [118] = "nonsense", ["2589"] = "materials" },
    })
    assertEquals(data.overrides, { [6948] = "consumables" })
  end)

  it("keeps saved characters and drops broken slots", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      characters = {
        ["Arsilus-Bah"] = {
          class = "DRUID", money = 500,
          bags = { { link = "first", count = 3 }, { link = 5 }, "junk", { link = "second", count = 0 } },
          bank = { { link = "third", count = 1 } },
        },
        ["Otro-Bah"] = "broken",
        [7] = {},
      },
    })
    assertEquals(data.characters, {
      ["Arsilus-Bah"] = {
        class = "DRUID", money = 500, bags = { { link = "first", count = 3 } }, bank = { { link = "third", count = 1 } },
      },
    })
  end)

  it("keeps a character without a saved bank without inventing one", function()
    local ns = Load()
    local data = ns.Database.Normalize({ characters = { ["Otro-Bah"] = { bags = {} } } })
    assertEquals(data.characters["Otro-Bah"], { money = 0, bags = {} })
  end)

  it("keeps window positions that make sense", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      positions = {
        bags = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 10, y = -20 },
        bank = { point = 5 },
      },
    })
    assertEquals(data.positions, { bags = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 10, y = -20 } })
  end)

  it("normalizes the saved variable on load and shares it with the module", function()
    local ns, world = Load()
    world.environment.HealsilusBagsDB = { settings = { columns = 12 } }
    ns.Database:Initialize()
    assertEquals(world.environment.HealsilusBagsDB.settings.columns, 12)
    assertTrue(ns.db == world.environment.HealsilusBagsDB)
  end)
end)
