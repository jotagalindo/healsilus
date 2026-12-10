local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local LINEN = BagsWorld.Link(2589)

local function Load(saved, prepare, arsilus)
  local world = BagsWorld.New()
  if prepare then
    prepare(world)
  end
  local ns = world:LoadModule()
  world:Login(saved, arsilus)
  return ns, world
end

-- ArsilusDB con las bolsas apagadas en el personaje de las pruebas.
local BAGS_OFF = { characters = { ["Arsilus-Bah"] = { class = "DRUID", disabledModules = { bags = true } } } }

-- Entrada en la que el arranque de las bolsas falla (sus ventanas no se pueden crear): no hay ventanas ni
-- sustitución, pero sí datos, pestaña y comando.
local function FailedStart()
  local world = BagsWorld.New()
  local ns = world:LoadModule()
  ns.BagWindow.New = function()
    error("broken window")
  end
  world:Login(nil)
  return ns, world
end

-- Un banco con su primera bolsa y una pestaña que se puede comprar (sale el botón seguro de comprar).
local function BankWorld(world)
  world:SetBag(5, 4)
  world:Put(5, 1, 2589)
  world.bankTabs = { max = 4, purchased = 2, cost = 100, bags = {} }
end

local function Printed(world)
  return table.concat(world.state.printed, "\n")
end

describe("Bags start", function()
  it("loads the saved data and adds the command, the options tab, the tooltips and the diag line", function()
    local ns, world = Load({ settings = { columns = 12 } })
    assertEquals(ns.db.settings.columns, 12)
    assertTrue(world.environment.ArsilusBagsDB == ns.db)
    assertEquals(ns.db.characters["Arsilus-Bah"], { class = "DRUID", money = 12345, bags = {} })
    assertEquals(type(world.core.Commands.handlers.bags), "function")
    assertTrue(world.core.Config.tabs.bags ~= nil)
    assertEquals(type(world.tooltipCallback), "function")
    world.core.Diagnostics:RunProviders()
    local expected = "Bags: replaces Blizzard's yes, saved characters 1, items the client could not classify 0, "
      .. "item buttons 8 for 8 slots"
    assertTrue(string.find(Printed(world), expected, 1, true) ~= nil, Printed(world))
  end)

  it("opens and closes the bags with /ars bags", function()
    local _, world = Load()
    local frame = world.environment.HealsilusBagsFrame
    world.environment.SlashCmdList.ARSILUS("bags")
    assertTrue(frame:IsShown())
    world.environment.SlashCmdList.ARSILUS("bags")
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
    -- Como en el juego, el BAG_UPDATE_DELAYED de la entrada llega tras el arranque de las bolsas y deja la ventana
    -- cerrada por rehacer: se rehace para partir de una ventana al día.
    ns.Bags:RefreshClosed()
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

  it("with the option off, turns an open bank window live at the banker and only marks a closed one", function()
    local ns, world = Load({ settings = { replaceBlizzard = false } }, BankWorld)
    local bank = ns.Bags.windows.bank
    world:Fire("BANKFRAME_OPENED")
    assertFalse(bank:IsOpen())
    assertTrue(bank.dirty)
    assertEquals(bank.liveCount, 0)
    world:Fire("BANKFRAME_CLOSED")
    ns.Bags.windows.bags:Open()
    ns.Bags.windows.bags.bankButton:Click()
    assertTrue(bank:IsOpen())
    assertEquals(bank.footerSlots.text, "1 items (saved)")
    world:Fire("BANKFRAME_OPENED")
    assertTrue(bank.liveButtons["5:1"]:IsShown())
    assertTrue(world.environment.BankFrame:GetParent() == world.environment.UIParent)
  end)

  it("with the option off, closing our bank window at the banker still ends the visit", function()
    local ns, world = Load({ settings = { replaceBlizzard = false } }, BankWorld)
    world:Fire("BANKFRAME_OPENED")
    ns.Bags.windows.bags:Open()
    ns.Bags.windows.bags.bankButton:Click()
    world.environment.HealsilusBankFrame:Hide()
    assertEquals(world.bankCloses, 1)
  end)

  it("with the option off, still lays out the closed windows just before combat", function()
    local ns, world = Load({ settings = { replaceBlizzard = false } })
    local window = ns.Bags.windows.bags
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertTrue(window.dirty)
    world:Fire("PLAYER_REGEN_DISABLED")
    assertFalse(window.dirty)
    assertEquals(window.liveButtons["0:1"].healsilusItem.itemID, 2589)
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

describe("Bags switch", function()
  it("registers its switch in the core, applied at the end of combat", function()
    local _, world = Load()
    assertEquals(world.core.Modules.KeyList(), { "bags" })
    assertEquals(world.core.Modules.Label("bags"), "Bags")
    assertTrue(world.core.Modules.registered.bags.deferredInCombat)
  end)

  it("starts only once the core knows the character", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule()
    world.environment.ArsilusBagsDB = false
    world:Fire("ADDON_LOADED", "Arsilus_Bags")
    assertTrue(ns.db ~= nil and ns.db == world.environment.ArsilusBagsDB)
    world:Fire("PLAYER_LOGIN")
    assertFalse(ns.Bags.started)
    world:Login(nil)
    assertTrue(ns.Bags.started)
  end)

  it("starts even when the core could not pick a profile", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule()
    world.core.Profiles.Initialize = function()
      error("broken profiles")
    end
    world:Login(nil)
    assertTrue(ns.Bags.started)
    assertTrue(ns.BlizzardBags.installed)
    assertEquals(world.core.Diagnostics.errors[1].context, "Login:profiles")
  end)

  it("switches without touching Blizzard's bank when its own start failed", function()
    local ns, world = FailedStart()
    assertFalse(ns.Bags.started)
    assertEquals(world.core.Diagnostics.errors[1].context, "Bags:Start")
    local onHide = world.environment.BankFrame:GetScript("OnHide")
    assertTrue(world.core.Modules.SetEnabled("bags", false))
    assertTrue(world.core.Modules.SetEnabled("bags", true))
    assertTrue(world.environment.BankFrame:GetScript("OnHide") == onHide)
    assertEquals(#world.core.Diagnostics.errors, 1)
  end)

  it("leaves Blizzard's bank alone when the option changes after its own start failed", function()
    local ns, world = FailedStart()
    local onHide = world.environment.BankFrame:GetScript("OnHide")
    ns.db.settings.replaceBlizzard = false
    ns.TabBags.onChanged("replaceBlizzard")
    ns.db.settings.replaceBlizzard = true
    ns.TabBags.onChanged("replaceBlizzard")
    assertTrue(world.environment.BankFrame:GetScript("OnHide") == onHide)
    assertTrue(world.environment.BankFrame:GetParent() == world.environment.UIParent)
    assertFalse(ns.BlizzardBags.installed)
    assertEquals(#world.core.Diagnostics.errors, 1)
  end)

  it("says why /ars bags does nothing when its own start failed", function()
    local _, world = FailedStart()
    world.environment.SlashCmdList.ARSILUS("bags")
    assertEquals(#world.core.Diagnostics.errors, 1)
    assertTrue(string.find(Printed(world), "Bags could not start this session", 1, true) ~= nil, Printed(world))
  end)

  it("never writes Blizzard's bank scripts when it starts without taking the bags over", function()
    for _, case in ipairs({ { arsilus = BAGS_OFF }, { saved = { settings = { replaceBlizzard = false } } } }) do
      local calls = 0
      Load(case.saved, function(world)
        local bankFrame = world.environment.BankFrame
        local original = bankFrame.SetScript
        bankFrame.SetScript = function(frame, ...)
          calls = calls + 1
          return original(frame, ...)
        end
      end, case.arsilus)
      assertEquals(calls, 0)
    end
  end)

  it("writes Blizzard's bank scripts only when the takeover really changes", function()
    local calls = 0
    local ns, world = Load()
    local bankFrame = world.environment.BankFrame
    local original = bankFrame.SetScript
    bankFrame.SetScript = function(frame, ...)
      calls = calls + 1
      return original(frame, ...)
    end
    ns.BlizzardBags:Apply()
    assertEquals(calls, 0)
    world.core.Modules.SetEnabled("bags", false)
    world.core.Modules.SetEnabled("bags", false)
    assertEquals(calls, 1)
  end)

  it("starts once even if the core says it is ready again", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    local hooks = 0
    world.environment.TooltipDataProcessor.AddTooltipPostCall = function()
      hooks = hooks + 1
    end
    world.core.Events:FireProtected("READY")
    assertTrue(ns.Bags.windows.bags == window)
    assertEquals(hooks, 0)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("leaves Blizzard's bags alone and counts nothing in tooltips when off for this character", function()
    local ns, world = Load({ characters = { ["Otro-Bah"] = { class = "PRIEST", bags = { { link = LINEN, count = 3 } } } } },
      nil, BAGS_OFF)
    local environment = world.environment
    assertFalse(ns.BlizzardBags.installed)
    environment.ToggleAllBags()
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    environment.SlashCmdList.ARSILUS("bags")
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(string.find(Printed(world), "Bags are off for this character", 1, true) ~= nil, Printed(world))
    world.tooltipLines = {}
    world.tooltipCallback(environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {})
    world.core.Diagnostics:RunProviders()
    local expected = "Bags: replaces Blizzard's no, saved characters 2, items the client could not classify 0, "
      .. "item buttons 0 for 8 slots"
    assertTrue(string.find(Printed(world), expected, 1, true) ~= nil, Printed(world))
  end)

  it("lays out nothing while off, not even just before combat", function()
    local ns, world = Load(nil, nil, BAGS_OFF)
    local window = ns.Bags.windows.bags
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    world:Fire("PLAYER_REGEN_DISABLED")
    assertTrue(window.dirty)
    assertEquals(window.liveCount, 0)
  end)

  it("keeps Blizzard's bank at the banker while off, and still saves it", function()
    local ns, world = Load(nil, BankWorld, BAGS_OFF)
    local environment = world.environment
    world:Fire("BANKFRAME_OPENED")
    assertEquals(ns.db.characters["Arsilus-Bah"].bank, { { link = LINEN, count = 1 } })
    assertFalse(environment.HealsilusBankFrame:IsShown())
    assertTrue(ns.Bags.windows.bank.dirty)
    assertEquals(ns.Bags.windows.bank.liveCount, 0)
    assertTrue(environment.BankFrame:GetParent() == environment.UIParent)
  end)

  it("applies the state its switch is given, like the other modules", function()
    local ns, world = Load()
    local environment = world.environment
    ns.Bags.windows.bags:Open()
    -- La función del interruptor, sin que Modules guarde nada: lo que aplica es lo que recibe.
    world.core.Modules.registered.bags.setEnabled(false)
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertFalse(ns.BlizzardBags.installed)
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    world.core.Modules.registered.bags.setEnabled(true)
    assertTrue(ns.BlizzardBags.installed)
  end)

  it("switching off closes its windows and gives the bags back to Blizzard, and on takes them again", function()
    local ns, world = Load()
    local environment = world.environment
    ns.Bags.windows.bags:Open()
    world.core.Modules.SetEnabled("bags", false)
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertFalse(ns.BlizzardBags.installed)
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    world.core.Modules.SetEnabled("bags", true)
    assertTrue(ns.BlizzardBags.installed)
    environment.ToggleAllBags()
    assertTrue(environment.HealsilusBagsFrame:IsShown())
  end)

  it("hands Blizzard's open bags over when switched off and takes them back open when switched on", function()
    local ns, world = Load()
    local environment = world.environment
    environment.OpenAllBags()
    assertTrue(environment.HealsilusBagsFrame:IsShown())
    world.core.Modules.SetEnabled("bags", false)
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(environment.ContainerFrame1:IsShown())
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    world.core.Modules.SetEnabled("bags", true)
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    assertTrue(environment.HealsilusBagsFrame:IsShown())
  end)

  it("switching on lays out the closed windows so they open ready in combat", function()
    local ns, world = Load(nil, nil, BAGS_OFF)
    local window = ns.Bags.windows.bags
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    world.core.Modules.SetEnabled("bags", true)
    assertFalse(window.dirty)
    assertEquals(window.liveButtons["0:1"].healsilusItem.itemID, 2589)
  end)

  it("gives the bank visit to Blizzard's bank when switched off at the banker, and takes it back", function()
    local ns, world = Load(nil, BankWorld)
    local environment = world.environment
    world:Fire("BANKFRAME_OPENED")
    local overlay = environment.HealsilusBankPurchaseButton
    assertTrue(overlay:IsShown())
    environment.BankFrame:Show()
    world.core.Modules.SetEnabled("bags", false)
    assertFalse(environment.HealsilusBankFrame:IsShown())
    assertFalse(overlay:IsShown())
    assertEquals(world.bankCloses, 0)
    assertTrue(ns.bankOpen)
    assertTrue(environment.BankFrame:GetParent() == environment.UIParent)
    assertTrue(environment.BankFrame:GetScript("OnHide") ~= nil)
    assertTrue(environment.BankFrame:IsShown())
    world.core.Modules.SetEnabled("bags", true)
    assertTrue(environment.BankFrame:GetParent() == ns.BlizzardBags.bankParent)
    assertEquals(environment.BankFrame:GetScript("OnHide"), nil)
    assertTrue(environment.HealsilusBankFrame:IsShown())
    assertTrue(ns.Bags.windows.bank.liveButtons["5:1"]:IsShown())
    assertTrue(overlay:IsShown())
  end)

  it("waits for the end of combat to switch", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    assertTrue(ns.BlizzardBags.installed)
    assertTrue(world.environment.HealsilusBagsFrame:IsShown())
    assertTrue(world.environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    assertTrue(string.find(Printed(world), "It will apply when combat ends.", 1, true) ~= nil, Printed(world))
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertFalse(ns.BlizzardBags.installed)
    assertFalse(world.environment.HealsilusBagsFrame:IsShown())
    assertTrue(world.environment.ContainerFrame1:GetParent() == world.environment.UIParent)
  end)

  it("shows our bank at the banker while switching off waits for combat, and gives the visit to Blizzard after", function()
    local ns, world = Load(nil, BankWorld)
    local environment = world.environment
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    world:Fire("BANKFRAME_OPENED")
    environment.BankFrame:Show()
    assertTrue(environment.HealsilusBankFrame:IsShown())
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertFalse(environment.HealsilusBankFrame:IsShown())
    assertTrue(environment.BankFrame:GetParent() == environment.UIParent)
    assertTrue(environment.BankFrame:IsShown())
    assertTrue(ns.bankOpen)
    assertEquals(world.bankCloses, 0)
  end)

  it("closing our bank while switching off waits for combat still ends the visit", function()
    local ns, world = Load(nil, BankWorld)
    world:Fire("BANKFRAME_OPENED")
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    ns.Bags.windows.bank:Close()
    assertEquals(world.bankCloses, 1)
  end)

  it("tells /ars diag what is taken over while a switch waits for combat", function()
    local ns, world = Load()
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    assertEquals(string.match(ns.Bags:DiagnosticLines()[1], "replaces Blizzard's (%a+)"), "yes")
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertEquals(string.match(ns.Bags:DiagnosticLines()[1], "replaces Blizzard's (%a+)"), "no")
  end)

  it("does not lay out at the end of combat a window that switching off closed", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    window:Open()
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    world:Put(0, 2, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertFalse(window:IsOpen())
    assertTrue(window.dirty)
  end)

  it("switching on away from the banker leaves the bank window closed", function()
    local ns, world = Load(nil, BankWorld, BAGS_OFF)
    world.core.Modules.SetEnabled("bags", true)
    assertFalse(world.environment.HealsilusBankFrame:IsShown())
    assertFalse(ns.Bags.windows.bank:IsOpen())
  end)

  it("names what waits for combat like the other modules: bags:<what>", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    ns.Bags:SettingChanged("replaceBlizzard")
    world:Put(0, 1, 2589)
    ns.Bags.windows.bags:Refresh()
    assertEquals(world.core.CombatQueue.order, { "bags:enabled", "bags:blizzard", "bags:layout:bags" })
  end)

  it("switches at the end of combat even if the option changes in the same combat", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    ns.db.settings.replaceBlizzard = false
    ns.Bags:SettingChanged("replaceBlizzard")
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertFalse(world.environment.HealsilusBagsFrame:IsShown())
    assertFalse(ns.BlizzardBags.installed)
  end)

  it("keeps saving what the character carries while off", function()
    local ns, world = Load(nil, nil, BAGS_OFF)
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertEquals(ns.db.characters["Arsilus-Bah"].bags, { { link = LINEN, count = 3 } })
  end)
end)

describe("Bags quest marks", function()
  local BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang"
  local BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder"

  -- En 0:1, un objeto que empieza una misión que aún no tienes.
  local function QuestStarter(world)
    world:Put(0, 1, 2725, 1)
    world.quests["0:1"] = { questID = 1001, isActive = false }
  end

  -- Cuenta las lecturas de las bolsas enteras (las que hacen guardar y recolocar).
  local function CountReads(ns)
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    return function()
      return reads
    end
  end

  it("repaints the open bags in place when the quest log changes, also in combat", function()
    local ns, world = Load(nil, QuestStarter)
    local window = ns.Bags.windows.bags
    window:Open()
    local button = window.liveButtons["0:1"]
    local quest = button.IconQuestTexture
    assertEquals(quest.texture, BANG)
    assertTrue(quest:IsShown())
    local points = button.points
    local version = ns.CharacterStore.version
    local reads = CountReads(ns)

    world.quests["0:1"].isActive = true
    world:Fire("QUEST_ACCEPTED", 1001)
    world:RunTimers()
    assertEquals(quest.texture, BORDER)
    assertTrue(quest:IsShown())

    world.state.inCombat = true
    world.quests["0:1"].isActive = false
    world:Fire("QUEST_REMOVED", 1001, false)
    world:RunTimers()
    assertEquals(quest.texture, BANG)

    world.quests["0:1"].isActive = true
    world:Fire("UNIT_QUEST_LOG_CHANGED", "player")
    world:RunTimers()
    assertEquals(quest.texture, BORDER)
    assertTrue(button.points == points)
    assertEquals(reads(), 0)
    assertEquals(ns.CharacterStore.version, version)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("repaints the locked slot and only the quest mark of the others when both change in the same frame", function()
    -- Aceptar una misión con otro objeto en el cursor (0:2 con el candado): el hueco de la misión también cambia.
    local ns, world = Load(nil, function(world)
      QuestStarter(world)
      world:Put(0, 2, 2589, 3)
    end)
    local window = ns.Bags.windows.bags
    window:Open()
    local quested, locked = window.liveButtons["0:1"], window.liveButtons["0:2"]
    local paints = {}
    local updateLive = ns.ItemButton.UpdateLive
    ns.ItemButton.UpdateLive = function(painted, ...)
      paints[painted] = (paints[painted] or 0) + 1
      return updateLive(painted, ...)
    end
    world.quests["0:1"].isActive = true
    world:Put(0, 2, 2589, 3, { locked = true })
    world:Fire("ITEM_LOCK_CHANGED", 0, 2)
    world:Fire("QUEST_ACCEPTED", 1001)
    world:RunTimers()
    assertEquals(quested.IconQuestTexture.texture, BORDER)
    assertEquals(locked.desaturated, true)
    -- El diario de misiones solo cambia marcas: el hueco de la misión no se vuelve a leer ni a pintar entero.
    assertEquals(paints[quested], nil)
    assertEquals(paints[locked], 1)
  end)

  it("repaints only for the player's own quest log, and never compares a secret unit", function()
    local ns, world = Load()
    world:Fire("UNIT_QUEST_LOG_CHANGED", "party1")
    assertFalse(ns.Bags.updateScheduled)
    world:Fire("UNIT_QUEST_LOG_CHANGED", Stubs.MakeSecret())
    assertFalse(ns.Bags.updateScheduled)
    assertEquals(world.core.Diagnostics.errors, {})
    world:Fire("UNIT_QUEST_LOG_CHANGED", "player")
    assertTrue(ns.Bags.updateScheduled)
    assertTrue(ns.Bags.pending.quests)
  end)

  it("only notes in a closed window that the quest log changed, without rebuilding it, and it opens with the new mark", function()
    local ns, world = Load(nil, QuestStarter)
    local window = ns.Bags.windows.bags
    local quest = window.liveButtons["0:1"].IconQuestTexture
    -- Como en el juego, el BAG_UPDATE_DELAYED de la entrada llega tras el arranque de las bolsas y deja la ventana
    -- cerrada por rehacer: se rehace para partir de una ventana al día.
    ns.Bags:RefreshClosed()
    assertFalse(window.dirty)
    world.quests["0:1"].isActive = true
    world:Fire("QUEST_ACCEPTED", 1001)
    world:RunTimers()
    assertFalse(window.dirty)
    assertTrue(window.stale.quests)
    assertEquals(quest.texture, BANG)
    window:Open()
    assertEquals(quest.texture, BORDER)
    assertEquals(window.stale, {})
  end)

  it("repaints no quest mark while off, and shows the right one when opened once switched on", function()
    local ns, world = Load(nil, QuestStarter)
    local window = ns.Bags.windows.bags
    window:Open()
    local quest = window.liveButtons["0:1"].IconQuestTexture
    world.core.Modules.SetEnabled("bags", false)
    assertFalse(window:IsOpen())
    world.quests["0:1"].isActive = true
    world:Fire("QUEST_ACCEPTED", 1001)
    world:RunTimers()
    assertEquals(quest.texture, BANG)
    assertTrue(window.stale.quests)
    world.core.Modules.SetEnabled("bags", true)
    window:Open()
    assertEquals(quest.texture, BORDER)
  end)
end)

describe("Bags item info loading", function()
  it("lays out nothing for the hundreds of items the auction house loads, only for a saved item that was waiting", function()
    local saved = {
      characters = {
        ["Otro-Bah"] = { class = "PRIEST", money = 999, bags = { { link = BagsWorld.Link(2140), count = 1 } } },
      },
    }
    local ns, world = Load(saved, function(world)
      world:Put(0, 1, 2589, 3)
      world.uncached[2140] = true
    end)
    local window = ns.Bags.windows.bags
    window:Open()
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    -- Lo que carga la subasta (y lo que ya tienes en las bolsas): ni se lee, ni se guarda, ni se recoloca.
    for _, itemID in ipairs({ 19019, 118, 2589, 6948 }) do
      world:Fire("GET_ITEM_INFO_RECEIVED", itemID, true)
    end
    assertFalse(ns.Bags.updateScheduled)
    world:RunTimers()
    assertEquals(reads, 0)
    -- Las bolsas guardadas de otro personaje, con un objeto que el cliente aún no tenía: sin calidad hasta que llega.
    window:ShowCharacter("Otro-Bah")
    local knife = window.savedButtons[1]
    assertEquals(knife.healsilusItem.quality, nil)
    world.uncached[2140] = nil
    world:Fire("GET_ITEM_INFO_RECEIVED", 2140, true)
    world:RunTimers()
    assertEquals(knife.healsilusItem.quality, 2)
    assertEquals(reads, 1)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("keeps borders, quest marks and order when, with the auction house open, a read comes without them", function()
    local ns, world = Load(nil, function(world)
      world:Put(0, 1, 2140, 1)
      world:Put(0, 2, 19019, 1)
      world:Put(0, 3, 2589, 3)
      world:Put(0, 4, 2725, 1)
      world.quests["0:4"] = { isQuestItem = true }
    end)
    local window = ns.Bags.windows.bags
    window:Open()
    world:Fire("AUCTION_HOUSE_SHOW")
    -- Dónde está cada objeto, el color de su borde y si lleva la marca de misión.
    local function Look()
      local look = {}
      for key, button in pairs(window.liveButtons) do
        if button.healsilusItem then
          local anchor = button.points.TOPLEFT
          look[key] = {
            anchor and anchor[3], anchor and anchor[4], button.healsilusBorder.borderColor,
            button.healsilusQuest:IsShown(),
          }
        end
      end
      return look
    end
    local before = Look()
    assertTrue(before["0:4"][4])
    -- Al pasar el ratón, el cliente olvida los datos de tus objetos y llega una lectura completa.
    for _, itemID in ipairs({ 2140, 19019, 2589, 2725 }) do
      world.forgotten[itemID] = true
    end
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertEquals(Look(), before)
    -- /ars diag cuenta esa lectura: qué la pidió, con la subasta abierta y cuántos llegaron sin calidad.
    world.core.Diagnostics:RunProviders()
    local expected = "by BAG_UPDATE_DELAYED · auction house yes · 4 items: without quality 4 (secret 0), completed "
      .. "with the last known 4, with a quest mark 1"
    assertTrue(string.find(Printed(world), expected, 1, true) ~= nil, Printed(world))
    assertTrue(string.find(Printed(world), "Auction house open now: yes; items waiting for the client: 0", 1, true) ~= nil)
    world:Fire("AUCTION_HOUSE_CLOSED")
    assertFalse(ns.Bags.auctionOpen)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("keeps in /ars diag the last full reads, newest first, with what asked for each", function()
    local ns, world = Load(nil, function(world)
      world:Put(0, 1, 2589, 3)
    end)
    local first = ns.Bags.reads
    world:Fire("BAG_UPDATE_DELAYED")
    world:Fire("BAG_UPDATE_DELAYED")
    world:Fire("BAG_CONTAINER_UPDATE")
    world:RunTimers()
    assertEquals(ns.Bags.reads, first + 1)
    assertEquals(ns.Bags.trace[1].reasons, "BAG_CONTAINER_UPDATE, BAG_UPDATE_DELAYED x2")
    assertFalse(ns.Bags.trace[1].auction)
    for _ = 1, ns.Bags.TRACE_SIZE + 2 do
      world:Fire("BAG_UPDATE_DELAYED")
      world:RunTimers()
    end
    assertEquals(#ns.Bags.trace, ns.Bags.TRACE_SIZE)
    assertEquals(ns.Bags.trace[1].number, ns.Bags.reads)
    assertEquals(ns.Bags.trace[ns.Bags.TRACE_SIZE].number, ns.Bags.reads - ns.Bags.TRACE_SIZE + 1)
  end)
end)

describe("Bags watched currencies", function()
  -- Cantidades de las monedas a la vista en la ventana de bolsas, en orden.
  local function Amounts(window)
    local amounts = {}
    for _, token in ipairs(window.currencyRow.buttons) do
      if token:IsShown() then
        amounts[#amounts + 1] = token.Count.text
      end
    end
    return amounts
  end

  it("repaints the currencies when they change or one is ticked on or off, without reading or saving the bags", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    window:Open()
    local honor = { name = "Honor", quantity = 5, iconFileID = 1455894, currencyTypesID = 1901 }
    local version = ns.CharacterStore.version
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    assertEquals(Amounts(window), {})
    -- Marcar "Mostrar en la mochila" en la ventana de Monedas de Blizzard.
    world.currencies[1] = honor
    world.environment.C_CurrencyInfo.SetCurrencyBackpack(3, true)
    world:RunTimers()
    assertEquals(Amounts(window), { "5" })
    honor.quantity = 120
    world:Fire("CURRENCY_DISPLAY_UPDATE", 1901, 120, 115)
    world:RunTimers()
    assertEquals(Amounts(window), { "120" })
    -- Mayús + clic en la moneda de las bolsas de Blizzard la quita.
    world.environment.C_CurrencyInfo.SetCurrencyBackpackByID(1901, false)
    world:RunTimers()
    assertEquals(Amounts(window), {})
    assertEquals(world.backpackChanges, { { 3, true }, { 1901, false } })
    assertEquals(reads, 0)
    assertEquals(ns.CharacterStore.version, version)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("only notes a currency change in the closed bags window, never the bank window, and opens it up to date", function()
    local ns, world = Load()
    local bags, bank = ns.Bags.windows.bags, ns.Bags.windows.bank
    -- Como en el juego, el BAG_UPDATE_DELAYED de la entrada llega tras el arranque de las bolsas y deja las ventanas
    -- cerradas por rehacer: se rehacen para partir de ventanas al día.
    ns.Bags:RefreshClosed()
    world.currencies[1] = { name = "Honor", quantity = 7, iconFileID = 1455894, currencyTypesID = 1901 }
    world:Fire("CURRENCY_DISPLAY_UPDATE")
    world:RunTimers()
    assertFalse(bags.dirty)
    assertTrue(bags.stale.currencies)
    assertFalse(bank.dirty)
    assertEquals(bank.stale, {})
    bags:Open()
    assertEquals(Amounts(bags), { "7" })
  end)
end)

describe("Bags new items", function()
  -- En 0:1 un cuchillo recién conseguido (poco común: brillo verde) y en 0:2 tela que ya tenías.
  local function NewKnife(world)
    world:Put(0, 1, 2140, 1)
    world:Put(0, 2, 2589, 3)
    world.newItems["0:1"] = true
  end

  -- Cuenta las lecturas de las bolsas enteras (las que hacen guardar y recolocar).
  local function CountReads(ns)
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    return function()
      return reads
    end
  end

  it("glows a new item in its usual section until the mouse goes over it, repainting only the glow", function()
    local ns, world = Load(nil, NewKnife)
    local window = ns.Bags.windows.bags
    window:Open()
    local knife, cloth = window.liveButtons["0:1"], window.liveButtons["0:2"]
    assertEquals(window.sectionTitles[1].name.text, "Equipment")
    assertTrue(knife.healsilusItem.itemID == 2140)
    assertTrue(knife.NewItemTexture:IsShown())
    assertEquals(knife.NewItemTexture.atlas, "bags-glow-green")
    assertTrue(knife.newitemglowAnim:IsPlaying())
    assertFalse(cloth.NewItemTexture:IsShown())
    local points = knife.points
    local version = ns.CharacterStore.version
    local reads = CountReads(ns)

    -- El OnEnter de la plantilla de Blizzard lo deja de marcar como nuevo, y el cliente avisa. La capa fija que
    -- refuerza el brillo se apaga ya con el ratón, sin esperar al aviso.
    assertTrue(knife.healsilusNewBoost:IsShown())
    knife:RunScript("OnEnter")
    assertEquals(world.newItems, {})
    assertFalse(knife.NewItemTexture:IsShown())
    assertFalse(knife.healsilusNewBoost:IsShown())
    world:Fire("BAG_NEW_ITEMS_UPDATED")
    world:RunTimers()
    assertFalse(knife.NewItemTexture:IsShown())
    assertFalse(knife.healsilusNew)
    assertTrue(knife.points == points)

    world.newItems["0:2"] = true
    world:Fire("BAG_NEW_ITEMS_UPDATED")
    world:RunTimers()
    assertTrue(cloth.NewItemTexture:IsShown())
    assertEquals(cloth.NewItemTexture.atlas, "bags-glow-white")
    assertEquals(reads(), 0)
    assertEquals(ns.CharacterStore.version, version)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  -- Lo pidió el usuario (2026-12-09): abrir y cerrar la bolsa apagaba lo nuevo sin haberlo mirado. Las bolsas de
  -- Blizzard, escondidas, lo quitan al cliente al cerrarse (UpdateNewItemList): aquí se recuerda hasta pasar el ratón,
  -- también tras /reload (en los datos del personaje).
  it("keeps a new item glowing after closing and opening the bags until the mouse goes over it", function()
    local ns, world = Load(nil, NewKnife)
    local environment = world.environment
    local window = ns.Bags.windows.bags
    local knife = window.liveButtons["0:1"]
    environment.ToggleAllBags()
    assertTrue(knife.NewItemTexture:IsShown())
    environment.ToggleAllBags()
    assertFalse(window:IsOpen())
    -- Como las bolsas de Blizzard al cerrarse: el cliente lo deja de marcar.
    world.newItems = {}
    world:Fire("BAG_NEW_ITEMS_UPDATED")
    world:RunTimers()
    environment.ToggleAllBags()
    assertTrue(knife.NewItemTexture:IsShown())
    assertTrue(knife.healsilusNewBoost:IsShown())
    assertEquals(ns.db.characters["Arsilus-Bah"].newItems, { ["0:1"] = 2140 })
    window:Close()
    window:Open()
    assertTrue(knife.NewItemTexture:IsShown())
    knife:RunScript("OnEnter")
    assertFalse(knife.NewItemTexture:IsShown())
    assertEquals(ns.db.characters["Arsilus-Bah"].newItems, {})
    window:Close()
    window:Open()
    assertFalse(knife.NewItemTexture:IsShown())
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("glows after a reload what was new and not looked at, and nothing that changed slot", function()
    local ns, world = Load({
      characters = { ["Arsilus-Bah"] = { class = "DRUID", bags = {}, newItems = { ["0:1"] = 2140, ["0:2"] = 2140 } } },
    }, NewKnife)
    world.newItems = {}
    local window = ns.Bags.windows.bags
    window:Open()
    assertTrue(window.liveButtons["0:1"].NewItemTexture:IsShown())
    -- En 0:2 hay tela, no el cuchillo que se recordaba: no brilla y se olvida.
    assertFalse(window.liveButtons["0:2"].NewItemTexture:IsShown())
    assertEquals(ns.db.characters["Arsilus-Bah"].newItems, { ["0:1"] = 2140 })
  end)

  it("opens with the glow of what became new while it was closed, without laying out again", function()
    local ns, world = Load(nil, function(world)
      world:Put(0, 1, 2140, 1)
    end)
    local window = ns.Bags.windows.bags
    -- Como en el juego, el BAG_UPDATE_DELAYED de la entrada llega tras el arranque de las bolsas y deja la ventana
    -- cerrada por rehacer: se rehace para partir de una ventana al día.
    ns.Bags:RefreshClosed()
    world.newItems["0:1"] = true
    world:Fire("BAG_NEW_ITEMS_UPDATED")
    world:RunTimers()
    assertFalse(window.dirty)
    local reads = CountReads(ns)
    window:Open()
    assertTrue(window.liveButtons["0:1"].NewItemTexture:IsShown())
    assertEquals(reads(), 0)
  end)

  it("glows a new item that arrives in combat, in its slot without moving anything", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    window:Open()
    local slot = window.liveButtons["0:1"]
    local points = slot.points
    world.state.inCombat = true
    world:Put(0, 1, 2140, 1)
    world.newItems["0:1"] = true
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertTrue(slot.NewItemTexture:IsShown())
    assertEquals(slot.NewItemTexture.atlas, "bags-glow-green")
    assertTrue(slot.points == points)
    assertEquals(world.core.Diagnostics.errors, {})
  end)

  it("glows nothing in the saved bags of another character, and keeps new what it did not show", function()
    local ns, world = Load({
      characters = { ["Otro-Bah"] = { class = "PRIEST", money = 1, bags = { { link = BagsWorld.Link(2140), count = 1 } } } },
    }, NewKnife)
    local window = ns.Bags.windows.bags
    window:ShowCharacter("Otro-Bah")
    window:Open()
    assertFalse(window.liveButtons["0:1"]:IsShown())
    assertTrue(window.savedButtons[1]:IsShown())
    -- Los botones de solo lectura no tienen brillo de objeto nuevo.
    assertEquals(rawget(window.savedButtons[1], "NewItemTexture"), nil)
    window:Close()
    assertEquals(world.newItems, { ["0:1"] = true })
    window:Open()
    assertTrue(window.liveButtons["0:1"].NewItemTexture:IsShown())
  end)
end)

describe("Bags work saved", function()
  -- Ventana de las bolsas abierta con un paño en 0:1 y otro montón en 0:2, ya pintada.
  local function Painted()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    window:Open()
    world:Put(0, 1, 2589, 3)
    world:Put(0, 2, 2589, 5)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    return ns, world, window
  end

  local function CountCalls(owner, name)
    local counter = { calls = 0 }
    local original = owner[name]
    owner[name] = function(...)
      counter.calls = counter.calls + 1
      return original(...)
    end
    return counter
  end

  it("notes on a closed window the cooldowns, the money and the locks without reading, and paints them on opening", function()
    local ns, world, window = Painted()
    window:Close()
    local reads = CountCalls(ns.Inventory, "Read")
    world:Put(0, 1, 2589, 3, { locked = true })
    world.cooldowns["0:1"] = { 10, 30, 1 }
    world.cooldowns["0:2"] = { 10, 30, 1 }
    world.money = 500
    world:Fire("ITEM_LOCK_CHANGED", 0, 1)
    world:Fire("BAG_UPDATE_COOLDOWN")
    world:Fire("PLAYER_MONEY")
    world:RunTimers()
    local cloth = window.liveButtons["0:1"]
    assertFalse(window.dirty)
    assertTrue(cloth.desaturated ~= true)
    assertTrue(cloth.Cooldown.cooldownSet == nil or cloth.Cooldown.cooldownSet[1] ~= 10)
    assertTrue(window.footerMoney.text ~= "500c")
    window:Open()
    assertEquals(cloth.desaturated, true)
    assertEquals(cloth.Cooldown.cooldownSet, { 10, 30, 1 })
    assertEquals(window.liveButtons["0:2"].Cooldown.cooldownSet, { 10, 30, 1 })
    assertEquals(window.footerMoney.text, "500c")
    assertEquals(reads.calls, 0)
    assertEquals(window.stale, {})
  end)

  it("lays out again without moving or repainting what did not change, and still sets every cooldown", function()
    local ns, world, window = Painted()
    local cloth = window.liveButtons["0:1"]
    local anchors = CountCalls(cloth, "SetPoint")
    local textures = CountCalls(world.environment, "SetItemButtonTexture")
    world:Put(0, 2, 2589, 4)
    world.cooldowns["0:1"] = { 20, 60, 1 }
    world.cooldowns["0:2"] = { 20, 60, 1 }
    world:Fire("BAG_UPDATE_DELAYED")
    world:Fire("BAG_UPDATE_COOLDOWN")
    world:RunTimers()
    assertEquals(anchors.calls, 0)
    assertEquals(textures.calls, 1)
    assertEquals(window.liveButtons["0:2"].shownCount, 4)
    assertEquals(cloth.Cooldown.cooldownSet, { 20, 60, 1 })
    assertEquals(window.liveButtons["0:2"].Cooldown.cooldownSet, { 20, 60, 1 })
  end)

  it("repaints in combat from the read it already made, without reading each slot again", function()
    local ns, world, window = Painted()
    world.state.inCombat = true
    local slots = CountCalls(ns.Inventory, "ReadSlot")
    world:Put(0, 3, 4306, 2)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    -- Una sola lectura de las bolsas: un ReadSlot por hueco (8 en el mundo de las pruebas).
    assertEquals(slots.calls, 8)
    assertEquals(window.liveButtons["0:3"].healsilusItem.itemID, 4306)
  end)

  it("does not lay out the bank window that shows the saved bank when the bags change", function()
    local ns, world = Load()
    local bank = ns.Bags.windows.bank
    bank:Open()
    local layouts = CountCalls(bank, "Layout")
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertEquals(layouts.calls, 0)
    assertFalse(bank.dirty)
  end)

  it("takes each item's name once while typing a search, and does nothing for the same text", function()
    local ns, world, window = Painted()
    local names = CountCalls(ns.Search, "ItemName")
    local applied = CountCalls(window, "ApplySearch")
    window:SetSearch("lin")
    window:SetSearch("line")
    window:SetSearch(" LINE ")
    assertEquals(applied.calls, 2)
    assertEquals(names.calls, 2)
    assertEquals(window.liveButtons["0:1"].healsilusMatched, true)
    window:SetSearch("silk")
    assertEquals(window.liveButtons["0:1"].healsilusMatched, false)
    assertEquals(names.calls, 2)
  end)
end)

describe("Bags TOC", function()
  it("registers once, on load, its command, its tab in the bags group with an icon that exists, its diag line and its switch", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule()
    local core = world.core
    assertEquals(type(core.Commands.handlers.bags), "function")
    assertEquals(core.Commands.help, { "/ars bags (open or close the bags)" })
    local tabs = {}
    for _, key in ipairs(core.Config.tabOrder) do
      if core.Config.tabs[key].group == "bags" then
        tabs[#tabs + 1] = key
      end
    end
    assertEquals(tabs, { "bags" })
    assertEquals(core.Config.tabs.bags.icon, "Interface\\AddOns\\Arsilus_Bags\\Media\\Bags")
    local handle = io.open("Arsilus_Bags/Media/Bags.tga", "rb")
    assertTrue(handle ~= nil)
    handle:close()
    assertEquals(#core.Diagnostics.providers, 1)
    assertEquals(core.Diagnostics.providers[1].key, "bags")
    assertEquals(core.Diagnostics.providers[1].lines(), { "Bags: saved data not loaded yet" })
    assertEquals(core.Modules.KeyList(), { "bags" })
    assertFalse(ns.Bags.started)
    world:Login(nil)
    assertEquals(#core.Diagnostics.providers, 1)
    assertEquals(core.Diagnostics.errors, {})
  end)
end)
