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
    assertEquals(ns.Inspect.counts, { requested = 1, received = 1, expired = 0, secret = 0, queued = 0, group = 0 })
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

  it("asks for the last player pointed at as soon as the queue is free, without pointing again", function()
    local ns, environment, world = LoadInspect()
    world:AddPlayer("target", SECOND)
    world:AddPlayer("focus", "Player-1-0004")
    assertTrue(ns.Inspect:Request("mouseover"))
    world:Ready("mouseover")
    world.time = 1000.5
    assertFalse(ns.Inspect:Request("target"))
    assertFalse(ns.Inspect:Request("focus"))
    assertTrue(ns.Inspect:Waiting("Player-1-0004"))
    assertFalse(ns.Inspect:Waiting(SECOND))
    environment.__runTimers()
    assertEquals(world.notified, { "mouseover" })
    world.time = 1001.5
    environment.__runTimers()
    assertEquals(world.notified, { "mouseover", "focus" })
    assertEquals(ns.Inspect.counts.queued, 1)
  end)

  it("asks for them when the previous request expires, but never in combat", function()
    local ns, environment, world = LoadInspect()
    world:AddPlayer("target", SECOND)
    assertTrue(ns.Inspect:Request("mouseover"))
    world.time = 1002
    assertFalse(ns.Inspect:Request("target"))
    world.time = 1003
    environment.__runTimers()
    assertEquals(world.notified, { "mouseover", "target" })
    assertEquals(ns.Inspect.counts.expired, 1)
    world:Ready("target")
    world.units.target.guid = "Player-1-0004"
    world.time = 1004
    environment.__state.inCombat = true
    assertFalse(ns.Inspect:Request("target"))
    assertFalse(ns.Inspect:Waiting("Player-1-0004"))
    world.time = 1010
    environment.__runTimers()
    assertEquals(world.notified, { "mouseover", "target" })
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
    local delays = {}
    for _, timer in ipairs(environment.__state.timers) do
      delays[#delays + 1] = timer.delay
    end
    assertEquals(delays, { 3, 0.4 })
    assertEquals(world.cleared, 0)
    world.uncached[19019] = nil
    environment.__runTimers()
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE)
    assertTrue(ns.Inspect.known[OTHER].complete)
    assertEquals(world.cleared, 1)
  end)

  it("keeps what it has 3.2 s after the first read", function()
    local ns, environment, world = LoadInspect()
    world.uncached[19019] = true
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    for step = 1, 7 do
      world.time = 1000 + 0.4 * step
      environment.__runTimers()
    end
    assertNil(ns.Inspect.known[OTHER])
    world.time = 1003.2
    environment.__runTimers()
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE - 118)
    assertFalse(ns.Inspect.known[OTHER].complete)
    assertEquals(environment.__state.timers, {})
    assertNil(ns.Inspect.pending)
  end)

  -- Con la subasta abierta llegan cientos de GET_ITEM_INFO_RECEIVED: solo se escucha mientras falta algún objeto, y
  -- varios juntos dan una sola lectura.
  it("reads again as soon as a missing item arrives, and only listens to arriving items meanwhile", function()
    local ns, environment, world = LoadInspect()
    assertNil(ns.Inspect.eventFrame.events.GET_ITEM_INFO_RECEIVED)
    world.uncached[19019] = true
    ns.Inspect:Request("mouseover")
    world:Ready("mouseover")
    assertTrue(ns.Inspect.eventFrame.events.GET_ITEM_INFO_RECEIVED)
    world.uncached[19019] = nil
    environment.__state.timers = {}
    environment.__fireEvent("GET_ITEM_INFO_RECEIVED", 19019, true)
    environment.__fireEvent("GET_ITEM_INFO_RECEIVED", 18523, true)
    assertEquals(#environment.__state.timers, 1)
    assertEquals(environment.__state.timers[1].delay, 0)
    environment.__runTimers()
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE)
    assertTrue(ns.Inspect.known[OTHER].complete)
    assertNil(ns.Inspect.eventFrame.events.GET_ITEM_INFO_RECEIVED)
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
    assertEquals(ns.Inspect.counts, { requested = 1, received = 2, expired = 1, secret = 0, queued = 0, group = 0 })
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
    assertEquals(ns.Inspect.counts, { requested = 0, received = 1, expired = 0, secret = 0, queued = 0, group = 0 })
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

describe("Inspect, the group", function()
  -- Un grupo: party1 y party3 a la vista, party2 lejos.
  local function LoadGroup()
    local ns, environment, world = LoadInspect()
    world.units.mouseover = nil
    world.group = "party"
    world:AddPlayer("party1", OTHER)
    world:AddPlayer("party2", SECOND).visible = false
    world:AddPlayer("party3", "Player-1-0004")
    return ns, environment, world
  end

  it("inspects the group out of combat one by one, every 1.5 s, only who is in sight and not known lately", function()
    local ns, environment, world = LoadGroup()
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals(world.notified, { "party1" })
    world:Ready("party1")
    environment.__runTimers()
    assertEquals(world.notified, { "party1" })
    world.time = 1001.5
    environment.__runTimers()
    assertEquals(world.notified, { "party1", "party3" })
    -- party3 no contesta: caduca y no se le vuelve a pedir hasta pasado un minuto.
    world.time = 1004.5
    environment.__runTimers()
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals(world.notified, { "party1", "party3" })
    assertEquals(ns.Inspect.counts.expired, 1)
    world.time = 1065
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals(world.notified, { "party1", "party3", "party3" })
    assertEquals(ns.Inspect.counts.group, 3)
    assertEquals(ns.Inspect.known[OTHER].score, GearScoreWorld.SET_SCORE)
  end)

  it("leaves the group alone in combat, with inspecting by itself off or with Blizzard's window open", function()
    local ns, environment, world = LoadGroup()
    environment.__state.inCombat = true
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    environment.__state.inCombat = false
    ns.Profiles.active.gear.autoInspect = false
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals(world.notified, {})
    ns.Profiles.active.gear.autoInspect = true
    world:LoadInspect()
    world:AddPlayer("target", "Player-1-0005")
    world:OpenInspect("target")
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals(world.notified, { "target" })
    environment.InspectFrame:Hide()
    environment.__runTimers()
    assertEquals(world.notified, { "target", "party1" })
  end)
end)
