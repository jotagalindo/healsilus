local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local LINEN = BagsWorld.Link(2589)

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Database.lua", "Healsilus_Bags/Core/CharacterStore.lua",
    "Healsilus_Bags/Frames/TooltipCounts.lua",
  })
  ns.db = ns.Database.Normalize({
    characters = {
      ["Arsilus-Bah"] = { class = "DRUID", bags = { { link = LINEN, count = 10 } }, bank = { { link = LINEN, count = 2 } } },
      ["Otro-Bah"] = { class = "PRIEST", bags = { { link = LINEN, count = 2 } } },
    },
  })
  assertTrue(ns.TooltipCounts:Initialize())
  return ns, world
end

describe("Bags tooltip counts", function()
  it("adds one line per character in its class color and the total", function()
    local _, world = Load()
    assertEquals(world.tooltipKind, 0)
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {
      { left = "Arsilus:", right = "12 (bags 10, bank 2)", color = { 1, 0.49, 0.04 } },
      { left = "Otro:", right = "2 (bags 2, bank 0)", color = { 1, 1, 1 } },
      { left = "Total:", right = "14", color = { 1, 1, 1 } },
    })
  end)

  it("adds no total with a single character", function()
    local ns, world = Load()
    ns.db.characters["Otro-Bah"] = nil
    ns.CharacterStore.version = ns.CharacterStore.version + 1
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(#world.tooltipLines, 1)
  end)

  it("adds nothing when nobody has the item, the item is secret or the option is off", function()
    local ns, world = Load()
    world.tooltipCallback(world.environment.GameTooltip, { id = 19019 })
    world.tooltipCallback(world.environment.GameTooltip, { id = Stubs.MakeSecret() })
    world.tooltipCallback(world.environment.GameTooltip, {})
    world.tooltipCallback(world.environment.GameTooltip, nil)
    ns.db.settings.tooltipCounts = false
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {})
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("only writes on the game tooltip and the chat link tooltip", function()
    local _, world = Load()
    local comparison = world.environment.CreateFrame("GameTooltip", "ShoppingTooltip1")
    world.tooltipCallback(comparison, { id = 2589 })
    assertEquals(world.tooltipLines, {})
  end)
end)
