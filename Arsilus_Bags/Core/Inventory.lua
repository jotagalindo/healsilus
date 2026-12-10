-- Lee las bolsas y el banco del personaje (un objeto por hueco ocupado, con lo necesario para
-- clasificarlo, ordenarlo y pintarlo), reparte los objetos en apartados y rehace los objetos guardados
-- de otros personajes a partir de su enlace.
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- Números de objeto leídos sin todo lo que el cliente sabe de ellos (calidad, icono o clase): solo por estos sirve
-- su GET_ITEM_INFO_RECEIVED, que llega por cada objeto que el cliente termina de cargar (en la subasta, cientos).
Inventory.waiting = {}

local function NoteWaiting(item)
  if item.itemID and (item.quality == nil or item.icon == nil or item.classID == nil) then
    Inventory.waiting[item.itemID] = true
  end
  return item
end

-- Lo último que se supo de cada hueco ("bolsa:hueco"): el objeto (itemID) con su calidad, su icono y su marca de
-- misión. Con la subasta abierta, al pasar el ratón por las bolsas, una lectura puede llegar sin calidad ni datos
-- de misión (el cliente acaba de cargar cientos de objetos de la subasta): todo salía con el borde gris, sin la
-- marca y en otro orden hasta la siguiente lectura buena. Mientras el hueco tenga el mismo objeto, lo que falte
-- se toma de aquí (la calidad y la misión de un objeto no cambian por releerlo): ni el borde ni el orden cambian.
Inventory.known = {}

-- Guarda lo que se sabe de un objeto leído entero, o completa con lo último sabido uno leído sin calidad.
-- Marca el objeto para /ars diag: unknownQuality (llegó sin calidad), secretQuality (llegó como secreto) y
-- filled (se completó con lo último sabido).
local function Remember(item, secretQuality)
  if item.itemID == nil then
    return item
  end
  local key = item.bag .. ":" .. item.slot
  if item.quality ~= nil then
    -- En su sitio: una lectura completa pasa por aquí con cada objeto.
    local known = Inventory.known[key]
    if known then
      known.itemID, known.quality, known.icon, known.questMark = item.itemID, item.quality, item.icon, item.questMark
    else
      Inventory.known[key] = { itemID = item.itemID, quality = item.quality, icon = item.icon, questMark = item.questMark }
    end
    return item
  end
  item.unknownQuality = true
  item.secretQuality = secretQuality or nil
  local known = Inventory.known[key]
  if known and known.itemID == item.itemID then
    item.quality = known.quality
    item.icon = item.icon or known.icon
    item.questMark = known.questMark
    item.filled = true
  end
  return item
end

-- itemID: el de GET_ITEM_INFO_RECEIVED. true (y lo deja de esperar) si se esperaba ese objeto; un secreto no se
-- puede buscar.
function Inventory.Received(itemID)
  if ns.IsSecret(itemID) or not Inventory.waiting[itemID] then
    return false
  end
  Inventory.waiting[itemID] = nil
  return true
end

-- Tipo de bolsa: 0 normal; cualquier otro (carcaj, bolsa de almas, de hierbas...) no admite de todo.
local NORMAL_BAG = 0

local function EquippedBagCount()
  return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

-- Bolsas equipadas (sin la mochila): las que se pueden cambiar.
function Inventory.EquippedBagIDs()
  local ids = {}
  for bag = (BACKPACK_CONTAINER or 0) + 1, EquippedBagCount() do
    ids[#ids + 1] = bag
  end
  return ids
end

-- El llavero de Forever (KEYRING_CONTAINER, Enum.BagIndex.Keyring), como las bolsas de Blizzard
-- (Mainline/ContainerFrame.lua): si el juego lo enseña (C_ActionBar.ShouldShowKeyring) y el personaje lo tiene
-- (HasKey, como Bagnon). Su tamaño es GetKeyRingSize, no C_Container.GetContainerNumSlots.
function Inventory.HasKeyring()
  if KEYRING_CONTAINER == nil or GetKeyRingSize == nil then
    return false
  end
  if C_ActionBar and C_ActionBar.ShouldShowKeyring and not C_ActionBar.ShouldShowKeyring() then
    return false
  end
  return HasKey == nil or HasKey() == true
end

-- Se lee el llavero con las bolsas: con la opción "Ver el llavero" y si el personaje lo tiene.
function Inventory.ShowsKeyring()
  return ns.db ~= nil and ns.db.settings.showKeyring == true and Inventory.HasKeyring()
end

function Inventory.IsKeyring(bag)
  return KEYRING_CONTAINER ~= nil and bag == KEYRING_CONTAINER
end

-- Huecos de una bolsa (0 si no hay).
function Inventory.NumSlots(bag)
  if Inventory.IsKeyring(bag) then
    return GetKeyRingSize() or 0
  end
  return C_Container.GetContainerNumSlots(bag) or 0
end

-- Mochila (0), bolsas equipadas y, al final, el llavero si se ve (ShowsKeyring).
function Inventory.BagIDs()
  local ids = { BACKPACK_CONTAINER or 0 }
  for _, bag in ipairs(Inventory.EquippedBagIDs()) do
    ids[#ids + 1] = bag
  end
  if Inventory.ShowsKeyring() then
    ids[#ids + 1] = KEYRING_CONTAINER
  end
  return ids
end

-- Como Bagnon en Forever: el hueco principal del banco si el cliente lo tiene y, justo después de las
-- bolsas equipadas, las bolsas o pestañas del banco (las que no tienes miden 0 huecos).
function Inventory.BankIDs()
  local ids = {}
  if BANK_CONTAINER then
    ids[#ids + 1] = BANK_CONTAINER
  end
  local slots = NUM_BANKBAGSLOTS
  if not slots and Constants and Constants.InventoryConstants then
    slots = Constants.InventoryConstants.NumCharacterBankSlots
  end
  local first = EquippedBagCount() + 1
  for bag = first, first + (slots or 0) - 1 do
    ids[#ids + 1] = bag
  end
  return ids
end

-- Un secreto no se puede comparar ni guardar: cuenta como desconocido.
local function Readable(value)
  if ns.IsSecret(value) then
    return nil
  end
  return value
end

-- Marca de misión de un hueco, como las bolsas de Blizzard (ContainerFrameItemButtonMixin:UpdateQuestItem):
-- "bang" si el objeto empieza una misión que aún no tienes, "border" si es de misión, nil si no lo es. En
-- Forever C_Container.GetContainerItemQuestInfo siempre da { isQuestItem, questID, isActive }. Un secreto no
-- se puede comparar: sin marca.
function Inventory.QuestMark(bag, slot)
  local info = C_Container.GetContainerItemQuestInfo(bag, slot)
  local IsSecret = ns.IsSecret
  if IsSecret(info.questID) or IsSecret(info.isActive) or IsSecret(info.isQuestItem) then
    return nil
  end
  if info.questID and not info.isActive then
    return "bang"
  end
  if info.questID or info.isQuestItem then
    return "border"
  end
  return nil
end

-- Cambia la marca de misión de un objeto ya leído (cambió el diario de misiones) y la de lo último sabido de su hueco,
-- para que una lectura sin datos no vuelva a poner la vieja.
function Inventory.SetQuestMark(item, mark)
  item.questMark = mark
  local known = item.itemID and Inventory.known[item.bag .. ":" .. item.slot]
  if known and known.itemID == item.itemID then
    known.questMark = mark
  end
end

-- nil si el hueco está vacío. questMark: la de QuestMark. noValue: el mercader no lo compra.
function Inventory.ReadSlot(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  if not info then
    return nil
  end
  local itemID = Readable(info.itemID)
  local classID = nil
  if itemID then
    classID = select(6, C_Item.GetItemInfoInstant(itemID))
  end
  return NoteWaiting(Remember({
    bag = bag, slot = slot, itemID = itemID, link = Readable(info.hyperlink),
    count = Readable(info.stackCount) or 1, quality = Readable(info.quality), icon = Readable(info.iconFileID),
    classID = Readable(classID), locked = Readable(info.isLocked) == true,
    readable = Readable(info.isReadable) == true, noValue = Readable(info.hasNoValue) == true,
    questMark = Inventory.QuestMark(bag, slot),
  }, ns.IsSecret(info.quality)))
end

-- Recuento de una lectura para /ars diag: objetos, cuántos llegaron sin calidad (y cuántos de ellos como
-- secreto), cuántos se completaron con lo último sabido y cuántos llevan marca de misión.
function Inventory.Stats(items)
  local stats = { items = #items, unknownQuality = 0, secretQuality = 0, filled = 0, questMarks = 0 }
  for _, item in ipairs(items) do
    if item.unknownQuality then
      stats.unknownQuality = stats.unknownQuality + 1
    end
    if item.secretQuality then
      stats.secretQuality = stats.secretQuality + 1
    end
    if item.filled then
      stats.filled = stats.filled + 1
    end
    if item.questMark then
      stats.questMarks = stats.questMarks + 1
    end
  end
  return stats
end

-- items: objetos de los huecos ocupados. total, freeCount y firstFree son solo de las bolsas normales, como el
-- contador de huecos libres de Blizzard (CalculateTotalNumberOfFreeBagSlots, que solo suma las de tipo 0):
-- firstFree es su primer hueco libre, nil si están llenas. special: las bolsas de profesión (hierbas,
-- encantamiento, carcaj...), donde solo cabe lo suyo, en el orden de bagIDs:
-- { { bag, family, total, freeCount, firstFree } }. El llavero solo aporta sus llaves: sus huecos no cuentan.
-- Una bolsa cuyo tipo llega secreto cuenta como normal.
function Inventory.Read(bagIDs)
  local result = { items = {}, total = 0, freeCount = 0, firstFree = nil, special = {} }
  for _, bag in ipairs(bagIDs) do
    local slots = Inventory.NumSlots(bag)
    local keyring = Inventory.IsKeyring(bag)
    local counts = result
    if slots > 0 and not keyring then
      local _, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
      local family = Readable(bagFamily) or NORMAL_BAG
      if family ~= NORMAL_BAG then
        counts = { bag = bag, family = family, total = 0, freeCount = 0, firstFree = nil }
        result.special[#result.special + 1] = counts
      end
    end
    for slot = 1, slots do
      local item = Inventory.ReadSlot(bag, slot)
      if item then
        result.items[#result.items + 1] = item
      end
      if not keyring then
        counts.total = counts.total + 1
        if not item then
          counts.freeCount = counts.freeCount + 1
          counts.firstFree = counts.firstFree or { bag = bag, slot = slot }
        end
      end
    end
  end
  return result
end

-- Tipos de bolsa de profesión (el segundo valor de C_Container.GetContainerNumFreeSlots), un bit cada uno, como
-- Enum.BagFamily del cliente. El 256 es el del llavero, que nunca llega aquí.
Inventory.FAMILIES = {
  { flag = 1, key = "quiver" }, { flag = 2, key = "ammo" }, { flag = 4, key = "soul" },
  { flag = 8, key = "leatherworking" }, { flag = 16, key = "inscription" }, { flag = 32, key = "herb" },
  { flag = 64, key = "enchanting" }, { flag = 128, key = "engineering" }, { flag = 512, key = "gem" },
  { flag = 1024, key = "mining" },
}

-- Clave del tipo de una bolsa de profesión: la de su primer bit conocido, o "profession" si no se conoce ninguno.
function Inventory.FamilyKey(family)
  for _, entry in ipairs(Inventory.FAMILIES) do
    if math.floor(family / entry.flag) % 2 == 1 then
      return entry.key
    end
  end
  return "profession"
end

-- De más a menos calidad y luego por número de objeto: un orden que no cambia cuando el cliente
-- termina de cargar los nombres. Montones del mismo objeto, en el orden de sus huecos: vender parte de uno en
-- la subasta, partirlo o gastarlo no los cambia de sitio.
local function Compare(left, right)
  local leftQuality, rightQuality = left.quality or -1, right.quality or -1
  if leftQuality ~= rightQuality then
    return leftQuality > rightQuality
  end
  local leftID, rightID = left.itemID or 0, right.itemID or 0
  if leftID ~= rightID then
    return leftID < rightID
  end
  if left.bag ~= right.bag then
    return left.bag < right.bag
  end
  return left.slot < right.slot
end

-- Apartados con objetos, en el orden de Categories.ORDER: { { key = "equipment", items = {...} } }.
-- Anota en cada objeto su apartado (item.category).
function Inventory.Sections(items, overrides)
  local byCategory = {}
  for _, item in ipairs(items) do
    local category = ns.Categories.For(item.itemID, item.classID, item.quality, overrides)
    item.category = category
    local list = byCategory[category]
    if not list then
      list = {}
      byCategory[category] = list
    end
    list[#list + 1] = item
  end
  local sections = {}
  for _, category in ipairs(ns.Categories.ORDER) do
    local list = byCategory[category]
    if list then
      table.sort(list, Compare)
      sections[#sections + 1] = { key = category, items = list }
    end
  end
  return sections
end

-- Objetos guardados ({ link, count }) de otro personaje o de tu banco lejos del banquero. No tienen
-- bolsa: slot es su puesto en la lista. Del enlace no se sabe si la misión ya la tienes (eso necesita el
-- hueco): los objetos de clase "Misión" llevan el reborde (questMark "border") y nunca la exclamación.
function Inventory.FromSaved(entries)
  local items = {}
  for position, entry in ipairs(entries) do
    local itemID, _, _, _, icon, classID = C_Item.GetItemInfoInstant(entry.link)
    local quality = nil
    if C_Item.GetItemQualityByID then
      quality = C_Item.GetItemQualityByID(entry.link)
    end
    items[#items + 1] = NoteWaiting({
      slot = position, itemID = itemID, link = entry.link, count = entry.count, quality = quality, icon = icon,
      classID = classID, locked = false, questMark = classID == ns.Categories.QUEST_CLASS and "border" or nil,
    })
  end
  return items
end
