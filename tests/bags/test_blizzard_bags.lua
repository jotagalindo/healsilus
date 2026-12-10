local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Core/Categories.lua",
  "Arsilus_Bags/Core/Database.lua", "Arsilus_Bags/Core/Inventory.lua", "Arsilus_Bags/Core/CharacterStore.lua",
  "Arsilus_Bags/Core/Search.lua", "Arsilus_Bags/Core/Junk.lua", "Arsilus_Bags/Frames/ItemButton.lua", "Arsilus_Bags/Frames/BagSlots.lua",
  "Arsilus_Bags/Frames/BankSlots.lua", "Arsilus_Bags/Frames/CurrencyRow.lua",
  "Arsilus_Bags/Frames/BagWindow.lua",
  "Arsilus_Bags/Frames/BlizzardBags.lua",
}

local function Load(saved)
  local world = BagsWorld.New()
  local ns = world:LoadModule(FILES)
  ns.db = ns.Database.Normalize(saved)
  local window = ns.BagWindow.New("bags", {
    onClosed = function()
      ns.BlizzardBags:OwnWindowClosed()
    end,
  })
  ns.BlizzardBags:Initialize(window)
  return ns, world, window
end

describe("Bags replacing Blizzard's bags", function()
  it("keeps Blizzard's bag windows working inside a hidden frame and mirrors them", function()
    local ns, world, window = Load()
    local environment = world.environment
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    assertTrue(environment.ContainerFrame2:GetParent() == ns.BlizzardBags.hiddenParent)
    assertFalse(ns.BlizzardBags.hiddenParent:IsShown())
    environment.ToggleAllBags()
    assertTrue(window:IsOpen())
    environment.ToggleAllBags()
    assertFalse(window:IsOpen())
    environment.ToggleBackpack()
    assertTrue(window:IsOpen())
    environment.CloseAllBags()
    assertFalse(window:IsOpen())
  end)

  it("closes Blizzard's bags when ours closes", function()
    local _, world, window = Load()
    world.environment.OpenAllBags()
    assertTrue(window:IsOpen())
    window.closeButton:Click()
    assertFalse(world.environment.ContainerFrame1:IsShown())
    assertFalse(window:IsOpen())
  end)

  it("hides Blizzard's bank inside a tiny frame without the handler that ends the visit", function()
    local ns, world = Load()
    local bankFrame = world.environment.BankFrame
    assertTrue(bankFrame:GetParent() == ns.BlizzardBags.bankParent)
    assertEquals(bankFrame:GetScript("OnHide"), nil)
    bankFrame:Show()
    bankFrame:Hide()
    assertEquals(world.blizzardBankHidden, nil)
  end)

  it("gives Blizzard its bags and bank back when the option is turned off, and takes them again", function()
    local ns, world, window = Load()
    local environment = world.environment
    ns.db.settings.replaceBlizzard = false
    ns.BlizzardBags:Apply()
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    assertTrue(environment.BankFrame:GetParent() == environment.UIParent)
    assertTrue(environment.BankFrame:GetScript("OnHide") ~= nil)
    environment.ToggleAllBags()
    assertFalse(window:IsOpen())
    environment.CloseAllBags()
    ns.db.settings.replaceBlizzard = true
    ns.BlizzardBags:Apply()
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    environment.ToggleAllBags()
    assertTrue(window:IsOpen())
  end)

  it("waits for the end of combat to move Blizzard's windows", function()
    local ns, world = Load()
    local environment = world.environment
    world.state.inCombat = true
    ns.db.settings.replaceBlizzard = false
    ns.BlizzardBags:Apply()
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
  end)

  it("leaves everything alone when the option starts off", function()
    local _, world, window = Load({ settings = { replaceBlizzard = false } })
    local environment = world.environment
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    environment.OpenAllBags()
    assertFalse(window:IsOpen())
    window:Open()
    window:Close()
    assertTrue(environment.ContainerFrame1:IsShown())
  end)
end)
