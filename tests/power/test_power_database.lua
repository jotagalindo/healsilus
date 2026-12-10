-- Apartado "power" de los perfiles (Arsilus_Power/Core/Database.lua): las barras de recurso del jugador, su
-- normalización y su validación al importar.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_Power/Core/Database.lua" }).power, environment
end

describe("Power Database.NormalizeProfile", function()
  it("shows only the mana by default, when it is not the current power, 10 px high, smooth, with its text, in its spot", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile(), {
      playerBars = {
        mana = { show = true, when = "NOT_CURRENT" },
        energy = { show = false, when = "NOT_CURRENT" },
        rage = { show = false, when = "NOT_CURRENT" },
        height = 10,
        text = true,
        smooth = true,
        offsetX = 0,
        offsetY = 0,
      },
    })
    assertEquals(ns.Database.BAR_KEYS, { "mana", "energy", "rage" })
  end)

  it("fills what is missing, fixes values that do not exist and drops unknown fields", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      playerBars = {
        mana = { show = false, when = "SOMETIMES", color = "blue" },
        energy = { when = "ALWAYS" },
        rage = "on",
        height = 99,
        smooth = "yes",
        offsetY = 25,
        focus = {},
      },
      plates = {},
    }, fixes)
    assertEquals(profile, {
      playerBars = {
        mana = { show = false, when = "NOT_CURRENT" },
        energy = { show = false, when = "ALWAYS" },
        rage = { show = false, when = "NOT_CURRENT" },
        height = 20,
        text = true,
        smooth = true,
        offsetX = 0,
        offsetY = 25,
      },
    })
    table.sort(fixes)
    assertEquals(fixes, {
      "plates", "playerBars.focus", "playerBars.height", "playerBars.mana.color", "playerBars.mana.when",
      "playerBars.rage", "playerBars.smooth",
    })
  end)

  it("keeps a bar height inside 4 to 20 px and the X and Y inside -300 to 300 px", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({ playerBars = { height = 1, offsetX = -999, offsetY = 301 } }, fixes)
    assertEquals(profile.playerBars.height, 4)
    assertEquals(profile.playerBars.offsetX, -300)
    assertEquals(profile.playerBars.offsetY, 300)
    table.sort(fixes)
    assertEquals(fixes, { "playerBars.height", "playerBars.offsetX", "playerBars.offsetY" })
  end)
end)

describe("Power Database.ValidateProfile", function()
  it("accepts a section with known fields and values, also a partial one", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile(ns.Database.DefaultProfile()))
    assertTrue(ns.Database.ValidateProfile({ playerBars = { rage = { show = true, when = "ALWAYS" } } }))
  end)

  it("refuses unknown fields, wrong types and values that do not exist, naming the first one", function()
    local ns = LoadDatabase()
    assertEquals({ ns.Database.ValidateProfile({ playerBars = { focus = {} } }) }, { false, "playerBars.focus" })
    assertEquals({ ns.Database.ValidateProfile({ playerBars = { text = "yes" } }) }, { false, "playerBars.text" })
    assertEquals({ ns.Database.ValidateProfile({ playerBars = { offsetX = "left" } }) }, { false, "playerBars.offsetX" })
    assertEquals({ ns.Database.ValidateProfile({ playerBars = { mana = { when = "NEVER" } } }) },
      { false, "playerBars.mana.when" })
    assertFalse((ns.Database.ValidateProfile("bars")))
  end)
end)

describe("Power section in ArsilusDB", function()
  it("gives every new profile its power section and keeps what a saved one changed", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus_Power/Core/Database.lua" })
    local stored = { playerBars = { rage = { show = true, when = "ALWAYS" }, height = 14 } }
    SavedData.Start(environment, addons, { arsilus = { classProfiles = { DRUID = { power = stored } }, characters = {} } })
    local core = addons.core
    assertTrue(core.Database.IsReady("power"))
    assertEquals(environment.ArsilusDB.sectionVersions.power, 1)
    assertEquals(stored.playerBars.rage, { show = true, when = "ALWAYS" })
    assertEquals(stored.playerBars.height, 14)
    assertEquals(stored.playerBars.mana, { show = true, when = "NOT_CURRENT" })
    -- Un perfil guardado antes de las barras suaves y la posición las recibe con su valor de serie.
    assertEquals({ stored.playerBars.smooth, stored.playerBars.offsetX, stored.playerBars.offsetY }, { true, 0, 0 })
    assertEquals(core.Database.NewProfile("WARRIOR").power, addons.power.Database.DefaultProfile())
  end)
end)
