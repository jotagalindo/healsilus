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

describe("Healing diagnostics", function()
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
end)
