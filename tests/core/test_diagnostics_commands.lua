local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/Core/Diagnostics.lua", "Arsilus/Core/Commands.lua",
  "Arsilus/UI/Theme.lua", "Arsilus/UI/Themes/Flat.lua", "Arsilus/UI/Themes/Vanilla.lua",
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

-- Versión del cliente que lee /ars diag en su primera línea.
local function SetBuildInfo(environment)
  environment.GetBuildInfo = function()
    return "1.60.1", "71139", "Nov 2026", 16001
  end
end

describe("Diagnostics", function()
  it("prints the client header first, each module's state and the error summary last", function()
    local ns, environment = LoadTools()
    SetBuildInfo(environment)
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    ns.Modules.SetEnabled("tank", false)
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Arsilus " .. ns.version, 1, true) ~= nil, printed[1])
    assertTrue(string.find(printed[1], "Interface 16001", 1, true) ~= nil, printed[1])
    assertTrue(Printed(environment, "Module Healing: on"))
    assertTrue(Printed(environment, "Module Tank: off"))
    assertTrue(string.find(printed[#printed], "No errors recorded.", 1, true) ~= nil)
  end)

  it("checks for the active spec group the same API the profiles read, and nothing from other clients", function()
    local ns, environment = LoadTools()
    SetBuildInfo(environment)
    environment.GetActiveTalentGroup = function()
      return 1
    end
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    assertTrue(Printed(environment, "C_SpecializationInfo.GetActiveSpecGroup: OK"))
    assertFalse(Printed(environment, "GetActiveTalentGroup"))
    environment.C_SpecializationInfo = nil
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    assertTrue(Printed(environment, "C_SpecializationInfo.GetActiveSpecGroup: MISSING"))
  end)

  it("checks only the client APIs and events the core uses: the modules check theirs", function()
    local ns, environment = LoadTools()
    SetBuildInfo(environment)
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    assertTrue(Printed(environment, "C_CurveUtil.CreateColorCurve: MISSING"))
    assertTrue(Printed(environment, "event PLAYER_SPECIALIZATION_CHANGED: OK"))
    assertFalse(Printed(environment, "CreateUnitHealPredictionCalculator"))
    assertFalse(Printed(environment, "RegisterStateDriver"))
    assertFalse(Printed(environment, "UNIT_HEAL_PREDICTION"))
    assertFalse(Printed(environment, "UNIT_THREAT_SITUATION_UPDATE"))
  end)

  it("turns a list of client APIs and events into status lines", function()
    local ns, environment = LoadTools()
    environment.C_EventUtils = {
      IsEventValid = function(event)
        return event == "KNOWN_EVENT"
      end,
    }
    assertEquals(ns.Diagnostics.CheckLines({
      { "Present", function() return print end },
      { "Absent", function() return nil end },
    }, { "KNOWN_EVENT", "UNKNOWN_EVENT" }), {
      "Present: OK", "Absent: MISSING", "event KNOWN_EVENT: OK", "event UNKNOWN_EVENT: MISSING",
    })
  end)

  it("names where the settings came from and which modules brought theirs, sorted", function()
    local ns = LoadTools({
      migratedFrom = "HealsilusDB",
      legacyImported = { tank = true, healing = true, bags = true, zeta = true, alpha = true },
    })
    assertEquals(ns.Diagnostics.HandoverLine(),
      "Settings brought over from HealsilusDB · modules done: alpha, bags, healing, tank, zeta")
    local none = LoadTools({ migratedFrom = "HealsilusDB" })
    assertEquals(none.Diagnostics.HandoverLine(), "Settings brought over from HealsilusDB · modules done: none")
    local fresh = LoadTools()
    assertEquals(fresh.Diagnostics.HandoverLine(), nil)
  end)

  it("prints the handover line and the lines of each module", function()
    local ns, environment = LoadTools({ migratedFrom = "HealsilusDB", legacyImported = { tank = true } })
    SetBuildInfo(environment)
    ns.Diagnostics.AddLines("bags", function()
      return { "Bags: line one" }
    end)
    ns.Diagnostics:Run()
    assertTrue(Printed(environment, "Settings brought over from HealsilusDB · modules done: tank"))
    assertTrue(Printed(environment, "Bags: line one"))
  end)

  it("says a module whose settings could not be prepared is not running and names any other such section", function()
    local ns = LoadTools()
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    assertFalse(ns.Database.RegisterSection("healing", BrokenSection()))
    assertFalse(ns.Database.RegisterSection("bank", BrokenSection()))
    assertEquals(ns.Diagnostics.ModuleLines(), {
      "Module Healing: on for this character · not running this session: its settings could not be prepared"
        .. " (see the errors below)",
      "Module Tank: on",
      "Section bank: settings could not be prepared (see the errors below)",
    })
  end)

  it("notes a module whose last switch could not be applied until a switch works", function()
    local ns = LoadTools()
    local broken = true
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function()
      if broken then
        error("broken")
      end
    end })
    ns.Modules.SetEnabled("tank", false)
    assertEquals(ns.Diagnostics.ModuleLines(), {
      "Module Tank: off · the last switch is saved but could not be applied (see the errors below);"
        .. " it will apply the next time you log in",
    })
    broken = false
    ns.Modules.SetEnabled("tank", true)
    assertEquals(ns.Diagnostics.ModuleLines(), { "Module Tank: on" })
  end)

  it("gives the line of one module, the same one the full list prints", function()
    local ns = LoadTools()
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    assertFalse(ns.Database.RegisterSection("healing", BrokenSection()))
    local lines = ns.Diagnostics.ModuleLines()
    assertEquals(ns.Diagnostics.ModuleLine("healing"), lines[1])
    assertEquals(ns.Diagnostics.ModuleLine("tank"), lines[2])
    assertEquals(lines[2], "Module Tank: on")
  end)

  it("says with the line of a module whether it runs, and points the minimap tooltip to /ars diag", function()
    local ns = LoadTools()
    local broken = false
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function()
      if broken then
        error("broken")
      end
    end })
    assertFalse(ns.Database.RegisterSection("healing", BrokenSection()))
    assertFalse((select(2, ns.Diagnostics.ModuleLine("healing"))))
    assertEquals({ ns.Diagnostics.ModuleLine("healing", true) },
      { "Module Healing: on · not running this session (see /ars diag)", false })
    assertEquals({ ns.Diagnostics.ModuleLine("tank", true) }, { "Module Tank: on", true })
    ns.Modules.SetEnabled("tank", false)
    assertEquals({ ns.Diagnostics.ModuleLine("tank", true) }, { "Module Tank: off", false })
    broken = true
    ns.Modules.SetEnabled("tank", true)
    assertEquals({ ns.Diagnostics.ModuleLine("tank", true) },
      { "Module Tank: on · last switch not applied yet (see /ars diag)", false })
  end)

  it("still prints the errors when the saved data could not be loaded", function()
    local environment = Stubs.NewEnvironment()
    local ns = Loader.LoadAddons(environment, FILES).core
    ns.Config = { RegisterGroup = function() end }
    SetBuildInfo(environment)
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    -- Como si Database:Initialize hubiera fallado en ADDON_LOADED: no hay ArsilusDB y queda un error anotado.
    ns.RecordError("Database:core", "could not load")
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    local printed = environment.__state.printed
    assertTrue(Printed(environment, "Module Tank: on"))
    assertTrue(string.find(printed[#printed], "1. Database:core: could not load", 1, true) ~= nil, printed[#printed])
  end)

  it("prints each corrected saved data apart, the handover warnings included", function()
    local ns, environment = LoadTools({ migratedFrom = "HealsilusDB", characters = { ["Arsilus-Bah"] = { own = 5 } } })
    SetBuildInfo(environment)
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

  it("prints the lines of module diagnostics and records a module that fails under its key", function()
    local ns, environment = LoadTools()
    environment.__state.printed = {}
    ns.Diagnostics.AddLines("bags", function()
      return { "Bags: line one", "Bags: line two" }
    end)
    ns.Diagnostics.AddLines("tank", function()
      error("broken", 0)
    end)
    ns.Diagnostics.AddLines("healing", function()
      return { "Healing: line" }
    end)
    ns.Diagnostics:RunProviders()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Bags: line one", 1, true) ~= nil)
    assertTrue(string.find(printed[2], "Bags: line two", 1, true) ~= nil)
    assertTrue(string.find(printed[#printed], "Healing: line", 1, true) ~= nil)
    assertEquals(ns.Diagnostics.errors, { { context = "Diagnostics:tank", message = "broken" } })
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
    assertTrue(Printed(environment, "Usage: /ars on|off <module>. Modules: tank"))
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

  it("refuses a module command that another module already registered", function()
    local ns, environment = LoadTools()
    local ran = {}
    ns.Commands.Register("toggle", function()
      ran[#ran + 1] = "healing"
    end, "/ars toggle (healing)")
    assertFalse(pcall(ns.Commands.Register, "TOGGLE", function()
      ran[#ran + 1] = "bags"
    end, "/ars toggle (bags)"))
    environment.SlashCmdList.ARSILUS("toggle")
    assertEquals(ran, { "healing" })
    assertEquals(ns.Commands.help, { "/ars toggle (healing)" })
  end)
end)
