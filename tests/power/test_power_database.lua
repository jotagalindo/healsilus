-- Apartado "power" de los perfiles (Arsilus_Power/Core/Database.lua): las barras de recurso del jugador, su
-- normalización, su validación al importar y la migración que quita su alto y su posición.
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
  it("shows only the mana by default, when it is not the current power, smooth and with its text", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile(), {
      playerBars = {
        mana = { show = true, when = "NOT_CURRENT" },
        energy = { show = false, when = "NOT_CURRENT" },
        rage = { show = false, when = "NOT_CURRENT" },
        text = true,
        smooth = true,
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
        smooth = "yes",
        focus = {},
      },
      plates = {},
    }, fixes)
    assertEquals(profile, {
      playerBars = {
        mana = { show = false, when = "NOT_CURRENT" },
        energy = { show = false, when = "ALWAYS" },
        rage = { show = false, when = "NOT_CURRENT" },
        text = true,
        smooth = true,
      },
    })
    table.sort(fixes)
    assertEquals(fixes, {
      "plates", "playerBars.focus", "playerBars.mana.color", "playerBars.mana.when", "playerBars.rage",
      "playerBars.smooth",
    })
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
    assertEquals({ ns.Database.ValidateProfile({ playerBars = { height = 10 } }) }, { false, "playerBars.height" })
    assertEquals({ ns.Database.ValidateProfile({ playerBars = { mana = { when = "NEVER" } } }) },
      { false, "playerBars.mana.when" })
    assertFalse((ns.Database.ValidateProfile("bars")))
  end)
end)

describe("Power section in ArsilusDB", function()
  it("gives every new profile its power section and keeps what a saved one changed", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus_Power/Core/Database.lua" })
    local stored = { playerBars = { rage = { show = true, when = "ALWAYS" }, text = false } }
    SavedData.Start(environment, addons, { arsilus = { classProfiles = { DRUID = { power = stored } }, characters = {} } })
    local core = addons.core
    assertTrue(core.Database.IsReady("power"))
    assertEquals(environment.ArsilusDB.sectionVersions.power, 2)
    assertEquals(stored.playerBars.rage, { show = true, when = "ALWAYS" })
    assertFalse(stored.playerBars.text)
    assertEquals(stored.playerBars.mana, { show = true, when = "NOT_CURRENT" })
    -- Un perfil guardado antes de las barras suaves las recibe con su valor de serie.
    assertTrue(stored.playerBars.smooth)
    assertEquals(core.Database.NewProfile("WARRIOR").power, addons.power.Database.DefaultProfile())
  end)

  it("drops the height and position of the bars saved by version 1, without counting it as a fix", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus_Power/Core/Database.lua" })
    local stored = {
      playerBars = { mana = { show = true, when = "ALWAYS" }, height = 14, offsetX = 12, offsetY = -8, smooth = false },
    }
    SavedData.Start(environment, addons, {
      arsilus = {
        classProfiles = { DRUID = { power = stored } }, characters = {}, sectionVersions = { power = 1 },
      },
    })
    assertEquals(environment.ArsilusDB.sectionVersions.power, 2)
    assertEquals(stored.playerBars, {
      mana = { show = true, when = "ALWAYS" }, energy = { show = false, when = "NOT_CURRENT" },
      rage = { show = false, when = "NOT_CURRENT" }, text = true, smooth = false,
    })
    assertEquals(addons.core.Database.fixes, {})
  end)
end)
