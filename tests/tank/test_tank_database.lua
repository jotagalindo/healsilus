-- Apartado "tank" de los perfiles (Arsilus_Tank/Core/Database.lua): los textos de las placas, su normalización,
-- su validación al importar y su traspaso desde Healsilus.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" }).tank, environment
end

local function StartTank(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" })
  SavedData.Start(environment, addons, saved)
  return addons, environment
end

describe("Database.NormalizeProfile", function()
  it("shows the three nameplate texts by default, your % above the level and the name below the bar", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile().plates, {
      health = { show = true, position = "CENTER", x = 0, y = 0, size = 10, background = false },
      threat = { show = true, position = "ABOVE_LEVEL", x = 0, y = 3, size = 10, background = true },
      target = {
        show = true, position = "BELOW", x = 0, y = -4, size = 10, background = true,
        onTank = false, onOthers = true, onMe = false,
      },
    })
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      plates = {
        health = { position = "MIDDLE", x = 200, size = 2, color = "red", background = "yes" },
        threat = { show = false, y = -9, position = "ABOVE_LEVEL", background = true },
        target = "left", mana = {},
      },
    }, fixes)
    assertEquals(profile.plates.health, { show = true, position = "CENTER", x = 60, y = 0, size = 6, background = false })
    assertEquals(profile.plates.threat,
      { show = false, position = "ABOVE_LEVEL", x = 0, y = -9, size = 10, background = true })
    assertEquals(profile.plates.target, {
      show = true, position = "BELOW", x = 0, y = -4, size = 10, background = true,
      onTank = false, onOthers = true, onMe = false,
    })
    assertEquals(profile.plates.mana, nil)
    table.sort(fixes)
    assertEquals(fixes, {
      "plates.health.background", "plates.health.color", "plates.health.position", "plates.health.size",
      "plates.health.x", "plates.mana", "plates.target",
    })
  end)

  it("keeps the points saved by the development version 8, except the name, which goes below the bar", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      plates = {
        health = { show = true, point = "TOP", x = 0, y = 2, size = 10 },
        threat = { show = false, point = "LEFT", x = 0, y = 0, size = 12 },
        target = { show = true, point = "LEFT", x = 0, y = 0, size = 11 },
      },
    }, fixes)
    assertEquals(profile.plates.health, { show = true, position = "TOP", x = 0, y = 2, size = 10, background = false })
    -- Si el texto ya tiene position, esa manda sobre el point antiguo.
    local both = ns.Database.NormalizeProfile({ plates = { health = { point = "TOP", position = "LEFT" } } }, {})
    assertEquals(both.plates.health.position, "LEFT")
    assertEquals(both.plates.health.point, nil)
    -- Sin fondo guardado, el de serie: con fondo tu % y el nombre, sin él la vida.
    assertEquals(profile.plates.threat, { show = false, position = "LEFT", x = 0, y = 0, size = 12, background = true })
    assertEquals(profile.plates.target, {
      show = true, position = "BELOW", x = 0, y = 0, size = 11, background = true,
      onTank = false, onOthers = true, onMe = false,
    })
    assertEquals(fixes, {})
    assertTrue(ns.Database.ValidateProfile(profile))
  end)
end)

describe("Tank section validation", function()
  it("accepts the default section and partial sections", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile(ns.Database.DefaultProfile()))
    assertTrue(ns.Database.ValidateProfile({ plates = { threat = { position = "TOPLEFT", x = -3, size = 12 } } }))
    assertTrue(ns.Database.ValidateProfile({ plates = { target = { position = "OUTSIDE_LEFT", show = false } } }))
    assertTrue(ns.Database.ValidateProfile({ plates = { threat = { position = "ABOVE_LEVEL", background = true } } }))
  end)

  it("rejects unknown texts and fields, wrong types and bad positions", function()
    local ns = LoadDatabase()
    local cases = {
      { { plates = { mana = {} } }, "plates.mana" },
      { { plates = { health = true } }, "plates.health" },
      { { plates = { health = { color = "red" } } }, "plates.health.color" },
      { { plates = { threat = { point = "ABOVE" } } }, "plates.threat.point" },
      { { plates = { threat = { position = "MIDDLE" } } }, "plates.threat.position" },
      { { plates = { health = { background = "dark" } } }, "plates.health.background" },
      { { plates = { target = { size = "big" } } }, "plates.target.size" },
    }
    for _, case in ipairs(cases) do
      local valid, field = ns.Database.ValidateProfile(case[1])
      assertFalse(valid, "case " .. case[2])
      assertEquals(field, case[2])
    end
    -- Un texto mal puesto se encuentra también detrás de otros que están bien.
    for _, badKey in ipairs(ns.Database.PLATE_TEXTS) do
      local plates = {}
      for _, key in ipairs(ns.Database.PLATE_TEXTS) do
        plates[key] = { position = key == badKey and "NOWHERE" or "CENTER" }
      end
      local valid, field = ns.Database.ValidateProfile({ plates = plates })
      assertFalse(valid, badKey)
      assertEquals(field, "plates." .. badKey .. ".position")
    end
  end)
end)

describe("Tank section", function()
  it("holds only the nameplate texts and accepts the level spot only for them", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile(), { plates = ns.Database.DefaultPlates() })
    assertEquals(ns.Database.PLATE_TEXTS, { "health", "threat", "target" })
    assertTrue(ns.Database.PLATE_POSITIONS.ABOVE_LEVEL)
    assertTrue(ns.Database.PLATE_POSITIONS.OUTSIDE_RIGHT)
    assertTrue(ns.Database.PLATE_POSITIONS.CENTER)
    assertEquals(ns.Core.Database.POSITIONS.ABOVE_LEVEL, nil)
    -- Tamaño y desplazamiento de los textos: los rangos comunes del núcleo.
    assertTrue(ns.Database.RANGES == ns.Core.Database.TEXT_RANGES)
  end)

  it("fills, clamps and cleans a stored section", function()
    local ns = LoadDatabase()
    local fixes = {}
    local section = ns.Database.NormalizeProfile({
      plates = { health = { size = 99, position = "NOWHERE", extra = 1 }, ghost = {} },
    }, fixes)
    assertEquals(section.plates.health.size, 24)
    assertEquals(section.plates.health.position, "CENTER")
    assertEquals(section.plates.health.extra, nil)
    assertEquals(section.plates.ghost, nil)
    assertTrue(section.plates.target.show)
    table.sort(fixes)
    assertEquals(fixes, { "plates.ghost", "plates.health.extra", "plates.health.position", "plates.health.size" })
  end)

  it("refuses anything but the nameplate texts when importing", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile({ plates = { threat = { position = "ABOVE_LEVEL" } } }))
    assertTrue(ns.Database.ValidateProfile({}))
    local valid, field = ns.Database.ValidateProfile({ frames = {} })
    assertFalse(valid)
    assertEquals(field, "frames")
    valid, field = ns.Database.ValidateProfile({ plates = { threat = "x" } })
    assertFalse(valid)
    assertEquals(field, "plates.threat")
    valid, field = ns.Database.ValidateProfile({ plates = { health = { position = "NOWHERE" } } })
    assertFalse(valid)
    assertEquals(field, "plates.health.position")
    valid, field = ns.Database.ValidateProfile(3)
    assertFalse(valid)
    assertEquals(field, "profile")
  end)

  it("gives every stored profile its tank section and leaves the healing one alone", function()
    local _, environment = StartTank({
      arsilus = {
        sectionVersions = { tank = 1 },
        classProfiles = { DRUID = { healing = { kept = true }, tank = { plates = { health = { show = false } } } } },
        characters = { ["Arsilus-Bah"] = { class = "DRUID", own = {}, specs = {} } },
      },
    })
    local stored = environment.ArsilusDB
    assertFalse(stored.classProfiles.DRUID.tank.plates.health.show)
    assertTrue(stored.classProfiles.DRUID.tank.plates.threat.show)
    assertEquals(stored.classProfiles.DRUID.healing, { kept = true })
    assertTrue(stored.characters["Arsilus-Bah"].own.tank.plates.target.show)
    assertEquals(stored.global.tank, nil)
  end)

  it("turns the three nameplate checkboxes of Healsilus 7 into its section", function()
    local _, environment = StartTank({
      healsilus = {
        version = 7,
        classProfiles = { DRUID = { frames = { showTanks = false, healthOnPlates = false, plateLooseWarning = false } } },
        characters = {
          ["Arsilus-Bah"] = {
            class = "DRUID",
            specs = { [2] = { frames = { threatOnPlates = false, healthOnPlates = false, plateLooseWarning = true } } },
          },
        },
      },
    })
    local stored = environment.ArsilusDB
    local plates = stored.classProfiles.DRUID.tank.plates
    assertFalse(plates.health.show)
    assertTrue(plates.threat.show)
    assertFalse(plates.target.show)
    assertEquals(plates.health.position, "CENTER")
    local specPlates = stored.characters["Arsilus-Bah"].specs[2].tank.plates
    assertEquals({ specPlates.health.show, specPlates.threat.show, specPlates.target.show }, { false, false, true })
    assertEquals(stored.classProfiles.DRUID.tank.frames, nil)
    assertTrue(stored.legacyImported.tank)
  end)

  it("brings the nameplate section of Healsilus 8 as it was, old points included", function()
    local _, environment = StartTank({
      healsilus = {
        version = 8,
        classProfiles = { DRUID = { plates = { threat = { point = "LEFT", size = 14 }, target = { point = "LEFT" } } } },
      },
    })
    local plates = environment.ArsilusDB.classProfiles.DRUID.tank.plates
    assertEquals(plates.threat.position, "LEFT")
    assertEquals(plates.threat.size, 14)
    assertEquals(plates.threat.point, nil)
    assertEquals(plates.target.position, "BELOW")
  end)

  it("leaves Healsilus data of a newer version as it is", function()
    local ns = LoadDatabase()
    local newer = { version = 9, classProfiles = { DRUID = { frames = { healthOnPlates = false } } } }
    ns.Database.UpgradeLegacy(newer)
    assertEquals(newer.classProfiles.DRUID.plates, nil)
  end)

  it("takes Healsilus data of version 8 or without a version as the latest, without looking at old checkboxes", function()
    local ns = LoadDatabase()
    for _, version in ipairs({ 8, "none" }) do
      local latest = {
        version = version ~= "none" and version or nil,
        classProfiles = { DRUID = { frames = { healthOnPlates = false }, plates = { threat = { size = 14 } } } },
      }
      ns.Database.UpgradeLegacy(latest)
      assertEquals(latest.classProfiles.DRUID.plates, { threat = { size = 14 } }, tostring(version))
    end
    local _, environment = StartTank({
      healsilus = { classProfiles = { DRUID = { plates = { health = { show = false } } } } },
    })
    assertFalse(environment.ArsilusDB.classProfiles.DRUID.tank.plates.health.show)
    assertTrue(environment.ArsilusDB.legacyImported.tank)
  end)

  it("adds no plates to an old Healsilus profile without plate checkboxes", function()
    local ns = LoadDatabase()
    local old = { version = 7, classProfiles = { DRUID = { frames = { showTanks = false } } } }
    ns.Database.UpgradeLegacy(old)
    assertEquals(old.classProfiles.DRUID.plates, nil)
    -- Una casilla que no es un sí o un no no cuenta.
    local broken = { version = 7, classProfiles = { DRUID = { frames = { healthOnPlates = "yes" } } } }
    ns.Database.UpgradeLegacy(broken)
    assertEquals(broken.classProfiles.DRUID.plates, nil)
    -- Ni a un perfil sin frames: un texto HS2: así no trae apartado del tanque que pise el tuyo.
    local withoutFrames = { version = 7, classProfiles = { DRUID = { clicks = { targetOnClick = true } } } }
    ns.Database.UpgradeLegacy(withoutFrames)
    assertEquals(withoutFrames.classProfiles.DRUID.plates, nil)
  end)

  it("keeps what an old profile already had in plates when it brings the checkboxes in", function()
    local ns = LoadDatabase()
    local old = {
      version = 7,
      classProfiles = {
        DRUID = { frames = { healthOnPlates = false }, plates = { health = { size = 14 }, target = { size = 12 } } },
      },
    }
    ns.Database.UpgradeLegacy(old)
    assertEquals(old.classProfiles.DRUID.plates, { health = { size = 14, show = false }, target = { size = 12 } })
  end)

  it("takes the nameplates of a Healsilus profile text, also from its old checkboxes, and none from a text without them", function()
    local addons = StartTank()
    local Serializer = addons.core.Serializer
    local sections = Serializer.Import(Serializer.Encode("HS2:", { frames = { threatOnPlates = false, showPets = true } }))
    assertFalse(sections.tank.plates.threat.show)
    assertTrue(sections.tank.plates.health.show)
    sections = Serializer.Import(Serializer.Encode("HS2:", { plates = { target = { position = "ABOVE", size = 12 } } }))
    assertEquals(sections.tank.plates.target.position, "ABOVE")
    assertEquals(sections.tank.plates.target.size, 12)
    for _, flat in ipairs({ { frames = { showPets = true } }, { clicks = { targetOnClick = true } } }) do
      local imported, failure = Serializer.Import(Serializer.Encode("HS2:", flat))
      assertEquals(imported, nil)
      assertEquals(failure, "nothing for the loaded modules")
    end
  end)
end)
