local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua" }

-- Núcleo con ArsilusDB cargado y el personaje ya conocido (como tras PLAYER_LOGIN). groups recoge los grupos que
-- registra cada módulo en la ventana.
local function Start(saved, login)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local core = addons.core
  local groups = {}
  core.Config = {
    RegisterGroup = function(_, key, label, order)
      groups[#groups + 1] = { key, label, order }
    end,
  }
  SavedData.Start(environment, addons, { arsilus = saved })
  if login ~= false then
    core.Profiles:Initialize()
  end
  return core, environment, groups
end

local function Recorder(calls, key)
  return function(enabled)
    calls[#calls + 1] = key .. ":" .. tostring(enabled)
  end
end

local function Printed(environment, text)
  for _, line in ipairs(environment.__state.printed) do
    if string.find(line, text, 1, true) then
      return true
    end
  end
  return false
end

describe("Modules", function()
  it("lists modules by their order and registers their settings group", function()
    local core, _, groups = Start(nil)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    assertEquals(core.Modules.KeyList(), { "healing", "tank" })
    assertEquals(core.Modules.Label("tank"), "Tank")
    assertEquals(groups, { { "tank", "Tank", 20 }, { "healing", "Healing", 10 } })
  end)

  it("refuses a module registered twice or without setEnabled", function()
    local core = Start(nil)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    assertFalse(pcall(core.Modules.Register, "tank", { label = "Tank", order = 20, setEnabled = function() end }))
    assertFalse(pcall(core.Modules.Register, "bags", { label = "Bags", order = 30 }))
  end)

  it("is on by default and switches at once for this character only", function()
    local core, environment = Start({ characters = { ["Other-Bah"] = { disabledModules = { tank = true } } } })
    local calls = {}
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = Recorder(calls, "tank") })
    assertTrue(core.Modules.IsEnabled("tank"))
    assertTrue(core.Modules.SetEnabled("tank", false))
    assertFalse(core.Modules.IsEnabled("tank"))
    assertEquals(core.Database.db.characters["Arsilus-Bah"].disabledModules, { tank = true })
    assertTrue(Printed(environment, "Module Tank: off for this character."))
    assertTrue(core.Modules.SetEnabled("tank", true))
    assertEquals(core.Database.db.characters["Arsilus-Bah"].disabledModules, {})
    assertEquals(core.Database.db.characters["Other-Bah"].disabledModules, { tank = true })
    assertEquals(calls, { "tank:false", "tank:true" })
    assertTrue(Printed(environment, "Module Tank: on."))
  end)

  it("reads the saved switch of this character from the first login", function()
    local core = Start({ characters = { ["Arsilus-Bah"] = { class = "DRUID", disabledModules = { bags = true } } } })
    assertFalse(core.Modules.IsEnabled("bags"))
    assertTrue(core.Modules.IsEnabled("tank"))
  end)

  it("announces each switch and toggles the current state", function()
    local core = Start(nil)
    local announced = {}
    core.Events:Register("MODULE_TOGGLED", function(key, enabled)
      announced[#announced + 1] = key .. ":" .. tostring(enabled)
    end)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Toggle("tank")
    core.Modules.Toggle("tank")
    assertEquals(announced, { "tank:false", "tank:true" })
  end)

  it("keeps announcing a switch to the other listeners when one of them fails", function()
    local core = Start(nil)
    local announced = {}
    core.Events:Register("MODULE_TOGGLED", function()
      error("broken tab")
    end)
    core.Events:Register("MODULE_TOGGLED", function(key, enabled)
      announced[#announced + 1] = key .. ":" .. tostring(enabled)
    end)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    assertTrue(core.Modules.SetEnabled("tank", false))
    assertEquals(announced, { "tank:false" })
    assertEquals(core.Diagnostics.errors[1].context, "Event:MODULE_TOGGLED")
  end)

  it("says it applies after combat only for the modules that wait for it", function()
    local core, environment = Start(nil)
    core.Modules.Register("healing", { label = "Healing", order = 10, deferredInCombat = true, setEnabled = function() end })
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    environment.__state.inCombat = true
    core.Modules.SetEnabled("tank", false)
    assertFalse(Printed(environment, "It will apply when combat ends."))
    core.Modules.SetEnabled("healing", false)
    assertTrue(Printed(environment, "It will apply when combat ends."))
  end)

  it("records a module that fails to switch and keeps the saved choice", function()
    local core = Start(nil)
    local announced = 0
    core.Events:Register("MODULE_TOGGLED", function()
      announced = announced + 1
    end)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function()
      error("broken")
    end })
    assertFalse(core.Modules.SetEnabled("tank", false))
    assertFalse(core.Modules.IsEnabled("tank"))
    assertEquals(core.Diagnostics.errors[1].context, "Module:tank")
    assertEquals(announced, 1)
  end)

  it("names the modules when the key is unknown", function()
    local core, environment = Start(nil)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    assertFalse(core.Modules.SetEnabled("bank", false))
    assertTrue(Printed(environment, "Unknown module. Modules: healing, tank"))
  end)

  it("knows when every module is off", function()
    local core = Start(nil)
    assertFalse(core.Modules.AllDisabled())
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Register("bags", { label = "Bags", order = 30, setEnabled = function() end })
    core.Modules.SetEnabled("tank", false)
    assertFalse(core.Modules.AllDisabled())
    core.Modules.SetEnabled("bags", false)
    assertTrue(core.Modules.AllDisabled())
  end)

  it("cannot switch a module before the character is known", function()
    local core = Start(nil, false)
    local calls = {}
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = Recorder(calls, "tank") })
    assertTrue(core.Modules.IsEnabled("tank"))
    assertFalse(pcall(core.Modules.SetEnabled, "tank", false))
    assertEquals(calls, {})
  end)
end)
