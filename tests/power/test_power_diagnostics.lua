-- Línea de las barras de recurso en /ars diag (Arsilus_Power/Core/PowerDiagnostics.lua).
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

local FILES = { "Arsilus_Power/Core/Database.lua", "Arsilus_Power/Frames/PowerBars.lua",
  "Arsilus_Power/Core/PowerDiagnostics.lua" }

-- El diagnóstico con un resumen de las barras de mentira (summary) en vez del de verdad.
local function LoadDiagnostics()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.power
  local summary = {}
  ns.PowerBars.Summary = function()
    return summary
  end
  return ns, summary, addons.core
end

describe("Power diagnostics", function()
  it("says where the bars hang, the current power and each ticked bar with its value as the client gives it", function()
    local ns, summary = LoadDiagnostics()
    summary.enabled, summary.anchor, summary.currentType = true, "container", 3
    summary.bars = {
      { key = "mana", shown = true, value = 1884, maximum = 5000 },
      { key = "rage", shown = false, value = Stubs.MakeSecret(), maximum = 100 },
    }
    assertEquals(ns.PowerDiagnostics.Line(), "Player power bars: yes · anchored under the player frame's bottom area"
      .. " · current power: Energy · Mana shown, 1884 / 5000; Rage hidden, secret / 100")
  end)

  it("says when nothing is ticked, where it could not anchor and a power it has no bar for", function()
    local ns, summary = LoadDiagnostics()
    summary.enabled, summary.anchor, summary.currentType, summary.bars = true, "none", 6, {}
    assertEquals(ns.PowerDiagnostics.Line(), "Player power bars: yes · anchored nowhere (no PlayerFrame)"
      .. " · current power: 6 · no bar ticked")
    summary.enabled, summary.anchor, summary.currentType = false, nil, nil
    assertEquals(ns.PowerDiagnostics.Line(), "Player power bars: no · anchored not yet · current power: unknown"
      .. " · no bar ticked")
  end)

  it("gives its line to /ars diag under its own key", function()
    local ns, summary, core = LoadDiagnostics()
    summary.enabled, summary.anchor, summary.currentType, summary.bars = true, "player", 0, {}
    assertEquals(core.Diagnostics.providers, { { key = "power", lines = ns.PowerDiagnostics.Lines } })
    assertEquals(ns.PowerDiagnostics.Lines(), { "Player power bars: yes · anchored under the player frame"
      .. " · current power: Mana · no bar ticked" })
  end)
end)
