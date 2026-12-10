local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue,
  Harness.assertFalse, Harness.assertNil

local WINDOW_FILES = {
  "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua", "Arsilus_Bags/Core/Categories.lua",
  "Arsilus_Bags/Core/Database.lua", "Arsilus_Bags/Core/Inventory.lua", "Arsilus_Bags/Core/CharacterStore.lua",
  "Arsilus_Bags/Core/Search.lua", "Arsilus_Bags/Core/Junk.lua", "Arsilus_Bags/Frames/ItemButton.lua", "Arsilus_Bags/Frames/BagSlots.lua",
  "Arsilus_Bags/Frames/BankSlots.lua", "Arsilus_Bags/Frames/CurrencyRow.lua",
  "Arsilus_Bags/Frames/BagWindow.lua",
}

local function Load(saved)
  local world = BagsWorld.New()
  local ns = world:LoadModule(WINDOW_FILES)
  ns.db = ns.Database.Normalize(saved)
  -- Las pruebas de colocación son con los apartados apilados; las de compactar lo encienden.
  ns.db.settings.compactSections = false
  return ns, world
end

-- Punto de un botón respecto a la ventana: { punto, punto relativo, x, y }.
local function Position(button, frame)
  local point = button.points[1]
  assertTrue(point.relativeTo == frame, "anchored to the window")
  return { point.point, point.relativePoint, point.x, point.y }
end

local function Titles(window)
  local titles = {}
  for _, labels in ipairs(window.sectionTitles) do
    if labels.name:IsShown() then
      titles[#titles + 1] = labels.name.text .. " " .. labels.count.text
    end
  end
  return titles
end

local SAVED_CHARACTERS = {
  characters = {
    ["Arsilus-Bah"] = { class = "DRUID", money = 12345, bags = {} },
    ["Otro-Bah"] = {
      class = "PRIEST", money = 999,
      bags = { { link = BagsWorld.Link(2589), count = 20 }, { link = BagsWorld.Link(2140), count = 1 } },
    },
  },
}

describe("Bags window layout", function()
  it("stacks the sections, then Free, and sizes the window", function()
    local ns = Load()
    local materials = {}
    for position = 1, 12 do
      materials[position] = { itemID = 2589 + position }
    end
    local equipment = { { itemID = 2140 }, { itemID = 19019 } }
    local layout = ns.BagWindow.ComputeLayout({
      { key = "equipment", items = equipment }, { key = "materials", items = materials },
    }, { text = "3", tiles = { { count = 3, bag = 0, slot = 4 } } }, { columns = 10, size = 36 })
    assertEquals(layout.width, 416)
    assertEquals(layout.height, 332)
    assertEquals(layout.titles, {
      { key = "equipment", count = "2", x = 10, y = 68, width = 396 },
      { key = "materials", count = "12", x = 10, y = 130, width = 396 },
      { key = "free", count = "3", x = 10, y = 232, width = 396 },
    })
    assertTrue(layout.cells[2].item == equipment[2])
    assertEquals({ layout.cells[2].x, layout.cells[2].y }, { 50, 88 })
    assertTrue(layout.cells[13].item == materials[11])
    assertEquals({ layout.cells[13].x, layout.cells[13].y }, { 10, 190 })
    assertEquals(layout.free, { { x = 10, y = 252 } })
  end)

  it("compacting, puts the sections side by side while they fit, each as wide as its tiles or its title", function()
    local ns = Load()
    local materials = {}
    for position = 1, 12 do
      materials[position] = { itemID = 2589 + position }
    end
    local equipment = { { itemID = 2140 }, { itemID = 19019 } }
    local junk = { { itemID = 5374 } }
    local measured = {}
    local layout = ns.BagWindow.ComputeLayout({
      { key = "equipment", items = equipment }, { key = "materials", items = materials }, { key = "junk", items = junk },
    }, { text = "1", tiles = { { count = 1, bag = 0, slot = 9 } } }, {
      columns = 10, size = 36, compact = true,
      titleWidth = function(key, count)
        measured[#measured + 1] = key .. " " .. count
        return 108
      end,
    })
    assertEquals(measured, { "equipment 2", "materials 12", "junk 1", "free 1" })
    -- Equipo (2 casillas, más estrecho que su título) y Materiales (una fila entera) no caben juntos; Basura y
    -- Libres, sí.
    assertEquals(layout.titles, {
      { key = "equipment", count = "2", x = 10, y = 68, width = 108 },
      { key = "materials", count = "12", x = 10, y = 130, width = 396 },
      { key = "junk", count = "1", x = 10, y = 232, width = 108 },
      { key = "free", count = "1", x = 130, y = 232, width = 108 },
    })
    assertEquals({ layout.cells[2].x, layout.cells[2].y }, { 50, 88 })
    assertEquals({ layout.cells[15].x, layout.cells[15].y }, { 10, 252 })
    assertEquals(layout.free, { { x = 130, y = 252 } })
    assertEquals(layout.height, 332)
  end)

  it("tells the free slots of the normal bags apart from those of each profession bag", function()
    local ns = Load()
    local free = ns.BagWindow.FreeSection({
      freeCount = 38, firstFree = { bag = 0, slot = 4 },
      special = {
        { bag = 2, family = 32, total = 12, freeCount = 3, firstFree = { bag = 2, slot = 10 } },
        { bag = 3, family = 64, total = 16, freeCount = 0 },
      },
    })
    assertEquals(free.text, "38 · Herbs 3/12 · Enchanting 0/16")
    assertEquals(#free.tiles, 2)
    assertEquals({ free.tiles[1].count, free.tiles[1].bag, free.tiles[1].slot }, { 38, 0, 4 })
    assertEquals({ free.tiles[2].count, free.tiles[2].bag, free.tiles[2].slot }, { 3, 2, 10 })
    assertEquals(free.tiles[2].special.family, 32)
    -- Sin sitio en ninguna, no hay apartado Libres.
    assertNil(ns.BagWindow.FreeSection({ freeCount = 0, special = { { bag = 2, family = 32, total = 12, freeCount = 0 } } }))
  end)

  it("writes the money with Forever's C_CurrencyInfo, another client's global, or the bare number", function()
    local ns, world = Load()
    assertEquals(ns.BagWindow.MoneyText(250), "250c")
    world.environment.C_CurrencyInfo = nil
    world.environment.GetCoinTextureString = function(money)
      return "global " .. money
    end
    assertEquals(ns.BagWindow.MoneyText(250), "global 250")
    world.environment.GetCoinTextureString = nil
    assertEquals(ns.BagWindow.MoneyText(250), "250")
  end)

  it("is only the header and the footer without items", function()
    local ns = Load()
    local layout = ns.BagWindow.ComputeLayout({}, nil, { columns = 10, size = 36 })
    assertEquals(layout.height, 112)
    assertEquals(layout.titles, {})
    assertEquals(layout.free, {})
  end)
end)

describe("Bags window", function()
  it("shows the bags by sections with the item buttons of their slots, Free and the footer", function()
    local ns, world = Load()
    world:SetBag(0, 4)
    world:Put(0, 1, 2589, 5)
    world:Put(0, 2, 2140)
    world:Put(0, 3, 5374)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame = window.frame
    assertTrue(world.environment.HealsilusBagsFrame == frame)
    assertTrue(frame:IsShown())
    assertEquals(window.title.text, "Bags")
    assertEquals({ frame:GetWidth(), frame:GetHeight() }, { 416, 354 })
    assertEquals(Titles(window), { "Equipment 1", "Materials 1", "Junk 1", "Free 1" })
    local knife = window.liveButtons["0:2"]
    assertEquals(Position(knife, frame), { "TOPLEFT", "TOPLEFT", 10, -88 })
    assertEquals(knife:GetParent():GetID(), 0)
    assertEquals(knife:GetID(), 2)
    assertTrue(knife:IsShown())
    local free = window.liveButtons["0:4"]
    assertEquals(Position(free, frame), { "TOPLEFT", "TOPLEFT", 10, -274 })
    assertTrue(free:IsShown())
    assertNil(free.healsilusItem)
    local overlay = window.freeOverlays[1]
    assertTrue(overlay:IsShown())
    assertTrue(overlay.points[1].relativeTo == free)
    assertEquals(overlay.label.text, "1")
    assertFalse(overlay.icon:IsShown())
    assertEquals(window.footerSlots.text, "1/4 free")
    assertEquals(window.footerMoney.text, "12345c")
    assertEquals(window.liveCount, 4)
    assertTrue(world.environment.UISpecialFrames[1] == "HealsilusBagsFrame")
  end)

  it("shows the keys of the keyring in their own section with buttons the game knows as the keyring's", function()
    local ns, world = Load()
    world:SetBag(0, 2)
    world:Put(0, 1, 2589)
    world:SetBag(BagsWorld.KEYRING, 4)
    world:Put(BagsWorld.KEYRING, 3, 7146)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(Titles(window), { "Materials 1", "Keys 1", "Free 1" })
    local key = window.liveButtons[BagsWorld.KEYRING .. ":3"]
    assertTrue(key:IsShown())
    assertEquals({ key:GetParent():GetID(), key:GetID() }, { BagsWorld.KEYRING, 3 })
    -- Los huecos vacíos del llavero no son sitio libre de las bolsas.
    assertFalse(window.liveButtons[BagsWorld.KEYRING .. ":1"]:IsShown())
    assertEquals(window.footerSlots.text, "1/2 free")
    -- Sin la opción, el llavero no se lee.
    ns.db.settings.showKeyring = false
    window:Refresh()
    assertEquals(Titles(window), { "Materials 1", "Free 1" })
    assertFalse(key:IsShown())
  end)

  it("counts only the normal bags in the footer and gives each profession bag its own Free tile", function()
    local ns, world = Load()
    world:SetBag(0, 2)
    world:Put(0, 1, 2589)
    world:SetBag(1, 4, 32)
    world:Put(1, 1, 2140)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(window.footerSlots.text, "1/2 free")
    assertEquals(Titles(window), { "Equipment 1", "Materials 1", "Free 1 · Herbs 3/4" })
    local normal, herbs = window.freeOverlays[1], window.freeOverlays[2]
    assertTrue(normal.points[1].relativeTo == window.liveButtons["0:2"])
    assertEquals(normal.label.text, "1")
    assertFalse(normal.icon:IsShown())
    assertTrue(herbs.points[1].relativeTo == window.liveButtons["1:2"])
    assertTrue(window.liveButtons["1:2"]:IsShown())
    assertEquals(herbs.label.text, "3")
    assertTrue(herbs.icon:IsShown())
    assertEquals(herbs.icon.texture, 133654)
    assertFalse(window.liveButtons["1:3"]:IsShown())
  end)

  it("says 0 free when only a profession bag has room", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:Put(0, 1, 2589)
    world:SetBag(1, 2, 32)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(window.footerSlots.text, "0/1 free")
    assertEquals(Titles(window), { "Materials 1", "Free 0 · Herbs 2/2" })
    assertTrue(window.freeOverlays[1].points[1].relativeTo == window.liveButtons["1:1"])
    assertEquals(window.freeOverlays[1].label.text, "2")
    assertTrue(window.freeOverlays[2] == nil or not window.freeOverlays[2]:IsShown())
  end)

  it("puts small sections side by side with Compact sections, each count at the right of its own block", function()
    local ns, world = Load()
    ns.db.settings.compactSections = true
    world:SetBag(0, 4)
    world:Put(0, 1, 2589, 5)
    world:Put(0, 2, 2140)
    world:Put(0, 3, 5374)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame = window.frame
    -- Los textos falsos miden 50: cada título, 50 + 8 + 50.
    assertEquals(Titles(window), { "Equipment 1", "Materials 1", "Junk 1", "Free 1" })
    assertEquals(Position(window.liveButtons["0:2"], frame), { "TOPLEFT", "TOPLEFT", 10, -88 })
    assertEquals(Position(window.liveButtons["0:1"], frame), { "TOPLEFT", "TOPLEFT", 130, -88 })
    assertEquals(Position(window.liveButtons["0:3"], frame), { "TOPLEFT", "TOPLEFT", 250, -88 })
    assertEquals(Position(window.liveButtons["0:4"], frame), { "TOPLEFT", "TOPLEFT", 10, -150 })
    local count = window.sectionTitles[2].count.points[1]
    assertEquals({ count.point, count.relativePoint, count.x, count.y }, { "TOPRIGHT", "TOPLEFT", 238, -73 })
    assertEquals(frame:GetHeight(), 230)
    -- Sin compactar, cada apartado en su fila y su recuento a la derecha de la ventana.
    ns.db.settings.compactSections = false
    window:Refresh()
    assertEquals(Position(window.liveButtons["0:1"], frame), { "TOPLEFT", "TOPLEFT", 10, -150 })
    count = window.sectionTitles[2].count.points[1]
    assertEquals({ count.point, count.relativePoint, count.x }, { "TOPRIGHT", "TOPLEFT", 406 })
  end)

  it("cleans up the bags like Blizzard's button, never in combat, and only with the bags of now", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertTrue(window.cleanupButton:IsShown())
    window.cleanupButton:Click()
    assertEquals(world.bagActions, { { "sort" } })
    window.cleanupButton:RunScript("OnEnter")
    assertEquals(world.tooltipText, ns.L.CLEANUP_TOOLTIP)
    world.state.inCombat = true
    window.cleanupButton:Click()
    assertEquals(world.bagActions, { { "sort" } })
    assertEquals(world.state.printed[#world.state.printed], "|cff33ff99Arsilus:|r " .. ns.L.CLEANUP_IN_COMBAT)
    world.state.inCombat = false
    window:ShowCharacter("Otro-Bah")
    assertFalse(window.cleanupButton:IsShown())
    assertNil(ns.BagWindow.New("bank", {}).cleanupButton)
  end)

  it("follows the items per row and the item size", function()
    local ns, world = Load({ settings = { columns = 6, itemSize = 30 } })
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(window.frame:GetWidth(), 300)
    assertEquals(window.liveButtons["0:1"]:GetWidth(), 30)
    ns.db.settings.columns = 12
    window:Refresh()
    assertEquals(window.frame:GetWidth(), 20 + 12 * 30 + 11 * 4)
  end)

  it("creates and moves nothing in combat: repaints in place and lays out when combat ends", function()
    local ns, world = Load()
    world:SetBag(0, 3)
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local cloth, empty = window.liveButtons["0:1"], window.liveButtons["0:2"]
    assertEquals(Position(empty, window.frame), { "TOPLEFT", "TOPLEFT", 10, -150 })

    world.state.inCombat = true
    world:Put(0, 2, 118)
    world:SetBag(1, 2)
    window:Refresh()
    assertEquals(Position(empty, window.frame), { "TOPLEFT", "TOPLEFT", 10, -150 })
    assertEquals(empty.icon.texture, 134830)
    assertEquals(window.liveCount, 3)
    assertEquals(world.core.CombatQueue:Count(), 1)

    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertEquals(Titles(window), { "Consumables 1", "Materials 1", "Free 3" })
    assertEquals(Position(empty, window.frame), { "TOPLEFT", "TOPLEFT", 10, -88 })
    assertEquals(Position(cloth, window.frame), { "TOPLEFT", "TOPLEFT", 10, -150 })
    assertTrue(window.liveButtons["0:3"]:IsShown())
    assertEquals(window.liveCount, 5)
  end)

  it("closed during combat, only marks itself at the end of combat instead of laying out", function()
    local ns, world = Load()
    world:SetBag(0, 3)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    world.state.inCombat = true
    world:SetBag(1, 2)
    window:Refresh()
    window:Close()
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertTrue(window.dirty)
    assertEquals(window.liveCount, 3)
    window:Open()
    assertFalse(window.dirty)
    assertEquals(window.liveCount, 5)
  end)

  it("dims what does not match the search without moving anything, and Escape clears it", function()
    local ns, world = Load()
    world:Put(0, 1, 2589)
    world:Put(0, 2, 4306)
    world:Put(0, 3, 118)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local silk = window.liveButtons["0:2"]
    local before = Position(silk, window.frame)
    window.searchBox:SetText("LINEN")
    assertEquals(window.liveButtons["0:1"]:GetAlpha(), 1)
    -- El botón entero (fondo, borde, marca de misión y enfriamiento cuelgan de él), no solo las partes que cambia el
    -- SetAlpha de la plantilla de Blizzard; el borde de calidad de Blizzard sigue escondido.
    assertEquals(silk:GetAlpha(), 0.25)
    assertEquals(silk.icon:GetAlpha(), 1)
    assertEquals(silk.IconBorder:GetAlpha(), 0)
    assertTrue(silk.healsilusBorder:GetParent() == silk)
    assertEquals(window.liveButtons["0:3"]:GetAlpha(), 0.25)
    assertEquals(window.liveButtons["0:4"]:GetAlpha(), 0.25)
    assertFalse(window.searchHint:IsShown())
    assertEquals(Position(silk, window.frame), before)
    window.searchBox:RunScript("OnEscapePressed")
    assertEquals(window.searchBox:GetText(), "")
    assertEquals(silk:GetAlpha(), 1)
    assertEquals(silk.IconBorder:GetAlpha(), 0)
    assertTrue(window.searchHint:IsShown())
  end)

  it("moves an item to another section with Alt + right click, and back with Automatic", function()
    local ns, world = Load()
    world:Put(0, 1, 6948)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(Titles(window)[1], "Other 1")
    world.altDown = true
    window.liveButtons["0:1"]:Click("RightButton")
    local menu = world:LastMenu()
    assertEquals(menu.entries[1], { kind = "title", text = "Show in section" })
    assertFalse(menu:Find("Consumables").isSelected())
    assertTrue(menu:Find("Automatic").isSelected())
    menu:Find("Consumables").callback()
    assertEquals(ns.db.overrides, { [6948] = "consumables" })
    assertEquals(Titles(window)[1], "Consumables 1")
    window.liveButtons["0:1"]:Click("RightButton")
    world:LastMenu():Find("Automatic").callback()
    assertEquals(ns.db.overrides, {})
    assertEquals(Titles(window)[1], "Other 1")
  end)

  it("shows another character's saved bags read only, and the bank button asks for that bank", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local asked = {}
    local window = ns.BagWindow.New("bags", {
      onShowBank = function(key)
        asked[#asked + 1] = key or "current"
      end,
    })
    window:Open()
    window.bankButton:Click()
    window:OpenCharacterMenu(window.charactersButton)
    local menu = world:LastMenu()
    assertEquals(menu.entries[1].text, "|cffff7d0aArsilus|r")
    assertEquals(menu.entries[2].text, "|cffffffffOtro|r")
    assertTrue(menu.entries[1].isSelected())
    menu.entries[2].callback()
    assertEquals(window.characterKey, "Otro-Bah")
    assertEquals(window.title.text, "Bags · Otro")
    assertEquals(Titles(window), { "Equipment 1", "Materials 1" })
    assertEquals(window.savedButtons[1].healsilusItem.itemID, 2140)
    assertEquals(window.savedButtons[2].Count.text, "20")
    assertTrue(window.savedButtons[2]:IsShown())
    assertFalse(window.liveButtons["0:1"]:IsShown())
    assertFalse(window.freeOverlays[1]:IsShown())
    assertEquals(window.footerSlots.text, "2 items (saved)")
    assertEquals(window.footerMoney.text, "999c")
    window.bankButton:Click()
    assertEquals(asked, { "current", "Otro-Bah" })

    window:OpenCharacterMenu(window.charactersButton)
    world:LastMenu().entries[1].callback()
    assertNil(window.characterKey)
    assertEquals(window.title.text, "Bags")
    assertFalse(window.savedButtons[1]:IsShown())
  end)

  it("deletes another saved character after confirming, never the current one", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    window:ShowCharacter("Otro-Bah")
    window:OpenCharacterMenu(window.charactersButton)
    local delete = world:LastMenu():Find("Delete character")
    assertEquals(#delete.entries, 1)
    assertEquals(delete.entries[1].text, "|cffffffffOtro|r")
    delete.entries[1].callback()
    local confirmation = world.confirmations[1]
    assertEquals(confirmation.name, "ARSILUS_CONFIRM")
    assertEquals(confirmation.text, "Delete the saved bags and bank of Otro?")
    confirmation.data()
    assertNil(ns.db.characters["Otro-Bah"])
    assertTrue(ns.db.characters["Arsilus-Bah"] ~= nil)
    assertNil(window.characterKey)
    assertEquals(window.title.text, "Bags")
  end)

  it("says when a character has no saved bank, and shows the live bank at the banker", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local bank = ns.BagWindow.New("bank", {})
    assertTrue(world.environment.HealsilusBankFrame == bank.frame)
    assertNil(bank.bankButton)
    bank:ShowCharacter("Otro-Bah")
    bank:Open()
    assertEquals(bank.title.text, "Bank · Otro")
    assertTrue(bank.message:IsShown())
    assertEquals(bank.message.text, "No bank saved for Otro yet: visit a banker with that character.")
    assertEquals(bank.frame:GetHeight(), 142)

    ns.bankOpen = true
    world:SetBag(5, 4)
    world:Put(5, 1, 2589)
    bank:ShowCharacter("Arsilus-Bah")
    assertNil(bank.characterKey)
    assertFalse(bank.message:IsShown())
    assertEquals(bank.title.text, "Bank")
    assertEquals(bank.liveButtons["5:1"]:GetParent():GetID(), 5)
    assertTrue(bank.liveButtons["5:1"]:IsShown())
    assertEquals(bank.footerSlots.text, "3/4 free")
  end)

  it("remembers where it was dragged, and the bank starts beside the bags", function()
    local ns, world = Load()
    local window = ns.BagWindow.New("bags", {})
    local UIParent = world.environment.UIParent
    assertEquals(Position(window.frame, UIParent), { "BOTTOMRIGHT", "BOTTOMRIGHT", -60, 110 })
    window.frame:ClearAllPoints()
    window.frame:SetPoint("CENTER", UIParent, "CENTER", 30, -40)
    window.frame:RunScript("OnDragStop")
    assertEquals(ns.db.positions.bags, { point = "CENTER", relativePoint = "CENTER", x = 30, y = -40 })
    local again = ns.BagWindow.New("bags", {})
    assertEquals(Position(again.frame, UIParent), { "CENTER", "CENTER", 30, -40 })
    local bank = ns.BagWindow.New("bank", { anchor = window.frame })
    assertEquals(Position(bank.frame, window.frame), { "TOPRIGHT", "TOPLEFT", -12, 0 })
  end)

  it("moves when dragged by its background, with the move cursor, and drops where it is if closed mid drag", function()
    local ns, world = Load()
    local environment = world.environment
    local cursors = {}
    environment.SetCursor = function(cursor)
      cursors[#cursors + 1] = cursor
    end
    environment.ResetCursor = function()
      cursors[#cursors + 1] = "reset"
    end
    local window = ns.BagWindow.New("bags", {})
    local frame = window.frame
    local moves = {}
    frame.StartMoving = function()
      moves[#moves + 1] = "start"
    end
    frame.StopMovingOrSizing = function()
      moves[#moves + 1] = "stop"
    end
    frame:RunScript("OnEnter")
    frame:RunScript("OnLeave")
    assertEquals(cursors, { "UI_MOVE_CURSOR", "reset" })
    window:Open()
    frame:RunScript("OnDragStart")
    assertTrue(window.moving)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", environment.UIParent, "TOPLEFT", 200, -150)
    window:Close()
    assertEquals(moves, { "start", "stop" })
    assertFalse(window.moving)
    assertEquals(ns.db.positions.bags, { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 200, y = -150 })
  end)

  it("goes back to its default place and forgets the saved one", function()
    local ns, world = Load({ positions = { bags = { point = "CENTER", relativePoint = "CENTER", x = 5, y = 6 } } })
    local window = ns.BagWindow.New("bags", {})
    local UIParent = world.environment.UIParent
    assertEquals(Position(window.frame, UIParent), { "CENTER", "CENTER", 5, 6 })
    window:ResetPosition()
    assertNil(ns.db.positions.bags)
    assertEquals(Position(window.frame, UIParent), { "BOTTOMRIGHT", "BOTTOMRIGHT", -60, 110 })
  end)

  it("repaints only the asked slots, the cooldowns or the money, without laying out again", function()
    local ns, world = Load()
    world:Put(0, 1, 2589, 2)
    world:Put(0, 2, 118)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local cloth, potion = window.liveButtons["0:1"], window.liveButtons["0:2"]
    local before = Position(potion, window.frame)
    world:Put(0, 1, 2589, 2, { locked = true })
    world:Put(0, 2, 118, 1, { locked = true })
    window:RepaintSlots({ ["0:1"] = true })
    assertEquals(cloth.desaturated, true)
    assertEquals(potion.desaturated, false)
    world.cooldowns["0:2"] = { 50, 120, 1 }
    window:RefreshCooldowns()
    assertEquals(potion.Cooldown.cooldownSet, { 50, 120, 1 })
    world.money = 777
    window:UpdateMoney()
    assertEquals(window.footerMoney.text, "777c")
    assertEquals(Position(potion, window.frame), before)
  end)

  it("lays out when opened only if something changed while it was closed", function()
    local ns, world = Load()
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    assertTrue(window.dirty)
    window:Open()
    assertFalse(window.dirty)
    window:Close()
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    window:Open()
    assertEquals(reads, 0)
    window:Close()
    window.dirty = true
    window:Open()
    assertEquals(reads, 1)
  end)

  it("shows the backpack and each equipped bag in the footer with its icon and size, before the free slots", function()
    local ns, world = Load()
    world:SetBag(0, 16)
    world:SetBag(1, 14)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame = window.frame
    local slots = window.bagSlots.buttons
    assertEquals(#slots, 5)
    assertEquals(Position(slots[1], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 5 })
    assertEquals(Position(slots[2], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 37, 5 })
    assertEquals(slots[1].icon.texture, ns.BagSlots.BACKPACK_ICON)
    assertEquals(slots[1].icon.desaturated, false)
    assertEquals(slots[1].Count.text, "16")
    assertEquals(slots[2].icon.texture, 133654)
    assertEquals(slots[2].icon.desaturated, false)
    assertEquals(slots[2].Count.text, "14")
    assertEquals(slots[3].icon.texture, ns.BagSlots.EMPTY_ICON)
    assertEquals(slots[3].Count.text, "")
    assertEquals(Position(window.footerSlots, frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10 + 5 * 24 + 4 * 3 + 6, 11 })
  end)

  it("puts the item on the cursor in the backpack, and never picks up, links or swaps the backpack", function()
    local ns, world = Load()
    world:SetBag(0, 16)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local backpack = window.bagSlots.buttons[1]
    backpack:Click()
    backpack:RunScript("OnDragStart")
    world.altDown = true
    backpack:Click()
    world.altDown = false
    assertNil(world.modifiedLink)
    assertEquals(world.bagActions, {})
    world.cursorItem = 2589
    backpack:RunScript("OnReceiveDrag")
    backpack:Click()
    assertEquals(world.bagActions, { { "backpack" }, { "backpack" } })
    world.state.inCombat = true
    backpack:RunScript("OnReceiveDrag")
    assertEquals(#world.bagActions, 2)
    backpack:RunScript("OnEnter")
    assertEquals(world.tooltipText, "Backpack")
    assertEquals(world.tooltipLines[#world.tooltipLines].left, ns.L.BAG_BACKPACK_HINT)
    assertNil(world.tooltipInventorySlot)
  end)

  it("shows the tooltip of a bag slot beside the window, on the side of the screen with more room", function()
    local ns, world = Load()
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local tooltip, frame = world.environment.GameTooltip, window.frame
    world.environment.UIParent.width = 1000
    frame.center = 300
    window.bagSlots.buttons[2]:RunScript("OnEnter")
    assertEquals(#tooltip.points, 1)
    assertTrue(tooltip.points[1].relativeTo == frame)
    assertEquals({ tooltip.points[1].point, tooltip.points[1].relativePoint, tooltip.points[1].x, tooltip.points[1].y },
      { "BOTTOMLEFT", "BOTTOMRIGHT", 4, 0 })
    window.bagSlots.buttons[2]:RunScript("OnLeave")
    frame.center = 700
    window.bagSlots.buttons[1]:RunScript("OnEnter")
    assertEquals(#tooltip.points, 1)
    assertEquals({ tooltip.points[1].point, tooltip.points[1].relativePoint, tooltip.points[1].x, tooltip.points[1].y },
      { "BOTTOMRIGHT", "BOTTOMLEFT", -4, 0 })
  end)

  it("puts the bag on the cursor in a slot by dropping or clicking, and picks one up by dragging", function()
    local ns, world = Load()
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local full, empty = window.bagSlots.buttons[2], window.bagSlots.buttons[3]
    empty:Click()
    empty:RunScript("OnDragStart")
    assertEquals(world.bagActions, {})
    world.cursorItem = 4245
    empty:RunScript("OnReceiveDrag")
    full:Click()
    assertEquals(world.bagActions, { { "put", 21 }, { "put", 20 } })
    world.cursorItem = nil
    full:RunScript("OnDragStart")
    assertEquals(world.bagActions[3], { "pickup", 20 })
    world.altDown = true
    full:Click()
    assertEquals(world.modifiedLink, BagsWorld.Link(14046))
    assertEquals(#world.bagActions, 3)
  end)

  it("neither takes nor puts bags in combat", function()
    local ns, world = Load()
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local full, empty = window.bagSlots.buttons[2], window.bagSlots.buttons[3]
    world.state.inCombat = true
    world.cursorItem = 4245
    empty:RunScript("OnReceiveDrag")
    empty:Click()
    full:RunScript("OnDragStart")
    assertEquals(world.bagActions, {})
  end)

  it("says what each bag slot holds and how to change it", function()
    local ns, world = Load()
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local full, empty = window.bagSlots.buttons[2], window.bagSlots.buttons[3]
    full:RunScript("OnEnter")
    assertEquals(world.tooltipInventorySlot, 20)
    assertNil(world.tooltipText)
    assertEquals(world.tooltipLines[#world.tooltipLines].left, ns.L.BAG_SLOT_HINT)
    assertEquals(full.borderColor, { ns.Core.Widgets.THEME.accent[1], ns.Core.Widgets.THEME.accent[2],
      ns.Core.Widgets.THEME.accent[3] })
    full:RunScript("OnLeave")
    empty:RunScript("OnEnter")
    assertEquals(world.tooltipText, "Empty bag slot")
  end)

  it("lights only the items of the bag under the mouse, and goes back to the search when it leaves", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:SetBag(1, 1)
    world:Put(0, 1, 2589)
    world:Put(1, 1, 118)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local cloth, potion = window.liveButtons["0:1"], window.liveButtons["1:1"]
    local backpack, bagSlot = window.bagSlots.buttons[1], window.bagSlots.buttons[2]
    backpack:RunScript("OnEnter")
    assertEquals(cloth:GetAlpha(), 1)
    assertEquals(potion:GetAlpha(), 0.25)
    backpack:RunScript("OnLeave")
    bagSlot:RunScript("OnEnter")
    assertEquals(cloth:GetAlpha(), 0.25)
    assertEquals(potion:GetAlpha(), 1)
    bagSlot:RunScript("OnLeave")
    assertEquals(cloth:GetAlpha(), 1)
    assertEquals(potion:GetAlpha(), 1)
    window.searchBox:SetText("LINEN")
    bagSlot:RunScript("OnEnter")
    bagSlot:RunScript("OnLeave")
    assertEquals(cloth:GetAlpha(), 1)
    assertEquals(potion:GetAlpha(), 0.25)
  end)

  it("repaints the bag slots when a bag is picked up or swapped, and hides them for saved characters", function()
    local ns, world = Load(SAVED_CHARACTERS)
    world:SetBag(1, 14)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local bagSlot = window.bagSlots.buttons[2]
    world.equipped[20].locked = true
    window:UpdateBagSlots()
    assertEquals(bagSlot.icon.desaturated, true)
    world.equipped[20] = { itemID = 4245 }
    world:SetBag(1, 6)
    window:Refresh()
    assertEquals(bagSlot.icon.texture, 133652)
    assertEquals(bagSlot.icon.desaturated, false)
    assertEquals(bagSlot.Count.text, "6")

    window:ShowCharacter("Otro-Bah")
    assertFalse(bagSlot:IsShown())
    assertEquals(Position(window.footerSlots, window.frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 11 })
    world.equipped[20].locked = true
    window:UpdateBagSlots()
    assertEquals(bagSlot.icon.desaturated, false)
    window:ShowCharacter(nil)
    assertTrue(bagSlot:IsShown())
    assertEquals(bagSlot.icon.desaturated, true)
  end)
end)

-- Las monedas 1 a count seguidas en la mochila: moneda 400 + n, icono 1000 + n y n * 10 de cantidad.
local function Watch(world, count)
  world.currencies = {}
  for position = 1, count do
    world.currencies[position] = {
      name = "Currency " .. position, quantity = position * 10, iconFileID = 1000 + position,
      currencyTypesID = 400 + position,
    }
  end
end

-- Botones de moneda a la vista, en orden.
local function ShownTokens(window)
  local shown = {}
  for _, token in ipairs(window.currencyRow.buttons) do
    if token:IsShown() then
      shown[#shown + 1] = token
    end
  end
  return shown
end

-- Ventana de bolsas de serie (10 por fila de 36: 416 de ancho) con la mochila de 8 vacía: 168 de alto sin monedas.
local EMPTY_HEIGHT = 168

describe("Watched currencies", function()
  it("shows the currencies watched on the backpack in a row above the footer, with their icon and amount", function()
    local ns, world = Load()
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(window.frame:GetHeight(), EMPTY_HEIGHT)
    assertEquals(ShownTokens(window), {})
    Watch(world, 2)
    window:Refresh()
    local frame = window.frame
    local row = ns.CurrencyRow
    assertEquals(frame:GetHeight(), EMPTY_HEIGHT + row.ROW_HEIGHT)
    local tokens = ShownTokens(window)
    assertEquals(#tokens, 2)
    assertEquals(Position(tokens[1], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 34 })
    assertEquals(Position(tokens[2], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10 + row.TOKEN_WIDTH, 34 })
    assertEquals(tokens[1].icon.texture, 1001)
    assertEquals(tokens[2].icon.texture, 1002)
    assertEquals(tokens[1].Count.text, "10")
    assertEquals(tokens[2].Count.text, "20")
    -- El pie sigue en su sitio, debajo.
    assertEquals(Position(window.footerMoney, frame), { "BOTTOMRIGHT", "BOTTOMRIGHT", -10, 11 })
  end)

  it("wraps onto more rows when they do not fit the width of the window", function()
    local ns, world = Load()
    Watch(world, 8)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame, width = window.frame, ns.CurrencyRow.TOKEN_WIDTH
    local height = ns.CurrencyRow.ROW_HEIGHT
    -- (416 - 2 * 10) / 56: siete por fila.
    assertEquals(frame:GetHeight(), EMPTY_HEIGHT + 2 * height)
    local tokens = ShownTokens(window)
    assertEquals(#tokens, 8)
    assertEquals(Position(tokens[1], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 34 + height })
    assertEquals(Position(tokens[7], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10 + 6 * width, 34 + height })
    assertEquals(Position(tokens[8], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 34 })
  end)

  it("writes the amount like Blizzard's bags: grouped up to four digits, shortened from five, a secret as it comes", function()
    local ns = Load()
    local QuantityText = ns.CurrencyRow.QuantityText
    assertEquals(QuantityText(999), "999")
    assertEquals(QuantityText(9999), "9,999")
    assertEquals(QuantityText(12500), "12.5K")
    assertTrue(Stubs.IsSecret(QuantityText(Stubs.MakeSecret())))
  end)

  it("shows Blizzard's tooltip of each currency and links it in the chat with a modified click", function()
    local ns, world = Load()
    Watch(world, 2)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local token = ShownTokens(window)[2]
    token:RunScript("OnEnter")
    assertEquals(world.tooltipBackpackToken, 2)
    assertTrue(world.environment.GameTooltip:IsShown())
    token:RunScript("OnLeave")
    assertFalse(world.environment.GameTooltip:IsShown())
    token:Click("LeftButton")
    assertNil(world.modifiedLink)
    world.altDown = true
    token:Click("LeftButton")
    assertEquals(world.modifiedLink, "|Hcurrency:402|h")
  end)

  it("repaints the amounts in place and grows or shrinks by its rows without moving any item, also in combat", function()
    local ns, world = Load()
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame, rowHeight = window.frame, ns.CurrencyRow.ROW_HEIGHT
    local base = frame:GetHeight()
    local cloth = window.liveButtons["0:1"]
    local clothPosition = Position(cloth, frame)
    Watch(world, 1)
    window:UpdateCurrencies()
    assertEquals(frame:GetHeight(), base + rowHeight)
    world.currencies[1].quantity = 77
    window:UpdateCurrencies()
    assertEquals(ShownTokens(window)[1].Count.text, "77")
    world.state.inCombat = true
    Watch(world, 8)
    window:UpdateCurrencies()
    assertEquals(frame:GetHeight(), base + 2 * rowHeight)
    assertEquals(#ShownTokens(window), 8)
    assertEquals(world.core.CombatQueue:Count(), 0)
    world.currencies = {}
    window:UpdateCurrencies()
    assertEquals(frame:GetHeight(), base)
    assertEquals(ShownTokens(window), {})
    assertEquals(Position(cloth, frame), clothPosition)
  end)

  it("has none for a saved character, none in the bank window, and only marks itself while closed", function()
    local ns, world = Load(SAVED_CHARACTERS)
    Watch(world, 2)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(#ShownTokens(window), 2)
    window:ShowCharacter("Otro-Bah")
    assertEquals(ShownTokens(window), {})
    local savedHeight = window.frame:GetHeight()
    window:UpdateCurrencies()
    assertEquals(ShownTokens(window), {})
    assertEquals(window.frame:GetHeight(), savedHeight)
    window:ShowCharacter(nil)
    assertEquals(#ShownTokens(window), 2)
    window:Close()
    window.dirty = false
    window:UpdateCurrencies()
    assertFalse(window.dirty)
    assertTrue(window.stale.currencies)
    assertNil(ns.BagWindow.New("bank", {}).currencyRow)
  end)
end)

-- En el banquero: pestaña 1 (bolsa 5) de serie, la 2 comprada con una bolsa de 6 casillas (bolsa 6), la 3
-- se puede comprar y la 4 no todavía.
local function OpenBankAtBanker(ns, world)
  ns.bankOpen = true
  world:SetBag(5, 4)
  world:SetBag(6, 6)
  world.bankTabs = { max = 4, purchased = 2, cost = 50000, bags = { [2] = { itemID = 14046 } } }
  world.money = 100000
  local bank = ns.BagWindow.New("bank", {})
  bank:Open()
  return bank, bank.bagSlots.buttons, world.environment.HealsilusBankPurchaseButton
end

-- El botón de comprar ocupa justo ese hueco (y solo ese punto).
local function Covers(overlay, slot)
  return #overlay.points == 1 and overlay.points[1].point == "ALL" and overlay.points[1].relativeTo == slot
end

describe("Bank bag slots", function()
  it("shows the bag of each bought bank slot, the next one to buy and the locked rest", function()
    local ns, world = Load()
    local bank, slots = OpenBankAtBanker(ns, world)
    assertEquals(bank.bagSlots.count, 3)
    assertEquals(slots[1].icon.texture, 133654)
    assertEquals(slots[1].Count.text, "6")
    assertFalse(slots[1].lock:IsShown())
    assertEquals(slots[1].icon.desaturated, false)
    assertTrue(slots[2].healsilusBuyable)
    assertTrue(slots[2].lock:IsShown())
    assertEquals(slots[2].icon.desaturated, true)
    assertEquals(slots[2].icon.texture, ns.BagSlots.EMPTY_ICON)
    local accent = ns.Core.Widgets.THEME.accent
    assertEquals(slots[2].borderColor, { accent[1], accent[2], accent[3] })
    assertFalse(slots[3].healsilusBuyable)
    assertTrue(slots[3].lock:IsShown())
    assertEquals(Position(bank.footerSlots, bank.frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10 + 3 * 24 + 2 * 3 + 6, 11 })
  end)

  it("buys the next slot through Blizzard's own buy button, with its price in the tooltip", function()
    local ns, world = Load()
    local bank, slots, overlay = OpenBankAtBanker(ns, world)
    assertEquals(overlay.template, "SecureActionButtonTemplate")
    assertTrue(overlay:IsShown())
    assertTrue(Covers(overlay, slots[2]), "the buy button covers that slot")
    assertEquals(overlay:GetAttribute("type"), "click")
    assertTrue(overlay:GetAttribute("clickbutton") == world.environment.BankFrame.BankPanel.PurchaseButton)
    overlay:RunScript("OnEnter")
    assertTrue(slots[2].healsilusHovered)
    assertEquals(world.tooltipText, "Buy this bank bag slot")
    assertEquals(world.tooltipLines[#world.tooltipLines - 1], { left = "Price: 50000c", color = { 1, 1, 1 } })
    assertEquals(world.tooltipLines[#world.tooltipLines].left, ns.L.BANK_SLOT_BUY_CLICK)
    overlay:RunScript("OnLeave")
    assertFalse(slots[2].healsilusHovered)
    world.money = 100
    bank:UpdateBagSlots()
    slots[2]:RunScript("OnEnter")
    assertEquals(world.tooltipLines[#world.tooltipLines - 1].color, { 1, 0.2, 0.2 })
    slots[3]:RunScript("OnEnter")
    assertEquals(world.tooltipText, "Bank bag slot not bought")

    world.bankTabs.purchased = 3
    bank:Refresh()
    assertFalse(slots[2].healsilusBuyable)
    assertTrue(Covers(overlay, slots[3]), "the buy button covers that slot")
    world.bankTabs.purchased = 4
    bank:Refresh()
    assertFalse(overlay:IsShown())
    assertEquals(overlay.points, {})
  end)

  it("swaps and takes the bag of a bought slot like Blizzard, and lights its items", function()
    local ns, world = Load()
    local bank, slots = OpenBankAtBanker(ns, world)
    world:Put(5, 1, 2589)
    world:Put(6, 1, 118)
    bank:Refresh()
    local bagTabs = ns.BankSlots
    assertTrue(bagTabs.SOURCE == bank.bagSlots.source)
    world.cursorItem = 4245
    slots[1]:RunScript("OnReceiveDrag")
    slots[1]:Click()
    slots[2]:RunScript("OnReceiveDrag")
    world.cursorItem = nil
    slots[1]:RunScript("OnDragStart")
    slots[2]:RunScript("OnDragStart")
    assertEquals(world.bagActions, { { "container", -2, 2 }, { "container", -2, 2 }, { "container", -2, 2 } })
    world.altDown = true
    slots[1]:Click()
    assertEquals(world.modifiedLink, BagsWorld.Link(14046))
    world.altDown = false
    world.state.inCombat = true
    world.cursorItem = 4245
    slots[1]:RunScript("OnReceiveDrag")
    slots[1]:RunScript("OnDragStart")
    assertEquals(#world.bagActions, 3)
    world.state.inCombat = false

    slots[1]:RunScript("OnEnter")
    assertEquals(world.tooltipBagItem, { -2, 2 })
    assertEquals(bank.liveButtons["5:1"]:GetAlpha(), 0.25)
    assertEquals(bank.liveButtons["6:1"]:GetAlpha(), 1)
    slots[1]:RunScript("OnLeave")
    slots[2]:RunScript("OnEnter")
    assertEquals(bank.liveButtons["5:1"]:GetAlpha(), 1)
    assertEquals(bank.liveButtons["6:1"]:GetAlpha(), 1)
  end)

  it("takes the buy button away when the bank window closes or shows a saved bank, never in combat", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local bank, slots, overlay = OpenBankAtBanker(ns, world)
    bank:Close()
    assertFalse(overlay:IsShown())
    assertEquals(overlay.points, {})
    bank:Open()
    assertTrue(overlay:IsShown())
    assertTrue(Covers(overlay, slots[2]), "the buy button covers that slot")

    world.state.inCombat = true
    bank:ReleaseBagSlots()
    bank:ArrangeBagSlots()
    assertTrue(overlay:IsShown())
    world.state.inCombat = false
    bank:ReleaseBagSlots()
    assertFalse(overlay:IsShown())

    bank:Open()
    bank:ArrangeBagSlots()
    assertTrue(overlay:IsShown())
    bank:ShowCharacter("Otro-Bah")
    assertFalse(slots[1]:IsShown())
    assertFalse(overlay:IsShown())
  end)

  it("has no bank bag slots in a client without Forever's bank tabs", function()
    local ns, world = Load()
    world.environment.C_Bank.FetchMaxNumBankTabs = nil
    local bank = ns.BagWindow.New("bank", {})
    assertNil(bank.bagSlots)
    assertNil(world.environment.HealsilusBankPurchaseButton)
  end)
end)

describe("Bags window closing", function()

  it("tells its owner when it closes and forgets the character it was showing", function()
    local ns = Load(SAVED_CHARACTERS)
    local closed = {}
    local window = ns.BagWindow.New("bags", {
      onClosed = function(closedWindow)
        closed[#closed + 1] = closedWindow
      end,
    })
    window:Open()
    window:ShowCharacter("Otro-Bah")
    window.closeButton:Click()
    assertFalse(window:IsOpen())
    assertEquals(#closed, 1)
    assertTrue(closed[1] == window)
    assertNil(window.characterKey)
    window:Toggle()
    assertTrue(window:IsOpen())
    window:SetOpen(false)
    assertFalse(window:IsOpen())
  end)
end)
