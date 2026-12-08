local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Spells.lua",
  "Arsilus_Healing/Data/Druid.lua", "Arsilus_Healing/Auras/DispelOverride.lua", "Arsilus_Healing/Core/HealingDiagnostics.lua",
}

local KNOWN = {
  [5185] = { name = "Toque de sanación" }, [774] = { name = "Rejuvenecimiento" }, [8936] = { name = "Recrecimiento" },
  [2782] = { name = "Quitar maldición" }, [2893] = { name = "Suprimir veneno" }, [8946] = { name = "Curar envenenamiento" },
  [20484] = { name = "Renacer" }, [1126] = { name = "Marca de lo Salvaje" }, [21849] = { name = "Don de lo Salvaje" },
}

local function LoadTools()
  local environment = Stubs.NewEnvironment({ spells = KNOWN })
  local ns = Loader.LoadAddons(environment, FILES).healing
  ns.Profiles = { active = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {}), source = "class" }
  return ns, environment
end

-- Lo que leen las líneas de la curación de las piezas que este fichero no carga: sin buffs vigilados, sin barras ni
-- cabeceras y con el estilo de serie.
local function StubPieces(ns, containersSupported, alphaFromBooleanWorks)
  ns.Containers = {
    IsSupported = function()
      return containersSupported
    end,
  }
  ns.MissingBuffs = {
    resolved = {}, READ_OUTCOMES = { "READ", "FAR", "SECRET", "BLOCKED", "NATIVE" },
    CanRead = function()
      return true
    end,
    AlwaysReadable = function()
      return {}
    end,
  }
  ns.UnitButton = { alphaFromBooleanWorks = alphaFromBooleanWorks, buttons = {} }
  ns.Headers = { list = {} }
  ns.Styles = { activeName = "Healsilus", context = "solo" }
end

describe("Healing diagnostics", function()
  -- El cliente de prueba no conoce el Revivir del druida (437138 ni 50769): sale el primero.
  it("lists spell IDs used by the profile that the client cannot resolve", function()
    local ns = LoadTools()
    assertEquals(ns.HealingDiagnostics.UnresolvedSpells(ns.Profiles.active), { "437138", "467" })
  end)

  it("also checks the resurrection spell of your class", function()
    local ns, environment = LoadTools()
    environment.__state.classToken = "PRIEST"
    assertEquals(ns.HealingDiagnostics.UnresolvedSpells(ns.Profiles.active), { "2006", "467" })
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
    assertEquals(ns.HealingDiagnostics.AurasLine(), "Auras readable now: yes · watched buffs: 1 · bars missing a buff: 1")
    readable = false
    assertEquals(ns.HealingDiagnostics.AurasLine(), "Auras readable now: no · watched buffs: 1 · bars missing a buff: 1")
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
    assertEquals(ns.HealingDiagnostics.AuraReadsLine(),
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
    assertEquals(ns.HealingDiagnostics.NeverSecretBuffsLine(), nil)
    list = { { label = "Marca de lo Salvaje", readable = true }, { label = "Espinas", readable = false } }
    assertEquals(ns.HealingDiagnostics.NeverSecretBuffsLine(),
      "Buffs readable even when auras are secret (PvP match): Marca de lo Salvaje: yes · Espinas: no")
  end)

  it("says whether threat can be read now", function()
    local ns, environment = LoadTools()
    assertEquals(ns.HealingDiagnostics.ThreatLine(), "Threat readable now: yes")
    environment.C_Secrets = {
      ShouldUnitThreatStateBeSecret = function(unit)
        return unit == "player"
      end,
    }
    assertEquals(ns.HealingDiagnostics.ThreatLine(), "Threat readable now: no")
  end)

  it("checks the client APIs and events the healing uses, the core does not", function()
    local ns = LoadTools()
    local checks = ns.HealingDiagnostics.ClientLines()
    assertEquals(checks,
      ns.Diagnostics.CheckLines(ns.HealingDiagnostics.API_CHECKS, ns.HealingDiagnostics.EVENT_CHECKS))
    local text = table.concat(checks, "|")
    for _, expected in ipairs({ "CreateUnitHealPredictionCalculator: ", "UnitGetDetailedHealPrediction: ",
      "UnitHealthMissing: ", "AbbreviateLargeNumbers: ", "C_UnitAuras.GetAuraDataBySpellName: ",
      "C_SpellBook.GetSpellBookItemInfo: ", "RegisterStateDriver: ", "event UNIT_IN_RANGE_UPDATE: ",
      "event UNIT_HEAL_PREDICTION: ", "event UNIT_ABSORB_AMOUNT_CHANGED: ", "event UNIT_THREAT_SITUATION_UPDATE: " }) do
      assertTrue(string.find(text, expected, 1, true) ~= nil, expected)
    end
  end)

  it("gives /ars diag its client checks first and then its other lines", function()
    local ns = LoadTools()
    StubPieces(ns, true, false)
    local lines = ns.HealingDiagnostics.Lines()
    assertEquals(lines[1], "Native aura containers: OK")
    assertEquals(lines[2], "SetAlphaFromBoolean: MISSING")
    assertEquals(lines[6], "Unknown spell IDs: 437138, 467")
    assertEquals(lines[#lines], "Style: Healsilus · situation: solo")
    assertEquals(#lines, 7)
    ns.HealingDiagnostics.UnresolvedSpells = function()
      return {}
    end
    assertEquals(ns.HealingDiagnostics.Lines()[6], "Every spell ID in the profile exists.")
    assertEquals(ns.Diagnostics.providers, {
      { key = "healing", lines = ns.HealingDiagnostics.ClientLines },
      { key = "healing", lines = ns.HealingDiagnostics.Lines },
    })
  end)

  it("still prints the client API and event lines when another healing line fails", function()
    local ns, environment = LoadTools()
    StubPieces(ns, true, true)
    ns.Containers.IsSupported = function()
      error("containers broke")
    end
    ns.Diagnostics:RunProviders()
    local printed = table.concat(environment.__state.printed, "|")
    for _, line in ipairs(ns.HealingDiagnostics.ClientLines()) do
      assertTrue(string.find(printed, line, 1, true) ~= nil, line)
    end
    assertEquals(ns.Diagnostics.errors[1].context, "Diagnostics:healing")
  end)

  it("adds the never-secret buffs, the buttons of each header, and no spell line without its section", function()
    local ns = LoadTools()
    StubPieces(ns, false, true)
    ns.MissingBuffs.AlwaysReadable = function()
      return { { label = "Marca de lo Salvaje", readable = true } }
    end
    ns.Headers = {
      list = { { healsilusKind = "party" } },
      CountButtons = function()
        return 5
      end,
    }
    ns.Profiles = { active = false }
    assertEquals(ns.HealingDiagnostics.Lines(), {
      "Native aura containers: MISSING",
      "SetAlphaFromBoolean: OK",
      "Auras readable now: yes · watched buffs: 0 · bars missing a buff: 0",
      "Last buff check per bar: read 0 · out of sight 0 · secret auras 0 · could not read 0 · native mark 0",
      "Buffs readable even when auras are secret (PvP match): Marca de lo Salvaje: yes",
      "Threat readable now: yes",
      "Header party: 5 buttons",
      "Style: Healsilus · situation: solo",
    })
  end)
end)
