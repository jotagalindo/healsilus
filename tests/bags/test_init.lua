local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local function ReadFile(path)
  local handle = assert(io.open(path, "rb"))
  local content = handle:read("*a")
  handle:close()
  return content
end

local function TocVersion(path)
  return string.match(ReadFile(path), "## Version:%s*([^%s]+)")
end

describe("Bags module setup", function()
  it("uses Healsilus's core through its global and records errors under Bags", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua" })
    assertTrue(ns.Core == world.core)
    assertEquals(ns.name, "Healsilus_Bags")
    assertTrue(ns.Protect("Test", function()
      error("broken")
    end) == false)
    assertEquals(world.core.Diagnostics.errors[1].context, "Bags:Test")
    assertTrue(ns.Protect("Test", function() end))
  end)

  it("declares the same version as Healsilus, in its TOC and in its code", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Healsilus_Bags/Core/Init.lua" })
    assertEquals(TocVersion("Healsilus_Bags/Healsilus_Bags.toc"), TocVersion("Healsilus.toc"))
    assertEquals(ns.version, TocVersion("Healsilus.toc"))
  end)

  it("depends on Healsilus and saves HealsilusBagsDB", function()
    local toc = ReadFile("Healsilus_Bags/Healsilus_Bags.toc")
    assertTrue(string.find(toc, "## Dependencies: Healsilus", 1, true) ~= nil)
    assertTrue(string.find(toc, "## SavedVariables: HealsilusBagsDB", 1, true) ~= nil)
    assertTrue(string.find(toc, "## Interface: 16001", 1, true) ~= nil)
  end)

  it("speaks Spanish on Spanish clients", function()
    local world = BagsWorld.New({ locale = "esES" })
    local ns = world:LoadModule({
      "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Locales/esES.lua",
    })
    assertEquals(ns.L.BAGS_TITLE, "Bolsas")
    assertEquals(ns.L.CATEGORY_JUNK, "Basura")
  end)
end)
