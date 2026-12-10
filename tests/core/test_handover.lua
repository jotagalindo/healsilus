local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua" }

local function Legacy()
  return {
    version = 8, debug = true, minimap = { angle = 90, hide = true },
    classProfiles = { DRUID = { frames = { showPets = true }, plates = { threat = { show = false } } } },
    characters = {
      ["Arsilus-Bah"] = {
        class = "DRUID", useClassProfile = false, useSpecProfiles = true,
        own = { plates = { health = { show = false } } }, specs = { [2] = { plates = {} } },
      },
    },
    disabledCharacters = { ["Arsilus-Bah"] = true, ["Gone-Bah"] = true, ["Other-Bah"] = false },
    styles = { Mine = {}, Yours = {} },
  }
end

-- Apartado "tank" de prueba: guarda en la cuenta cuántos estilos había y marca lo que pasa por sus pasos.
local function TankSpec(version)
  return {
    version = version or 1,
    profile = {
      defaults = function()
        return {}
      end,
      normalize = function(section)
        return section
      end,
      validate = function()
        return true
      end,
    },
    global = {
      normalize = function(global)
        return global
      end,
    },
    migrations = {
      [1] = {
        profile = function(section)
          section.migrated = true
        end,
      },
    },
    legacy = {
      upgrade = function(copy)
        copy.upgraded = true
      end,
      global = function(copy)
        local count = 0
        for _ in pairs(copy.styles) do
          count = count + 1
        end
        return { styles = count, upgraded = copy.upgraded }
      end,
    },
  }
end

local function Start(saved, legacy, register)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved
  environment.HealsilusDB = legacy
  if register then
    core.Database.RegisterSection("tank", register)
  end
  return core.Database:Initialize(), core, environment
end

describe("Handover", function()
  it("knows the last Healsilus version and its old nameplate checkboxes", function()
    local _, core = Start(nil, nil)
    assertEquals(core.Handover.LEGACY_VERSION, 8)
    assertEquals(core.Handover.PLATE_FLAGS, { health = "healthOnPlates", threat = "threatOnPlates", target = "plateLooseWarning" })
  end)

  it("does nothing without HealsilusDB", function()
    local db = Start(nil, nil, TankSpec())
    assertEquals(db.migratedFrom, nil)
    assertEquals(db.legacyImported, {})
  end)

  it("copies characters, empty profile slots, switched-off characters, minimap and debug", function()
    local db = Start(nil, Legacy())
    assertEquals(db.migratedFrom, "HealsilusDB")
    assertEquals(db.classProfiles, { DRUID = {} })
    assertEquals(db.characters["Arsilus-Bah"], {
      class = "DRUID", useClassProfile = false, useSpecProfiles = true, own = {}, specs = { [2] = {} }, specNames = {},
      disabledModules = { healing = true },
    })
    assertEquals(db.characters["Gone-Bah"].disabledModules, { healing = true })
    assertEquals(db.characters["Other-Bah"], nil)
    assertEquals(db.global.core, { minimap = { angle = 90, hide = true }, debug = true, theme = "flat" })
  end)

  it("brings each module's part of every profile the first time it loads, then migrates it", function()
    local db = Start(nil, Legacy(), TankSpec(2))
    assertEquals(db.classProfiles.DRUID.tank, { plates = { threat = { show = false } }, migrated = true })
    assertEquals(db.classProfiles.DRUID.healing, nil)
    assertEquals(db.characters["Arsilus-Bah"].own.tank, { plates = { health = { show = false } }, migrated = true })
    assertEquals(db.characters["Arsilus-Bah"].specs[2].tank, { plates = {}, migrated = true })
    assertEquals(db.global.tank, { styles = 2, upgraded = true })
    assertEquals(db.sectionVersions.tank, 2)
    assertEquals(db.legacyImported, { tank = true })
  end)

  it("never changes HealsilusDB", function()
    local legacy = Legacy()
    local _, core = Start(nil, legacy, TankSpec())
    local expected = Legacy()
    assertEquals(legacy, expected)
    assertTrue(core.Handover.Legacy() == legacy)
  end)

  it("does not import again once the section exists", function()
    local first = Start(nil, Legacy(), TankSpec())
    local changed = Legacy()
    changed.classProfiles.DRUID.plates.threat.show = true
    local db = Start(first, changed, TankSpec())
    assertEquals(db.classProfiles.DRUID.tank.plates.threat.show, false)
  end)

  it("imports a module that loads in a later session", function()
    local first = Start(nil, Legacy())
    assertEquals(first.classProfiles.DRUID.tank, nil)
    local db = Start(first, Legacy(), TankSpec())
    assertEquals(db.classProfiles.DRUID.tank.plates, { threat = { show = false } })
    assertEquals(db.legacyImported, { tank = true })
  end)

  it("imports nothing of a module whose legacy step fails, and tries again in the next session", function()
    local broken = TankSpec()
    broken.legacy.global = function()
      error("broken legacy global")
    end
    local first, core = Start(nil, Legacy(), broken)
    assertEquals(core.Diagnostics.errors[1].context, "Database:tank")
    assertEquals(first.classProfiles.DRUID, {})
    assertEquals(first.characters["Arsilus-Bah"].own, {})
    assertEquals(first.global.tank, nil)
    assertEquals(first.sectionVersions.tank, nil)
    assertEquals(first.legacyImported, {})
    local db = Start(first, Legacy(), TankSpec())
    assertEquals(db.classProfiles.DRUID.tank, { plates = { threat = { show = false } } })
    assertEquals(db.global.tank, { styles = 2, upgraded = true })
    assertEquals(db.legacyImported, { tank = true })
  end)

  it("never imports a section again once it was imported, even if its version entry is lost", function()
    local first = Start(nil, Legacy(), TankSpec())
    first.classProfiles.DRUID.tank.plates.threat.show = true
    first.sectionVersions.tank = 0
    local second, core = Start(first, Legacy(), TankSpec())
    assertEquals(second.classProfiles.DRUID.tank.plates.threat.show, true)
    assertEquals(core.Database.fixes, { "sectionVersions.tank" })
    second.sectionVersions.tank = nil
    local db = Start(second, Legacy(), TankSpec())
    assertEquals(db.classProfiles.DRUID.tank.plates.threat.show, true)
  end)

  it("warns when a module first loads after a handover without HealsilusDB", function()
    local first = Start(nil, Legacy())
    local db, core = Start(first, nil, TankSpec())
    assertEquals(core.Database.fixes, { "section tank: HealsilusDB not loaded, Healsilus settings not brought over" })
    assertEquals(db.legacyImported, {})
    assertEquals(db.classProfiles.DRUID.tank, {})
  end)

  it("leaves ArsilusDB unset when the handover fails, so the next session tries again", function()
    local environment = Stubs.NewEnvironment()
    local core = Loader.LoadAddons(environment, FILES).core
    environment.HealsilusDB = setmetatable({}, {
      __index = function()
        error("unreadable HealsilusDB")
      end,
    })
    assertEquals(pcall(core.Database.Initialize, core.Database), false)
    assertEquals(rawget(environment, "ArsilusDB"), nil)
  end)

  it("splits a Healsilus profile into sections and names a field it does not know", function()
    local _, core = Start(nil, nil)
    local sections = core.Handover.SplitProfile({ bindings = {}, frames = { locked = true }, plates = {} }, {})
    assertEquals(sections, { healing = { bindings = {}, frames = { locked = true } }, tank = { plates = {} } })
    assertEquals(core.Handover.SplitProfile({ bindings = {} }, {}), { healing = { bindings = {} } })
    local missing, field = core.Handover.SplitProfile({ bindings = {}, strange = 1 }, {})
    assertEquals(missing, nil)
    assertEquals(field, "strange")
  end)

  it("runs each module's legacy steps on its own copy of a Healsilus profile before taking its part", function()
    local _, core = Start(nil, nil)
    local seen = {}
    -- Como el paso v7 → v8: el tanque saca plates de una casilla de frames y la curación la quita.
    local specs = {
      tank = {
        legacy = {
          upgrade = function(copy)
            seen[#seen + 1] = copy.version
            core.Handover.EachLegacyProfile(copy, function(profile)
              profile.plates = { health = { show = profile.frames.healthOnPlates } }
            end)
          end,
        },
      },
      healing = {
        legacy = {
          upgrade = function(copy)
            core.Handover.EachLegacyProfile(copy, function(profile)
              profile.frames.healthOnPlates = nil
            end)
          end,
        },
      },
    }
    local flat = { frames = { healthOnPlates = false, locked = true } }
    local sections = core.Handover.SplitProfile(flat, specs)
    assertEquals(sections, {
      healing = { frames = { locked = true } }, tank = { plates = { health = { show = false } } },
    })
    assertEquals(seen, { core.Handover.PROFILE_TEXT_VERSION })
    assertEquals(flat, { frames = { healthOnPlates = false, locked = true } })
  end)
end)
