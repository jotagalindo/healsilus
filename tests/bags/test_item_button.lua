local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse
local assertNil = Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Core/Categories.lua",
    "Arsilus_Bags/Core/Inventory.lua", "Arsilus_Bags/Core/Junk.lua", "Arsilus_Bags/Frames/ItemButton.lua",
  })
  return ns, world
end

local function NewLive(ns, world, bag, slot)
  local holder = world.environment.CreateFrame("Frame", nil, world.environment.UIParent)
  holder:SetID(bag)
  return ns.ItemButton.CreateLive(holder, slot, 36), holder
end

-- La textura va pegada al botón entero (SetAllPoints) y a nada más.
local function assertCoversButton(texture, button)
  assertEquals(#texture.points, 1)
  assertEquals(texture.points[1].point, "ALL")
  assertTrue(texture.points[1].relativeTo == button)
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

  it("shows Blizzard's quest marks on a live button and clears them when the slot changes", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    local quest = button.IconQuestTexture
    assertTrue(button.healsilusQuest == quest)
    assertCoversButton(quest, button)
    assertFalse(quest:IsShown())
    world:Put(0, 1, 2725, 1)
    world.quests["0:1"] = { questID = 1001, isActive = false }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(quest.texture, "Interface\\ContainerFrame\\UI-Icon-QuestBang")
    assertTrue(quest:IsShown())

    world.quests["0:1"] = { questID = 1001, isActive = true }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(quest.texture, "Interface\\ContainerFrame\\UI-Icon-QuestBorder")
    assertTrue(quest:IsShown())

    world:Put(0, 1, 2589, 5)
    world.quests["0:1"] = nil
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(quest:IsShown())

    world:Put(0, 1, 2725, 1)
    world.quests["0:1"] = { isQuestItem = true }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertTrue(quest:IsShown())
    ns.ItemButton.UpdateLive(button, nil)
    assertFalse(quest:IsShown())
  end)

  it("shows the yellow border on a saved quest item", function()
    local ns, world = Load()
    local button = ns.ItemButton.CreateSaved(world.environment.UIParent, 36, function() end)
    local quest = button.healsilusQuest
    assertCoversButton(quest, button)
    -- La misma capa que IconQuestTexture en la plantilla de Blizzard (ContainerFrame.xml).
    assertEquals(quest.drawLayer, { "OVERLAY", 2 })
    assertFalse(quest:IsShown())
    local items = ns.Inventory.FromSaved({ { link = BagsWorld.Link(2725), count = 1 } })
    ns.ItemButton.UpdateSaved(button, items[1])
    assertEquals(quest.texture, "Interface\\ContainerFrame\\UI-Icon-QuestBorder")
    assertTrue(quest:IsShown())
    ns.ItemButton.UpdateSaved(button, ns.Inventory.FromSaved({ { link = BagsWorld.Link(2589), count = 1 } })[1])
    assertFalse(quest:IsShown())
  end)

  it("gives the quest gold to the 1 px border of a quest item instead of its quality, as Blizzard's bags do", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    local border = button.healsilusBorder
    world:Put(0, 1, 2140, 1)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(border.borderColor, { 0.12, 1, 0 })

    world.quests["0:1"] = { questID = 1001, isActive = false }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(border.borderColor, { 1, 0.84, 0.32 })
    world.quests["0:1"] = { questID = 1001, isActive = true }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(border.borderColor, { 1, 0.84, 0.32 })

    world.quests["0:1"] = nil
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(border.borderColor, { 0.12, 1, 0 })
    ns.ItemButton.UpdateLive(button, nil)
    local theme = world.core.Widgets.THEME.border
    assertEquals(border.borderColor, { theme[1], theme[2], theme[3] })
  end)

  it("gives the quest gold to the border of a saved quest item, and its quality to the rest", function()
    local ns, world = Load()
    local button = ns.ItemButton.CreateSaved(world.environment.UIParent, 36, function() end)
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2725), count = 1 }, { link = BagsWorld.Link(2140), count = 1 },
    })
    ns.ItemButton.UpdateSaved(button, items[1])
    assertEquals(button.healsilusBorder.borderColor, { 1, 0.84, 0.32 })
    ns.ItemButton.UpdateSaved(button, items[2])
    assertEquals(button.healsilusBorder.borderColor, { 0.12, 1, 0 })
  end)

  it("picks the quest gold over any quality for the border colour", function()
    local ns = Load()
    for _, mark in ipairs({ "bang", "border" }) do
      assertEquals({ ns.ItemButton.BorderColor(5, mark) }, { 1, 0.84, 0.32 }, mark)
    end
    assertEquals({ ns.ItemButton.BorderColor(2, nil) }, { 0.12, 1, 0 })
  end)

  it("glows a new item in the colour of its quality and flashes once, as Blizzard's bags do", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    local glow = button.NewItemTexture
    -- El brillo y su destello, del tamaño del botón (la plantilla les da el del atlas, para un botón de 37 px).
    assertCoversButton(glow, button)
    assertCoversButton(button.flash, button)
    assertFalse(glow:IsShown())
    -- La capa fija que lo refuerza: suma luz, en la misma capa que el brillo y del tamaño del botón.
    local boost = button.healsilusNewBoost
    assertCoversButton(boost, button)
    assertEquals(boost.blendMode, "ADD")
    assertEquals(boost.drawLayer, { "OVERLAY", 2 })
    assertFalse(boost:IsShown())
    world:Put(0, 1, 2140, 1)
    world.newItems["0:1"] = true
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertTrue(glow:IsShown())
    assertEquals(glow.atlas, "bags-glow-green")
    assertTrue(boost:IsShown())
    assertEquals(boost.atlas, "bags-glow-green")
    assertTrue(button.newitemglowAnim:IsPlaying())
    assertTrue(button.flashAnim:IsPlaying())
    assertTrue(button.healsilusNew)

    world:Put(0, 1, 19019, 1)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(glow.atlas, "bags-glow-orange")
    assertEquals(boost.atlas, "bags-glow-orange")

    -- El cliente lo deja de marcar sin que pase el ratón (las bolsas de Blizzard lo quitan al cerrarse): sigue
    -- brillando. Otro objeto en el hueco ya no es nuevo.
    world.newItems["0:1"] = nil
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertTrue(glow:IsShown())
    world:Put(0, 1, 2589, 1)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(glow:IsShown())
    assertFalse(boost:IsShown())
    assertFalse(button.newitemglowAnim:IsPlaying())
    assertFalse(button.flashAnim:IsPlaying())
    assertFalse(button.healsilusNew)
    world:Put(0, 1, 19019, 1)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(glow:IsShown())
  end)

  it("glows white when the client does not know the quality yet, and never on an empty slot", function()
    local ns, world = Load()
    assertEquals(ns.ItemButton.NewItemAtlas(nil), "bags-glow-white")
    assertEquals(ns.ItemButton.NewItemAtlas(3), "bags-glow-blue")
    world.environment.ColorManager = nil
    assertEquals(ns.ItemButton.NewItemAtlas(3), "bags-glow-white")
    local button = NewLive(ns, world, 0, 1)
    world:Put(0, 1, 2140, 1)
    world.newItems["0:1"] = true
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(button.NewItemTexture.atlas, "bags-glow-white")
    assertTrue(button.NewItemTexture:IsShown())
    world:Clear(0, 1)
    ns.ItemButton.UpdateLive(button, nil)
    assertFalse(button.NewItemTexture:IsShown())
    assertFalse(button.newitemglowAnim:IsPlaying())
  end)

  it("takes a secret answer about a new item as not new, without comparing it", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    world:Put(0, 1, 2140, 1)
    world.newItems["0:1"] = Stubs.MakeSecret()
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(button.NewItemTexture:IsShown())
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("shows the coin only on a button of the bags window and only on what a merchant buys", function()
    local ns, world = Load()
    ns.db = { junk = {}, keep = {}, characters = {} }
    local bank = NewLive(ns, world, 0, 1)
    local bags = NewLive(ns, world, 0, 2)
    ns.ItemButton.AddMarker(bags, function() end)
    world:Put(0, 1, 5374, 1)
    world:Put(0, 2, 5374, 1)
    ns.ItemButton.UpdateLive(bank, ns.Inventory.ReadSlot(0, 1))
    ns.ItemButton.UpdateLive(bags, ns.Inventory.ReadSlot(0, 2))
    assertFalse(bank.JunkIcon:IsShown())
    assertTrue(bags.JunkIcon:IsShown())
    ns.db.junk[6948] = true
    world:Put(0, 2, 6948, 1)
    ns.ItemButton.UpdateLive(bags, ns.Inventory.ReadSlot(0, 2))
    assertFalse(bags.JunkIcon:IsShown())
  end)

  it("forgets a new item when the mouse goes over it, for the client and for what it remembers", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    world:Put(0, 1, 2140, 1)
    world.newItems["0:1"] = true
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(ns.ItemButton.sessionNew, { ["0:1"] = 2140 })
    button:RunScript("OnEnter")
    assertNil(world.newItems["0:1"])
    assertEquals(ns.ItemButton.sessionNew, {})
    assertFalse(button.NewItemTexture:IsShown())
    assertFalse(button.healsilusNewBoost:IsShown())
    assertFalse(button.newitemglowAnim:IsPlaying())
    assertFalse(button.healsilusNew)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(button.NewItemTexture:IsShown())
  end)

  it("keeps remembering an item whose number comes secret, and forgets an emptied slot", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    world:Put(0, 1, 2140, 1)
    world.newItems["0:1"] = true
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    world.newItems["0:1"] = nil
    world:Put(0, 1, 2140, 1, { secret = true })
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(button.NewItemTexture:IsShown())
    assertEquals(ns.ItemButton.sessionNew, { ["0:1"] = 2140 })
    world:Put(0, 1, 2140, 1)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertTrue(button.NewItemTexture:IsShown())
    world:Clear(0, 1)
    ns.ItemButton.UpdateLive(button, nil)
    assertEquals(ns.ItemButton.sessionNew, {})
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)
end)
