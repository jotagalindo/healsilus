-- Apartado "gearscore" de los perfiles (Arsilus_GearScore/Core/Database.lua): dónde se ve el GearScore, su
-- normalización y su validación al importar.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_GearScore/Core/Database.lua" }).gearscore
end

local function Sorted(list)
  table.sort(list)
  return list
end

local ALL_ON = { players = true, items = true, character = true, inspect = true, itemLevel = true, autoInspect = true }

describe("GearScore Database", function()
  it("starts with everything on: both tooltips, both windows, the item level and inspecting by itself", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile(), { gear = ALL_ON })
  end)

  it("fills what is missing, fixes wrong types and drops unknown fields (only fixes and drops are noted)", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({ gear = { players = "yes", items = false, pink = true }, finder = {} },
      fixes)
    local expected = ns.Database.DefaultGear()
    expected.items = false
    assertEquals(profile, { gear = expected })
    assertEquals(Sorted(fixes), { "finder", "gear.pink", "gear.players" })
  end)

  it("accepts an imported section only if every field exists with a valid type", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile({ gear = { players = false, autoInspect = false } }))
    assertTrue(ns.Database.ValidateProfile({}))
    assertEquals({ ns.Database.ValidateProfile({ gear = { items = 1 } }) }, { false, "gear.items" })
    assertEquals({ ns.Database.ValidateProfile({ gear = { colours = true } }) }, { false, "gear.colours" })
    assertFalse(ns.Database.ValidateProfile("gear"))
  end)
end)
