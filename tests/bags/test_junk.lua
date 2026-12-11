local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Bolsas de las pruebas: un reloj gris (5374, 223 de cobre), tela de lino (2589) en dos montones, una piedra de hogar
-- (6948, el mercader no la compra) y un cuchillo (2140).
local function Prepare(world)
  world:SetBag(0, 16)
  world:Put(0, 1, 5374)
  world:Put(0, 2, 2589, 5)
  world:Put(0, 3, 6948)
  world:Put(0, 4, 2589, 3)
  world:Put(0, 5, 2140)
end

local function Load(saved, arsilus)
  local world = BagsWorld.New()
  Prepare(world)
  local ns = world:LoadModule()
  world:Login(saved, arsilus)
  return ns, world
end

local function Uses(world)
  local uses = {}
  for _, action in ipairs(world.bagActions) do
    if action[1] == "use" then
      uses[#uses + 1] = action[2] .. ":" .. action[3]
    end
  end
  return uses
end

local function Merchant(world, open)
  world.merchantOpen = open
  world:Fire(open and "MERCHANT_SHOW" or "MERCHANT_CLOSED")
end

describe("Bags junk", function()
  it("counts a grey item to sell unless kept, and any other only when marked, with every item like it", function()
    local ns = Load(nil)
    local watch = ns.Inventory.ReadSlot(0, 1)
    local linen = ns.Inventory.ReadSlot(0, 2)
    assertTrue(ns.Junk.IsMarked(watch))
    assertFalse(ns.Junk.IsMarked(linen))
    assertTrue(ns.Junk.Toggle(linen))
    assertTrue(ns.Junk.IsMarked(ns.Inventory.ReadSlot(0, 4)))
    assertEquals(ns.db.junk, { [2589] = true })
    assertFalse(ns.Junk.Toggle(watch))
    assertEquals(ns.db.keep, { [5374] = true })
    assertTrue(ns.Junk.Toggle(watch))
    assertTrue(ns.Junk.Toggle(watch) == false)
    assertFalse(ns.Junk.Toggle(linen))
    assertEquals(ns.db.junk, {})
    assertFalse(ns.Junk.IsMarked(nil))
  end)

  it("refuses to mark an item merchants do not buy", function()
    local ns = Load(nil)
    local hearthstone = ns.Inventory.ReadSlot(0, 3)
    assertTrue(hearthstone.noValue)
    assertEquals(ns.Junk.Toggle(hearthstone), nil)
    assertEquals(ns.db.junk, {})
  end)

  it("sells what is marked on opening a merchant, in batches, and says how many and for how much", function()
    local ns, world = Load({ junk = { [2589] = true } })
    for slot = 6, 16 do
      world:Put(0, slot, 2589, 1)
    end
    local before = world.money
    Merchant(world, true)
    -- Primera tanda: 10 montones; el resto llega con el reloj.
    assertEquals(#Uses(world), ns.Junk.BATCH_SIZE)
    assertTrue(ns.Junk.selling ~= nil)
    world:RunTimers()
    assertEquals(#Uses(world), 14)
    assertTrue(ns.Junk.selling == nil)
    -- El reloj gris (223), los dos montones de lino del principio (8 × 13) y los once nuevos (11 × 13).
    local earned = 223 + 8 * 13 + 11 * 13
    assertEquals(world.money - before, earned)
    local printed = world.state.printed
    assertTrue(printed[#printed]:find("Sold 14 marked items for " .. earned .. "c", 1, true) ~= nil)
    -- El cuchillo y la piedra de hogar siguen ahí.
    assertEquals(world.bags[0].items[5].itemID, 2140)
    assertEquals(world.bags[0].items[3].itemID, 6948)
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("stops selling when the merchant closes or combat starts, and says what it sold until then", function()
    local ns, world = Load({ junk = { [2589] = true } })
    for slot = 6, 16 do
      world:Put(0, slot, 2589, 1)
    end
    Merchant(world, true)
    Merchant(world, false)
    world:RunTimers()
    assertEquals(#Uses(world), 10)
    assertTrue(ns.Junk.selling == nil)
    assertTrue(world.state.printed[#world.state.printed]:find("Sold 10", 1, true) ~= nil)

    -- Quedan 4 y llegan 10 más: la primera tanda vende 10 y el combate corta el resto.
    world:SetBag(1, 16)
    for slot = 1, 10 do
      world:Put(1, slot, 2589, 1)
    end
    world.bagActions = {}
    Merchant(world, true)
    assertEquals(#Uses(world), 10)
    world:Fire("PLAYER_REGEN_DISABLED")
    world:RunTimers()
    assertEquals(#Uses(world), 10)
    assertTrue(ns.Junk.selling == nil)
  end)

  it("leaves a slot whose item changed, was unmarked or is locked before its batch", function()
    local ns, world = Load({ junk = { [2589] = true } })
    for slot = 6, 16 do
      world:Put(0, slot, 2589, 1)
    end
    world.merchantOpen = true
    ns.Junk.merchantOpen = true
    local list = ns.Junk.ToSell()
    assertEquals(#list, 14)
    ns.Junk.selling = { list = list, nextPosition = 11, count = 0, money = 0 }
    world:Put(0, 14, 2140)
    world:Put(0, 15, 2589, 1, { locked = true })
    ns.Junk.SellBatch(ns.Junk)
    assertEquals(Uses(world), { "0:13", "0:16" })
  end)

  it("sells nothing with the module off or in combat, and nothing twice when the merchant shows again", function()
    local ns, world = Load(nil, { characters = { ["Arsilus-Bah"] = { class = "DRUID", disabledModules = { bags = true } } } })
    Merchant(world, true)
    assertEquals(Uses(world), {})
    Merchant(world, false)

    ns, world = Load(nil)
    world:Fire("PLAYER_REGEN_DISABLED")
    Merchant(world, true)
    assertEquals(Uses(world), {})
    world:Fire("PLAYER_REGEN_ENABLED")
    Merchant(world, false)
    Merchant(world, true)
    assertEquals(Uses(world), { "0:1" })
    Merchant(world, true)
    assertEquals(Uses(world), { "0:1" })
  end)
end)

describe("Bags sell mode", function()
  it("marks and unmarks with a click in sell mode, with the coin on every item like it, and turns off on closing", function()
    local ns, world = Load(nil)
    local window = ns.Bags.windows.bags
    window:Open()
    local watch, linen, other = window.liveButtons["0:1"], window.liveButtons["0:2"], window.liveButtons["0:4"]
    assertTrue(watch.JunkIcon:IsShown())
    assertFalse(linen.JunkIcon:IsShown())
    assertFalse(linen.healsilusMarker:IsShown())
    window.sellButton:Click()
    assertTrue(window.marking)
    assertTrue(linen.healsilusMarker:IsShown())
    linen.healsilusMarker:Click("LeftButton")
    assertTrue(linen.JunkIcon:IsShown())
    assertTrue(other.JunkIcon:IsShown())
    watch.healsilusMarker:Click("RightButton")
    assertFalse(watch.JunkIcon:IsShown())
    -- La piedra de hogar no se puede marcar: lo dice el chat.
    window.liveButtons["0:3"].healsilusMarker:Click("LeftButton")
    assertFalse(window.liveButtons["0:3"].JunkIcon:IsShown())
    assertTrue(world.state.printed[#world.state.printed]:find("do not buy", 1, true) ~= nil)
    assertEquals(world.bagActions, {})
    window:Close()
    assertFalse(window.marking)
    assertFalse(linen.healsilusMarker:IsShown())
    window:Open()
    assertTrue(linen.JunkIcon:IsShown())
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("shows the sell mode with the merchant's cursor over the items, kept while the tooltip updates", function()
    local ns, world = Load(nil)
    local window = ns.Bags.windows.bags
    window:Open()
    local linen = window.liveButtons["0:2"]
    -- Fuera del modo vender, el botón de la plantilla deja el cursor de serie.
    world.cursor = "UI_MOVE_CURSOR"
    linen:RunScript("OnEnter")
    assertTrue(world.cursor == nil)
    linen:RunScript("OnLeave")
    window.sellButton:Click()
    local marker = linen.healsilusMarker
    marker:RunScript("OnEnter")
    assertEquals(world.cursor, "BUY_CURSOR")
    -- GameTooltip pone al día el tooltip del dueño cada poco (UpdateTooltip, el OnUpdate de la plantilla, que deja el
    -- cursor de serie): el de vender sigue.
    linen:UpdateTooltip()
    assertEquals(world.cursor, "BUY_CURSOR")
    marker:RunScript("OnLeave")
    assertTrue(world.cursor == nil)
    linen:UpdateTooltip()
    assertTrue(world.cursor == nil)
    -- Con un hechizo esperando objetivo, el cursor es el del hechizo.
    world.spellTargeting = true
    world.cursor = "CAST_CURSOR"
    marker:RunScript("OnEnter")
    assertEquals(world.cursor, "CAST_CURSOR")
    marker:RunScript("OnLeave")
    world.spellTargeting = false
    -- Cerrar la ventana con el ratón encima de un objeto deja el cursor de serie.
    marker:RunScript("OnEnter")
    window:Close()
    assertTrue(world.cursor == nil)
    window:Open()
    window.sellButton:Click()
    linen:UpdateTooltip()
    assertTrue(world.cursor == nil)
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("keeps the sell button pushed while sell mode is on, in the flat and in the vanilla theme", function()
    local ns, world = Load(nil)
    local window = ns.Bags.windows.bags
    window:Open()
    local button = window.sellButton
    assertFalse(button.selected == true)
    button:Click()
    assertTrue(button.selected)
    button:Click()
    assertFalse(button.selected)
    assertTrue(world.core.Theme:Set("vanilla"))
    local vanilla = button.arsilusSkins.vanilla
    assertEquals(vanilla.left.texture, "Interface\\Buttons\\UI-Panel-Button-Up")
    assertFalse(vanilla.highlight:IsShown())
    button:Click()
    for _, piece in ipairs({ "left", "middle", "right" }) do
      assertEquals(vanilla[piece].texture, "Interface\\Buttons\\UI-Panel-Button-Down")
    end
    assertTrue(vanilla.highlight:IsShown())
    window:Close()
    assertEquals(vanilla.left.texture, "Interface\\Buttons\\UI-Panel-Button-Up")
    assertFalse(vanilla.highlight:IsShown())
  end)

  it("has no sell mode in the bank window", function()
    local ns = Load(nil)
    assertTrue(ns.Bags.windows.bank.sellButton == nil)
  end)
end)
