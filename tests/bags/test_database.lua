local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Core/Categories.lua",
    "Arsilus_Bags/Core/Database.lua",
  })
  return ns, world
end

describe("Bags database", function()
  it("fills a new database with the defaults", function()
    local ns = Load()
    assertEquals(ns.Database.Normalize(nil), {
      version = 1,
      settings = {
        replaceBlizzard = true, columns = 10, itemSize = 36, tooltipCounts = true, showKeyring = true,
        compactSections = true,
      },
      overrides = {}, characters = {}, positions = {}, junk = {}, keep = {},
    })
  end)

  it("keeps the items marked to sell and the greys kept, and what each character still has new", function()
    local ns = Load()
    local fixes = {}
    local data = ns.Database.Normalize({
      junk = { [2589] = true, [118] = "yes", ["4306"] = true },
      keep = { [5374] = true, [6948] = false },
      characters = {
        ["Arsilus-Bah"] = { bags = {}, newItems = { ["0:1"] = 2140, ["-1:3"] = 7146, ["0:x"] = 1, ["1:2"] = "knife" } },
      },
    }, fixes)
    assertEquals(data.junk, { [2589] = true })
    assertEquals(data.keep, { [5374] = true })
    assertEquals(data.characters["Arsilus-Bah"].newItems, { ["0:1"] = 2140, ["-1:3"] = 7146 })
    table.sort(fixes)
    assertEquals(fixes, {
      "bags.characters.Arsilus-Bah.newItems.0:x", "bags.characters.Arsilus-Bah.newItems.1:2", "bags.junk.118",
      "bags.junk.4306", "bags.keep.6948",
    })
  end)

  it("keeps valid settings and clamps the numbers to their limits", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      settings = {
        replaceBlizzard = false, columns = 50, itemSize = 10, tooltipCounts = false, showKeyring = false,
        compactSections = false,
      },
    })
    assertEquals(data.settings, {
      replaceBlizzard = false, columns = 20, itemSize = 28, tooltipCounts = false, showKeyring = false,
      compactSections = false,
    })
    data = ns.Database.Normalize({
      settings = { replaceBlizzard = "yes", columns = "ten", itemSize = 40.4, showKeyring = "no", compactSections = 1 },
    })
    assertEquals(data.settings, {
      replaceBlizzard = true, columns = 10, itemSize = 40, tooltipCounts = true, showKeyring = true,
      compactSections = true,
    })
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
    world.environment.ArsilusBagsDB = { settings = { columns = 12 } }
    ns.Database:Initialize()
    assertEquals(world.environment.ArsilusBagsDB.settings.columns, 12)
    assertTrue(ns.db == world.environment.ArsilusBagsDB)
  end)
end)

describe("Bags database fixes", function()
  it("names every saved value it had to change or drop, and nothing it only filled in", function()
    local ns = Load()
    local fixes = {}
    ns.Database.Normalize({
      version = 1,
      settings = { replaceBlizzard = "yes", columns = 50, itemSize = 40, tooltipCounts = false, zoom = 2 },
      overrides = { [6948] = "consumables", [118] = "nonsense" },
      characters = {
        ["Arsilus-Bah"] = {
          class = 5, money = "rich", bags = { { link = "first", count = 3 }, "junk", { link = "second", count = 1.5 } },
          bank = "vault",
        },
        ["Otro-Bah"] = "broken",
        ["Nuevo-Bah"] = { bags = {} },
      },
      positions = { bags = { point = 5 }, bank = { point = "TOP", relativePoint = "TOP", x = 1, y = 2 } },
      ghost = true,
    }, fixes)
    table.sort(fixes)
    assertEquals(fixes, {
      "bags.characters.Arsilus-Bah.bags.2", "bags.characters.Arsilus-Bah.bags.3", "bags.characters.Arsilus-Bah.bank",
      "bags.characters.Arsilus-Bah.class", "bags.characters.Arsilus-Bah.money", "bags.characters.Otro-Bah",
      "bags.ghost", "bags.overrides.118", "bags.positions.bags", "bags.settings.columns",
      "bags.settings.replaceBlizzard", "bags.settings.zoom",
    })
    local clean = {}
    ns.Database.Normalize(nil, clean)
    ns.Database.Normalize(false, clean)
    ns.Database.Normalize(ns.Database.Normalize({ settings = { columns = 12 } }), clean)
    assertEquals(clean, {})
  end)

  it("names a saved variable or a part that is not a table", function()
    local ns = Load()
    local fixes = {}
    ns.Database.Normalize("broken", fixes)
    ns.Database.Normalize({ settings = 3, overrides = "x", characters = 4, positions = true }, fixes)
    assertEquals(fixes, { "bags", "bags.settings", "bags.overrides", "bags.characters", "bags.positions" })
  end)

  it("adds its fixes on load to the saved data corrected in /ars diag", function()
    local ns, world = Load()
    world.environment.ArsilusBagsDB = { settings = { columns = "ten" } }
    ns.Database:Initialize()
    assertEquals(ns.Core.Database.fixes, { "bags.settings.columns" })
    -- Lo ya corregido se guarda bien: la próxima carga no anota nada.
    ns.Database:Initialize()
    assertEquals(ns.Core.Database.fixes, { "bags.settings.columns" })
  end)
end)
