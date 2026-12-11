-- Mundo falso para las pruebas del módulo de bolsas: carga el núcleo de Arsilus y luego los ficheros del
-- módulo, con bolsas y objetos de mentira, marcos falsos, menús que se
-- pueden recorrer, ventanas de bolsa de Blizzard y tooltips.
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local FakeFrames = require("fake_frames")

local BagsWorld = {}

-- Objetos conocidos: clase 0 consumible, 2 arma, 7 comerciable, 12 misión, 13 llave, 15 miscelánea. sellPrice: lo que
-- da el mercader por uno (en cobre); sin él, el mercader no lo compra (hasNoValue).
BagsWorld.ITEMS = {
  [118] = { name = "Minor Healing Potion", classID = 0, quality = 1, icon = 134830, sellPrice = 5 },
  [2140] = { name = "Carving Knife", classID = 2, quality = 2, icon = 135641, sellPrice = 1400 },
  [2589] = { name = "Linen Cloth", classID = 7, quality = 1, icon = 132889, sellPrice = 13 },
  [2725] = { name = "Green Hills of Stranglethorn - Page 1", classID = 12, quality = 1, icon = 134332 },
  [4306] = { name = "Silk Cloth", classID = 7, quality = 1, icon = 132905, sellPrice = 38 },
  [5374] = { name = "Small Pocket Watch", classID = 15, quality = 0, icon = 134376, sellPrice = 223 },
  [6948] = { name = "Hearthstone", classID = 15, quality = 1, icon = 134414 },
  [19019] = { name = "Thunderfury", classID = 2, quality = 5, icon = 135349, sellPrice = 255355 },
  [4245] = { name = "Small Silk Pack", classID = 1, quality = 1, icon = 133652, sellPrice = 750 },
  [14046] = { name = "Runecloth Bag", classID = 1, quality = 1, icon = 133654, sellPrice = 1250 },
  [7146] = { name = "The Scarlet Key", classID = 13, quality = 1, icon = 134235 },
}

-- Llavero de Forever: la bolsa Enum.BagIndex.Keyring.
BagsWorld.KEYRING = -1

-- Hueco de inventario de cada bolsa equipada (como CharacterBag0Slot = 20 para la bolsa 1).
BagsWorld.FIRST_BAG_INVENTORY_SLOT = 20
-- Banco por pestañas de Forever: la bolsa de cada pestaña está en (Characterbanktab, pestaña) y sus
-- objetos en CharacterBankTab_1 + pestaña - 1. Aquí la primera pestaña es la bolsa 5, la primera del
-- banco de este mundo (4 bolsas equipadas; en Forever, con la de componentes, es la 6).
BagsWorld.BANK_TAB_BAG_SLOTS = -2
BagsWorld.FIRST_BANK_TAB = 5

local QUALITY_COLORS = {
  [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
  [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 },
}
BagsWorld.QUALITY_COLORS = QUALITY_COLORS

function BagsWorld.Link(itemID)
  return "|cffffffff|Hitem:" .. itemID .. "::::::::60:::::|h[" .. BagsWorld.ITEMS[itemID].name .. "]|h|r"
end

local function ItemIDFrom(item)
  if type(item) == "number" then
    return item
  end
  return tonumber(string.match(tostring(item), "item:(%d+)"))
end

-- Menú de MenuUtil que guarda sus entradas para recorrerlas en las pruebas.
local function NewMenu()
  local menu = { entries = {} }
  function menu:CreateButton(text, callback)
    local entry = NewMenu()
    entry.kind, entry.text, entry.callback = "button", text, callback
    self.entries[#self.entries + 1] = entry
    return entry
  end
  function menu:CreateRadio(text, isSelected, setSelected, data)
    local entry = { kind = "radio", text = text, isSelected = isSelected, callback = setSelected, data = data }
    self.entries[#self.entries + 1] = entry
    return entry
  end
  function menu:CreateTitle(text)
    self.entries[#self.entries + 1] = { kind = "title", text = text }
  end
  function menu:CreateDivider()
    self.entries[#self.entries + 1] = { kind = "divider" }
  end
  -- Primera entrada cuyo texto contiene text.
  function menu:Find(text)
    for _, entry in ipairs(self.entries) do
      if entry.text and string.find(entry.text, text, 1, true) then
        return entry
      end
    end
    return nil
  end
  return menu
end

local World = {}
World.__index = World

-- options: locale ("enUS" de serie) y permissive (lo que este mundo no tiene devuelve un objeto falso, para
-- cargar también el resto de los addons: tests/lib/game_world.lua).
function BagsWorld.New(options)
  options = options or {}
  local environment = Stubs.NewEnvironment({ locale = options.locale, permissive = options.permissive })
  local state = environment.__state
  local world = setmetatable({
    environment = environment, state = state, bags = {}, money = 12345, menus = {}, confirmations = {},
    tooltipLines = {}, bankCloses = 0, altDown = false, cooldowns = {}, quests = {},
    -- Objetos que el cliente marca como nuevos (C_NewItems, abajo): newItems["bolsa:hueco"] = true o un secreto.
    newItems = {},
    -- Monedas seguidas en la mochila y los cambios de sus casillas (C_CurrencyInfo, abajo).
    currencies = {}, backpackChanges = {},
    -- Objetos que el cliente aún no ha cargado (sin calidad hasta su GET_ITEM_INFO_RECEIVED).
    uncached = {},
    -- Objetos de tus bolsas cuyos datos el cliente acaba de olvidar, como se vio con la subasta abierta al pasar el
    -- ratón: forgotten[itemID] = true (sin calidad ni datos de misión) o "secret" (la calidad llega como secreto).
    forgotten = {},
    -- Llavero: shown (C_ActionBar.ShouldShowKeyring) y has (HasKey). Sus huecos, con SetBag(BagsWorld.KEYRING, n).
    keyring = { shown = true, has = true },
    -- equipped[hueco de inventario] = { itemID, locked }; cursorItem: lo que lleva el cursor;
    -- bagActions: PutItemInBag, PutItemInBackpack y PickupBagFromSlot por orden ({ "put", hueco }, { "backpack" }).
    equipped = {}, cursorItem = nil, bagActions = {},
    -- cursor: el que se ve (el nombre de SetCursor; nil, el de serie). spellTargeting: un hechizo espera objetivo.
    cursor = nil, spellTargeting = false,
    -- Pestañas del banco: max (las que puede haber), purchased (compradas, la 1 incluida), cost de la
    -- siguiente y bags[pestaña] = { itemID, locked } con la bolsa que lleva cada una.
    bankTabs = { max = 0, purchased = 1, cost = 0, bags = {} },
  }, World)

  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  environment.UISpecialFrames = {}
  environment.StaticPopupDialogs = {}
  environment.SlashCmdList = {}
  environment.RAID_CLASS_COLORS = {
    DRUID = { r = 1, g = 0.49, b = 0.04 }, PRIEST = { r = 1, g = 1, b = 1 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 },
  }
  environment.BACKPACK_CONTAINER = 0
  -- El llavero, como en Forever (Blizzard_FrameXMLBase/Constants.lua, ActionBarFrameDocumentation y
  -- PlayerScriptDocumentation). GetKeyRingSize no está en la documentación, pero las bolsas de Blizzard de Forever
  -- la usan para su tamaño (Mainline/ContainerFrame.lua).
  environment.KEYRING_CONTAINER = BagsWorld.KEYRING
  environment.C_ActionBar = {
    ShouldShowKeyring = function()
      return world.keyring.shown
    end,
  }
  environment.HasKey = function()
    return world.keyring.has
  end
  environment.GetKeyRingSize = function()
    local keyring = world.bags[BagsWorld.KEYRING]
    return keyring and keyring.size or 0
  end
  environment.NUM_BAG_SLOTS = 4
  environment.NUM_BANKBAGSLOTS = 2
  environment.NUM_CONTAINER_FRAMES = 2
  environment.GetMoney = function()
    return world.money
  end
  -- Como en Forever: el oro con iconos solo está en C_CurrencyInfo; la global de antes no existe.
  environment.GetCoinTextureString = nil
  -- Monedas seguidas en la mochila (world.currencies, en orden): { name, quantity, iconFileID, currencyTypesID }.
  -- Las casillas "Mostrar en la mochila" quitan o ponen una (backpackChanges las apunta por orden).
  local function SetBackpack(currencyID, backpack)
    world.backpackChanges[#world.backpackChanges + 1] = { currencyID, backpack }
    for index, currency in ipairs(world.currencies) do
      if currency.currencyTypesID == currencyID then
        if not backpack then
          table.remove(world.currencies, index)
        end
        return
      end
    end
  end
  environment.C_CurrencyInfo = {
    GetCoinTextureString = function(money)
      return tostring(money) .. "c"
    end,
    -- Como en Forever (BackpackCurrencyInfo): nada si en ese puesto no hay moneda.
    GetBackpackCurrencyInfo = function(index)
      local currency = world.currencies[index]
      if not currency then
        return nil
      end
      return {
        name = currency.name, quantity = currency.quantity, iconFileID = currency.iconFileID,
        currencyTypesID = currency.currencyTypesID,
      }
    end,
    GetCurrencyLink = function(currencyID)
      return "|Hcurrency:" .. currencyID .. "|h"
    end,
    -- index: puesto en la ventana de Monedas; aquí, el ID de la moneda.
    SetCurrencyBackpack = function(index, backpack)
      SetBackpack(index, backpack)
    end,
    SetCurrencyBackpackByID = function(currencyID, backpack)
      SetBackpack(currencyID, backpack)
    end,
  }
  -- Como los de Forever (LocalizationDocumentation): aceptan secretos y devuelven un secreto.
  environment.BreakUpLargeNumbers = function(number)
    if Stubs.IsSecret(number) then
      return Stubs.MakeSecret()
    end
    local text = tostring(math.floor(number))
    local grouped
    repeat
      text, grouped = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
    until grouped == 0
    return text
  end
  environment.AbbreviateNumbers = function(number)
    if Stubs.IsSecret(number) then
      return Stubs.MakeSecret()
    end
    return string.format("%.1fK", number / 1000)
  end
  environment.IsAltKeyDown = function()
    return world.altDown
  end
  environment.IsModifiedClick = function()
    return world.altDown
  end
  environment.HandleModifiedItemClick = function(link)
    world.modifiedLink = link
    return true
  end
  environment.SetItemButtonCount = function(button, count)
    button.shownCount = count
  end
  environment.SetItemButtonDesaturated = function(button, desaturated)
    button.desaturated = desaturated
  end
  environment.SetItemButtonTexture = function(button, texture)
    button.icon:SetTexture(texture)
  end
  -- Como el de Blizzard, no acepta secretos (los compararía).
  environment.CooldownFrame_Set = function(cooldown, start, duration, enable)
    assert(not Stubs.IsSecret(start) and not Stubs.IsSecret(duration), "CooldownFrame_Set compares secrets")
    cooldown.cooldownSet = { start, duration, enable }
  end
  environment.GetInventoryItemTexture = function(unit, inventorySlot)
    local equipped = unit == "player" and world.equipped[inventorySlot]
    return equipped and BagsWorld.ITEMS[equipped.itemID].icon or nil
  end
  environment.GetInventoryItemLink = function(unit, inventorySlot)
    local equipped = unit == "player" and world.equipped[inventorySlot]
    return equipped and BagsWorld.Link(equipped.itemID) or nil
  end
  environment.IsInventoryItemLocked = function(inventorySlot)
    local equipped = world.equipped[inventorySlot]
    return equipped ~= nil and equipped.locked == true
  end
  environment.CursorHasItem = function()
    return world.cursorItem ~= nil
  end
  environment.SetCursor = function(cursor)
    world.cursor = cursor
  end
  environment.ResetCursor = function()
    world.cursor = nil
  end
  environment.SpellIsTargeting = function()
    return world.spellTargeting == true
  end
  environment.PutItemInBag = function(inventorySlot)
    world.bagActions[#world.bagActions + 1] = { "put", inventorySlot }
    return true
  end
  environment.PutItemInBackpack = function()
    world.bagActions[#world.bagActions + 1] = { "backpack" }
    return true
  end
  environment.PickupBagFromSlot = function(inventorySlot)
    world.bagActions[#world.bagActions + 1] = { "pickup", inventorySlot }
  end
  environment.Enum.BagIndex = {
    Characterbanktab = BagsWorld.BANK_TAB_BAG_SLOTS, CharacterBankTab_1 = BagsWorld.FIRST_BANK_TAB,
  }
  environment.Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
  environment.ItemLocation = {
    CreateFromBagAndSlot = function(_, bagID, slotIndex)
      return { bagID = bagID, slotIndex = slotIndex }
    end,
  }
  -- La bolsa de una pestaña del banco en ese sitio, o nil.
  local function BankTabBag(bag, slot)
    if bag ~= BagsWorld.BANK_TAB_BAG_SLOTS or slot > world.bankTabs.purchased then
      return nil
    end
    return world.bankTabs.bags[slot]
  end
  world.BankTabBag = BankTabBag
  -- Marcas de misión de las bolsas, como en Forever (Blizzard_FrameXMLBase/Constants.lua).
  environment.TEXTURE_ITEM_QUEST_BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang"
  environment.TEXTURE_ITEM_QUEST_BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder"
  environment.C_Container = {
    ContainerIDToInventoryID = function(bag)
      return BagsWorld.FIRST_BAG_INVENTORY_SLOT + bag - 1
    end,
    PickupContainerItem = function(bag, slot)
      world.bagActions[#world.bagActions + 1] = { "container", bag, slot }
    end,
    -- Limpiar de Blizzard (ContainerDocumentation de Forever): se anota en world.bagActions.
    SortBags = function()
      world.bagActions[#world.bagActions + 1] = { "sort" }
    end,
    -- Usar un objeto: con el mercader abierto (world.merchantOpen) lo vende, como el clic derecho, y el hueco se queda
    -- vacío y el oro sube. Se anota en world.bagActions ({ "use", bolsa, hueco }).
    UseContainerItem = function(bag, slot)
      world.bagActions[#world.bagActions + 1] = { "use", bag, slot }
      local container = world.bags[bag]
      local entry = container and container.items[slot]
      if world.merchantOpen and entry then
        world.money = world.money + (BagsWorld.ITEMS[entry.itemID].sellPrice or 0) * entry.count
        container.items[slot] = nil
      end
    end,
    GetContainerNumSlots = function(bag)
      local container = world.bags[bag]
      return container and container.size or 0
    end,
    GetContainerNumFreeSlots = function(bag)
      local container = world.bags[bag]
      if not container then
        return 0, 0
      end
      local free = container.size
      for _ in pairs(container.items) do
        free = free - 1
      end
      return free, container.family
    end,
    GetContainerItemInfo = function(bag, slot)
      local container = world.bags[bag]
      local entry = container and container.items[slot]
      if not entry then
        return nil
      end
      local item = BagsWorld.ITEMS[entry.itemID]
      local quality = item.quality
      local forgotten = world.forgotten[entry.itemID]
      if forgotten == "secret" then
        quality = Stubs.MakeSecret()
      elseif forgotten then
        quality = nil
      end
      return {
        itemID = entry.secret and Stubs.MakeSecret() or entry.itemID, hyperlink = BagsWorld.Link(entry.itemID),
        stackCount = entry.count, quality = quality, iconFileID = item.icon, isLocked = entry.locked,
        isReadable = false, hasNoValue = item.sellPrice == nil,
      }
    end,
    -- world.cooldowns["bolsa:hueco"] = { inicio, duración, activo }; sin entrada, sin enfriamiento.
    GetContainerItemCooldown = function(bag, slot)
      local cooldown = world.cooldowns[bag .. ":" .. slot]
      if cooldown then
        return cooldown[1], cooldown[2], cooldown[3]
      end
      return 0, 0, 1
    end,
    -- Como en Forever, siempre una tabla { isQuestItem, questID, isActive }.
    -- world.quests["bolsa:hueco"] = { isQuestItem, questID, isActive, secret }; sin entrada, no es de misión.
    -- secret: el campo que el cliente da como valor secreto ("questID", "isActive" o "isQuestItem").
    GetContainerItemQuestInfo = function(bag, slot)
      local container = world.bags[bag]
      local entry = container and container.items[slot]
      local quest = world.quests[bag .. ":" .. slot] or {}
      if entry and world.forgotten[entry.itemID] == true then
        quest = {}
      end
      local info = { isQuestItem = quest.isQuestItem == true, questID = quest.questID, isActive = quest.isActive == true }
      if quest.secret then
        info[quest.secret] = Stubs.MakeSecret()
      end
      return info
    end,
  }
  -- Como en Forever (NewItemsDocumentation): lo recién conseguido es nuevo hasta que se quita.
  environment.C_NewItems = {
    IsNewItem = function(bag, slot)
      local isNew = world.newItems[bag .. ":" .. slot]
      if Stubs.IsSecret(isNew) then
        return isNew
      end
      return isNew == true
    end,
    RemoveNewItem = function(bag, slot)
      world.newItems[bag .. ":" .. slot] = nil
    end,
    ClearAll = function()
      world.newItems = {}
    end,
  }
  -- El brillo de cada calidad, como NEW_ITEM_ATLAS_BY_QUALITY de Forever (Blizzard_Colors/Mainline/ColorConstants.lua).
  local NEW_ITEM_ATLASES = {
    [0] = "bags-glow-white", [1] = "bags-glow-white", [2] = "bags-glow-green", [3] = "bags-glow-blue",
    [4] = "bags-glow-purple", [5] = "bags-glow-orange", [6] = "bags-glow-artifact", [7] = "bags-glow-heirloom",
  }
  environment.ColorManager = {
    GetAtlasDataForNewItemQuality = function(quality)
      return NEW_ITEM_ATLASES[quality]
    end,
  }
  environment.C_Item = {
    GetItemInfoInstant = function(item)
      local itemID = ItemIDFrom(item)
      local info = itemID and BagsWorld.ITEMS[itemID]
      if not info then
        return nil
      end
      return itemID, "Type", "Subtype", "", info.icon, info.classID, 0
    end,
    -- Como el cliente: nada de un objeto que aún no tiene cargado (world.uncached[itemID]).
    GetItemQualityByID = function(item)
      local itemID = ItemIDFrom(item)
      if itemID == nil or world.uncached[itemID] then
        return nil
      end
      local info = BagsWorld.ITEMS[itemID]
      return info and info.quality
    end,
    -- Como en Forever (ItemDocumentation): el undécimo valor es el precio de venta; nada si no se conoce el objeto.
    GetItemInfo = function(item)
      local itemID = ItemIDFrom(item)
      local info = itemID and BagsWorld.ITEMS[itemID]
      if not info then
        return nil
      end
      return info.name, BagsWorld.Link(itemID), info.quality, 1, 1, "Type", "Subtype", 20, "", info.icon,
        info.sellPrice or 0, info.classID, 0
    end,
    GetItemNameByID = function(itemID)
      local info = BagsWorld.ITEMS[itemID]
      return info and info.name
    end,
    GetItemQualityColor = function(quality)
      local color = QUALITY_COLORS[quality]
      return color[1], color[2], color[3]
    end,
    DoesItemExist = function(location)
      return BankTabBag(location.bagID, location.slotIndex) ~= nil
    end,
    GetItemIcon = function(location)
      local bag = BankTabBag(location.bagID, location.slotIndex)
      return bag and BagsWorld.ITEMS[bag.itemID].icon or nil
    end,
    GetItemLink = function(location)
      local bag = BankTabBag(location.bagID, location.slotIndex)
      return bag and BagsWorld.Link(bag.itemID) or nil
    end,
    IsLocked = function(location)
      local bag = BankTabBag(location.bagID, location.slotIndex)
      return bag ~= nil and bag.locked == true
    end,
  }
  environment.C_Bank = {
    CloseBankFrame = function()
      world.bankCloses = world.bankCloses + 1
    end,
    FetchMaxNumBankTabs = function(bankType)
      return bankType == environment.Enum.BankType.Character and world.bankTabs.max or 0
    end,
    FetchPurchasedBankTabData = function()
      local tabs = {}
      for tab = 1, world.bankTabs.purchased do
        tabs[tab] = { ID = BagsWorld.FIRST_BANK_TAB + tab - 1, name = "Tab " .. tab }
      end
      return tabs
    end,
    CanPurchaseBankTab = function()
      return world.bankTabs.purchased < world.bankTabs.max
    end,
    FetchNextPurchasableBankTabData = function()
      if world.bankTabs.purchased >= world.bankTabs.max then
        return nil
      end
      return { tabCost = world.bankTabs.cost, canAfford = world.money >= world.bankTabs.cost }
    end,
  }
  environment.MenuUtil = {
    CreateContextMenu = function(owner, generator)
      local root = NewMenu()
      root.owner = owner
      generator(owner, root)
      world.menus[#world.menus + 1] = root
    end,
  }
  environment.StaticPopup_Show = function(name, text, _, data)
    world.confirmations[#world.confirmations + 1] = { name = name, text = text, data = data }
  end
  -- Como el cliente: hooksecurefunc(nombre, gancho) para un global o hooksecurefunc(tabla, nombre, gancho).
  environment.hooksecurefunc = function(first, second, third)
    local target, name, hook = environment, first, second
    if type(first) == "table" then
      target, name, hook = first, second, third
    end
    local original = target[name]
    target[name] = function(...)
      original(...)
      hook(...)
    end
  end
  environment.GameTooltip = FakeFrames.New(state, "GameTooltip", "GameTooltip", environment.UIParent)
  environment.GameTooltip.AddDoubleLine = function(_, left, right, red, green, blue)
    world.tooltipLines[#world.tooltipLines + 1] = { left = left, right = right, color = { red, green, blue } }
  end
  environment.GameTooltip.SetHyperlink = function(_, link)
    world.tooltipLink = link
  end
  -- Como el cliente: true si en ese hueco hay algo.
  environment.GameTooltip.SetInventoryItem = function(_, unit, inventorySlot)
    world.tooltipInventorySlot = inventorySlot
    return unit == "player" and world.equipped[inventorySlot] ~= nil
  end
  environment.GameTooltip.SetBagItem = function(_, bag, slot)
    world.tooltipBagItem = { bag, slot }
    return BankTabBag(bag, slot) ~= nil
  end
  environment.GameTooltip.SetBackpackToken = function(_, index)
    world.tooltipBackpackToken = index
  end
  environment.GameTooltip.SetText = function(_, text)
    world.tooltipText = text
  end
  environment.GameTooltip.AddLine = function(_, text, red, green, blue)
    world.tooltipLines[#world.tooltipLines + 1] = { left = text, color = { red, green, blue } }
  end
  environment.ItemRefTooltip = FakeFrames.New(state, "GameTooltip", "ItemRefTooltip", environment.UIParent)
  environment.TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, callback)
      world.tooltipKind, world.tooltipCallback = kind, callback
    end,
  }
  environment.Enum.TooltipDataType = { Item = 0 }

  -- Ventanas de bolsa de Blizzard: la 1 es la mochila cuando está abierta.
  for index = 1, 2 do
    local frame = FakeFrames.New(state, "Frame", "ContainerFrame" .. index, environment.UIParent)
    frame.shown = false
  end
  environment.OpenAllBags = function()
    environment.ContainerFrame1:SetID(0)
    environment.ContainerFrame1:Show()
  end
  environment.CloseAllBags = function()
    environment.ContainerFrame1:Hide()
    environment.ContainerFrame2:Hide()
  end
  environment.ToggleAllBags = function()
    if environment.ContainerFrame1:IsShown() then
      environment.CloseAllBags()
    else
      environment.OpenAllBags()
    end
  end
  environment.ToggleBackpack = function()
    environment.ToggleAllBags()
  end
  environment.BankFrame = FakeFrames.New(state, "Frame", "BankFrame", environment.UIParent)
  environment.BankFrame.shown = false
  environment.BankFrame:SetScript("OnHide", function()
    world.blizzardBankHidden = true
  end)
  -- El botón de comprar del banco de Blizzard (BankFrame.BankPanel.PurchaseButton en Forever).
  environment.BankFrame.BankPanel = FakeFrames.New(state, "Frame", nil, environment.BankFrame)
  environment.BankFrame.BankPanel.PurchaseButton = FakeFrames.New(state, "Button", nil, environment.BankFrame.BankPanel)
  environment.ShowUIPanel = function(panel)
    panel:Show()
  end
  environment.HideUIPanel = function(panel)
    panel:Hide()
  end

  world:SetBag(0, 8)
  return world
end

function BagsWorld.ModuleFiles()
  return Loader.TocFiles("Arsilus_Bags/Arsilus_Bags.toc")
end

-- family: 0 bolsa normal; otra cifra, bolsa especial (carcaj, bolsa de almas...).
function World:SetBag(bag, size, family)
  self.bags[bag] = { size = size, family = family or 0, items = {} }
end

-- extra: { locked = true } o { secret = true } (el número de objeto llega secreto).
function World:Put(bag, slot, itemID, count, extra)
  extra = extra or {}
  self.bags[bag].items[slot] = { itemID = itemID, count = count or 1, locked = extra.locked == true, secret = extra.secret == true }
end

function World:Clear(bag, slot)
  self.bags[bag].items[slot] = nil
end

-- files: los del TOC del módulo si no se dicen otros. El núcleo entero (menos su arranque) se carga delante,
-- como en el juego.
function World:LoadModule(files)
  local addons = Loader.LoadAddons(self.environment, files or BagsWorld.ModuleFiles())
  self.core, self.ns = addons.core, addons.bags
  return self.ns
end

function World:Fire(event, ...)
  self.environment.__fireEvent(event, ...)
end

function World:RunTimers()
  self.environment.__runTimers()
end

-- Entrada como en el juego, con el arranque de verdad del núcleo (SavedData.Login): ArsilusDB (arsilus: su
-- contenido, opcional), ADDON_LOADED de las bolsas con sus datos (saved), PLAYER_LOGIN (el núcleo elige el perfil
-- del personaje y avisa READY, que es cuando las bolsas se ponen en marcha) y el resto de la entrada al mundo.
function World:Login(saved, arsilus)
  SavedData.Login(self.environment, {
    arsilus = arsilus,
    modules = { { folder = "Arsilus_Bags", variables = { ArsilusBagsDB = saved or false } } },
  })
end

function World:LastMenu()
  return self.menus[#self.menus]
end

return BagsWorld
