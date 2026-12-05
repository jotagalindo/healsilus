local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local LINEN = BagsWorld.Link(2589)

local function Load(saved, prepare)
  local world = BagsWorld.New()
  if prepare then
    prepare(world)
  end
  local ns = world:LoadModule()
  world:Login(saved)
  return ns, world
end

local function Printed(world)
  return table.concat(world.state.printed, "\n")
end

describe("Bags start", function()
  it("loads the saved data and adds the command, the options tab, the tooltips and the diag line", function()
    local ns, world = Load({ settings = { columns = 12 } })
    assertEquals(ns.db.settings.columns, 12)
    assertTrue(world.environment.HealsilusBagsDB == ns.db)
    assertEquals(ns.db.characters["Arsilus-Bah"], { class = "DRUID", money = 12345, bags = {} })
    assertEquals(type(world.core.Commands.handlers.bags), "function")
    assertTrue(world.core.Config.tabs.bags ~= nil)
    assertEquals(type(world.tooltipCallback), "function")
    world.core.Diagnostics:RunProviders()
    local expected = "Bags: replaces Blizzard's yes, saved characters 1, items the client could not classify 0, "
      .. "item buttons 8 for 8 slots"
    assertTrue(string.find(Printed(world), expected, 1, true) ~= nil, Printed(world))
  end)

  it("opens and closes the bags with /hs bags", function()
    local _, world = Load()
    local frame = world.environment.HealsilusBagsFrame
    world.environment.SlashCmdList.HEALSILUS("bags")
    assertTrue(frame:IsShown())
    world.environment.SlashCmdList.HEALSILUS("bags")
    assertFalse(frame:IsShown())
  end)

  it("saves the bags and repaints at most once per frame after changes", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    world:Put(0, 1, 2589, 3)
    local timers = #world.state.timers
    world:Fire("BAG_UPDATE_DELAYED")
    world:Fire("ITEM_LOCK_CHANGED")
    world:Fire("PLAYER_MONEY")
    assertEquals(#world.state.timers, timers + 1)
    world:RunTimers()
    assertEquals(ns.db.characters["Arsilus-Bah"].bags, { { link = LINEN, count = 3 } })
    assertEquals(ns.Bags.windows.bags.sectionTitles[1].name.text, "Materials")
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {
      { left = "Arsilus:", right = "3 (bags 3, bank 0)", color = { 1, 0.49, 0.04 } },
    })
  end)

  it("reads the bags once per change to save and paint them", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertEquals(reads, 1)
    assertTrue(ns.Bags.windows.bags.liveButtons["0:1"].healsilusItem ~= nil)
  end)

  it("repaints a locked slot, the cooldowns and the money without reading, saving or laying out", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    window:Open()
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    local version = ns.CharacterStore.version
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    world:Put(0, 1, 2589, 3, { locked = true })
    world.cooldowns["0:1"] = { 10, 30, 1 }
    world.money = 500
    world.equipped[20] = { itemID = 14046, locked = true }
    world:Fire("ITEM_LOCK_CHANGED", 0, 1)
    world:Fire("ITEM_LOCK_CHANGED", 20)
    world:Fire("BAG_UPDATE_COOLDOWN")
    world:Fire("PLAYER_MONEY")
    world:RunTimers()
    local cloth = window.liveButtons["0:1"]
    assertEquals(cloth.desaturated, true)
    local bagSlot = window.bagSlots.buttons[1]
    assertEquals(bagSlot.icon.texture, 133654)
    assertEquals(bagSlot.icon.desaturated, true)
    assertEquals(cloth.Cooldown.cooldownSet, { 10, 30, 1 })
    assertEquals(window.footerMoney.text, "500c")
    assertEquals(ns.db.characters["Arsilus-Bah"].money, 500)
    assertEquals(reads, 0)
    assertEquals(ns.CharacterStore.version, version)
  end)

  it("only marks a closed window, and lays it out just before combat so it opens ready", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    assertFalse(window.dirty)
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertTrue(window.dirty)
    assertTrue(window.liveButtons["0:1"].healsilusItem == nil)
    world:Fire("PLAYER_REGEN_DISABLED")
    assertFalse(window.dirty)
    assertEquals(window.liveButtons["0:1"].healsilusItem.itemID, 2589)
  end)

  it("follows Blizzard's bags, and closing ours closes theirs", function()
    local _, world = Load()
    local environment = world.environment
    environment.ToggleAllBags()
    assertTrue(environment.HealsilusBagsFrame:IsShown())
    environment.ToggleAllBags()
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    environment.OpenAllBags()
    environment.HealsilusBagsFrame:Hide()
    assertFalse(environment.ContainerFrame1:IsShown())
  end)

  it("leaves Blizzard's bags alone with the option off", function()
    local _, world = Load({ settings = { replaceBlizzard = false } })
    local environment = world.environment
    environment.ToggleAllBags()
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
  end)

  it("opens the bank at the banker, saves it, and closing ours ends the visit", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
      world:Put(5, 1, 2589)
    end)
    local environment = world.environment
    world:Fire("BANKFRAME_OPENED")
    assertTrue(ns.bankOpen)
    assertTrue(environment.HealsilusBankFrame:IsShown())
    assertEquals(ns.db.characters["Arsilus-Bah"].bank, { { link = LINEN, count = 1 } })
    assertTrue(ns.Bags.windows.bank.liveButtons["5:1"]:IsShown())
    assertTrue(environment.BankFrame:GetParent() == ns.BlizzardBags.bankParent)
    environment.HealsilusBankFrame:Hide()
    assertEquals(world.bankCloses, 1)
    world:Fire("BANKFRAME_CLOSED")
    assertFalse(ns.bankOpen)
    assertEquals(world.bankCloses, 1)
  end)

  it("moves the bank buy button after a purchase, and takes it away for combat until combat ends", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
      world.bankTabs = { max = 4, purchased = 2, cost = 100, bags = {} }
    end)
    local environment = world.environment
    world:Fire("BANKFRAME_OPENED")
    local slots = ns.Bags.windows.bank.bagSlots.buttons
    local overlay = environment.HealsilusBankPurchaseButton
    assertTrue(overlay:IsShown())
    assertTrue(overlay.points[1].relativeTo == slots[2])

    world.bankTabs.purchased = 3
    world:Fire("BANK_TABS_CHANGED", 0)
    world:RunTimers()
    assertTrue(overlay.points[1].relativeTo == slots[3])

    world:Fire("PLAYER_REGEN_DISABLED")
    assertFalse(overlay:IsShown())
    assertEquals(#overlay.points, 0)
    world.state.inCombat = true
    world:Fire("PLAYER_MONEY")
    world:RunTimers()
    assertFalse(overlay:IsShown())
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertTrue(overlay:IsShown())
    assertTrue(overlay.points[1].relativeTo == slots[3])

    world:Fire("BANKFRAME_CLOSED")
    assertFalse(overlay:IsShown())
  end)

  it("closes our bank when the visit ends, without asking to end it again", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
    end)
    world:Fire("BANKFRAME_OPENED")
    world:Fire("BANKFRAME_CLOSED")
    assertFalse(world.environment.HealsilusBankFrame:IsShown())
    assertFalse(ns.bankOpen)
    assertEquals(world.bankCloses, 0)
  end)

  it("shows your own bank away from the banker from the saved copy", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
      world:Put(5, 1, 2589)
    end)
    world:Fire("BANKFRAME_OPENED")
    world:Fire("BANKFRAME_CLOSED")
    ns.Bags.windows.bags:Open()
    ns.Bags.windows.bags.bankButton:Click()
    local bank = ns.Bags.windows.bank
    assertTrue(bank:IsOpen())
    assertEquals(bank.title.text, "Bank")
    assertEquals(bank.savedButtons[1].healsilusItem.itemID, 2589)
    assertFalse(bank.liveButtons["5:1"]:IsShown())
    assertEquals(bank.footerSlots.text, "1 items (saved)")
  end)

  it("records a failing update instead of breaking, and keeps updating afterwards", function()
    local ns, world = Load()
    ns.Inventory.Read = function()
      error("broken")
    end
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    local errors = world.core.Diagnostics.errors
    assertEquals(errors[#errors].context, "Bags:Update")
    local timers = #world.state.timers
    world:Fire("BAG_UPDATE_DELAYED")
    assertEquals(#world.state.timers, timers + 1)
  end)

  it("waits for the login before handling bag events", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule()
    world:Fire("BAG_UPDATE_DELAYED")
    assertEquals(#world.state.timers, 0)
    assertFalse(ns.Bags.started)
  end)
end)
