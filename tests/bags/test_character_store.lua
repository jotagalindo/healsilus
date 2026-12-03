local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue,
  Harness.assertFalse, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  return world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/CharacterStore.lua",
  })
end

local LINEN, SILK = BagsWorld.Link(2589), BagsWorld.Link(4306)

describe("Bags character store", function()
  it("saves bags and bank of a character with class and money", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 500 }, "bags", {
      { link = LINEN, count = 10 }, { link = nil, count = 1 }, { link = SILK, count = 2 },
    })
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 600 }, "bank", { { link = LINEN, count = 2 } })
    assertEquals(characters["Arsilus-Bah"], {
      class = "DRUID", money = 600,
      bags = { { link = LINEN, count = 10 }, { link = SILK, count = 2 } },
      bank = { { link = LINEN, count = 2 } },
    })
  end)

  it("counts an item over every character, bags and bank apart", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 10 } })
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bank", { { link = LINEN, count = 2 } })
    CharacterStore.Save(characters, "Otro-Bah", { class = "PRIEST", money = 0 }, "bags", {
      { link = LINEN, count = 1 }, { link = LINEN, count = 1 }, { link = SILK, count = 5 },
    })
    assertEquals(CharacterStore.Count(characters, 2589), {
      { key = "Arsilus-Bah", class = "DRUID", bags = 10, bank = 2, total = 12 },
      { key = "Otro-Bah", class = "PRIEST", bags = 2, bank = 0, total = 2 },
    })
    assertEquals(CharacterStore.Count(characters, 19019), {})
  end)

  it("counts again after a save changes the bags", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 10 } })
    assertEquals(CharacterStore.Count(characters, 2589)[1].total, 10)
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 4 } })
    assertEquals(CharacterStore.Count(characters, 2589)[1].total, 4)
  end)

  it("keeps the counts index when a save brings the same slots, and saves money and class apart", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 10 } })
    local version = CharacterStore.version
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 50 }, "bags", { { link = LINEN, count = 10 } })
    assertEquals(CharacterStore.version, version)
    assertEquals(characters["Arsilus-Bah"].money, 50)
    CharacterStore.SaveInfo(characters, "Arsilus-Bah", { class = "DRUID", money = 80 })
    assertEquals(characters["Arsilus-Bah"].money, 80)
    assertEquals(CharacterStore.version, version)
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 80 }, "bank", {})
    assertTrue(CharacterStore.version > version)
    assertEquals(characters["Arsilus-Bah"].bank, {})
    CharacterStore.SaveInfo(characters, "Nuevo-Bah", { class = "MAGE", money = 1 })
    assertEquals(characters["Nuevo-Bah"], { class = "MAGE", money = 1, bags = {} })
  end)

  it("deletes another character but never the current one", function()
    local CharacterStore = Load().CharacterStore
    local characters = { ["Arsilus-Bah"] = { bags = {} }, ["Otro-Bah"] = { bags = {} } }
    assertFalse(CharacterStore.Delete(characters, "Arsilus-Bah", "Arsilus-Bah"))
    assertFalse(CharacterStore.Delete(characters, "Nadie-Bah", "Arsilus-Bah"))
    assertTrue(CharacterStore.Delete(characters, "Otro-Bah", "Arsilus-Bah"))
    assertNil(characters["Otro-Bah"])
    assertTrue(characters["Arsilus-Bah"] ~= nil)
  end)

  it("lists the current character first and the rest by name", function()
    local CharacterStore = Load().CharacterStore
    local characters = { ["Zeta-Bah"] = {}, ["Arsilus-Bah"] = {}, ["Beta-Bah"] = {} }
    assertEquals(CharacterStore.Keys(characters, "Zeta-Bah"), { "Zeta-Bah", "Arsilus-Bah", "Beta-Bah" })
  end)

  it("reads item numbers from links and names from keys", function()
    local CharacterStore = Load().CharacterStore
    assertEquals(CharacterStore.ItemIDFromLink(LINEN), 2589)
    assertNil(CharacterStore.ItemIDFromLink(nil))
    assertNil(CharacterStore.ItemIDFromLink("no link"))
    assertEquals(CharacterStore.DisplayName("Arsilus-Bah"), "Arsilus")
  end)
end)
