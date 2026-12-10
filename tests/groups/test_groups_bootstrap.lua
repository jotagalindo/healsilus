-- Arranque del módulo de grupos (Arsilus_Groups/Core/Bootstrap.lua) y su TOC entero.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Groups/Core/Database.lua", "Arsilus_Groups/Core/Bootstrap.lua" }

-- El módulo con su filtro cambiado por un espía que cuenta cada vez que se le pide filtrar otra vez.
local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local refreshes = { count = 0 }
  addons.groups.GroupFinder = {
    Refresh = function()
      refreshes.count = refreshes.count + 1
    end,
  }
  return addons, environment, refreshes
end

describe("Groups bootstrap", function()
  it("registers the groups section, its switch and its settings group after the power bars", function()
    local addons = LoadBootstrap()
    local core = addons.core
    assertTrue(core.Database.sections.groups ~= nil)
    assertEquals(core.Modules.KeyList(), { "groups" })
    assertEquals(core.Modules.Label("groups"), "Groups")
    assertFalse(core.Modules.registered.groups.deferredInCombat)
    assertEquals(core.Config.groups.groups.order, 50)
  end)

  it("sees its own section of the active profile once logged in", function()
    local addons, environment = LoadBootstrap()
    SavedData.Login(environment)
    local groups = addons.groups
    assertTrue(groups.SectionReady())
    assertTrue(groups.Profiles.active == addons.core.Profiles.active.groups)
    assertEquals(groups.Profiles.active, groups.Database.DefaultProfile())
  end)

  it("switches at once, also in combat, filtering again, for this character", function()
    local addons, environment, refreshes = LoadBootstrap()
    SavedData.Login(environment)
    environment.__state.inCombat = true
    addons.core.Modules.SetEnabled("groups", false)
    assertEquals(refreshes.count, 1)
    assertTrue(environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules.groups)
    assertFalse(addons.groups.IsEnabled())
    addons.core.Modules.SetEnabled("groups", true)
    assertEquals(refreshes.count, 2)
    assertTrue(addons.groups.IsEnabled())
  end)
end)

describe("Groups TOC", function()
  it("loads every file, puts its tab in the groups group with an icon that exists and gives its line to /ars diag", function()
    local environment = Stubs.NewEnvironment({ permissive = true })
    local addons = Loader.LoadAddons(environment, Loader.TocFiles("Arsilus_Groups/Arsilus_Groups.toc"))
    local core, groups = addons.core, addons.groups
    local tabs = {}
    for _, key in ipairs(core.Config.tabOrder) do
      local tab = core.Config.tabs[key]
      if tab.group == "groups" then
        tabs[#tabs + 1] = key
        assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_Groups\\Media\\Icons\\" .. key)
        local handle = io.open("Arsilus_Groups/Media/Icons/" .. key .. ".tga", "rb")
        assertTrue(handle ~= nil, key)
        handle:close()
      end
    end
    assertEquals(tabs, { "groups" })
    assertEquals(core.Diagnostics.providers, { { key = "groups", lines = groups.GroupsDiagnostics.Lines } })
    assertEquals(core.Modules.KeyList(), { "groups" })
    assertEquals(core.Diagnostics.errors, {})
  end)

  it("names the module and its tab in Spanish on a Spanish client (check.lua checks every key matches)", function()
    local spanish = Stubs.NewEnvironment({ locale = "esES" })
    local L = Loader.LoadAddons(spanish, { "Arsilus_Groups/Locales/esES.lua" }).groups.L
    assertEquals(L.MODULE_NAME, "Grupos")
    assertEquals(L.TAB_GROUPS, "Buscar grupo")
    assertEquals(L.FINDER_WITHOUT, "Sin")
  end)
end)
