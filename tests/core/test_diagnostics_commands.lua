local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/Core/Diagnostics.lua", "Arsilus/Core/Commands.lua",
}

local function LoadTools(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  local calls = {}
  ns.Config = {
    RegisterGroup = function() end,
    Toggle = function()
      calls[#calls + 1] = "toggle"
    end,
  }
  SavedData.Start(environment, addons, { arsilus = saved })
  ns.Profiles:Initialize()
  return ns, environment, calls
end

local function Printed(environment, text)
  for _, line in ipairs(environment.__state.printed) do
    if string.find(line, text, 1, true) then
      return true
    end
  end
  return false
end

-- Apartado de prueba que falla al prepararse (su normalize da error).
local function BrokenSection()
  return {
    version = 1,
    profile = {
      defaults = function()
        return {}
      end,
      normalize = function()
        error("broken")
      end,
    },
  }
end

describe("Diagnostics", function()
  it("prints the client header first, each module's state and the error summary last", function()
    local ns, environment = LoadTools()
    environment.GetBuildInfo = function()
      return "1.60.1", "71139", "Nov 2026", 16001
    end
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    ns.Modules.SetEnabled("tank", false)
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Arsilus 0.1.0", 1, true) ~= nil, printed[1])
    assertTrue(string.find(printed[1], "Interface 16001", 1, true) ~= nil, printed[1])
    assertTrue(Printed(environment, "Module Healing: on"))
    assertTrue(Printed(environment, "Module Tank: off"))
    assertTrue(string.find(printed[#printed], "No errors recorded.", 1, true) ~= nil)
  end)

  it("names where the settings came from and which modules brought theirs", function()
    local ns = LoadTools({ migratedFrom = "HealsilusDB", legacyImported = { tank = true, healing = true } })
    assertEquals(ns.Diagnostics.HandoverLine(), "Settings brought over from HealsilusDB · modules done: healing, tank")
    local fresh = LoadTools()
    assertEquals(fresh.Diagnostics.HandoverLine(), nil)
  end)

  it("marks the modules whose settings could not be prepared and names any other such section", function()
    local ns = LoadTools()
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    assertFalse(ns.Database.RegisterSection("healing", BrokenSection()))
    assertFalse(ns.Database.RegisterSection("bank", BrokenSection()))
    assertEquals(ns.Diagnostics.ModuleLines(), {
      "Module Healing: on · settings could not be prepared (see the errors below)",
      "Module Tank: on",
      "Section bank: settings could not be prepared (see the errors below)",
    })
  end)

  it("prints each corrected saved data apart, the handover warnings included", function()
    local ns, environment = LoadTools({ migratedFrom = "HealsilusDB", characters = { ["Arsilus-Bah"] = { own = 5 } } })
    environment.GetBuildInfo = function()
      return "1.60.1", "71139", "Nov 2026", 16001
    end
    ns.Database.RegisterSection("tank", {
      version = 1,
      profile = {
        defaults = function()
          return {}
        end,
        normalize = function(section)
          return section
        end,
      },
      legacy = {
        upgrade = function() end,
      },
    })
    ns.Diagnostics:Run()
    assertTrue(Printed(environment, "Saved data corrected: characters.own; section tank: HealsilusDB not loaded,"
      .. " Healsilus settings not brought over"))
  end)

  it("uses the same status words everywhere", function()
    local ns = LoadTools()
    assertEquals(ns.Diagnostics.Status(true), "OK")
    assertEquals(ns.Diagnostics.Status(false), "MISSING")
  end)

  it("prints the lines of module diagnostics and records a module that fails", function()
    local ns, environment = LoadTools()
    environment.__state.printed = {}
    ns.Diagnostics.AddLines(function()
      return { "Bags: line one", "Bags: line two" }
    end)
    ns.Diagnostics.AddLines(function()
      error("broken")
    end)
    ns.Diagnostics:RunProviders()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Bags: line one", 1, true) ~= nil)
    assertTrue(string.find(printed[2], "Bags: line two", 1, true) ~= nil)
    assertEquals(ns.Diagnostics.errors[1].context, "Diagnostics:module")
  end)
end)

describe("Commands", function()
  it("answers /ars, /arsilus and /hs with the same handler", function()
    local _, environment = LoadTools()
    assertEquals(environment.SLASH_ARSILUS1, "/ars")
    assertEquals(environment.SLASH_ARSILUS2, "/arsilus")
    assertEquals(environment.SLASH_ARSILUS3, "/hs")
    assertTrue(type(environment.SlashCmdList.ARSILUS) == "function")
  end)

  it("opens the settings with no argument and runs diag", function()
    local ns, environment, calls = LoadTools()
    local ran = false
    ns.Diagnostics.Run = function()
      ran = true
    end
    environment.SlashCmdList.ARSILUS("")
    environment.SlashCmdList.ARSILUS("  CONFIG ")
    environment.SlashCmdList.ARSILUS("diag")
    assertEquals(calls, { "toggle", "toggle" })
    assertTrue(ran)
  end)

  it("keeps the debug switch in the account settings", function()
    local ns, environment = LoadTools()
    environment.SlashCmdList.ARSILUS("debug")
    assertTrue(ns.Database.db.global.core.debug)
    assertTrue(Printed(environment, "Debug messages on."))
    environment.SlashCmdList.ARSILUS("debug")
    assertFalse(ns.Database.db.global.core.debug)
  end)

  it("toggles the minimap button", function()
    local ns, environment = LoadTools()
    local hidden, requested = false, {}
    ns.MinimapButton = {
      IsHidden = function()
        return hidden
      end,
      SetHidden = function(_, value)
        requested[#requested + 1] = value
        hidden = value
      end,
    }
    environment.SlashCmdList.ARSILUS("minimap")
    environment.SlashCmdList.ARSILUS("minimap")
    assertEquals(requested, { true, false })
  end)

  it("switches modules on and off by name in any case", function()
    local ns, environment = LoadTools()
    local calls = {}
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function(enabled)
      calls[#calls + 1] = enabled
    end })
    environment.SlashCmdList.ARSILUS("off TANK")
    environment.SlashCmdList.ARSILUS("on tank")
    environment.SlashCmdList.ARSILUS("off")
    assertEquals(calls, { false, true })
    assertTrue(Printed(environment, "Unknown module. Modules: tank"))
  end)

  it("prints the help for unknown commands", function()
    local _, environment = LoadTools()
    environment.__state.printed = {}
    environment.SlashCmdList.ARSILUS("bogus")
    assertTrue(string.find(environment.__state.printed[1], "/ars diag", 1, true) ~= nil)
  end)

  it("runs commands registered by modules and lists their help after the core help", function()
    local ns, environment = LoadTools()
    local received = {}
    ns.Commands.Register("bags", function(argument)
      received[#received + 1] = argument
    end, "/ars bags (open or close the bags)")
    environment.SlashCmdList.ARSILUS("bags")
    environment.SlashCmdList.ARSILUS("BAGS bank")
    assertEquals(received, { "", "bank" })
    environment.SlashCmdList.ARSILUS("nothing")
    local printed = environment.__state.printed
    assertTrue(string.find(printed[#printed - 1], "/ars diag", 1, true) ~= nil)
    assertTrue(string.find(printed[#printed], "/ars bags (open or close the bags)", 1, true) ~= nil)
  end)

  it("records a failing command instead of breaking the others", function()
    local ns, environment = LoadTools()
    ns.Commands.Register("bags", function()
      error("broken")
    end, "help")
    environment.SlashCmdList.ARSILUS("bags")
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "Command:bags")
    environment.SlashCmdList.ARSILUS("debug")
    assertTrue(ns.Database.db.global.core.debug)
  end)

  it("refuses a module command with the name of a core command", function()
    local ns = LoadTools()
    assertFalse(pcall(ns.Commands.Register, "DIAG", function() end, "help"))
  end)
end)
