-- Arranque del módulo de recursos (Arsilus_Power/Core/Bootstrap.lua) y su TOC entero.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Power/Core/Database.lua", "Arsilus_Power/Core/Bootstrap.lua" }

-- El módulo con sus barras cambiadas por un espía que apunta cada encendido o apagado que se les pide.
local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local applied = {}
  addons.power.PowerBars = {
    ApplyEnabled = function(_, enabled)
      applied[#applied + 1] = enabled
    end,
  }
  return addons, environment, applied
end

describe("Power bootstrap", function()
  it("registers the power section, its switch and its settings group after the bags", function()
    local addons = LoadBootstrap()
    local core = addons.core
    assertTrue(core.Database.sections.power ~= nil)
    assertEquals(core.Modules.KeyList(), { "power" })
    assertEquals(core.Modules.Label("power"), "Power")
    assertFalse(core.Modules.registered.power.deferredInCombat)
    assertEquals(core.Config.groups.power.order, 40)
  end)

  it("sees its own section of the active profile once logged in", function()
    local addons, environment = LoadBootstrap()
    SavedData.Login(environment)
    local power = addons.power
    assertTrue(power.SectionReady())
    assertTrue(power.Profiles.active == addons.core.Profiles.active.power)
    assertEquals(power.Profiles.active, power.Database.DefaultProfile())
  end)

  it("switches at once, also in combat, through its bars, for this character", function()
    local addons, environment, applied = LoadBootstrap()
    SavedData.Login(environment)
    environment.__state.inCombat = true
    addons.core.Modules.SetEnabled("power", false)
    assertEquals(applied, { false })
    assertTrue(environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules.power)
    assertFalse(addons.power.IsEnabled())
    addons.core.Modules.SetEnabled("power", true)
    assertEquals(applied, { false, true })
    assertTrue(addons.power.IsEnabled())
  end)
end)

describe("Power TOC", function()
  it("loads every file, puts its tab in the power group with an icon that exists and gives its line to /ars diag", function()
    local environment = Stubs.NewEnvironment({ permissive = true })
    local addons = Loader.LoadAddons(environment, Loader.TocFiles("Arsilus_Power/Arsilus_Power.toc"))
    local core, power = addons.core, addons.power
    local tabs = {}
    for _, key in ipairs(core.Config.tabOrder) do
      local tab = core.Config.tabs[key]
      if tab.group == "power" then
        tabs[#tabs + 1] = key
        assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_Power\\Media\\Icons\\" .. key)
        local handle = io.open("Arsilus_Power/Media/Icons/" .. key .. ".tga", "rb")
        assertTrue(handle ~= nil, key)
        handle:close()
      end
    end
    assertEquals(tabs, { "power" })
    assertEquals(core.Diagnostics.providers, { { key = "power", lines = power.PowerDiagnostics.Lines } })
    assertEquals(core.Modules.KeyList(), { "power" })
    assertEquals(core.Diagnostics.errors, {})
  end)

  it("names the module and its tab in Spanish on a Spanish client (check.lua checks every key matches)", function()
    local spanish = Stubs.NewEnvironment({ locale = "esES" })
    local L = Loader.LoadAddons(spanish, { "Arsilus_Power/Locales/esES.lua" }).power.L
    assertEquals(L.MODULE_NAME, "Recursos")
    assertEquals(L.TAB_POWER, "Recursos")
    assertEquals(L.POWER_WHEN_NOT_CURRENT, "Solo cuando no es mi recurso de ahora")
  end)
end)
