local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadInit()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua" }).core
  return ns, environment
end

describe("Init", function()
  it("detects fake secret values", function()
    local ns = LoadInit()
    assertTrue(ns.IsSecret(Stubs.MakeSecret()))
    assertFalse(ns.IsSecret(42))
    assertFalse(ns.IsSecret(nil))
  end)

  it("treats every value as readable when issecretvalue does not exist", function()
    local environment = Stubs.NewEnvironment()
    environment.issecretvalue = nil
    local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" }).core
    assertFalse(ns.IsSecret(Stubs.MakeSecret()))
  end)

  it("deep-copies nested tables without sharing references", function()
    local ns = LoadInit()
    local original = { frames = { width = 110 }, list = { 1, 2 } }
    local copy = ns.DeepCopy(original)
    assertEquals(copy, original)
    copy.frames.width = 50
    assertEquals(original.frames.width, 110)
    assertEquals(ns.DeepCopy(7), 7)
  end)

  it("builds the character key from name and realm", function()
    local ns = LoadInit()
    assertEquals(ns.CharacterKey(), "Arsilus-Bah")
  end)

  it("records every error and prints only the first one per context", function()
    local ns, environment = LoadInit()
    ns.RecordError("auras", "boom")
    ns.RecordError("auras", "again")
    assertEquals(#ns.Diagnostics.errors, 2)
    assertEquals(#environment.__state.printed, 1)
  end)

  it("exposes the namespace as the Arsilus global", function()
    local ns, environment = LoadInit()
    assertTrue(environment.Arsilus == ns)
  end)

  it("falls back to the key for missing translations", function()
    local ns = LoadInit()
    assertEquals(ns.L.SOME_MISSING_KEY, "SOME_MISSING_KEY")
  end)

  it("accepts unknown events only when C_EventUtils is missing", function()
    local ns, environment = LoadInit()
    assertTrue(ns.IsEventValid("ANYTHING"))
    environment.C_EventUtils = {
      IsEventValid = function(event)
        return event == "UNIT_HEALTH"
      end,
    }
    assertTrue(ns.IsEventValid("UNIT_HEALTH"))
    assertFalse(ns.IsEventValid("FAKE_EVENT"))
  end)

  it("prints with the Arsilus prefix and shows debug lines only when debug is on", function()
    local environment = Stubs.NewEnvironment()
    local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" }).core
    ns.Print("hello")
    assertEquals(environment.__state.printed[1], "|cff33ff99Arsilus:|r hello")
    ns.Debug("hidden")
    assertEquals(#environment.__state.printed, 1)
    ns.Database = { db = { global = { core = { debug = true } } } }
    ns.Debug("shown")
    assertEquals(environment.__state.printed[2], "|cff33ff99Arsilus:|r [debug] shown")
  end)

  it("reads additions first and calls the base functions with the base as self", function()
    local ns = LoadInit()
    local base = { count = 0, label = "base" }
    function base:Add(amount)
      self.count = self.count + amount
      return self
    end
    function base.Twice(value)
      return value * 2
    end
    local union = ns.Extend(base, { label = "union" })
    assertEquals(union.label, "union")
    assertTrue(union:Add(3) == base)
    assertEquals(base.count, 3)
    assertEquals(rawget(union, "count"), nil)
    assertEquals(union.Twice(4), 8)
    assertTrue(union.Add == union.Add, "the wrapper is reused")
  end)

  it("shares the core services with a module, with its own translations over the core ones", function()
    local environment = Stubs.NewEnvironment()
    local core = Loader.LoadAddons(environment, {
      "Arsilus/Core/Init.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/Profiles.lua",
    }).core
    local module = core.Share({}, "Arsilus_Tank", "tank")
    assertEquals(module.name, "Arsilus_Tank")
    assertEquals(module.version, core.version)
    assertEquals(module.MEDIA_PATH, "Interface\\AddOns\\Arsilus_Tank\\Media\\")
    assertTrue(module.Core == core)
    for _, name in ipairs({ "Events", "Print", "RecordError", "IsSecret", "Extend" }) do
      assertTrue(module[name] == core[name], name)
    end
    core.L.SHARED_EXAMPLE = "core text"
    assertEquals(module.L.SHARED_EXAMPLE, "core text")
    module.L.SHARED_EXAMPLE = "module text"
    assertEquals(core.L.SHARED_EXAMPLE, "core text")
    assertEquals(module.Profiles.active, false)
  end)

  it("gives a module a tab helper that uses its icon folder and its group", function()
    local environment = Stubs.NewEnvironment()
    local core = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" }).core
    local registered
    local viewedSection
    core.Profiles = {
      View = function(_, section)
        viewedSection = section
        return {}
      end,
    }
    core.Config = {
      RegisterTab = function(_, ...)
        registered = { ... }
      end,
    }
    local module = core.Share({}, "Arsilus_Healing", "healing")
    local build, refresh = function() end, function() end
    module.RegisterTab("clicks", "Clicks", build, refresh)
    assertEquals(viewedSection, "healing")
    assertEquals(registered, { "clicks", "Clicks", build, refresh, "Interface\\AddOns\\Arsilus_Healing\\Media\\Icons\\clicks", "healing" })
  end)

  it("refuses to share a table that is already shared", function()
    local environment = Stubs.NewEnvironment()
    local core = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" }).core
    core.Profiles = { View = function() return {} end }
    local module = core.Share({}, "Arsilus_Tank", "tank")
    local ok, failure = pcall(core.Share, module, "Arsilus_Tank", "tank")
    assertEquals(ok, false)
    assertTrue(string.find(tostring(failure), "Arsilus_Tank is already shared", 1, true) ~= nil, tostring(failure))
  end)

  it("refuses additions that already have a metatable", function()
    local ns = LoadInit()
    local ok, failure = pcall(ns.Extend, {}, setmetatable({}, {}))
    assertEquals(ok, false)
    assertTrue(string.find(tostring(failure), "additions already have a metatable", 1, true) ~= nil, tostring(failure))
  end)

  it("matches the version of every TOC", function()
    local ns = LoadInit()
    for _, toc in ipairs({ "Arsilus/Arsilus.toc", "Arsilus_Healing/Arsilus_Healing.toc", "Arsilus_Tank/Arsilus_Tank.toc",
      "Arsilus_Bags/Arsilus_Bags.toc", "Healsilus/Healsilus.toc" }) do
      local handle = assert(io.open(toc, "rb"))
      local version = string.match(handle:read("*a"), "## Version:%s*([^%s]+)")
      handle:close()
      assertEquals(version, ns.version, toc)
    end
  end)
end)
