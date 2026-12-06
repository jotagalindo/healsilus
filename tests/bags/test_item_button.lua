local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Inventory.lua", "Healsilus_Bags/Frames/ItemButton.lua",
  })
  return ns, world
end

local function NewLive(ns, world, bag, slot)
  local holder = world.environment.CreateFrame("Frame", nil, world.environment.UIParent)
  holder:SetID(bag)
  return ns.ItemButton.CreateLive(holder, slot, 36), holder
end

describe("Bags item buttons", function()
  it("uses Blizzard's item button on the bag holder, with the slot as its ID and no Blizzard updates", function()
    local ns, world = Load()
    local button, holder = NewLive(ns, world, 2, 5)
    assertEquals(button.template, "ContainerFrameItemButtonTemplate")
    assertTrue(button:GetParent() == holder)
    assertEquals(button:GetID(), 5)
    assertEquals(button:GetName(), "HealsilusBagsItem1")
    assertTrue(world.environment.HealsilusBagsItem1 == button)
    assertNil(button.scripts.OnEvent)
    assertNil(button.scripts.OnShow)
    assertNil(button.bagID)
    assertEquals(button.IconBorder:GetAlpha(), 0)
    assertEquals(button:GetWidth(), 36)
    assertEquals(ns.ItemButton.created, 1)
  end)

  it("paints an item: icon, count, lock, cooldown and the quality border", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    world:Put(0, 1, 2140, 1, { locked = true })
    world.cooldowns["0:1"] = { 100, 30, 1 }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(button.hasItem, true)
    assertNil(button.readable)
    assertEquals(button.icon.texture, 135641)
    assertEquals(button.shownCount, 1)
    assertEquals(button.desaturated, true)
    assertEquals(button.Cooldown.cooldownSet, { 100, 30, 1 })
    assertEquals(button.healsilusBorder.borderColor, { 0.12, 1, 0 })
    assertEquals(button.healsilusItem.itemID, 2140)
    assertEquals(button.healsilusBag, 0)

    world:Put(0, 1, 2589, 20)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    local border = world.core.Widgets.THEME.border
    assertEquals(button.healsilusBorder.borderColor, { border[1], border[2], border[3] })
    assertEquals(button.shownCount, 20)
    assertEquals(button.desaturated, false)

    ns.ItemButton.UpdateLive(button, nil)
    assertNil(button.hasItem)
    assertNil(button.icon.texture)
    assertEquals(button.shownCount, 0)
    assertEquals(button.Cooldown.cooldownSet, { 0, 0, 0 })
    assertNil(button.healsilusItem)
  end)

  it("hands a secret cooldown straight to the cooldown frame without comparing it", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 3, 2)
    world:SetBag(3, 4)
    world:Put(3, 2, 118)
    local secretStart, secretDuration = Stubs.MakeSecret(), Stubs.MakeSecret()
    world.cooldowns["3:2"] = { secretStart, secretDuration, 1 }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(3, 2))
    assertTrue(button.Cooldown.cooldown[1] == secretStart)
    assertTrue(button.Cooldown.cooldown[2] == secretDuration)
    assertNil(button.Cooldown.cooldownSet)
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("dims items that do not match the search", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    ns.ItemButton.SetMatched(button, false)
    assertEquals(button:GetAlpha(), 0.25)
    ns.ItemButton.SetMatched(button, true)
    assertEquals(button:GetAlpha(), 1)
  end)

  it("asks to move the item only with Alt and the right button", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    local moved = {}
    ns.ItemButton.HookMove(button, function(clicked)
      moved[#moved + 1] = clicked
    end)
    button:Click("RightButton")
    world.altDown = true
    button:Click("LeftButton")
    assertEquals(#moved, 0)
    button:Click("RightButton")
    assertEquals(#moved, 1)
    assertTrue(moved[1] == button)
  end)

  it("shows a saved item read only, with the tooltip and the chat link of its link", function()
    local ns, world = Load()
    local moved = {}
    local button = ns.ItemButton.CreateSaved(world.environment.UIParent, 36, function(clicked)
      moved[#moved + 1] = clicked
    end)
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2589), count = 20 }, { link = BagsWorld.Link(19019), count = 1 },
    })
    ns.ItemButton.UpdateSaved(button, items[1])
    assertEquals(button.icon.texture, 132889)
    assertEquals(button.Count.text, "20")
    button:RunScript("OnEnter")
    assertEquals(world.tooltipLink, BagsWorld.Link(2589))
    world.altDown = true
    button:Click("LeftButton")
    assertEquals(world.modifiedLink, BagsWorld.Link(2589))
    button:Click("RightButton")
    assertEquals(#moved, 1)

    ns.ItemButton.UpdateSaved(button, items[2])
    assertEquals(button.Count.text, "")
    assertEquals(button.healsilusBorder.borderColor, { 1, 0.5, 0 })
  end)
end)
