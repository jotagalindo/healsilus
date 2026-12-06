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

-- Un módulo genérico (Arsilus_Probe, apartado "probe") sobre un núcleo con piezas falsas. ready: si su apartado
-- está listo; registered: los módulos registrados con su nombre. Devuelve el módulo, el entorno, las pestañas que
-- registra (por clave) y los textos de las etiquetas que crean sus pestañas.
local function ShareProbe(ready, registered)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua" }).core
  core.Profiles = { View = function()
    return {}
  end }
  core.Database = { IsReady = function(name)
    return name == "probe" and ready
  end }
  core.Modules = { registered = registered or {} }
  local tabs, labels = {}, {}
  core.Config = { RegisterTab = function(_, key, label, build, refresh, icon, group)
    tabs[key] = { label = label, build = build, refresh = refresh, icon = icon, group = group }
  end }
  core.Widgets = { Label = function(_, text)
    labels[#labels + 1] = text
    return { SetPoint = function() end }
  end }
  return core.Share({}, "Arsilus_Probe", "probe"), environment, tabs, labels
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
    local module, _, tabs = ShareProbe(true)
    local calls = {}
    module.RegisterTab("clicks", "Clicks", function(panel)
      calls[#calls + 1] = "build:" .. panel
    end, function(panel)
      calls[#calls + 1] = "refresh:" .. panel
    end)
    local tab = tabs.clicks
    assertEquals({ tab.label, tab.icon, tab.group }, { "Clicks", "Interface\\AddOns\\Arsilus_Probe\\Media\\Icons\\clicks", "probe" })
    tab.build("panel")
    tab.refresh("panel")
    assertEquals(calls, { "build:panel", "refresh:panel" })
    module.RegisterTab("about", "About", function() end)
    assertEquals(tabs.about.refresh, nil)
  end)

  it("lets a module's actions go on silently when its section is ready", function()
    local module, environment = ShareProbe(true)
    assertTrue(module.SectionReady())
    assertTrue(module.RequireSection())
    assertEquals(environment.__state.printed, {})
  end)

  it("says once why a module's action does nothing when its section could not be prepared", function()
    local module, environment = ShareProbe(false)
    assertFalse(module.SectionReady())
    assertFalse(module.RequireSection())
    assertEquals(environment.__state.printed,
      { "|cff33ff99Arsilus:|r probe is not running this session: its settings could not be prepared (see /ars diag)." })
  end)

  it("names the module by its label once it is registered", function()
    local module, environment = ShareProbe(false, { probe = { label = "Probing" } })
    module.RequireSection()
    assertEquals(environment.__state.printed,
      { "|cff33ff99Arsilus:|r Probing is not running this session: its settings could not be prepared (see /ars diag)." })
  end)

  it("builds and refreshes a module's tabs only with its section, and otherwise shows why", function()
    local module, _, tabs, labels = ShareProbe(false, { probe = { label = "Probing" } })
    local calls = {}
    module.RegisterTab("clicks", "Clicks", function()
      calls[#calls + 1] = "build"
    end, function()
      calls[#calls + 1] = "refresh"
    end)
    tabs.clicks.build("panel")
    tabs.clicks.refresh("panel")
    assertEquals(calls, {})
    assertEquals(labels, { "Probing is not running this session: its settings could not be prepared (see /ars diag)." })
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
