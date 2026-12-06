local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus_Healing/Auras/DispelOverride.lua", "Arsilus/Core/Diagnostics.lua", "Arsilus/Core/Commands.lua",
}

local KNOWN = {
  [5185] = { name = "Toque de sanación" }, [774] = { name = "Rejuvenecimiento" }, [8936] = { name = "Recrecimiento" },
  [2782] = { name = "Quitar maldición" }, [2893] = { name = "Suprimir veneno" }, [8946] = { name = "Curar envenenamiento" },
  [20484] = { name = "Renacer" }, [1126] = { name = "Marca de lo Salvaje" }, [21849] = { name = "Don de lo Salvaje" },
}

local function LoadTools()
  local environment = Stubs.NewEnvironment({ spells = KNOWN })
  environment.SlashCmdList = {}
  environment.HealsilusDB = { debug = false, minimap = { angle = 225, hide = false } }
  local ns = Loader.Load(environment, FILES)
  local calls = {}
  ns.Profiles = { active = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {}), source = "class" }
  ns.Config = {
    Toggle = function()
      calls[#calls + 1] = "toggle"
    end,
  }
  ns.Preview = {
    Show = function(_, count)
      calls[#calls + 1] = "preview:" .. count
    end,
    Hide = function()
      calls[#calls + 1] = "preview:hide"
    end,
  }
  return ns, environment, calls
end

describe("Diagnostics", function()
  -- El cliente de prueba no conoce el Revivir del druida (437138 ni 50769): sale el primero.
  it("lists spell IDs used by the profile that the client cannot resolve", function()
    local ns = LoadTools()
    assertEquals(ns.Diagnostics.UnresolvedSpells(ns.Profiles.active), { "437138", "467" })
  end)

  it("also checks the resurrection spell of your class", function()
    local ns, environment = LoadTools()
    environment.__state.classToken = "PRIEST"
    assertEquals(ns.Diagnostics.UnresolvedSpells(ns.Profiles.active), { "2006", "467" })
  end)

  it("says whether auras can be read now and how many bars miss a buff", function()
    local ns = LoadTools()
    local readable = true
    ns.MissingBuffs = {
      resolved = { { label = "Marca de lo Salvaje" } },
      CanRead = function()
        return readable
      end,
    }
    ns.UnitButton = { buttons = { [{ healsilusMissing = { "Marca de lo Salvaje" } }] = true, [{ healsilusMissing = {} }] = true } }
    assertEquals(ns.Diagnostics.AurasLine(), "Auras readable now: yes · watched buffs: 1 · bars missing a buff: 1")
    readable = false
    assertEquals(ns.Diagnostics.AurasLine(), "Auras readable now: no · watched buffs: 1 · bars missing a buff: 1")
  end)

  it("counts how the last buff read of each bar with a unit ended", function()
    local ns = LoadTools()
    ns.MissingBuffs = { READ_OUTCOMES = { "READ", "FAR", "SECRET", "BLOCKED", "NATIVE" } }
    ns.UnitButton = {
      buttons = {
        [{ unit = "raid6", healsilusBuffRead = "NATIVE" }] = true,
        [{ unit = "raid1", healsilusBuffRead = "READ" }] = true,
        [{ unit = "raid2", healsilusBuffRead = "READ" }] = true,
        [{ unit = "raid3", healsilusBuffRead = "FAR" }] = true,
        [{ unit = "raid4", healsilusBuffRead = "SECRET" }] = true,
        [{ unit = "raid5" }] = true,
        [{ healsilusBuffRead = "BLOCKED" }] = true,
      },
    }
    assertEquals(ns.Diagnostics.AuraReadsLine(),
      "Last buff check per bar: read 2 · out of sight 1 · secret auras 1 · could not read 0 · native mark 1")
  end)

  it("lists which watched buffs can be read during a PvP match", function()
    local ns = LoadTools()
    local list = {}
    ns.MissingBuffs = {
      AlwaysReadable = function()
        return list
      end,
    }
    assertEquals(ns.Diagnostics.NeverSecretBuffsLine(), nil)
    list = { { label = "Marca de lo Salvaje", readable = true }, { label = "Espinas", readable = false } }
    assertEquals(ns.Diagnostics.NeverSecretBuffsLine(),
      "Buffs readable even when auras are secret (PvP match): Marca de lo Salvaje: yes · Espinas: no")
  end)

  it("says whether threat can be read now", function()
    local ns, environment = LoadTools()
    assertEquals(ns.Diagnostics.ThreatLine(), "Threat readable now: yes")
    environment.C_Secrets = {
      ShouldUnitThreatStateBeSecret = function(unit)
        return unit == "player"
      end,
    }
    assertEquals(ns.Diagnostics.ThreatLine(), "Threat readable now: no")
  end)

  it("says whether nameplate aggro is on and how many enemy plates it watches", function()
    local ns = LoadTools()
    local count = 2
    ns.NamePlateThreat = {
      EnemyCount = function()
        return count
      end,
      ReadSummary = function()
        return { readable = count, secret = 1, none = 3, unread = 1 }
      end,
      LevelSummary = function()
        return count - 1, count
      end,
      JoinedSummary = function()
        return { readable = 1, secret = 2, none = 1, unread = 0 }, 3, 1
      end,
    }
    assertEquals(ns.Diagnostics.PlateJoinLine(), "Nameplates that showed up mid-fight in the last combat: 4,"
      .. " your % readable on 1, secret on 2, not on its list on 1, never refreshed on 0"
      .. " · plates picked up without notice: 3 · your % with no spot on screen on 1")
    local tail = " · last combat: 7 enemy plates, your % readable on 2, secret on 1, not on its list on 3,"
      .. " never refreshed on 1"
    assertEquals(ns.Diagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 2" .. tail)
    ns.Profiles.active.plates.threat.show = false
    ns.Profiles.active.plates.health.show = false
    assertEquals(ns.Diagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 2" .. tail)
    ns.Profiles.active.plates.target.show = false
    assertEquals(ns.Diagnostics.PlateLevelLine(),
      'Nameplates: level box found on 1 of 2 (if not, "Just above the level" uses an approximate spot)')
    -- Sin placas a la vista (mobs muertos) sigue contando las del último combate.
    count = 0
    assertEquals(ns.Diagnostics.PlatesLine(), "Nameplates: no · enemy plates in sight: 0"
      .. " · last combat: 5 enemy plates, your % readable on 0, secret on 1, not on its list on 3,"
      .. " never refreshed on 1")
    -- Si no se ha buscado el recuadro del nivel en ninguna placa, no hay línea.
    assertEquals(ns.Diagnostics.PlateLevelLine(), nil)
  end)

  it("prints the client header first and the error summary last", function()
    local ns, environment = LoadTools()
    environment.GetBuildInfo = function()
      return "1.60.1", "71139", "Nov 2026", 16001
    end
    ns.Containers = {
      IsSupported = function()
        return true
      end,
    }
    ns.UnitButton = { alphaFromBooleanWorks = false }
    ns.Headers = { list = {} }
    ns.Diagnostics:Run()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Interface 16001", 1, true) ~= nil)
    assertTrue(string.find(printed[#printed], "No errors recorded.", 1, true) ~= nil)
  end)

  it("prints the lines of module diagnostics and records a module that fails", function()
    local ns, environment = LoadTools()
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
  it("registers /hs and /healsilus", function()
    local _, environment = LoadTools()
    assertEquals(environment.SLASH_HEALSILUS1, "/hs")
    assertEquals(environment.SLASH_HEALSILUS2, "/healsilus")
    assertTrue(type(environment.SlashCmdList.HEALSILUS) == "function")
  end)

  it("opens the settings with no argument and runs diag", function()
    local ns, environment, calls = LoadTools()
    local ran = false
    ns.Diagnostics.Run = function()
      ran = true
    end
    environment.SlashCmdList.HEALSILUS("")
    environment.SlashCmdList.HEALSILUS("  CONFIG ")
    environment.SlashCmdList.HEALSILUS("diag")
    assertEquals(calls, { "toggle", "toggle" })
    assertTrue(ran)
  end)

  it("toggles debug output and frame locking", function()
    local ns, environment = LoadTools()
    local sections = {}
    ns.Events:Register("SETTINGS_CHANGED", function(section)
      sections[#sections + 1] = section
    end)
    environment.SlashCmdList.HEALSILUS("debug")
    assertTrue(environment.HealsilusDB.debug)
    environment.SlashCmdList.HEALSILUS("lock")
    assertEquals(ns.Profiles.active.frames.locked, false)
    assertEquals(sections, { "frames" })
  end)

  it("opens the preview with a clamped size and hides it without a size", function()
    local _, environment, calls = LoadTools()
    environment.SlashCmdList.HEALSILUS("preview 10")
    environment.SlashCmdList.HEALSILUS("preview 99")
    environment.SlashCmdList.HEALSILUS("preview")
    assertEquals(calls, { "preview:10", "preview:40", "preview:hide" })
  end)

  it("toggles the minimap button", function()
    local ns, environment = LoadTools()
    local requested = {}
    ns.MinimapButton = {
      SetHidden = function(_, hidden)
        requested[#requested + 1] = hidden
        environment.HealsilusDB.minimap.hide = hidden
      end,
    }
    environment.SlashCmdList.HEALSILUS("minimap")
    environment.SlashCmdList.HEALSILUS("minimap")
    assertEquals(requested, { true, false })
  end)

  it("prints the help for unknown commands", function()
    local _, environment = LoadTools()
    environment.SlashCmdList.HEALSILUS("bogus")
    assertTrue(string.find(environment.__state.printed[1], "/hs diag", 1, true) ~= nil)
  end)

  it("runs commands registered by modules and lists their help after the core help", function()
    local ns, environment = LoadTools()
    local received = {}
    ns.Commands.Register("bags", function(argument)
      received[#received + 1] = argument
    end, "/hs bags (open or close the bags)")
    environment.SlashCmdList.HEALSILUS("bags")
    environment.SlashCmdList.HEALSILUS("BAGS bank")
    assertEquals(received, { "", "bank" })
    environment.SlashCmdList.HEALSILUS("nothing")
    local printed = environment.__state.printed
    assertTrue(string.find(printed[#printed - 1], "/hs diag", 1, true) ~= nil)
    assertTrue(string.find(printed[#printed], "/hs bags (open or close the bags)", 1, true) ~= nil)
  end)

  it("records a failing module command instead of breaking /hs", function()
    local ns, environment = LoadTools()
    ns.Commands.Register("bags", function()
      error("broken")
    end, "help")
    environment.SlashCmdList.HEALSILUS("bags")
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "Command:bags")
  end)
end)
