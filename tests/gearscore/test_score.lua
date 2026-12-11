-- La fórmula del GearScore (Arsilus_GearScore/Core/Score.lua): el GS de cada objeto como GearScoreLite (los valores
-- esperados son los que da Gearscore_Forever 1.4.1 con los mismos objetos), el de un personaje con su equipo, el
-- cazador, la media de nivel de objeto, lo que aún no ha cargado o llega secreto, y el color de cada tramo.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local GearScoreWorld = require("gearscore_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_GearScore/Core/Database.lua", "Arsilus_GearScore/Core/Score.lua" }

local function LoadScore(options)
  return GearScoreWorld.LoadModule(FILES, options)
end

-- Color redondeado a milésimas, para compararlo.
local function Rounded(red, green, blue)
  local function Round(value)
    return math.floor(value * 1000 + 0.5) / 1000
  end
  return { Round(red), Round(green), Round(blue) }
end

describe("Score.ItemScore", function()
  it("gives each item the GearScoreLite value for its item level, quality and slot", function()
    local ns = LoadScore()
    local cases = {
      { 76, 4, "INVTYPE_HEAD", 86 }, { 63, 3, "INVTYPE_NECK", 36 }, { 76, 4, "INVTYPE_SHOULDER", 64 },
      { 66, 4, "INVTYPE_WAIST", 56 }, { 40, 2, "INVTYPE_FEET", 22 }, { 60, 3, "INVTYPE_WRIST", 34 },
      { 78, 4, "INVTYPE_FINGER", 50 }, { 75, 4, "INVTYPE_TRINKET", 48 }, { 71, 4, "INVTYPE_CLOAK", 45 },
      { 80, 5, "INVTYPE_WEAPON", 118 }, { 71, 4, "INVTYPE_HOLDABLE", 80 }, { 75, 4, "INVTYPE_RANGED", 27 },
      { 77, 4, "INVTYPE_2HWEAPON", 175 }, { 20, 0, "INVTYPE_LEGS", 0 },
      -- Por encima de lo de nivel 60 y en el tramo del medio.
      { 170, 4, "INVTYPE_HEAD", 224 }, { 150, 3, "INVTYPE_HEAD", 157 }, { 140, 2, "INVTYPE_HEAD", 124 },
      { 130, 2, "INVTYPE_HEAD", 113 }, { 120, 4, "INVTYPE_HEAD", 145 },
    }
    for _, case in ipairs(cases) do
      local score = ns.Score.ItemScore(case[1], case[2], case[3])
      assertEquals(score, case[4], case[3] .. " " .. case[1])
    end
  end)

  it("does not count the shirt, a slot it does not know or a quality it does not know", function()
    local ns = LoadScore()
    assertEquals({ ns.Score.ItemScore(10, 1, "INVTYPE_BODY") }, { 0 })
    assertEquals({ ns.Score.ItemScore(10, 1, "") }, { 0 })
    assertEquals({ ns.Score.ItemScore(70, 9, "INVTYPE_HEAD") }, { 0 })
  end)

  it("counts 0 what would be negative", function()
    local ns = LoadScore()
    assertEquals({ ns.Score.ItemScore(5, 1, "INVTYPE_CHEST") }, { 0, 0 })
  end)
end)

describe("Score.Unit", function()
  it("adds up every slot but the shirt and takes the average item level the client gives", function()
    local ns = LoadScore()
    assertEquals(ns.Score.Unit("player"), { score = GearScoreWorld.SET_SCORE, itemLevel = 70, items = 17,
      complete = true })
  end)

  it("weighs a hunter's ranged weapon more and his melee weapons less", function()
    local ns, _, world = LoadScore({ classToken = "HUNTER" })
    world.units.player.classFile = "HUNTER"
    assertEquals(ns.Score.Unit("player").score, GearScoreWorld.SET_HUNTER_SCORE)
  end)

  it("averages the items it read when the client gives no average, or a secret one", function()
    local ns, _, world = LoadScore()
    world.averageItemLevel = 0
    assertEquals(ns.Score.Unit("player").itemLevel, GearScoreWorld.SET_ITEM_LEVEL)
    world.averageItemLevel = Stubs.MakeSecret()
    assertEquals(ns.Score.Unit("player").itemLevel, GearScoreWorld.SET_ITEM_LEVEL)
  end)

  it("takes the inspect item level only for a unit just inspected", function()
    local ns, _, world = LoadScore()
    world:AddPlayer("target", "Player-1-0002")
    world.inspectItemLevels.target = 72.6
    assertEquals(ns.Score.Unit("target", true).itemLevel, 72)
    assertEquals(ns.Score.Unit("target").itemLevel, GearScoreWorld.SET_ITEM_LEVEL)
  end)

  it("is incomplete with an item the client has not loaded yet, and asks for it", function()
    local ns, _, world = LoadScore()
    world.uncached[19019] = true
    world.linkless[16900] = true
    local result = ns.Score.Unit("player")
    assertFalse(result.complete)
    assertEquals(result.items, 15)
    assertEquals(result.score, GearScoreWorld.SET_SCORE - 118 - 86)
    table.sort(world.requested)
    assertEquals(world.requested, { 16900, 19019 })
  end)

  it("is incomplete when the links come secret, without asking or comparing anything", function()
    local ns, _, world = LoadScore()
    world.secretLinks = true
    world.averageItemLevel = 0
    assertEquals(ns.Score.Unit("player"), { score = 0, itemLevel = 0, items = 0, complete = false })
    assertEquals(world.requested, {})
  end)

  it("gives 0 and complete for a unit with nothing on", function()
    local ns, _, world = LoadScore()
    world:AddPlayer("target", "Player-1-0002", "MAGE", {})
    assertEquals(ns.Score.Unit("target"), { score = 0, itemLevel = 0, items = 0, complete = true })
  end)
end)

describe("Score.Item", function()
  it("reads an item by its link and asks for it when the client does not have it", function()
    local ns, _, world = LoadScore()
    assertEquals(ns.Score.Item(GearScoreWorld.Link(16900)),
      { score = 86, itemLevel = 76, equipLocation = "INVTYPE_HEAD", raw = 86 })
    world.uncached[16900] = true
    assertEquals(ns.Score.Item(16900), nil)
    assertEquals(world.requested, { 16900 })
  end)
end)

describe("Score.Color", function()
  it("goes grey, white, green, blue, purple and orange in steps of 200 and stays orange above", function()
    local ns = LoadScore()
    assertEquals({ ns.Score.Color(0) }, { 0.55, 0.55, 0.55 })
    assertEquals(Rounded(ns.Score.Color(150)), { 0.618, 0.618, 0.618 })
    assertEquals(Rounded(ns.Score.Color(201)), { 0.999, 1, 0.999 })
    assertEquals(Rounded(ns.Score.Color(450)), { 0.114, 0.975, 0.05 })
    assertEquals(Rounded(ns.Score.Color(660)), { 0.041, 0.487, 0.998 })
    assertEquals(Rounded(ns.Score.Color(880)), { 0.71, 0.295, 0.893 })
    assertEquals(Rounded(ns.Score.Color(1060)), { 0.944, 0.442, 0 })
    assertEquals(Rounded(ns.Score.Color(1500)), Rounded(ns.Score.Color(1199)))
    assertTrue(ns.Score.Color(1199) > 0.9)
  end)

  it("colours an item as a character with that item in every slot", function()
    local ns = LoadScore()
    assertEquals({ ns.Score.ItemColor(86) }, { ns.Score.Color(86 * 11.25) })
    assertEquals({ ns.Score.ItemColor(nil) }, { 0.55, 0.55, 0.55 })
  end)
end)
