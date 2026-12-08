local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertError = Harness.assertEquals, Harness.assertError

local function Load(locale)
  local world = BagsWorld.New({ locale = locale })
  return world:LoadModule({
    "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Locales/esES.lua",
    "Arsilus_Bags/Core/Categories.lua",
  })
end

describe("Bags categories", function()
  it("sends each item class to its section", function()
    local Categories = Load().Categories
    assertEquals(Categories.For(2140, 2, 2, {}), "equipment")
    assertEquals(Categories.For(1, 4, 1, {}), "equipment")
    assertEquals(Categories.For(118, 0, 1, {}), "consumables")
    assertEquals(Categories.For(2589, 7, 1, {}), "materials")
    assertEquals(Categories.For(1, 5, 1, {}), "materials")
    assertEquals(Categories.For(1, 9, 1, {}), "materials")
    assertEquals(Categories.For(2725, 12, 1, {}), "quest")
    assertEquals(Categories.For(7146, 13, 1, {}), "keys")
    assertEquals(Categories.For(6948, 15, 1, {}), "other")
  end)

  it("sends items the client cannot classify yet to Other", function()
    local Categories = Load().Categories
    assertEquals(Categories.For(nil, nil, nil, {}), "other")
    assertEquals(Categories.For(6948, nil, 1, {}), "other")
  end)

  it("puts poor quality items in Junk whatever their class", function()
    local Categories = Load().Categories
    assertEquals(Categories.For(5374, 15, 0, {}), "junk")
    assertEquals(Categories.For(1, 2, 0, {}), "junk")
  end)

  it("follows a manual change and drops it with Automatic", function()
    local Categories = Load().Categories
    local overrides = {}
    Categories.SetOverride(overrides, 6948, "consumables")
    assertEquals(overrides, { [6948] = "consumables" })
    assertEquals(Categories.For(6948, 15, 1, overrides), "consumables")
    assertEquals(Categories.For(5374, 15, 0, { [5374] = "other" }), "other")
    Categories.SetOverride(overrides, 6948, "automatic")
    assertEquals(overrides, {})
    assertEquals(Categories.For(6948, 15, 1, overrides), "other")
  end)

  it("refuses unknown sections and ignores them in saved changes", function()
    local Categories = Load().Categories
    assertError(function()
      Categories.SetOverride({}, 1, "nonsense")
    end, "unknown section")
    assertEquals(Categories.For(6948, 15, 1, { [6948] = "nonsense" }), "other")
  end)

  it("keeps the sections in the window order", function()
    local Categories = Load().Categories
    assertEquals(Categories.ORDER, { "equipment", "consumables", "materials", "quest", "keys", "other", "junk" })
  end)

  it("names every section in English and Spanish", function()
    local english = Load().Categories
    assertEquals(english.Label("equipment"), "Equipment")
    assertEquals(english.Label("free"), "Free")
    assertEquals(english.Label("automatic"), "Automatic")
    local spanish = Load("esES").Categories
    assertEquals(spanish.Label("materials"), "Materiales")
    assertEquals(spanish.Label("quest"), "Misión")
    assertEquals(english.Label("keys"), "Keys")
    assertEquals(spanish.Label("keys"), "Llaves")
    assertEquals(spanish.Label("free"), "Libres")
  end)
end)
