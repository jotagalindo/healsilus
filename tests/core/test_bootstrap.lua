local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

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
    assertEquals(calls, {
      "Database:Initialize", "LOGIN_STARTED", "Profiles:Initialize", "PROFILES_READY",
      "Config:RegisterSettingsCategory", "MinimapButton:Initialize", "READY",
    })
  end)

  it("finishes the login even if a module fails while the profiles get ready", function()
    local ns, environment, calls = LoadBootstrap()
    ns.Events:Register("PROFILES_READY", function()
      error("broken module")
    end)
    environment.__fireEvent("PLAYER_LOGIN")
    assertEquals(calls[#calls], "READY")
    assertEquals(ns.Diagnostics.errors[1].context, "Event:PROFILES_READY")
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
