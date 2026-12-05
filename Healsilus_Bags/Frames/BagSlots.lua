-- Fila de huecos de bolsa en el pie de una ventana, como Bagnon y la barra de bolsas de Blizzard: icono,
-- número de casillas y tooltip de cada uno. Soltar una bolsa encima (o hacer clic con ella en el cursor)
-- la pone en ese hueco y cambia la que hubiera; arrastrar una la coge para quitarla o moverla; Mayús +
-- clic la enlaza en el chat. Al pasar el ratón por una, sus objetos se quedan encendidos y los demás se
-- apagan (onFocus). En combate no se cogen ni se ponen bolsas. Solo se ven con lo de ahora, no con lo
-- guardado de otro personaje.
-- Qué huecos hay y cómo se leen y cambian lo dice su fuente: BagSlots.EQUIPPED (bolsas equipadas, aquí)
-- o la del banco (BankSlots). Las bolsas equipadas usan las funciones del cliente como
-- Blizzard_MainMenuBarBagButtons en Forever: PutItemInBag, PickupBagFromSlot y SetInventoryItem con el
-- hueco de inventario de la bolsa (C_Container.ContainerIDToInventoryID).
local _, ns = ...
local L = ns.L

local BagSlots = {}
ns.BagSlots = BagSlots

BagSlots.SIZE = 24
BagSlots.SPACING = 3
BagSlots.BOTTOM = 5
BagSlots.EMPTY_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
-- Candado de los huecos sin comprar (el del banco de Blizzard).
BagSlots.LOCK_ATLAS = "bankslot-icon-lock"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SLOT_BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }
local ICON_CROP = 0.08

local function Theme()
  return ns.Core.Widgets.THEME
end

-- Bolsas que se pueden cambiar: las equipadas; la mochila no.
function BagSlots.BagIDs()
  local ids = {}
  for _, bag in ipairs(ns.Inventory.BagIDs()) do
    if bag ~= (BACKPACK_CONTAINER or 0) then
      ids[#ids + 1] = bag
    end
  end
  return ids
end

-- Borde de color con el ratón encima o si el hueco se puede comprar.
local function Paint(button)
  local control, border = Theme().control, Theme().border
  local edge = (button.healsilusHovered or button.healsilusBuyable) and Theme().accent or border
  button:SetBackdropColor(control[1], control[2], control[3], control[4])
  button:SetBackdropBorderColor(edge[1], edge[2], edge[3])
end

-- texture: icono de la bolsa (nil: el del hueco vacío). grey: cogida o sin comprar. size: casillas (0: nada).
function BagSlots.Paint(button, texture, grey, size)
  button.icon:SetTexture(texture or BagSlots.EMPTY_ICON)
  button.icon:SetDesaturated(grey == true)
  button.Count:SetText(size > 0 and tostring(size) or "")
  Paint(button)
end

-- Tooltip de un hueco comprado: lo que hace showBag (true si había bolsa que enseñar) o "hueco vacío",
-- y la ayuda para cambiarla.
function BagSlots.BagTooltip(button, showBag)
  local shown = button.healsilusEquipped and showBag()
  if not shown then
    GameTooltip:SetText(L.BAG_SLOT_EMPTY, 1, 1, 1)
  end
  GameTooltip:AddLine(L.BAG_SLOT_HINT, 0.8, 0.8, 0.8, true)
end

-- Fuente de las bolsas equipadas. Cada fuente tiene IDs() (lo que va en cada hueco), Setup(botón, id),
-- Update(botón, contexto), Link, Put (devuelve true si había algo en el cursor), Pickup y Tooltip; y, si
-- quiere, Prepare() (el contexto de cada Update), Arrange(fila) y Release(fila).
local Equipped = {}
BagSlots.EQUIPPED = Equipped

Equipped.IDs = BagSlots.BagIDs

function Equipped.Setup(button, bag)
  button.healsilusBag = bag
  button.healsilusInventorySlot = C_Container.ContainerIDToInventoryID(bag)
end

-- Icono (o el del hueco vacío), casillas de la bolsa y gris mientras está cogida.
function Equipped.Update(button)
  local slot = button.healsilusInventorySlot
  local texture = GetInventoryItemTexture("player", slot)
  button.healsilusEquipped = texture ~= nil
  button.healsilusFocus = button.healsilusBag
  local size = 0
  if texture then
    size = C_Container.GetContainerNumSlots(button.healsilusBag) or 0
  end
  BagSlots.Paint(button, texture, IsInventoryItemLocked(slot) == true, size)
end

function Equipped.Link(button)
  return button.healsilusEquipped and GetInventoryItemLink("player", button.healsilusInventorySlot) or nil
end

function Equipped.Put(button)
  if InCombatLockdown() or not CursorHasItem() then
    return false
  end
  PutItemInBag(button.healsilusInventorySlot)
  return true
end

function Equipped.Pickup(button)
  if InCombatLockdown() or not button.healsilusEquipped then
    return
  end
  PickupBagFromSlot(button.healsilusInventorySlot)
end

function Equipped.Tooltip(button)
  BagSlots.BagTooltip(button, function()
    return GameTooltip:SetInventoryItem("player", button.healsilusInventorySlot)
  end)
end

-- Pone la bolsa del cursor en ese hueco. Devuelve true si había algo en el cursor.
function BagSlots.Put(button)
  return button.healsilusSource.Put(button)
end

-- Coge la bolsa de ese hueco (para quitarla o moverla a otro).
function BagSlots.Pickup(button)
  button.healsilusSource.Pickup(button)
end

function BagSlots.OnClick(button)
  local link = button.healsilusSource.Link(button)
  if link and IsModifiedClick("CHATLINK") then
    HandleModifiedItemClick(link)
    return
  end
  BagSlots.Put(button)
end

function BagSlots.ShowTooltip(button)
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  button.healsilusSource.Tooltip(button)
  GameTooltip:Show()
end

local function CreateSlot(row, parent)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(BagSlots.SIZE, BagSlots.SIZE)
  button:SetBackdrop(SLOT_BACKDROP)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  button.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  button.lock = button:CreateTexture(nil, "OVERLAY")
  button.lock:SetAllPoints(button.icon)
  button.lock:SetAtlas(BagSlots.LOCK_ATLAS)
  button.lock:Hide()
  button.healsilusSource = row.source
  button:RegisterForClicks("LeftButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", BagSlots.OnClick)
  button:SetScript("OnReceiveDrag", BagSlots.Put)
  button:SetScript("OnDragStart", BagSlots.Pickup)
  button:SetScript("OnEnter", function(self)
    self.healsilusHovered = true
    Paint(self)
    BagSlots.ShowTooltip(self)
    if row.onFocus then
      row.onFocus(self.healsilusFocus)
    end
  end)
  button:SetScript("OnLeave", function(self)
    self.healsilusHovered = false
    Paint(self)
    GameTooltip:Hide()
    if row.onFocus then
      row.onFocus(nil)
    end
  end)
  Paint(button)
  return button
end

local Row = {}
Row.__index = Row

-- parent: la ventana. left: margen izquierdo. onFocus(bolsa o nil) al entrar y salir el ratón.
-- source: BagSlots.EQUIPPED si no se dice otra.
function BagSlots.New(parent, left, onFocus, source)
  local row = setmetatable({
    buttons = {}, count = 0, parent = parent, left = left, onFocus = onFocus, source = source or Equipped,
    shown = true,
  }, Row)
  row:Rebuild()
  return row
end

-- Un botón por cada id de la fuente (los que sobran se esconden). Los huecos pueden cambiar: los del
-- banco solo se conocen del todo al hablar con el banquero.
function Row:Rebuild()
  local ids = self.source.IDs()
  for position, id in ipairs(ids) do
    local button = self.buttons[position]
    if not button then
      button = CreateSlot(self, self.parent)
      button:SetPoint("BOTTOMLEFT", self.parent, "BOTTOMLEFT",
        self.left + (position - 1) * (BagSlots.SIZE + BagSlots.SPACING), BagSlots.BOTTOM)
      self.buttons[position] = button
    end
    self.source.Setup(button, id)
  end
  self.count = #ids
  for position = self.count + 1, #self.buttons do
    self.buttons[position]:Hide()
  end
end

-- Ancho de la fila (0 sin huecos).
function Row:Width()
  if self.count == 0 then
    return 0
  end
  return self.count * BagSlots.SIZE + (self.count - 1) * BagSlots.SPACING
end

function Row:Update()
  self:Rebuild()
  local context = self.source.Prepare and self.source.Prepare() or nil
  for position = 1, self.count do
    local button = self.buttons[position]
    button:SetShown(self.shown)
    self.source.Update(button, context)
  end
  self:Arrange()
end

function Row:SetShown(shown)
  self.shown = shown
  for position, button in ipairs(self.buttons) do
    button:SetShown(shown and position <= self.count)
  end
  self:Arrange()
end

-- Lo que la fuente tenga que colocar encima de sus huecos (el botón de comprar del banco).
function Row:Arrange()
  if self.source.Arrange then
    self.source.Arrange(self)
  end
end

-- Lo quita antes de cerrar la ventana o de entrar en combate.
function Row:Release()
  if self.source.Release then
    self.source.Release(self)
  end
end
