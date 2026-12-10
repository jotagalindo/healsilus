local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua" }
local EXAMPLE_DEFAULTS = { size = 10, mode = "A" }

-- Apartado de ejemplo: un tamaño entre 1 y 20 y un modo A o B; la clase MAGE trae otros valores de serie.
local function ExampleSpec(Database, overrides)
  local rules = {
    enumFor = function(key)
      if key == "mode" then
        return { A = true, B = true }
      end
      return nil
    end,
    ranges = { size = { 1, 20 } },
  }
  local spec = {
    version = 1,
    profile = {
      defaults = function()
        return { size = 10, mode = "A" }
      end,
      classDefault = function(classToken)
        if classToken == "MAGE" then
          return { size = 15, mode = "B" }
        end
        return nil
      end,
      normalize = function(section, fixes)
        Database.FillDefaults(section, EXAMPLE_DEFAULTS, "example", fixes, rules)
        return section
      end,
      validate = function()
        return true
      end,
    },
    migrations = {},
  }
  for key, value in pairs(overrides or {}) do
    spec[key] = value
  end
  return spec
end

local function Load(saved)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved
  return core, environment
end

local function Sorted(list)
  local copy = {}
  for position, value in ipairs(list) do
    copy[position] = value
  end
  table.sort(copy)
  return copy
end

describe("Database (core)", function()
  it("creates ArsilusDB with the core defaults the first time", function()
    local core, environment = Load(nil)
    local db = core.Database:Initialize()
    assertTrue(environment.ArsilusDB == db)
    assertEquals(db.version, 1)
    assertEquals(db.global.core, { minimap = { angle = 225, hide = false }, debug = false, theme = "flat" })
    assertEquals(db.classProfiles, {})
    assertEquals(db.characters, {})
    assertEquals(db.sectionVersions, {})
    assertEquals(db.migratedFrom, nil)
  end)

  it("keeps a saved general theme and puts an unknown one back to the flat default, noting it", function()
    local core = Load({ version = 1, global = { core = { theme = "vanilla" } } })
    assertEquals(core.Database:Initialize().global.core.theme, "vanilla")
    assertEquals(core.Database.fixes, {})
    local broken = Load({ version = 1, global = { core = { theme = "glass" } } })
    assertEquals(broken.Database:Initialize().global.core.theme, "flat")
    assertEquals(broken.Database.fixes, { "core.theme" })
  end)

  it("repairs characters and keeps only the modules really switched off", function()
    local core = Load({
      version = 1,
      classProfiles = { DRUID = {}, BAD = 1 },
      characters = {
        ["Arsilus-Bah"] = {
          class = 5, useClassProfile = "yes", own = 7, specs = { [1] = {}, [0] = {}, x = 3 },
          disabledModules = { tank = true, bags = "no" },
        },
        broken = 4,
      },
    })
    local db = core.Database:Initialize()
    assertEquals(db.characters["Arsilus-Bah"], {
      useClassProfile = true, useSpecProfiles = false, specs = { [1] = {} }, specNames = {}, disabledModules = { tank = true },
    })
    assertEquals(db.characters.broken, nil)
    assertEquals(db.classProfiles.BAD, nil)
    assertEquals(Sorted(core.Database.fixes), Sorted({
      "characters.own", "characters.specs.0", "characters.specs.x", "characters.broken", "classProfiles.BAD",
    }))
  end)

  it("fills a section registered before loading in every stored profile, with the class default if any", function()
    local core = Load({
      classProfiles = { MAGE = {}, DRUID = { example = { size = 99, mode = "Z" } } },
      characters = { ["Arsilus-Bah"] = { class = "MAGE", own = {}, specs = { [2] = {} } } },
    })
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(db.classProfiles.MAGE.example, { size = 15, mode = "B" })
    assertEquals(db.classProfiles.DRUID.example, { size = 20, mode = "A" })
    assertEquals(db.characters["Arsilus-Bah"].own.example, { size = 15, mode = "B" })
    assertEquals(db.characters["Arsilus-Bah"].specs[2].example, { size = 15, mode = "B" })
    assertEquals(db.sectionVersions.example, 1)
    assertEquals(Sorted(core.Database.fixes), { "example.mode", "example.size" })
  end)

  it("prepares a section registered after loading at once", function()
    local core = Load({ classProfiles = { DRUID = {} } })
    local db = core.Database:Initialize()
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    assertEquals(db.classProfiles.DRUID.example, { size = 10, mode = "A" })
  end)

  it("leaves the sections of modules that are not loaded untouched", function()
    local core = Load({ classProfiles = { DRUID = { other = { anything = "kept" } } }, sectionVersions = { other = 4 } })
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(db.classProfiles.DRUID.other, { anything = "kept" })
    assertEquals(db.sectionVersions.other, 4)
  end)

  it("runs the section migrations from the stored version and saves the new one", function()
    local core = Load({
      sectionVersions = { example = 1 },
      classProfiles = { DRUID = { example = { size = 4, mode = "A" } } },
      global = { example = { count = 0 } },
    })
    core.Database.RegisterSection("example", ExampleSpec(core.Database, {
      version = 3,
      global = {
        normalize = function(global)
          return global
        end,
      },
      migrations = {
        [1] = {
          profile = function(section)
            section.size = section.size + 1
          end,
          global = function(global)
            global.count = global.count + 1
          end,
        },
        [2] = {
          profile = function(section)
            section.size = section.size * 2
          end,
        },
      },
    }))
    local db = core.Database:Initialize()
    assertEquals(db.classProfiles.DRUID.example.size, 10)
    assertEquals(db.global.example.count, 1)
    assertEquals(db.sectionVersions.example, 3)
  end)

  it("keeps every stored part of a section as it was when one of its migrations fails", function()
    local core = Load({
      sectionVersions = { example = 1 },
      classProfiles = { DRUID = { example = { size = 4, mode = "A" } } },
      characters = { ["Arsilus-Bah"] = { class = "DRUID", own = { example = { size = 4, mode = "A", fail = true } } } },
      global = { example = { count = 0 } },
    })
    core.Database.RegisterSection("example", ExampleSpec(core.Database, {
      version = 2,
      global = {
        normalize = function(global)
          return global
        end,
      },
      migrations = {
        [1] = {
          profile = function(section)
            if section.fail then
              error("broken migration")
            end
            section.size = section.size + 1
          end,
          global = function(global)
            global.count = global.count + 1
          end,
        },
      },
    }))
    local db = core.Database:Initialize()
    assertEquals(core.Diagnostics.errors[1].context, "Database:example")
    assertEquals(db.classProfiles.DRUID.example, { size = 4, mode = "A" })
    assertEquals(db.characters["Arsilus-Bah"].own.example, { size = 4, mode = "A", fail = true })
    assertEquals(db.global.example, { count = 0 })
    assertEquals(db.sectionVersions.example, 1)
  end)

  it("records a section saved by a newer version", function()
    local core = Load({ sectionVersions = { example = 5 } })
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(db.sectionVersions.example, 5)
    assertEquals(core.Database.fixes, {
      "section example version 5 is newer than this addon: settings only that version allows may have been reset",
    })
  end)

  it("gives profile migration steps the account part already at the final version", function()
    local seen = {}
    local core = Load({
      sectionVersions = { example = 1 },
      classProfiles = { DRUID = { example = { size = 4, mode = "A" } } },
      global = { example = { count = 0 } },
    })
    local function Record(section, global)
      seen[#seen + 1] = global.count
      section.size = section.size + 1
    end
    local function Count(global)
      global.count = global.count + 1
    end
    core.Database.RegisterSection("example", ExampleSpec(core.Database, {
      version = 3,
      global = {
        normalize = function(global)
          return global
        end,
      },
      migrations = { [1] = { profile = Record, global = Count }, [2] = { profile = Record, global = Count } },
    }))
    local db = core.Database:Initialize()
    assertEquals(seen, { 2, 2 })
    assertEquals(db.global.example, { count = 2 })
    assertEquals(db.classProfiles.DRUID.example.size, 6)
  end)

  it("leaves a failed section out of new profiles so the next session migrates every part exactly once", function()
    local function Spec(core, broken)
      return ExampleSpec(core.Database, {
        version = 2,
        migrations = {
          [1] = {
            profile = function(section)
              if broken and section.mode == "B" then
                error("broken migration")
              end
              section.size = section.size * 2
            end,
          },
        },
      })
    end
    local core = Load({
      sectionVersions = { example = 1 },
      classProfiles = { DRUID = { example = { size = 5, mode = "A" } }, MAGE = { example = { size = 5, mode = "B" } } },
    })
    core.Database.RegisterSection("example", Spec(core, true))
    local first = core.Database:Initialize()
    assertEquals(core.Diagnostics.errors[1].context, "Database:example")
    assertEquals(core.Database.IsReady("example"), false)
    first.classProfiles.PRIEST = core.Database.NewProfile("PRIEST")
    assertEquals(first.classProfiles.PRIEST, {})
    assertEquals(core.Database.EnsureSections(first.classProfiles.PRIEST, "PRIEST"), {})
    assertEquals(first.classProfiles.DRUID.example, { size = 5, mode = "A" })
    assertEquals(first.sectionVersions.example, 1)
    local nextCore = Load(first)
    nextCore.Database.RegisterSection("example", Spec(nextCore, false))
    local db = nextCore.Database:Initialize()
    assertEquals(db.classProfiles.DRUID.example, { size = 10, mode = "A" })
    assertEquals(db.classProfiles.MAGE.example, { size = 10, mode = "B" })
    assertEquals(db.classProfiles.PRIEST.example, { size = 10, mode = "A" })
    assertEquals(db.sectionVersions.example, 2)
    assertEquals(nextCore.Database.IsReady("example"), true)
  end)

  it("says from RegisterSection whether the section is ready", function()
    local core = Load({ classProfiles = { DRUID = {} } })
    assertEquals(core.Database.RegisterSection("example", ExampleSpec(core.Database)), false)
    assertEquals(core.Database.IsReady("example"), false)
    core.Database:Initialize()
    assertEquals(core.Database.IsReady("example"), true)
    assertEquals(core.Database.RegisterSection("other", ExampleSpec(core.Database)), true)
    assertEquals(core.Database.RegisterSection("broken", ExampleSpec(core.Database, {
      profile = {
        defaults = function()
          error("broken defaults")
        end,
      },
    })), false)
    assertEquals(core.Database.IsReady("broken"), false)
    assertEquals(core.Database.IsReady("unknown"), false)
  end)

  it("records a failing section and still prepares the others", function()
    local core = Load({ classProfiles = { DRUID = {} } })
    core.Database.RegisterSection("broken", ExampleSpec(core.Database, {
      profile = {
        defaults = function()
          error("broken defaults")
        end,
      },
    }))
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(core.Diagnostics.errors[1].context, "Database:broken")
    assertEquals(db.classProfiles.DRUID.example, { size = 10, mode = "A" })
  end)

  it("refuses a section registered twice or without a version", function()
    local core = Load(nil)
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    assertEquals(pcall(core.Database.RegisterSection, "example", ExampleSpec(core.Database)), false)
    assertEquals(pcall(core.Database.RegisterSection, "other", ExampleSpec(core.Database, { version = 0 })), false)
  end)

  it("builds new profiles and fills only the sections a profile lacks", function()
    local core = Load(nil)
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    core.Database:Initialize()
    assertEquals(core.Database.NewProfile("MAGE"), { example = { size = 15, mode = "B" } })
    local profile = { example = { size = 3, mode = "B" }, other = 1 }
    assertTrue(core.Database.EnsureSections(profile, "DRUID") == profile)
    assertEquals(profile, { example = { size = 3, mode = "B" }, other = 1 })
    assertEquals(core.Database.EnsureSections({}, "DRUID"), { example = { size = 10, mode = "A" } })
  end)

  it("fills defaults without mixing opaque tables, and fixes enums and ranges", function()
    local core = Load(nil)
    local fixes = {}
    local target = { list = { 7 }, size = 50, mode = "Z", nested = { flag = "x" } }
    core.Database.FillDefaults(target, { list = { 1 }, size = 10, mode = "A", nested = { flag = true }, extra = { 1 } },
      "", fixes, {
        opaque = { list = true },
        enumFor = function(key)
          return key == "mode" and { A = true } or nil
        end,
        ranges = { size = { 1, 20 } },
      })
    assertEquals(target, { list = { 7 }, size = 20, mode = "A", nested = { flag = true }, extra = { 1 } })
    assertEquals(Sorted(fixes), { "mode", "nested.flag", "size" })
  end)

  it("names numeric keys in fix paths, resets NaN once and works without rules", function()
    local core = Load(nil)
    local fixes = {}
    local target = { [1] = "x", list = { [2] = "y" }, size = 0 / 0 }
    core.Database.FillDefaults(target, { [1] = 5, list = { [2] = 7 }, size = 10 }, "", fixes, nil)
    assertEquals(target, { [1] = 5, list = { [2] = 7 }, size = 10 })
    assertEquals(Sorted(fixes), { "1", "list.2", "size" })
    core.Database.FillDefaults(target, { [1] = 5, list = { [2] = 7 }, size = 10 }, "", fixes, nil)
    assertEquals(#fixes, 3)
  end)

  it("removes fields that no longer exist, inside tables too, and names each one in the fixes", function()
    local core = Load(nil)
    local fixes = {}
    local values = { mode = "A", ghost = 1, nested = { flag = true, color = "red", deeper = { size = 3, old = 2 } } }
    core.Database.RemoveUnknownFields(values, { mode = "A", nested = { flag = true, deeper = { size = 1 } } },
      "finder", fixes)
    assertEquals(values, { mode = "A", nested = { flag = true, deeper = { size = 3 } } })
    assertEquals(Sorted(fixes), { "finder.ghost", "finder.nested.color", "finder.nested.deeper.old" })
    local rootFixes = {}
    local root = { kept = {}, gone = true }
    core.Database.RemoveUnknownFields(root, { kept = {} }, "", rootFixes)
    assertEquals({ root, rootFixes }, { { kept = {} }, { "gone" } })
  end)

  it("checks imported fields strictly: known names, the default's type, allowed values, inside tables too", function()
    local core = Load(nil)
    local defaults = { list = { 1 }, mode = "A", nested = { flag = true, size = 10 } }
    local rules = {
      opaque = { list = true },
      enumFor = function(key)
        return key == "mode" and { A = true, B = true } or nil
      end,
    }
    local function Check(values)
      return { core.Database.CheckFields(values, defaults, rules, "") }
    end
    assertEquals(Check({}), { true })
    assertEquals(Check({ list = { "anything", 7 }, mode = "B", nested = { size = 99 } }), { true })
    assertEquals(Check("not a table"), { false, "profile" })
    assertEquals(Check({ ghost = 1 }), { false, "ghost" })
    assertEquals(Check({ mode = 3 }), { false, "mode" })
    assertEquals(Check({ mode = "Z" }), { false, "mode" })
    assertEquals(Check({ list = "x" }), { false, "list" })
    assertEquals(Check({ nested = true }), { false, "nested" })
    assertEquals(Check({ nested = { flag = "yes" } }), { false, "nested.flag" })
    assertEquals(Check({ nested = { color = "red" } }), { false, "nested.color" })
    assertEquals({ core.Database.CheckFields({ flag = 1 }, { flag = true }, nil, "frames") }, { false, "frames.flag" })
    assertEquals({ core.Database.CheckFields(5, { flag = true }, nil, "frames") }, { false, "frames" })
  end)

  it("gives the modules one size and offset range for their texts", function()
    local core = Load(nil)
    assertEquals(core.Database.TEXT_RANGES, { size = { 6, 24 }, x = { -60, 60 }, y = { -60, 60 } })
  end)
end)
