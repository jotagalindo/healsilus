-- Línea del filtro de Buscar grupo en /ars diag (Arsilus_Groups/Core/GroupsDiagnostics.lua).
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

local FILES = { "Arsilus_Groups/Core/Database.lua", "Arsilus_Groups/Frames/GroupFinder.lua",
  "Arsilus_Groups/UI/FinderBar.lua", "Arsilus_Groups/Core/GroupsDiagnostics.lua" }

-- El diagnóstico con un resumen de mentira (summary) en vez del de verdad.
local function LoadDiagnostics()
  local environment = Stubs.NewEnvironment()
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid" }
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.groups
  local summary = {}
  ns.GroupFinder.Summary = function()
    return summary
  end
  return ns, summary, addons.core
end

describe("Groups diagnostics", function()
  it("says whether it filters, the class, the mode, the window and how the last list went", function()
    local ns, summary, core = LoadDiagnostics()
    summary.enabled, summary.filter, summary.class, summary.mode = true, true, "DRUID", "HIDE"
    summary.loaded, summary.installed = true, true
    summary.last = { entries = 12, matched = 3, hidden = 3, unknown = 1 }
    assertEquals(ns.GroupsDiagnostics.Lines(), {
      "Group finder: module yes · filter yes · Druid · Hide · window hooked · last list: 12 entries, 3 with the class, "
        .. "3 hidden, 1 unreadable",
    })
    assertEquals(core.Diagnostics.providers, { { key = "groups", lines = ns.GroupsDiagnostics.Lines } })
  end)

  it("says when the window is not loaded or could not be hooked, and when nothing is known", function()
    local ns, summary = LoadDiagnostics()
    summary.enabled, summary.filter, summary.loaded, summary.installed = false, false, false, false
    assertEquals(ns.GroupsDiagnostics.Line(),
      "Group finder: module no · filter no · unknown · unknown · window not loaded yet · last list: none yet")
    summary.loaded = true
    assertEquals(ns.GroupsDiagnostics.Line(),
      "Group finder: module no · filter no · unknown · unknown · window loaded but not hooked · last list: none yet")
  end)
end)
