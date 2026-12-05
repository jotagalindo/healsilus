local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue,
  Harness.assertFalse, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  return world:LoadModule({ "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Core/Search.lua" }).Search
end

describe("Bags search", function()
  it("matches names without minding upper and lower case", function()
    local Search = Load()
    local query = Search.Normalize("  LiNeN ")
    assertEquals(query, "linen")
    assertTrue(Search.Matches(query, "Linen Cloth"))
    assertFalse(Search.Matches(query, "Silk Cloth"))
  end)

  it("matches everything with an empty search", function()
    local Search = Load()
    assertTrue(Search.Matches(Search.Normalize(""), "Linen Cloth"))
    assertTrue(Search.Matches(Search.Normalize(nil), nil))
  end)

  it("does not match a name the client has not loaded yet", function()
    local Search = Load()
    assertFalse(Search.Matches("linen", nil))
  end)

  it("takes the name from the link, or asks the client by item number", function()
    local Search = Load()
    assertEquals(Search.ItemName({ link = BagsWorld.Link(2589) }), "Linen Cloth")
    assertEquals(Search.ItemName({ itemID = 4306 }), "Silk Cloth")
    assertNil(Search.ItemName({}))
  end)

  it("treats search text as plain text", function()
    local Search = Load()
    assertTrue(Search.Matches(Search.Normalize("page 1"), "Green Hills of Stranglethorn - Page 1"))
    assertFalse(Search.Matches(Search.Normalize("%a"), "Linen Cloth"))
  end)
end)
