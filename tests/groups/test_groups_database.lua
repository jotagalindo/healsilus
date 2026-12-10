-- Apartado "groups" de los perfiles (Arsilus_Groups/Core/Database.lua): el filtro por clase de Buscar grupo, su
-- normalización y su validación al importar.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_Groups/Core/Database.lua" }).groups
end

local function Sorted(list)
  table.sort(list)
  return list
end

describe("Groups Database", function()
  it("starts with the filter off, on your own class, hiding", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile(), { finder = { filter = false, class = "PLAYER", mode = "HIDE" } })
    assertEquals(ns.Database.CLASSES,
      { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" })
  end)

  it("fills what is missing, fixes values that do not exist and drops unknown fields", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      finder = { filter = "yes", class = "DEATHKNIGHT", mode = "BLINK", roles = {} },
      plates = {},
    }, fixes)
    assertEquals(profile, { finder = { filter = false, class = "PLAYER", mode = "HIDE" } })
    assertEquals(Sorted(fixes), { "finder.class", "finder.filter", "finder.mode", "finder.roles", "plates" })
    local kept = ns.Database.NormalizeProfile({ finder = { filter = true, class = "DRUID", mode = "MARK" } }, fixes)
    assertEquals(kept, { finder = { filter = true, class = "DRUID", mode = "MARK" } })
    assertEquals(#fixes, 5)
  end)

  it("accepts an imported section only if every field exists with a valid value", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile({ finder = { filter = true, class = "MAGE", mode = "MARK" } }))
    assertTrue(ns.Database.ValidateProfile({}))
    assertEquals({ ns.Database.ValidateProfile({ finder = { class = "MONK" } }) }, { false, "finder.class" })
    assertEquals({ ns.Database.ValidateProfile({ finder = { mode = 1 } }) }, { false, "finder.mode" })
    assertEquals({ ns.Database.ValidateProfile({ finder = { ghost = true } }) }, { false, "finder.ghost" })
    assertFalse(ns.Database.ValidateProfile("finder"))
  end)
end)
