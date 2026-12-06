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

describe("Tank diagnostics", function()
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
end)
