-- El GearScore en los tooltips (Arsilus_GearScore/Frames/Tooltips.lua): el tuyo, el de otro jugador (al momento si se
-- recuerda, cuando llega su inspección si no) y el de los objetos que se equipan.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local GearScoreWorld = require("gearscore_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_GearScore/Core/Database.lua", "Arsilus_GearScore/Core/Score.lua",
  "Arsilus_GearScore/Core/Inspect.lua", "Arsilus_GearScore/Frames/Tooltips.lua", "Arsilus_GearScore/Frames/PaperDoll.lua" }

local OTHER, SECOND = "Player-1-0002", "Player-1-0003"
local GOLD = { 1, 0.82, 0 }

-- El módulo con los tooltips enganchados y READY recibido; un sacerdote con el equipo de prueba bajo el ratón.
local function LoadTooltips()
  local ns, environment, world = GearScoreWorld.LoadModule(FILES)
  assertTrue(ns.Tooltips:Initialize())
  ns.Events:Fire("READY")
  world:AddPlayer("mouseover", OTHER)
  return ns, environment, world
end

local function Settings(ns)
  return ns.Profiles.active.gear
end

-- Lo añadido al tooltip, sin el propio tooltip: { left, right, color, rightColor }.
local function Lines(world)
  local lines = {}
  for _, line in ipairs(world.lines) do
    lines[#lines + 1] = { left = line.left, right = line.right, color = line.color, rightColor = line.rightColor }
  end
  return lines
end

-- La línea mientras llega la inspección: "GearScore: loading…" en gris, con el lado del nivel de objeto vacío.
local function LoadingLine(ns)
  local grey = { ns.Score.Color(0) }
  return { left = "GearScore: loading…", right = "", color = grey, rightColor = grey }
end

local function ScoreLine(ns, score, itemLevel)
  return {
    left = "GearScore " .. score, right = "iLvl " .. itemLevel, color = { ns.Score.Color(score) }, rightColor = GOLD,
  }
end

describe("Tooltips on players", function()
  it("adds your GearScore in its colour and your item level in gold, at once", function()
    local ns, _, world = LoadTooltips()
    world:ShowUnit("player")
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, 70) })
    assertEquals(world.notified, {})
  end)

  it("adds a single line without the item level when it is off", function()
    local ns, _, world = LoadTooltips()
    Settings(ns).itemLevel = false
    world:ShowUnit("player")
    assertEquals(Lines(world), { { color = { ns.Score.Color(GearScoreWorld.SET_SCORE) }, left = "GearScore 963" } })
  end)

  it("says loading while it inspects another player and fills that same line when the inspection arrives", function()
    local ns, _, world = LoadTooltips()
    world:ShowUnit("mouseover")
    assertEquals(Lines(world), { LoadingLine(ns) })
    assertEquals(world.notified, { "mouseover" })
    world:Ready("mouseover")
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, GearScoreWorld.SET_ITEM_LEVEL) })
    world:Ready("mouseover")
    assertEquals(#world.lines, 1)
  end)

  it("shows at once what it remembers and does not inspect that player again for 5 minutes", function()
    local ns, _, world = LoadTooltips()
    world:ShowUnit("mouseover")
    world:Ready("mouseover")
    world.time = 1100
    world:ShowUnit("mouseover")
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, GearScoreWorld.SET_ITEM_LEVEL) })
    assertEquals(world.notified, { "mouseover" })
  end)

  it("does not add someone else's inspection to the tooltip of another player", function()
    local ns, _, world = LoadTooltips()
    world:AddPlayer("target", SECOND)
    world:ShowUnit("mouseover")
    world:Ready("target")
    assertEquals(Lines(world), { LoadingLine(ns) })
  end)

  it("adds nothing when the inspection arrives after the tooltip was hidden or cleared", function()
    local ns, environment, world = LoadTooltips()
    world:ShowUnit("mouseover")
    environment.GameTooltip:Hide()
    world:Ready("mouseover")
    assertEquals(Lines(world), { LoadingLine(ns) })
  end)

  -- Pasar el ratón de uno a otro: el segundo llega con la cola ocupada (la petición de antes hace menos de 1,5 s). Se
  -- le pide en cuanto se puede, con el tooltip aún abierto, sin volver a pasar el ratón.
  it("asks for the next player as soon as the queue is free and fills their open tooltip", function()
    local ns, environment, world = LoadTooltips()
    world:ShowUnit("mouseover")
    world:Ready("mouseover")
    world.time = 1000.5
    world:AddPlayer("target", SECOND)
    world:ShowUnit("target")
    assertEquals(Lines(world), { LoadingLine(ns) })
    assertEquals(world.notified, { "mouseover" })
    world.time = 1001.5
    environment.__runTimers()
    assertEquals(world.notified, { "mouseover", "target" })
    world:Ready("target")
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, GearScoreWorld.SET_ITEM_LEVEL) })
  end)

  it("says there is no data when the inspection never answers", function()
    local ns, environment, world = LoadTooltips()
    world:ShowUnit("mouseover")
    world.time = 1003
    environment.__runTimers()
    assertEquals(Lines(world), {
      { left = "GearScore: no data", right = "", color = { ns.Score.Color(0) }, rightColor = { ns.Score.Color(0) } },
    })
  end)

  it("shows what it remembers without inspecting when inspecting by itself is off", function()
    local ns, _, world = LoadTooltips()
    Settings(ns).autoInspect = false
    world:ShowUnit("mouseover")
    assertEquals(world.notified, {})
    ns.Inspect.known[OTHER] = { score = 500, itemLevel = 60, complete = true, time = 1000 }
    world:ShowUnit("mouseover")
    assertEquals(Lines(world), { ScoreLine(ns, 500, 60) })
  end)

  -- Una barra de curación: GameTooltip_SetDefaultAnchor(GameTooltip, barra) y SetUnit("party2"); en Forever, GetUnit
  -- saca la unidad de UnitTokenFromGUID, que ahí puede no dar ninguna.
  local function Bar(environment, unit)
    local bar = environment.CreateFrame("Button", nil, environment.UIParent)
    bar:SetAttribute("unit", unit)
    return bar
  end

  it("takes the player of a unit frame's tooltip from the frame when GetUnit gives no unit (healing bars)", function()
    local ns, environment, world = LoadTooltips()
    world:AddPlayer("party2", SECOND)
    local bar = Bar(environment, "party2")
    world:ShowUnit("party2", { owner = bar, tokenless = true })
    assertEquals(world.notified, { "party2" })
    world:Ready("party2")
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, GearScoreWorld.SET_ITEM_LEVEL) })
    world.time = 1100
    world:ShowUnit("party2", { owner = bar, tokenless = true })
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, GearScoreWorld.SET_ITEM_LEVEL) })
    assertEquals(world.notified, { "party2" })
    world:ShowUnit("player", { owner = Bar(environment, "player"), tokenless = true })
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, 70) })
    assertEquals(ns.Tooltips.counts, { tooltip = 0, owner = 3, mouseover = 0, guid = 0, none = 0 })
  end)

  it("falls back on the mouseover unit and then on the GUID alone, never on a unit that is someone else", function()
    local ns, environment, world = LoadTooltips()
    world:AddPlayer("party2", OTHER)
    world:ShowUnit("party2", { owner = Bar(environment, "party3"), tokenless = true })
    assertEquals(world.notified, { "mouseover" })
    world:Ready("mouseover")
    assertEquals(Lines(world), { ScoreLine(ns, GearScoreWorld.SET_SCORE, GearScoreWorld.SET_ITEM_LEVEL) })
    world:AddPlayer("party3", SECOND)
    ns.Inspect.known[SECOND] = { score = 500, itemLevel = 60, complete = true, time = 1000 }
    world:ShowUnit("party3", { owner = Bar(environment, "party2"), tokenless = true })
    assertEquals(Lines(world), { ScoreLine(ns, 500, 60) })
    assertEquals(world.notified, { "mouseover" })
    assertEquals(ns.Tooltips.counts, { tooltip = 0, owner = 0, mouseover = 1, guid = 1, none = 0 })
  end)

  it("adds nothing to creatures, to players whose GUID comes secret, or with player tooltips or the module off", function()
    local ns, _, world = LoadTooltips()
    world.units.target = { guid = "Creature-0-1-2-3-4-5", player = false, equipment = {} }
    world:ShowUnit("target")
    assertEquals(Lines(world), {})
    world.secretGuids = true
    world:ShowUnit("mouseover")
    assertEquals(Lines(world), {})
    assertEquals(world.notified, {})
    world.secretGuids = false
    Settings(ns).players = false
    world:ShowUnit("player")
    assertEquals(Lines(world), {})
    Settings(ns).players = true
    world.enabled = false
    world:ShowUnit("player")
    world:ShowUnit("mouseover")
    assertEquals(Lines(world), {})
    assertEquals(world.notified, {})
  end)
end)

describe("Tooltips on items", function()
  it("adds the GearScore of an item in the colour of a character wearing it everywhere, and its item level", function()
    local ns, environment, world = LoadTooltips()
    world:ShowItem(16900)
    local expected = {
      left = "GearScore 86", right = "iLvl 76", color = { ns.Score.ItemColor(86) }, rightColor = GOLD,
    }
    assertEquals(Lines(world), { expected })
    world:ShowItem(GearScoreWorld.Link(16900), environment.ItemRefTooltip)
    assertEquals(Lines(world), { expected })
    assertTrue(world.lines[1].tooltip == environment.ItemRefTooltip)
  end)

  it("adds nothing to what is not equipped, to the shirt, to an item still loading or with item tooltips off", function()
    local ns, _, world = LoadTooltips()
    world:ShowItem(2589)
    world:ShowItem(2575)
    assertEquals(Lines(world), {})
    world.uncached[16900] = true
    world:ShowItem(16900)
    assertEquals(Lines(world), {})
    assertEquals(world.requested, { 16900 })
    world.uncached[16900] = nil
    Settings(ns).items = false
    world:ShowItem(16900)
    assertEquals(Lines(world), {})
  end)

  it("takes the item from the link of the tooltip or else from the number the tooltip data brings", function()
    local ns = LoadTooltips()
    local tooltip = { GetItem = function() return nil, nil end }
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 16900 }), 16900)
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = Stubs.MakeSecret() }), nil)
    assertEquals(ns.Tooltips.ItemOf(tooltip, Stubs.MakeSecret()), nil)
    tooltip.GetItem = function() return "Stormrage Cover", GearScoreWorld.Link(16900) end
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 1 }), GearScoreWorld.Link(16900))
    tooltip.GetItem = function() return nil, Stubs.MakeSecret() end
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 16900 }), 16900)
  end)

  -- Al pasar el ratón por un objeto de las bolsas, el de al lado ("Equipado") lo rellena TooltipComparisonManager con
  -- ProcessInfo en ShoppingTooltip1/2 (o ItemRefShoppingTooltip1/2 con un enlace del chat), que no tienen GetItem.
  it("adds the line to the comparison tooltips of what is equipped, which have no GetItem", function()
    local ns, environment, world = LoadTooltips()
    local expected = {
      left = "GearScore 86", right = "iLvl 76", color = { ns.Score.ItemColor(86) }, rightColor = GOLD,
    }
    for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
      world:CompareItem(16900, environment[name])
      assertEquals(Lines(world), { expected })
      assertTrue(world.lines[1].tooltip == environment[name])
    end
    Settings(ns).items = false
    world:CompareItem(16900, environment.ShoppingTooltip1)
    assertEquals(Lines(world), {})
    local errors = environment.__addons.Arsilus.Diagnostics.errors
    assertEquals(#errors, 0)
  end)

  it("takes the item of a tooltip without GetItem from the GUID or the link the tooltip data brings", function()
    local ns, _, world = LoadTooltips()
    local tooltip = {}
    world.itemGuids["Item-1-16900"] = 16900
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 1, guid = "Item-1-16900" }), GearScoreWorld.Link(16900))
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 1, hyperlink = GearScoreWorld.Link(16902) }),
      GearScoreWorld.Link(16902))
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 16900, guid = Stubs.MakeSecret() }), 16900)
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 16900, guid = "Item-1-unknown" }), 16900)
    assertEquals(ns.Tooltips.ItemOf(tooltip, { id = 16900, hyperlink = Stubs.MakeSecret() }), 16900)
  end)
end)

describe("Tooltips:Initialize", function()
  it("notes it in /ars diag and hooks nothing when the client has no tooltip post-calls", function()
    local ns, environment = GearScoreWorld.LoadModule(FILES)
    environment.TooltipDataProcessor = nil
    assertFalse(ns.Tooltips:Initialize())
    local errors = environment.__addons.Arsilus.Diagnostics.errors
    assertEquals(errors[#errors].context, "GearScore:Tooltips")
  end)
end)
