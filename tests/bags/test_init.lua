local Harness = require("harness")
local BagsWorld = require("bags_world")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

describe("Bags module setup", function()
  it("shares Arsilus's core like the other modules, without a profile section", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua" })
    assertTrue(ns.Core == world.core)
    assertTrue(ns.Core == world.environment.Arsilus)
    assertEquals(ns.name, "Arsilus_Bags")
    assertEquals(ns.MEDIA_PATH, "Interface\\AddOns\\Arsilus_Bags\\Media\\")
    for _, name in ipairs({ "Protect", "RecordError", "Print", "IsSecret", "CharacterKey", "Widgets", "Events" }) do
      assertTrue(ns[name] == world.core[name], name)
    end
    assertEquals(ns.Profiles, nil)
    assertEquals(ns.SectionReady, nil)
    assertEquals(type(ns.IsEnabled), "function")
  end)

  it("falls back to the core texts for a key it does not have", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua" })
    assertEquals(ns.L.BAGS_TITLE, "Bags")
    assertEquals(world.core.L.BAGS_TITLE, "BAGS_TITLE")
    assertEquals(ns.L.MODULE_ON, world.core.L.MODULE_ON)
    assertTrue(ns.L.MODULE_ON ~= "MODULE_ON")
  end)

  it("takes its version from the core, the same as its TOC", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Arsilus_Bags/Core/Init.lua" })
    assertEquals(ns.version, world.core.version)
    assertEquals(Loader.TocFields("Arsilus_Bags/Arsilus_Bags.toc").Version, Loader.TocFields("Arsilus/Arsilus.toc").Version)
  end)

  it("depends on Arsilus and saves ArsilusBagsDB", function()
    local fields = Loader.TocFields("Arsilus_Bags/Arsilus_Bags.toc")
    assertEquals({ fields.Dependencies, fields.SavedVariables, fields.Interface }, { "Arsilus", "ArsilusBagsDB", "16001" })
  end)

  it("speaks Spanish on Spanish clients", function()
    local world = BagsWorld.New({ locale = "esES" })
    local ns = world:LoadModule({
      "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Locales/esES.lua",
    })
    assertEquals(ns.L.BAGS_TITLE, "Bolsas")
    assertEquals(ns.L.CATEGORY_JUNK, "Basura")
  end)
end)
