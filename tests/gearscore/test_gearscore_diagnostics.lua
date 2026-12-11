-- Línea del GearScore en /ars diag (Arsilus_GearScore/Core/GearScoreDiagnostics.lua).
local Harness = require("harness")
local Stubs = require("wow_stubs")
local GearScoreWorld = require("gearscore_world")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

local FILES = { "Arsilus_GearScore/Core/Database.lua", "Arsilus_GearScore/Core/Score.lua",
  "Arsilus_GearScore/Core/Inspect.lua", "Arsilus_GearScore/Frames/Tooltips.lua", "Arsilus_GearScore/Frames/PaperDoll.lua",
  "Arsilus_GearScore/Core/GearScoreDiagnostics.lua" }

describe("GearScore diagnostics", function()
  it("says whether it is on, your GS and item level, who it remembers, how inspecting goes and what it hooked", function()
    local ns, environment, world = GearScoreWorld.LoadModule(FILES)
    ns.Events:Fire("READY")
    world:AddPlayer("mouseover", "Player-1-0002")
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    world.time = 1002
    world:AddPlayer("target", "Player-1-0003")
    ns.Inspect:Request("target")
    world.time = 1006
    ns.Inspect:ExpirePending(world.time)
    environment.__fireEvent("INSPECT_READY", Stubs.MakeSecret())
    assertEquals(ns.GearScoreDiagnostics.Lines(), {
      "GearScore: module yes · your GS 963 (iLvl 70, every item read) · players remembered 1 · inspections: asked 2, "
        .. "read 1, expired 1, hidden identity 1 · character sheet hooked yes · inspect window hooked no",
    })
    assertEquals(environment.__addons.Arsilus.Diagnostics.providers,
      { { key = "gearscore", lines = ns.GearScoreDiagnostics.Lines } })
  end)

  it("says when some of your items are not loaded yet and when the module is off", function()
    local ns, _, world = GearScoreWorld.LoadModule(FILES)
    world.uncached[19019] = true
    world.enabled = false
    assertEquals(ns.GearScoreDiagnostics.Line(),
      "GearScore: module no · your GS 845 (iLvl 70, some items not loaded yet) · players remembered 0 · inspections: "
        .. "asked 0, read 0, expired 0, hidden identity 0 · character sheet hooked no · inspect window hooked no")
  end)
end)
