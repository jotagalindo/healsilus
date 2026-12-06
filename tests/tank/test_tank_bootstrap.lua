local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Tank/Core/Database.lua", "Arsilus_Tank/Core/Bootstrap.lua" }

-- El tanque con sus placas cambiadas por un espía que apunta cada encendido o apagado que se les pide.
local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local applied = {}
  addons.tank.NamePlateThreat = {
    ApplyEnabled = function(_, enabled)
      applied[#applied + 1] = enabled
    end,
  }
  return addons, environment, applied
end

-- El arranque como en el juego: ArsilusDB al cargarse (ADDON_LOADED) y, al entrar, el aviso antes del perfil, el
-- perfil y el aviso de perfil listo (PLAYER_LOGIN del núcleo).
local function Login(environment, addons, saved)
  local core = addons.core
  SavedData.Start(environment, addons, saved)
  core.Events:FireProtected("LOGIN_STARTED")
  core.Profiles:Initialize()
  core.Events:FireProtected("PROFILES_READY")
end

describe("Tank bootstrap", function()
  it("registers the tank section, its switch and its settings group", function()
    local addons = LoadBootstrap()
    local core = addons.core
    assertTrue(core.Database.sections.tank ~= nil)
    assertEquals(core.Modules.KeyList(), { "tank" })
    assertEquals(core.Modules.Label("tank"), "Tank")
    assertFalse(core.Modules.registered.tank.deferredInCombat)
    assertEquals(core.Config.groups.tank.order, 20)
  end)

  it("sees its own section of the active profile once logged in", function()
    local addons, environment = LoadBootstrap()
    Login(environment, addons)
    local tank = addons.tank
    assertTrue(tank.SectionReady())
    assertTrue(tank.Profiles.active == addons.core.Profiles.active.tank)
    assertEquals(tank.Profiles.active, { plates = tank.Database.DefaultPlates() })
  end)

  it("leaves its section and the nameplates alone this session when the section could not be prepared", function()
    local addons, environment = LoadBootstrap()
    local core = addons.core
    -- Un apartado guardado que el módulo no sabe preparar (lo que haría un fallo de NormalizeProfile).
    core.Database.sections.tank.profile.normalize = function()
      error("broken section")
    end
    local stored = { plates = { health = { show = false } } }
    Login(environment, addons, { arsilus = { classProfiles = { DRUID = { tank = stored } }, characters = {} } })
    assertFalse(addons.tank.SectionReady())
    assertEquals(core.Diagnostics.errors[1].context, "Database:tank")
    assertFalse(addons.tank.Profiles.active)
    assertTrue(environment.ArsilusDB.classProfiles.DRUID.tank == stored)
    assertEquals(stored, { plates = { health = { show = false } } })
  end)

  it("switches tank at once, also in combat, through its nameplates", function()
    local addons, environment, applied = LoadBootstrap()
    Login(environment, addons)
    environment.__state.inCombat = true
    addons.core.Modules.SetEnabled("tank", false)
    assertEquals(applied, { false })
    assertTrue(environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules.tank)
    local printed = environment.__state.printed
    assertEquals(printed[#printed], "|cff33ff99Arsilus:|r Module Tank: off for this character. Turn it on in the"
      .. " Modules tab, the minimap menu or with /ars on tank.")
    addons.core.Modules.SetEnabled("tank", true)
    assertEquals(applied, { false, true })
    assertTrue(addons.core.Modules.IsEnabled("tank"))
  end)
end)

describe("Tank TOC", function()
  it("loads every file, puts its tab in the tank group with an icon that exists and gives its lines to /ars diag", function()
    local environment = Stubs.NewEnvironment({ permissive = true })
    local addons = Loader.LoadAddons(environment, Loader.TocFiles("Arsilus_Tank/Arsilus_Tank.toc"))
    local core, tank = addons.core, addons.tank
    local tabs = {}
    for _, key in ipairs(core.Config.tabOrder) do
      local tab = core.Config.tabs[key]
      if tab.group == "tank" then
        tabs[#tabs + 1] = key
        assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_Tank\\Media\\Icons\\" .. key)
        local handle = io.open("Arsilus_Tank/Media/Icons/" .. key .. ".tga", "rb")
        assertTrue(handle ~= nil, key)
        handle:close()
      end
    end
    assertEquals(tabs, { "plates" })
    assertTrue(core.Diagnostics.providers[1] == tank.TankDiagnostics.Lines)
    assertEquals(core.Modules.KeyList(), { "tank" })
    assertEquals(core.Diagnostics.errors, {})
  end)
end)
