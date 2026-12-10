local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertNil

local function LoadSerializer()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus/Core/Serializer.lua" }).core
end

describe("Serializer Base64", function()
  it("encodes the RFC 4648 test vectors", function()
    local ns = LoadSerializer()
    local vectors = { [""] = "", f = "Zg==", fo = "Zm8=", foo = "Zm9v", foob = "Zm9vYg==", fooba = "Zm9vYmE=", foobar = "Zm9vYmFy" }
    for plain, encoded in pairs(vectors) do
      assertEquals(ns.Serializer.EncodeBase64(plain), encoded)
      assertEquals(ns.Serializer.DecodeBase64(encoded), plain)
    end
  end)

  it("round-trips every byte value", function()
    local ns = LoadSerializer()
    local bytes = {}
    for code = 0, 255 do
      bytes[#bytes + 1] = string.char(code)
    end
    local data = table.concat(bytes)
    assertEquals(ns.Serializer.DecodeBase64(ns.Serializer.EncodeBase64(data)), data)
  end)

  it("rejects invalid characters, lengths and padding", function()
    local ns = LoadSerializer()
    assertNil(ns.Serializer.DecodeBase64("Zm9*"))
    assertNil(ns.Serializer.DecodeBase64("Zm9"))
    assertNil(ns.Serializer.DecodeBase64("Z=9v"))
    assertNil(ns.Serializer.DecodeBase64("Zg==Zm9v"))
  end)
end)

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Profiles.lua", "Arsilus/Core/Serializer.lua" }

-- Apartado "tank" de prueba (version 2): { plates = { show = booleano } }; la migración 1 → 2 pasa
-- plates.visible a plates.show.
local function TankSpec()
  return {
    version = 2,
    profile = {
      defaults = function()
        return { plates = { show = true } }
      end,
      normalize = function(section)
        if type(section.plates) ~= "table" then
          section.plates = {}
        end
        if type(section.plates.show) ~= "boolean" then
          section.plates.show = true
        end
        return section
      end,
      validate = function(section)
        for key, value in pairs(section) do
          if key ~= "plates" or type(value) ~= "table" then
            return false, tostring(key)
          end
          for field, setting in pairs(value) do
            if field ~= "show" or type(setting) ~= "boolean" then
              return false, "plates." .. tostring(field)
            end
          end
        end
        return true
      end,
    },
    migrations = {
      [1] = {
        profile = function(section)
          if type(section.plates) == "table" then
            section.plates.show, section.plates.visible = section.plates.visible, nil
          end
        end,
      },
    },
  }
end

-- saved: ArsilusDB guardado (nada si se omite). Devuelve el núcleo y el entorno.
local function StartProfiles(spec, saved)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved or false
  core.Database.RegisterSection("tank", spec or TankSpec())
  core.Database:Initialize()
  core.Profiles:Initialize()
  return core, environment
end

local function AssertRefused(core, text, reason)
  local sections, failure = core.Serializer.Import(text)
  assertNil(sections, reason)
  assertTrue(string.find(tostring(failure), reason, 1, true) ~= nil, reason .. " / " .. tostring(failure))
end

describe("Serializer profiles", function()
  it("round-trips the sections of the active profile with their versions", function()
    local core = StartProfiles()
    core.Profiles.active.tank.plates.show = false
    local text = core.Serializer.Export(core.Profiles.active)
    assertEquals(string.sub(text, 1, 4), "AR1:")
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
    assertEquals(core.Serializer.Export(core.Profiles.active), core.Serializer.Export(core.DeepCopy(core.Profiles.active)))
  end)

  it("migrates a section exported by an older version", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("AR1:", {
      versions = { tank = 1 }, sections = { tank = { plates = { visible = false } } },
    })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
  end)

  it("refuses a section from a newer version or with a bad version", function()
    local core = StartProfiles()
    local newer = core.Serializer.Encode("AR1:", { versions = { tank = 3 }, sections = { tank = {} } })
    assertEquals(select(2, core.Serializer.Import(newer)), "profile from a newer version")
    local bad = core.Serializer.Encode("AR1:", { versions = { tank = "x" }, sections = { tank = {} } })
    assertEquals(select(2, core.Serializer.Import(bad)), "invalid field: versions.tank")
  end)

  it("ignores sections of modules that are not loaded and says when nothing is left", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("AR1:", {
      versions = { tank = 2, bank = 1 }, sections = { tank = { plates = { show = true } }, bank = { x = 1 } },
    })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = true } } })
    local only = core.Serializer.Encode("AR1:", { versions = { bank = 1 }, sections = { bank = {} } })
    assertEquals(select(2, core.Serializer.Import(only)), "nothing for the loaded modules")
  end)

  it("imports a Healsilus profile by splitting it into sections", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("HS2:", { plates = { visible = false } })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
    local unknown = core.Serializer.Encode("HS2:", { strange = {} })
    assertEquals(select(2, core.Serializer.Import(unknown)), "invalid field: strange")
  end)

  it("brings a Healsilus profile through each module's legacy steps first", function()
    local spec = TankSpec()
    local seenVersions = {}
    -- Como el paso v7 → v8 de Healsilus: una casilla de frames pasa a plates (todavía en la forma de la versión 1
    -- del apartado, plates.visible).
    spec.legacy = {
      upgrade = function(copy)
        seenVersions[#seenVersions + 1] = copy.version
        for _, profile in pairs(copy.classProfiles) do
          if type(profile.frames) == "table" then
            profile.plates = { visible = profile.frames.plateFlag }
            profile.frames.plateFlag = nil
          end
        end
      end,
    }
    local core = StartProfiles(spec)
    local text = core.Serializer.Encode("HS2:", { frames = { plateFlag = false } })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
    assertEquals(seenVersions, { core.Handover.PROFILE_TEXT_VERSION })
  end)

  it("names the offending field of an invalid section", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("AR1:", {
      versions = { tank = 2 }, sections = { tank = { plates = { show = "yes" } } },
    })
    assertEquals(select(2, core.Serializer.Import(text)), "invalid field: plates.show")
  end)

  it("refuses a section whose module could not be prepared this session", function()
    local broken = TankSpec()
    broken.migrations[1].profile = function()
      error("broken step")
    end
    local core = StartProfiles(broken, {
      sectionVersions = { tank = 1 }, classProfiles = { DRUID = { tank = { plates = { visible = true } } } },
    })
    assertTrue(core.Database.failed.tank)
    AssertRefused(core, core.Serializer.Encode("AR1:", {
      versions = { tank = 2 }, sections = { tank = { plates = { show = false } } },
    }), "section not available: tank")
    AssertRefused(core, core.Serializer.Encode("HS2:", { plates = {} }), "section not available: tank")
  end)

  it("gives the steps of a section a copy of its account part, or nil if it has none", function()
    local seen = {}
    local withAccount = TankSpec()
    withAccount.global = {
      normalize = function(global)
        if type(global.count) ~= "number" then
          global.count = 0
        end
      end,
    }
    local migrate = withAccount.migrations[1].profile
    withAccount.migrations[1].profile = function(section, global)
      seen[#seen + 1] = type(global)
      if global then
        global.count = global.count + 1
      end
      migrate(section)
    end
    local core = StartProfiles(withAccount)
    local text = core.Serializer.Encode("AR1:", { versions = { tank = 1 }, sections = { tank = { plates = {} } } })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = true } } })
    assertEquals(core.Database.db.global.tank, { count = 0 })
    local withoutAccount = TankSpec()
    withoutAccount.migrations[1].profile = withAccount.migrations[1].profile
    local other = StartProfiles(withoutAccount)
    assertEquals(other.Serializer.Import(text), { tank = { plates = { show = true } } })
    assertEquals(seen, { "table", "nil" })
  end)

  it("turns an error in a module's steps into a reason, records it and raises nothing", function()
    local brokenValidate = TankSpec()
    brokenValidate.profile.validate = function()
      error("validate exploded")
    end
    local core = StartProfiles(brokenValidate)
    AssertRefused(core, core.Serializer.Encode("AR1:", { versions = { tank = 2 }, sections = { tank = {} } }),
      "module tank could not read it: ")
    local errors = core.Diagnostics.errors
    assertEquals(errors[#errors].context, "Serializer:tank")
    assertTrue(string.find(errors[#errors].message, "validate exploded", 1, true) ~= nil, errors[#errors].message)
    local brokenLegacy = TankSpec()
    brokenLegacy.legacy = {
      upgrade = function()
        error("legacy exploded")
      end,
    }
    local other = StartProfiles(brokenLegacy)
    AssertRefused(other, other.Serializer.Encode("HS2:", { plates = {} }), "a module could not read it: ")
    AssertRefused(other, other.Serializer.Encode("HS2:", { plates = {} }), "legacy exploded")
    local otherErrors = other.Diagnostics.errors
    assertEquals(otherErrors[#otherErrors].context, "Serializer:Healsilus")
    assertTrue(string.find(otherErrors[#otherErrors].message, "legacy exploded", 1, true) ~= nil)
  end)

  it("names the section whose normalize does not give a section back, and records it", function()
    local spec = TankSpec()
    local core = StartProfiles(spec)
    spec.profile.normalize = function()
      return nil
    end
    AssertRefused(core, core.Serializer.Encode("AR1:", { versions = { tank = 2 }, sections = { tank = {} } }),
      "module tank could not read it: ")
    local errors = core.Diagnostics.errors
    assertEquals(errors[#errors].context, "Serializer:tank")
  end)

  it("never runs the legacy steps of a section that is not ready", function()
    local broken = TankSpec()
    broken.migrations[1].profile = function()
      error("broken step")
    end
    broken.legacy = {
      upgrade = function()
        error("legacy exploded")
      end,
    }
    local core = StartProfiles(broken, {
      sectionVersions = { tank = 1 }, classProfiles = { DRUID = { tank = { plates = { visible = true } } } },
    })
    local sections, failure = core.Serializer.Import(core.Serializer.Encode("HS2:", { plates = {} }))
    assertEquals(sections, nil)
    assertEquals(failure, "section not available: tank")
  end)

  it("exports only the sections that are tables", function()
    local core = StartProfiles()
    local text = core.Serializer.Export({ tank = 5 })
    assertEquals(core.Serializer.Decode(text, "AR1:"), { versions = {}, sections = {} })
  end)

  it("explains that a profile from the first beta cannot be imported", function()
    local core = StartProfiles()
    assertEquals(select(2, core.Serializer.Import("HS1:" .. core.Serializer.EncodeBase64("{}"))), "profile from an older version")
  end)

  it("ignores whitespace and line breaks pasted with the text", function()
    local core = StartProfiles()
    local text = core.Serializer.Export(core.Profiles.active)
    local spaced = string.sub(text, 1, 10) .. "\n  " .. string.sub(text, 11)
    assertTrue(core.Serializer.Import(spaced) ~= nil)
  end)

  it("rejects text that is not an Arsilus profile", function()
    local core = StartProfiles()
    for _, case in ipairs({
      { "", "empty" },
      { "hello", "not an Arsilus profile" },
      { "AR1:" .. core.Serializer.EncodeBase64("s5:ab"), "corrupted data" },
      { "AR1:" .. core.Serializer.EncodeBase64("{}t"), "trailing data" },
      { "AR1:" .. core.Serializer.EncodeBase64("{}"), "invalid field: profile" },
    }) do
      local sections, failure = core.Serializer.Import(case[1])
      assertEquals(sections, nil, case[1])
      assertTrue(string.find(failure, case[2], 1, true) ~= nil, case[2] .. " / " .. tostring(failure))
    end
  end)

  it("rejects malformed, truncated, oversized and mistyped text without changing anything", function()
    local core = StartProfiles()
    local Serializer = core.Serializer
    local saved = core.DeepCopy(core.Database.db)
    local text = Serializer.Export(core.Profiles.active)
    for _, case in ipairs({
      { 42, "empty" },
      { "AR1:****", "corrupted text" },
      { string.sub(text, 1, #text - 1), "corrupted text" },
      { string.sub(text, 1, #text - 4), "corrupted data" },
      { "AR1:" .. string.rep("A", 200000), "too long" },
      { "AR1:" .. Serializer.EncodeBase64("s2:ab"), "invalid field: profile" },
      { Serializer.Encode("AR1:", { versions = {}, sections = 5 }), "invalid field: profile" },
      { Serializer.Encode("AR1:", { versions = { tank = 2 }, sections = { tank = "off" } }), "invalid field: tank" },
      { Serializer.Encode("AR1:", { versions = {}, sections = { tank = {} } }), "invalid field: versions.tank" },
      { Serializer.Encode("AR1:", { versions = { tank = 0 }, sections = { tank = {} } }), "invalid field: versions.tank" },
      { Serializer.Encode("AR1:", { versions = { tank = 1.5 }, sections = { tank = {} } }), "invalid field: versions.tank" },
      { "HS2:****", "corrupted text" },
      { "HS2:" .. Serializer.EncodeBase64("s2:ab"), "invalid field: profile" },
      { Serializer.Encode("HS2:", { plates = 5 }), "invalid field: plates" },
    }) do
      AssertRefused(core, case[1], case[2])
    end
    assertEquals(core.Database.db, saved)
  end)

  it("refuses values it cannot represent and limits nesting depth on import", function()
    local core = StartProfiles()
    assertEquals(pcall(core.Serializer.Encode, "AR1:", { callback = function() end }), false)
    assertEquals(pcall(core.Serializer.Encode, "AR1:", { value = math.huge }), false)
    local deep = "{}"
    for _ = 1, 30 do
      deep = "{s1:a" .. deep .. "}"
    end
    local sections, failure = core.Serializer.Import("AR1:" .. core.Serializer.EncodeBase64(deep))
    assertEquals(sections, nil)
    assertTrue(string.find(failure, "too deep", 1, true) ~= nil, failure)
  end)
end)

-- La pestaña Perfiles con sus diálogos capturados: TextDialog no se abre y Confirm guarda la acción en popups.
local function StartProfilesTab()
  local environment = Stubs.NewEnvironment()
  local popups = {}
  environment.StaticPopup_Show = function(name, message, _, action)
    popups[#popups + 1] = { name = name, message = message, action = action }
  end
  local core = Loader.LoadAddons(environment, FILES).core
  Loader.LoadAddons(environment, { "Arsilus/UI/Theme.lua", "Arsilus/UI/Themes/Flat.lua", "Arsilus/UI/Themes/Vanilla.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua", "Arsilus/UI/TabProfiles.lua" })
  environment.ArsilusDB = false
  core.Database.RegisterSection("tank", TankSpec())
  core.Database:Initialize()
  core.Profiles:Initialize()
  return core, environment, popups
end

describe("Profiles tab import", function()
  it("prints why a text cannot be imported and asks nothing", function()
    local core, environment, popups = StartProfilesTab()
    local saved = core.DeepCopy(core.Database.db)
    core.TabProfiles.ImportText("hello")
    assertEquals(environment.__state.printed[#environment.__state.printed],
      "|cff33ff99Arsilus:|r Import failed: not an Arsilus profile")
    assertEquals(popups, {})
    assertEquals(core.Database.db, saved)
  end)

  it("replaces the imported sections of the active profile once confirmed", function()
    local core, _, popups = StartProfilesTab()
    local text = core.Serializer.Encode("AR1:", { versions = { tank = 2 }, sections = { tank = { plates = { show = false } } } })
    core.TabProfiles.ImportText(text)
    assertEquals(core.Profiles.active.tank.plates.show, true)
    assertEquals(#popups, 1)
    assertEquals(popups[1].message,
      "Replace the settings this text brings in DRUID · class profile? The rest of the profile stays as it is.")
    popups[1].action()
    assertEquals(core.Profiles.active.tank.plates.show, false)
    assertEquals(core.Database.db.classProfiles.DRUID.tank, { plates = { show = false } })
  end)
end)
