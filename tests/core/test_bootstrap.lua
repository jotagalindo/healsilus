local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

-- Pasos del arranque, en su orden, tras ADDON_LOADED del núcleo.
local LOGIN_STEPS = {
  "LOGIN_STARTED", "Profiles:Initialize", "PROFILES_READY", "Config:RegisterSettingsCategory",
  "MinimapButton:Initialize", "READY",
}

-- LOGIN_STEPS sin el paso skipped.
local function StepsWithout(skipped)
  local steps = {}
  for _, step in ipairs(LOGIN_STEPS) do
    if step ~= skipped then
      steps[#steps + 1] = step
    end
  end
  return steps
end

local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua", "Arsilus/Core/Bootstrap.lua" }).core
  local calls = {}
  local function Spy(name)
    return function()
      calls[#calls + 1] = name
    end
  end
  ns.Database = { Initialize = Spy("Database:Initialize") }
  ns.Theme = { Load = Spy("Theme:Load") }
  ns.Profiles = { Initialize = Spy("Profiles:Initialize"), Refresh = Spy("Profiles:Refresh") }
  ns.Config = { RegisterSettingsCategory = Spy("Config:RegisterSettingsCategory") }
  ns.MinimapButton = { Initialize = Spy("MinimapButton:Initialize") }
  for _, event in ipairs({ "LOGIN_STARTED", "PROFILES_READY", "READY" }) do
    ns.Events:Register(event, Spy(event))
  end
  return ns, environment, calls
end

describe("Bootstrap", function()
  it("initializes the saved data only for the core, then logs in in the order the modules rely on", function()
    local _, environment, calls = LoadBootstrap()
    environment.__fireEvent("ADDON_LOADED", "Arsilus_Healing")
    environment.__fireEvent("ADDON_LOADED", "Arsilus")
    environment.__fireEvent("PLAYER_LOGIN")
    local expected = { "Database:Initialize", "Theme:Load" }
    for _, step in ipairs(LOGIN_STEPS) do
      expected[#expected + 1] = step
    end
    assertEquals(calls, expected)
  end)

  it("finishes the login even if a module fails at any announced stage", function()
    for _, event in ipairs({ "LOGIN_STARTED", "PROFILES_READY", "READY" }) do
      local ns, environment, calls = LoadBootstrap()
      ns.Events:Register(event, function()
        error("broken module")
      end)
      environment.__fireEvent("PLAYER_LOGIN")
      assertEquals(calls, LOGIN_STEPS, event)
      assertEquals(ns.Diagnostics.errors[1].context, "Event:" .. event)
    end
  end)

  it("finishes the login even if the settings page or the minimap button fail", function()
    for _, case in ipairs({
      { service = "Config", method = "RegisterSettingsCategory", context = "Login:settings" },
      { service = "MinimapButton", method = "Initialize", context = "Login:minimap" },
    }) do
      local ns, environment, calls = LoadBootstrap()
      ns[case.service][case.method] = function()
        error("broken")
      end
      environment.__fireEvent("PLAYER_LOGIN")
      assertEquals(calls, StepsWithout(case.service .. ":" .. case.method), case.context)
      assertEquals(ns.Diagnostics.errors[1].context, case.context)
    end
  end)

  it("builds no module frames without a profile, but still finishes the login", function()
    local ns, environment, calls = LoadBootstrap()
    ns.Profiles.Initialize = function()
      error("broken profiles")
    end
    environment.__fireEvent("PLAYER_LOGIN")
    assertEquals(calls, { "LOGIN_STARTED", "Config:RegisterSettingsCategory", "MinimapButton:Initialize", "READY" })
    assertEquals(ns.Diagnostics.errors[1].context, "Login:profiles")
  end)

  it("refreshes the profile when the player's specialization changes", function()
    local ns, environment, calls = LoadBootstrap()
    ns.Profiles.active = {}
    environment.__fireEvent("PLAYER_SPECIALIZATION_CHANGED", "party1")
    environment.__fireEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    environment.__fireEvent("ACTIVE_TALENT_GROUP_CHANGED")
    assertEquals(calls, { "Profiles:Refresh", "Profiles:Refresh" })
  end)

  it("does not refresh a profile before login", function()
    local _, environment, calls = LoadBootstrap()
    environment.__fireEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    assertEquals(calls, {})
  end)
end)

describe("Login with the healing module", function()
  -- Con los perfiles de verdad, la curación cargada y la entrada de verdad (SavedData.Login). El entorno estricto no
  -- tiene cabeceras seguras (RegisterStateDriver): ese fallo también se anota, detrás del del módulo roto.
  it("goes on to PROFILES_READY and READY when another module fails on the new profile", function()
    local environment = Stubs.NewEnvironment()
    local files = Loader.TocFiles("Arsilus_Healing/Arsilus_Healing.toc")
    table.insert(files, 1, "Arsilus/Core/Bootstrap.lua")
    local addons = Loader.LoadAddons(environment, files)
    local core = addons.core
    local seen = {}
    for _, event in ipairs({ "PROFILES_READY", "READY" }) do
      core.Events:Register(event, function()
        seen[#seen + 1] = event
      end)
    end
    -- Un módulo roto que carga después de la curación y otro detrás de él.
    core.Events:Register("PROFILE_CHANGED", function()
      error("broken module")
    end)
    local told = 0
    core.Events:Register("PROFILE_CHANGED", function()
      told = told + 1
    end)
    SavedData.Login(environment)
    assertEquals(seen, { "PROFILES_READY", "READY" })
    assertEquals(told, 1)
    assertEquals(addons.healing.Styles.activeName, "Healsilus")
    assertEquals(core.Diagnostics.errors[1].context, "Event:PROFILE_CHANGED")
  end)
end)
