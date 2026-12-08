local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus_Tank/Core/Database.lua", "Arsilus_Tank/Core/TankDiagnostics.lua" }

local function LoadTools()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, FILES).tank
  ns.Profiles = { active = ns.Database.DefaultProfile() }
  return ns, environment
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
    assertEquals(ns.TankDiagnostics.PlateJoinLine(), "Nameplates that showed up mid-fight in the last combat: 4,"
      .. " your % readable on 1, secret on 2, not on its list on 1, never refreshed on 0"
      .. " · plates picked up without notice: 3 · your % with no spot on screen on 1")
    local tail = " · last combat: 7 enemy plates, your % readable on 2, secret on 1, not on its list on 3,"
      .. " never refreshed on 1"
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 2" .. tail)
    ns.Profiles.active.plates.threat.show = false
    ns.Profiles.active.plates.health.show = false
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 2" .. tail)
    -- Cualquiera de los tres textos a la vista cuenta.
    ns.Profiles.active.plates.target.show = false
    ns.Profiles.active.plates.health.show = true
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 2" .. tail)
    ns.Profiles.active.plates.health.show = false
    ns.Profiles.active.plates.threat.show = true
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 2" .. tail)
    -- Con el tanque apagado no sale ninguno.
    ns.Modules = {
      IsEnabled = function(key)
        assertEquals(key, "tank")
        return false
      end,
    }
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: no · enemy plates in sight: 2" .. tail)
    ns.Modules = ns.Core.Modules
    ns.Profiles.active.plates.threat.show = false
    assertEquals(ns.TankDiagnostics.PlateLevelLine(),
      'Nameplates: level box found on 1 of 2 (if not, "Just above the level" uses an approximate spot)')
    -- Sin placas a la vista (mobs muertos) sigue contando las del último combate.
    count = 0
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: no · enemy plates in sight: 0"
      .. " · last combat: 5 enemy plates, your % readable on 0, secret on 1, not on its list on 3,"
      .. " never refreshed on 1")
    -- Si no se ha buscado el recuadro del nivel en ninguna placa, no hay línea.
    assertEquals(ns.TankDiagnostics.PlateLevelLine(), nil)
  end)

  it("gives its lines to /ars diag, the level line only when it was searched", function()
    local ns = LoadTools()
    local searched = 0
    ns.NamePlateThreat = {
      EnemyCount = function()
        return 0
      end,
      ReadSummary = function()
        return { readable = 0, secret = 0, none = 0, unread = 0 }
      end,
      LevelSummary = function()
        return 0, searched
      end,
      JoinedSummary = function()
        return { readable = 0, secret = 0, none = 0, unread = 0 }, 0, 0
      end,
      ThreatNow = function()
        return {}
      end,
    }
    assertEquals(#ns.TankDiagnostics.Lines(), 2)
    searched = 3
    local lines = ns.TankDiagnostics.Lines()
    assertEquals(#lines, 3)
    assertEquals(lines[1], ns.TankDiagnostics.PlatesLine())
    assertEquals(ns.Diagnostics.providers, { { key = "tank", lines = ns.TankDiagnostics.Lines } })
  end)

  it("says the texts are off, without failing, when its section could not be prepared", function()
    local ns = LoadTools()
    ns.Profiles = { active = false }
    ns.NamePlateThreat = {
      EnemyCount = function()
        return 1
      end,
      ReadSummary = function()
        return { readable = 1, secret = 0, none = 0, unread = 0 }
      end,
    }
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: no · enemy plates in sight: 1"
      .. " · last combat: 1 enemy plates, your % readable on 1, secret on 0, not on its list on 0,"
      .. " never refreshed on 0")
  end)
end)
