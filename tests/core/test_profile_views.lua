local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua", "Arsilus/Core/Profiles.lua" }

-- Apartado de ejemplo con un campo de serie. overrides cambia la versión o las migraciones.
local function Section(defaults, overrides)
  local spec = {
    version = 1,
    profile = {
      defaults = function()
        local copy = {}
        for key, value in pairs(defaults) do
          copy[key] = value
        end
        return copy
      end,
      normalize = function(section)
        return section
      end,
      validate = function()
        return true
      end,
    },
  }
  for key, value in pairs(overrides or {}) do
    spec[key] = value
  end
  return spec
end

local function Start(saved)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved
  core.Database.RegisterSection("first", Section({ value = 1 }))
  core.Database.RegisterSection("second", Section({ value = 2 }))
  core.Database:Initialize()
  return core, environment
end

-- Como Start, pero el apartado "second" está guardado en su versión 1 y su migración a la 2 falla: queda sin
-- preparar en esta sesión.
local function StartWithFailedSecond(saved)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  saved.sectionVersions = { first = 1, second = 1 }
  environment.ArsilusDB = saved
  core.Database.RegisterSection("first", Section({ value = 1 }))
  core.Database.RegisterSection("second", Section({ value = 2 }, {
    version = 2,
    migrations = {
      [1] = {
        profile = function()
          error("broken migration")
        end,
      },
    },
  }))
  core.Database:Initialize()
  return core, environment
end

describe("Profile views", function()
  it("shows each module only its section, false before a profile is chosen", function()
    local core = Start(nil)
    local view = core.Profiles:View("first")
    assertEquals(view.active, false)
    core.Profiles:Initialize()
    assertTrue(view.active == core.Profiles.active.first)
    assertEquals(view.active, { value = 1 })
    assertEquals(view.source, "class")
    assertTrue(core.Profiles:View("first") == view)
  end)

  it("updates the views before announcing a new profile", function()
    local core = Start(nil)
    local view = core.Profiles:View("second")
    core.Profiles:Initialize()
    local seen
    core.Events:Register("PROFILE_CHANGED", function()
      seen = view.active
    end)
    core.Profiles:ReplaceEditing({ second = { value = 9 } })
    assertEquals(seen, { value = 9 })
  end)

  it("moves the views to the spec or own profile that becomes active", function()
    local core, environment = Start(nil)
    local view = core.Profiles:View("first")
    core.Profiles:Initialize()
    local seen = {}
    core.Events:Register("PROFILE_CHANGED", function()
      seen[#seen + 1] = view.active
    end)
    local character = environment.ArsilusDB.characters["Arsilus-Bah"]
    core.Profiles:SetUseSpecProfiles(true)
    assertTrue(view.active == character.specs[1].first)
    assertTrue(seen[1] == character.specs[1].first)
    assertTrue(view.active ~= environment.ArsilusDB.classProfiles.DRUID.first)
    character.specs[2] = { first = { value = 6 } }
    environment.__state.specGroup = 2
    core.Profiles:Refresh()
    assertTrue(view.active == character.specs[2].first)
    assertTrue(seen[2] == character.specs[2].first)
    core.Profiles:SetUseSpecProfiles(false)
    core.Profiles:SetUseClassProfile(false)
    assertTrue(view.active == character.own.first)
    assertTrue(seen[#seen] == character.own.first)
    assertTrue(view.active ~= environment.ArsilusDB.classProfiles.DRUID.first)
  end)

  it("shows a section registered after the profile was chosen from the next refresh", function()
    local core = Start(nil)
    local view = core.Profiles:View("late")
    core.Profiles:Initialize()
    assertEquals(view.active, false)
    core.Database.RegisterSection("late", Section({ value = 3 }))
    core.Profiles:Refresh()
    assertTrue(view.active == core.Profiles.active.late)
    assertEquals(view.active, { value = 3 })
  end)

  it("gives the active profile the registered sections it lacks", function()
    local core = Start({ classProfiles = { DRUID = { first = { value = 5 } } } })
    core.Profiles:Initialize()
    core.Profiles:ReplaceEditing({ first = { value = 7 } })
    assertEquals(core.Profiles.active, { first = { value = 7 }, second = { value = 2 } })
  end)

  it("imports sections over a copy of the active profile and keeps the others", function()
    local core = Start({ classProfiles = { DRUID = { first = { value = 5 }, unloaded = { kept = true } } } })
    core.Profiles:Initialize()
    local before = core.Profiles.active
    core.Profiles:ImportSections({ first = { value = 8 } })
    assertTrue(core.Profiles.active ~= before)
    assertEquals(core.Profiles.active, { first = { value = 8 }, second = { value = 2 }, unloaded = { kept = true } })
    assertEquals(before.first, { value = 5 })
  end)

  it("creates the character record with its module switches", function()
    local core = Start(nil)
    core.Profiles:Initialize()
    assertEquals(core.Database.db.characters["Arsilus-Bah"], {
      class = "DRUID", useClassProfile = true, useSpecProfiles = false, specs = {}, specNames = {}, disabledModules = {},
    })
  end)

  it("resets to a new profile with every registered section", function()
    local core = Start(nil)
    core.Profiles:Initialize()
    core.Profiles:ReplaceEditing({ first = { value = 3 }, second = { value = 4 } })
    core.Profiles:ResetEditing()
    assertEquals(core.Profiles.active, { first = { value = 1 }, second = { value = 2 } })
  end)

  it("keeps the parts of modules that are not loaded when resetting, copying or replacing", function()
    local core = Start({ classProfiles = { DRUID = { first = { value = 5 }, unloaded = { kept = true } } } })
    core.Profiles:Initialize()
    core.Profiles:ResetEditing()
    assertEquals(core.Profiles.active, { first = { value = 1 }, second = { value = 2 }, unloaded = { kept = true } })
    core.Profiles:CopyFrom({ first = { value = 6 }, unloaded = { other = true }, missing = { added = true } })
    assertEquals(core.Profiles.active, { first = { value = 6 }, second = { value = 2 }, unloaded = { kept = true } })
    core.Profiles:ReplaceEditing({ first = { value = 4 } })
    assertEquals(core.Profiles.active, { first = { value = 4 }, second = { value = 2 }, unloaded = { kept = true } })
  end)

  it("shows no profile to the module whose section failed to prepare", function()
    local core = StartWithFailedSecond({ classProfiles = { DRUID = { first = { value = 5 }, second = { value = 20 } } } })
    local failedView = core.Profiles:View("second")
    core.Profiles:Initialize()
    assertEquals(core.Diagnostics.errors[1].context, "Database:second")
    assertEquals(failedView.active, false)
    assertEquals(core.Profiles:View("first").active, { value = 5 })
    assertEquals(core.Profiles:View("unknown").active, false)
  end)

  it("never creates or changes the part of a section that failed to prepare", function()
    local core, environment = StartWithFailedSecond({
      classProfiles = { DRUID = { first = { value = 5 }, second = { value = 20 } } },
    })
    core.Profiles:Initialize()
    local stored = environment.ArsilusDB
    assertEquals(core.Profiles.active, { first = { value = 5 }, second = { value = 20 } })
    core.Profiles:ResetEditing()
    assertEquals(stored.classProfiles.DRUID, { first = { value = 1 }, second = { value = 20 } })
    core.Profiles:CopyFrom({ first = { value = 6 }, second = { value = 99 } })
    assertEquals(stored.classProfiles.DRUID, { first = { value = 6 }, second = { value = 20 } })
    core.Profiles:ReplaceEditing({ first = { value = 4 }, second = { value = 98 } })
    assertEquals(stored.classProfiles.DRUID, { first = { value = 4 }, second = { value = 20 } })
    local ok, failure = pcall(core.Profiles.ImportSections, core.Profiles, { first = { value = 7 }, second = { value = 97 } })
    assertEquals(ok, false)
    assertTrue(string.find(tostring(failure), "section second is not ready", 1, true) ~= nil, tostring(failure))
    assertEquals(stored.classProfiles.DRUID, { first = { value = 4 }, second = { value = 20 } })
    local created = core.Profiles.Resolve(stored, "Sacer-Bah", "PRIEST", 1)
    assertEquals(created, { first = { value = 1 } })
    assertEquals(stored.sectionVersions.second, 1)
  end)

  it("leaves a failed section out of a profile that lacked it", function()
    local core, environment = StartWithFailedSecond({
      classProfiles = { DRUID = { first = { value = 5 } }, MAGE = { first = { value = 1 }, second = { value = 20 } } },
    })
    core.Profiles:Initialize()
    assertEquals(core.Diagnostics.errors[1].context, "Database:second")
    core.Profiles:SetUseSpecProfiles(true)
    core.Profiles:ReplaceEditing({ first = { value = 3 }, second = { value = 96 } })
    local stored = environment.ArsilusDB
    assertEquals(stored.characters["Arsilus-Bah"].specs[1], { first = { value = 3 } })
    assertEquals(stored.classProfiles.DRUID, { first = { value = 5 } })
    assertEquals(stored.classProfiles.MAGE.second, { value = 20 })
  end)
end)
