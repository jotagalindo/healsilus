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
  it("uses Arsilus's core through its global and records errors under Bags", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua" })
    assertTrue(ns.Core == world.core)
    assertTrue(ns.Core == world.environment.Arsilus)
    assertEquals(ns.name, "Arsilus_Bags")
    assertTrue(ns.Protect("Test", function()
      error("broken")
    end) == false)
    assertEquals(world.core.Diagnostics.errors[1].context, "Bags:Test")
    assertTrue(ns.Protect("Test", function() end))
  end)

  it("takes its version from the core, the same as its TOC", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Arsilus_Bags/Core/Init.lua" })
    assertEquals(ns.version, world.core.version)
    assertEquals(TocVersion("Arsilus_Bags/Arsilus_Bags.toc"), TocVersion("Arsilus/Arsilus.toc"))
  end)

  it("depends on Arsilus and saves ArsilusBagsDB", function()
    local toc = ReadFile("Arsilus_Bags/Arsilus_Bags.toc")
    assertTrue(string.find(toc, "## Dependencies: Arsilus", 1, true) ~= nil)
    assertTrue(string.find(toc, "## SavedVariables: ArsilusBagsDB", 1, true) ~= nil)
    assertTrue(string.find(toc, "## Interface: 16001", 1, true) ~= nil)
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
