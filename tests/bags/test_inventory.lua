local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertNil, assertTrue = Harness.assertEquals, Harness.assertNil, Harness.assertTrue
local assertFalse = Harness.assertFalse

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Core/Categories.lua",
    "Arsilus_Bags/Core/Inventory.lua",
  })
  return ns, world
end

local function ItemIDs(items)
  local ids = {}
  for _, item in ipairs(items) do
    ids[#ids + 1] = item.itemID
  end
  return ids
end

describe("Bags inventory", function()
  it("lists the backpack and the equipped bags", function()
    local ns, world = Load()
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4 })
    world.environment.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4, 5 })
  end)

  it("adds the keyring after the bags with the option on and a keyring the game shows and the character has", function()
    local ns, world = Load()
    ns.db = { settings = { showKeyring = true } }
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4, BagsWorld.KEYRING })
    assertEquals(ns.Inventory.EquippedBagIDs(), { 1, 2, 3, 4 })
    world.keyring.has = false
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4 })
    world.keyring.has, world.keyring.shown = true, false
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4 })
    world.keyring.shown = true
    ns.db.settings.showKeyring = false
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4 })
    -- Un cliente sin llavero.
    ns.db.settings.showKeyring = true
    world.environment.KEYRING_CONTAINER = nil
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4 })
  end)

  it("reads the keys of the keyring with its own size and counts none of its slots as bag space", function()
    local ns, world = Load()
    world:SetBag(0, 2)
    world:Put(0, 1, 2589)
    world:SetBag(BagsWorld.KEYRING, 4)
    world:Put(BagsWorld.KEYRING, 3, 7146)
    -- Como las bolsas de Blizzard en Forever: el tamaño del llavero es GetKeyRingSize.
    local numSlots = world.environment.C_Container.GetContainerNumSlots
    world.environment.C_Container.GetContainerNumSlots = function(bag)
      assertTrue(bag ~= BagsWorld.KEYRING, "the keyring size comes from GetKeyRingSize")
      return numSlots(bag)
    end
    assertEquals(ns.Inventory.NumSlots(BagsWorld.KEYRING), 4)
    local read = ns.Inventory.Read({ 0, BagsWorld.KEYRING })
    assertEquals(ItemIDs(read.items), { 2589, 7146 })
    assertEquals({ read.items[2].bag, read.items[2].slot, read.items[2].classID }, { BagsWorld.KEYRING, 3, 13 })
    assertEquals({ read.total, read.freeCount }, { 2, 1 })
    assertEquals(read.firstFree, { bag = 0, slot = 2 })
  end)

  it("lists the bank like Bagnon does in Forever", function()
    local ns, world = Load()
    assertEquals(ns.Inventory.BankIDs(), { 5, 6 })
    world.environment.BANK_CONTAINER = -1
    assertEquals(ns.Inventory.BankIDs(), { -1, 5, 6 })
    world.environment.NUM_BANKBAGSLOTS = nil
    world.environment.Constants = { InventoryConstants = { NumCharacterBankSlots = 3 } }
    assertEquals(ns.Inventory.BankIDs(), { -1, 5, 6, 7 })
  end)

  it("counts the free slots of the normal bags apart from those of each profession bag", function()
    local ns, world = Load()
    world:SetBag(0, 2)
    world:Put(0, 1, 2589, 5)
    world:Put(0, 2, 118, 2, { locked = true })
    world:SetBag(1, 2, 32)
    world:Put(1, 1, 4306)
    world:SetBag(2, 3)
    world:Put(2, 1, 6948)
    local read = ns.Inventory.Read({ 0, 1, 2 })
    -- Como el contador de Blizzard: solo las bolsas normales.
    assertEquals({ read.total, read.freeCount }, { 5, 2 })
    assertEquals(read.firstFree, { bag = 2, slot = 2 })
    assertEquals(read.special, {
      { bag = 1, family = 32, total = 2, freeCount = 1, firstFree = { bag = 1, slot = 2 } },
    })
    assertEquals(ItemIDs(read.items), { 2589, 118, 4306, 6948 })
    assertEquals(read.items[1], {
      bag = 0, slot = 1, itemID = 2589, link = BagsWorld.Link(2589), count = 5, quality = 1, icon = 132889,
      classID = 7, locked = false, readable = false, noValue = false,
    })
    assertEquals(read.items[2].locked, true)
  end)

  it("has no free slot in the normal bags when only a profession bag has room", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:Put(0, 1, 2589)
    world:SetBag(1, 2, 32)
    local read = ns.Inventory.Read({ 0, 1 })
    assertNil(read.firstFree)
    assertEquals({ read.total, read.freeCount }, { 1, 0 })
    assertEquals(read.special[1].freeCount, 2)
    assertEquals(read.special[1].firstFree, { bag = 1, slot = 1 })
  end)

  it("counts a bag whose type comes as a secret as a normal one", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:SetBag(1, 2, 32)
    local numFreeSlots = world.environment.C_Container.GetContainerNumFreeSlots
    world.environment.C_Container.GetContainerNumFreeSlots = function(bag)
      local free = numFreeSlots(bag)
      return free, Stubs.MakeSecret()
    end
    local read = ns.Inventory.Read({ 0, 1 })
    assertEquals({ read.total, read.freeCount }, { 3, 3 })
    assertEquals(read.special, {})
  end)

  it("names the type of a profession bag by its first known flag", function()
    local ns = Load()
    assertEquals(ns.Inventory.FamilyKey(32), "herb")
    assertEquals(ns.Inventory.FamilyKey(1), "quiver")
    assertEquals(ns.Inventory.FamilyKey(64 + 128), "enchanting")
    assertEquals(ns.Inventory.FamilyKey(1024), "mining")
    assertEquals(ns.Inventory.FamilyKey(4096), "profession")
  end)

  it("has no free slot when the bags are full", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:Put(0, 1, 2589)
    local read = ns.Inventory.Read({ 0 })
    assertNil(read.firstFree)
    assertEquals(read.freeCount, 0)
  end)

  it("does not keep a secret item number and sends that item to Other", function()
    local ns, world = Load()
    world:Put(0, 1, 2589, 1, { secret = true })
    local item = ns.Inventory.ReadSlot(0, 1)
    assertNil(item.itemID)
    assertNil(item.classID)
    local sections = ns.Inventory.Sections({ item }, {})
    assertEquals(sections[1].key, "other")
  end)

  it("splits items into sections in order and sorts each by quality, item number and slot", function()
    local ns, world = Load()
    world:SetBag(0, 10)
    local contents = { 2589, 19019, 118, 5374, 2725, 2140, 6948, 4306, 2589 }
    for slot, itemID in ipairs(contents) do
      world:Put(0, slot, itemID, slot == 9 and 10 or 3)
    end
    local sections = ns.Inventory.Sections(ns.Inventory.Read({ 0 }).items, {})
    local keys = {}
    for _, section in ipairs(sections) do
      keys[#keys + 1] = section.key
    end
    assertEquals(keys, { "equipment", "consumables", "materials", "quest", "other", "junk" })
    assertEquals(ItemIDs(sections[1].items), { 19019, 2140 })
    assertEquals(ItemIDs(sections[3].items), { 2589, 2589, 4306 })
    assertEquals({ sections[3].items[1].slot, sections[3].items[2].slot }, { 1, 9 })
    assertEquals(sections[3].items[1].category, "materials")
  end)

  it("keeps the stacks of one item in place when one of them grows or shrinks (selling part of it, splitting it)", function()
    local ns, world = Load()
    world:SetBag(0, 4)
    world:Put(0, 1, 2589, 5)
    world:Put(0, 2, 4306, 1)
    world:Put(0, 3, 2589, 20)
    local function MaterialSlots()
      local slots = {}
      for _, item in ipairs(ns.Inventory.Sections(ns.Inventory.Read({ 0 }).items, {})[1].items) do
        slots[#slots + 1] = item.slot
      end
      return slots
    end
    assertEquals(MaterialSlots(), { 1, 3, 2 })
    world:Put(0, 1, 2589, 40)
    assertEquals(MaterialSlots(), { 1, 3, 2 })
    world:Put(0, 1, 2589, 1)
    assertEquals(MaterialSlots(), { 1, 3, 2 })
  end)

  it("waits only for the items it read without everything the client knows once it loads them", function()
    local ns, world = Load()
    local Received = ns.Inventory.Received
    world:Put(0, 1, 2589, 5)
    ns.Inventory.Read({ 0 })
    -- Lo de tus bolsas llega entero: no se espera a nada, tampoco a los cientos que carga la subasta.
    assertEquals(Received(2589), false)
    assertEquals(Received(19019), false)
    -- Lo guardado sin calidad (el cliente no tenía cargado el objeto): se espera a ese, una vez.
    world.uncached[2140] = true
    ns.Inventory.FromSaved({ { link = BagsWorld.Link(2140), count = 1 } })
    assertEquals(Received(2140), true)
    assertEquals(Received(2140), false)
    assertEquals(Received(Stubs.MakeSecret()), false)
  end)

  it("keeps the last known quality and quest mark of the same item in a slot when a read comes without them", function()
    local ns, world = Load()
    world:Put(0, 1, 2140, 1)
    world:Put(0, 2, 2725, 1)
    world.quests["0:2"] = { isQuestItem = true }
    local read = ns.Inventory.Read({ 0 })
    assertEquals(ns.Inventory.Stats(read.items),
      { items = 2, unknownQuality = 0, secretQuality = 0, filled = 0, questMarks = 1 })
    -- El cliente olvida los dos (la subasta): la calidad llega vacía o secreta y la misión, sin datos.
    world.forgotten[2140], world.forgotten[2725] = "secret", true
    read = ns.Inventory.Read({ 0 })
    local knife, page = read.items[1], read.items[2]
    assertEquals(knife.quality, 2)
    assertEquals(page.quality, 1)
    assertEquals(page.questMark, "border")
    assertEquals(ns.Inventory.Stats(read.items),
      { items = 2, unknownQuality = 2, secretQuality = 1, filled = 2, questMarks = 1 })
    -- Completados: no se espera a que el cliente los cargue.
    assertFalse(ns.Inventory.Received(2140))
    assertFalse(ns.Inventory.Received(2725))
    -- Otro objeto en el hueco no hereda nada del de antes, y ese sí se espera.
    world.forgotten[19019] = true
    world:Put(0, 1, 19019, 1)
    local thunderfury = ns.Inventory.ReadSlot(0, 1)
    assertEquals(thunderfury.quality, nil)
    assertTrue(thunderfury.unknownQuality)
    assertEquals(thunderfury.filled, nil)
    assertTrue(ns.Inventory.Received(19019))
    -- Con la calidad de vuelta, la misión vale lo que diga el cliente (ya no es de misión).
    world.forgotten[2725] = nil
    world.quests["0:2"] = nil
    assertEquals(ns.Inventory.ReadSlot(0, 2).questMark, nil)
  end)

  it("leaves out empty sections and follows manual changes", function()
    local ns, world = Load()
    world:Put(0, 1, 6948)
    world:Put(0, 2, 118)
    local sections = ns.Inventory.Sections(ns.Inventory.Read({ 0 }).items, { [6948] = "consumables" })
    assertEquals(#sections, 1)
    assertEquals(sections[1].key, "consumables")
    assertEquals(ItemIDs(sections[1].items), { 118, 6948 })
  end)

  it("rebuilds saved items from their links", function()
    local ns = Load()
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2140), count = 1 }, { link = BagsWorld.Link(2589), count = 20 },
    })
    assertEquals(items[1], {
      slot = 1, itemID = 2140, link = BagsWorld.Link(2140), count = 1, quality = 2, icon = 135641, classID = 2,
      locked = false,
    })
    assertEquals(items[2].count, 20)
    assertEquals(items[2].classID, 7)
  end)

  it("marks a slot like Blizzard's bags: exclamation, yellow border or nothing", function()
    local ns, world = Load()
    world:Put(0, 1, 2725, 1)
    world:Put(0, 2, 2725, 1)
    world:Put(0, 3, 2725, 1)
    world:Put(0, 4, 2589, 5)
    world.quests["0:1"] = { questID = 1001, isActive = false }
    world.quests["0:2"] = { questID = 1002, isActive = true }
    world.quests["0:3"] = { isQuestItem = true }
    assertEquals(ns.Inventory.ReadSlot(0, 1).questMark, "bang")
    assertEquals(ns.Inventory.ReadSlot(0, 2).questMark, "border")
    assertEquals(ns.Inventory.ReadSlot(0, 3).questMark, "border")
    assertNil(ns.Inventory.ReadSlot(0, 4).questMark)
  end)

  it("marks nothing when the client gives any part of the quest as a secret", function()
    local ns, world = Load()
    world:Put(0, 1, 2725, 1)
    for _, field in ipairs({ "questID", "isActive", "isQuestItem" }) do
      world.quests["0:1"] = { questID = field ~= "isQuestItem" and 1001 or nil, isQuestItem = true, secret = field }
      assertNil(ns.Inventory.ReadSlot(0, 1).questMark, field)
    end
  end)

  it("puts the yellow border on saved quest items and never the exclamation", function()
    local ns = Load()
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2725), count = 1 }, { link = BagsWorld.Link(2589), count = 3 },
    })
    assertEquals(items[1].questMark, "border")
    assertNil(items[2].questMark)
  end)
end)
