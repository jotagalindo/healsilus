-- Inspeccionar a otros jugadores (Arsilus_GearScore/Core/Inspect.lua): cuándo se pide, qué se lee con INSPECT_READY,
-- los objetos que tardan en cargar, la ventana de inspeccionar de Blizzard y los GUID secretos.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local GearScoreWorld = require("gearscore_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil =
  Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local FILES = { "Arsilus_GearScore/Core/Database.lua", "Arsilus_GearScore/Core/Score.lua",
  "Arsilus_GearScore/Core/Inspect.lua", "Arsilus_GearScore/Frames/Tooltips.lua", "Arsilus_GearScore/Frames/PaperDoll.lua" }

local OTHER, SECOND = "Player-1-0002", "Player-1-0003"

-- El módulo cargado, con READY ya recibido y un sacerdote con el equipo de prueba bajo el ratón.
local function LoadInspect(options)
  local ns, environment, world = GearScoreWorld.LoadModule(FILES, options)
  ns.Events:Fire("READY")
  world:AddPlayer("mouseover", OTHER)
  return ns, environment, world
end

describe("Inspect:Request", function()
  it("asks once for a player, reads them with INSPECT_READY, remembers them and lets the client go", function()
    local ns, _, world = LoadInspect()
    assertTrue(ns.Inspect:Request("mouseover"))
    assertEquals(world.notified, { "mouseover" })
    world:Ready("mouseover")
    assertEquals(ns.Inspect.known[OTHER],
      { score = GearScoreWorld.SET_SCORE, itemLevel = GearScoreWorld.SET_ITEM_LEVEL, complete = true, time = 1000 })
    assertNil(ns.Inspect.pending)
    assertEquals(world.cleared, 1)
    assertEquals(ns.Inspect.counts, { requested = 1, received = 1, expired = 0, secret = 0 })
    assertEquals(ns.Inspect:KnownCount(), 1)
  end)

  it("uses the item level the client gives for an inspected player", function()
    local ns, _, world = LoadInspect()
    world.inspectItemLevels.mouseover = 71.8
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    assertEquals(ns.Inspect.known[OTHER].itemLevel, 71)
  end)

  it("never asks in combat, for you, for a creature or for someone the client will not inspect", function()
    local ns, environment, world = LoadInspect()
    environment.__state.inCombat = true
    assertFalse(ns.Inspect:Request("mouseover"))
    environment.__state.inCombat = false
    world:AddPlayer("target", world.units.player.guid)
    assertFalse(ns.Inspect:Request("target"))
    world.units.focus = { guid = "Creature-0-1-2-3-4-5", player = false, canInspect = true, equipment = {} }
    assertFalse(ns.Inspect:Request("focus"))
    world:AddPlayer("party1", SECOND).canInspect = false
    assertFalse(ns.Inspect:Request("party1"))
    assertEquals(world.notified, {})
    assertEquals(ns.Inspect.counts.requested, 0)
  end)

  it("never asks while Blizzard's inspect window is open: that inspection is Blizzard's", function()
    local ns, _, world = LoadInspect()
    world:LoadInspect()
    world:AddPlayer("target", SECOND)
    world:OpenInspect("target")
    assertFalse(ns.Inspect:Request("mouseover"))
    assertEquals(world.notified, { "target" })
  end)

  it("asks at most once every 1.5 s, one at a time, and not again for 5 minutes", function()
    local ns, _, world = LoadInspect()
    world:AddPlayer("target", SECOND)
    assertTrue(ns.Inspect:Request("mouseover"))
    world:Ready("mouseover")
    world.time = 1001
    assertFalse(ns.Inspect:Request("target"))
    world.time = 1001.5
    assertTrue(ns.Inspect:Request("target"))
    world.time = 1003
    assertFalse(ns.Inspect:Request("mouseover"))
    world:Ready("target")
    world.time = 1250
    assertFalse(ns.Inspect:Request("mouseover"))
    world.time = 1300
    assertTrue(ns.Inspect:Request("mouseover"))
    assertEquals(world.notified, { "mouseover", "target", "mouseover" })
  end)

  it("forgets after 3 s a request that got no answer, and asks for someone else", function()
    local ns, _, world = LoadInspect()
    world:AddPlayer("target", SECOND)
    assertTrue(ns.Inspect:Request("mouseover"))
    world.time = 1002
    assertFalse(ns.Inspect:Request("target"))
    world.time = 1003
    assertTrue(ns.Inspect:Request("target"))
    assertEquals(ns.Inspect.counts.expired, 1)
    assertEquals(ns.Inspect.pending.guid, SECOND)
  end)

  it("asks nobody whose GUID comes secret (dungeons, raids, PvP)", function()
    local ns, _, world = LoadInspect()
    world.secretGuids = true
    assertFalse(ns.Inspect:Request("mouseover"))
    assertEquals(world.notified, {})
  end)
end)

describe("Inspect:OnInspectReady", function()
  it("reads again every 0.4 s while items are still loading", function()
    local ns, environment, world = LoadInspect()
    world.uncached[19019] = true
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    assertNil(ns.Inspect.known[OTHER])
    assertEquals(#environment.__state.timers, 1)
    assertEquals(environment.__state.timers[1].delay, 0.4)
    assertEquals(world.cleared, 0)
    world.uncached[19019] = nil
    environment.__runTimers()
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE)
    assertTrue(ns.Inspect.known[OTHER].complete)
    assertEquals(world.cleared, 1)
  end)

  it("keeps what it has after 8 more reads", function()
    local ns, environment, world = LoadInspect()
    world.uncached[19019] = true
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    for _ = 1, 7 do
      environment.__runTimers()
    end
    assertNil(ns.Inspect.known[OTHER])
    environment.__runTimers()
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE - 118)
    assertFalse(ns.Inspect.known[OTHER].complete)
    assertEquals(environment.__state.timers, {})
    assertNil(ns.Inspect.pending)
  end)

  it("follows the player to another unit when the first one changes between reads", function()
    local ns, environment, world = LoadInspect()
    world.uncached[19019] = true
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    world.units.target, world.units.mouseover = world.units.mouseover, nil
    world.uncached[19019] = nil
    environment.__runTimers()
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE)
  end)

  it("finds a group member in their party or raid unit when the inspection arrives after the request expired", function()
    local ns, _, world = LoadInspect()
    world.units.mouseover = nil
    world:AddPlayer("party2", OTHER)
    world:AddPlayer("raid7", SECOND)
    ns.Inspect:Request("party2")
    world.time = 1004
    ns.Inspect:ExpirePending(world.time)
    world:Ready("party2")
    world:Ready("raid7")
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE)
    assertEquals(ns.Inspect.known[SECOND].score, GearScoreWorld.SET_SCORE)
    assertEquals(ns.Inspect.counts, { requested = 1, received = 2, expired = 1, secret = 0 })
  end)

  it("lets the request and the client go, remembering nothing, when the player is in no unit anymore", function()
    local ns, environment, world = LoadInspect()
    ns.Inspect:Request("mouseover")
    world.units.mouseover = nil
    environment.__fireEvent("INSPECT_READY", OTHER)
    assertNil(ns.Inspect.pending)
    assertEquals(world.cleared, 1)
    assertEquals(ns.Inspect.known, {})
  end)

  it("also reads the inspections of Blizzard's window, and leaves the client to it", function()
    local ns, _, world = LoadInspect()
    world:LoadInspect()
    world:AddPlayer("target", SECOND)
    world:OpenInspect("target")
    world:Ready("target")
    assertEquals(ns.Inspect.known[SECOND].score, GearScoreWorld.SET_SCORE)
    assertEquals(world.cleared, 0)
    assertEquals(ns.Inspect.counts, { requested = 0, received = 1, expired = 0, secret = 0 })
  end)

  it("does not let the client go while Blizzard's window shows someone, even after its own request", function()
    local ns, _, world = LoadInspect()
    world:LoadInspect()
    world:AddPlayer("target", SECOND)
    ns.Inspect:Request("mouseover")
    world:OpenInspect("target")
    world:Ready("mouseover")
    assertNil(ns.Inspect.pending)
    assertEquals(world.cleared, 0)
  end)

  it("only counts an INSPECT_READY whose GUID comes secret", function()
    local ns, environment = LoadInspect()
    environment.__fireEvent("INSPECT_READY", Stubs.MakeSecret())
    assertEquals(ns.Inspect.counts.secret, 1)
    assertEquals(ns.Inspect.known, {})
  end)

  it("does nothing with the module switched off", function()
    local ns, _, world = LoadInspect()
    world.enabled = false
    world:Ready("mouseover")
    assertEquals(ns.Inspect.known, {})
    assertEquals(ns.Inspect.counts.received, 0)
  end)

  it("remembers nobody with nothing equipped", function()
    local ns, _, world = LoadInspect()
    world.units.mouseover.equipment = {}
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    assertEquals(ns.Inspect.known, {})
    assertEquals(world.cleared, 1)
  end)
end)
