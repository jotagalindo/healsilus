-- Arranque del módulo de GearScore (Arsilus_GearScore/Core/Bootstrap.lua) y su TOC entero.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- El módulo con los tooltips y las ventanas cambiados por espías: cuántas veces se engancharon los tooltips y cuántas
-- se repintaron las ventanas.
local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, { "Arsilus_GearScore/Core/Database.lua" })
  local calls = { initialize = 0, refresh = 0 }
  addons.gearscore.Tooltips = {
    Initialize = function()
      calls.initialize = calls.initialize + 1
      return true
    end,
  }
  addons.gearscore.PaperDoll = {
    Refresh = function()
      calls.refresh = calls.refresh + 1
    end,
  }
  addons = Loader.LoadAddons(environment, { "Arsilus_GearScore/Core/Bootstrap.lua" })
  return addons, environment, calls
end

describe("GearScore bootstrap", function()
  it("registers the gearscore section, hooks the tooltips once and puts its switch and group after Groups", function()
    local addons, _, calls = LoadBootstrap()
    local core = addons.core
    assertTrue(core.Database.sections.gearscore ~= nil)
    assertEquals(calls.initialize, 1)
    assertEquals(core.Modules.KeyList(), { "gearscore" })
    assertEquals(core.Modules.Label("gearscore"), "GearScore")
    assertFalse(core.Modules.registered.gearscore.deferredInCombat)
    assertEquals(core.Config.groups.gearscore.order, 60)
  end)

  it("sees its own section of the active profile once logged in", function()
    local addons, environment = LoadBootstrap()
    SavedData.Login(environment)
    local gearscore = addons.gearscore
    assertTrue(gearscore.SectionReady())
    assertTrue(gearscore.Profiles.active == addons.core.Profiles.active.gearscore)
    assertEquals(gearscore.Profiles.active, gearscore.Database.DefaultProfile())
  end)

  it("switches at once, also in combat, repainting the windows, for this character", function()
    local addons, environment, calls = LoadBootstrap()
    SavedData.Login(environment)
    environment.__state.inCombat = true
    addons.core.Modules.SetEnabled("gearscore", false)
    assertEquals(calls.refresh, 1)
    assertTrue(environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules.gearscore)
    assertFalse(addons.gearscore.IsEnabled())
    addons.core.Modules.SetEnabled("gearscore", true)
    assertEquals(calls.refresh, 2)
    assertTrue(addons.gearscore.IsEnabled())
  end)
end)

describe("GearScore TOC", function()
  it("loads every file, puts its tab in its group with an icon that exists and gives its line to /ars diag", function()
    local environment = Stubs.NewEnvironment({ permissive = true })
    environment.Enum.TooltipDataType = { Item = 0, Unit = 2 }
    local addons = Loader.LoadAddons(environment, Loader.TocFiles("Arsilus_GearScore/Arsilus_GearScore.toc"))
    local core, gearscore = addons.core, addons.gearscore
    local tabs = {}
    for _, key in ipairs(core.Config.tabOrder) do
      local tab = core.Config.tabs[key]
      if tab.group == "gearscore" then
        tabs[#tabs + 1] = key
        assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_GearScore\\Media\\Icons\\" .. key)
        local handle = io.open("Arsilus_GearScore/Media/Icons/" .. key .. ".tga", "rb")
        assertTrue(handle ~= nil, key)
        handle:close()
      end
    end
    assertEquals(tabs, { "gearscore" })
    assertEquals(core.Diagnostics.providers,
      { { key = "gearscore", lines = gearscore.GearScoreDiagnostics.Lines } })
    assertEquals(core.Modules.KeyList(), { "gearscore" })
    assertEquals(core.Diagnostics.errors, {})
  end)

  it("names the module and its tab in Spanish on a Spanish client (check.lua checks every key matches)", function()
    local spanish = Stubs.NewEnvironment({ locale = "esES" })
    local L = Loader.LoadAddons(spanish, { "Arsilus_GearScore/Locales/esES.lua" }).gearscore.L
    assertEquals(L.MODULE_NAME, "GearScore")
    assertEquals(L.GEAR_PLAYERS, "Tooltip de los jugadores (tú y los que se inspeccionan)")
    assertEquals(L.SHEET_WAITING, "GS …")
  end)
end)
