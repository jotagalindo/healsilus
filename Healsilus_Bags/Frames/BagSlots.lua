-- Bolsas equipadas en el pie de la ventana de bolsas, como Bagnon y la barra de bolsas de Blizzard:
-- icono, número de casillas y tooltip de cada una. Soltar una bolsa encima (o hacer clic con ella en el
-- cursor) la pone en ese hueco y cambia la que hubiera; arrastrar una la coge para quitarla o moverla;
-- Mayús + clic la enlaza en el chat. Al pasar el ratón por una, sus objetos se quedan encendidos y los
-- demás se apagan (onFocus). En combate no se cogen ni se ponen bolsas. Solo se ven con tus bolsas de
-- ahora, no con las guardadas de otro personaje. Funciones del cliente como las usa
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

local function Paint(button)
  local control, border = Theme().control, Theme().border
  local edge = button.healsilusHovered and Theme().accent or border
  button:SetBackdropColor(control[1], control[2], control[3], control[4])
  button:SetBackdropBorderColor(edge[1], edge[2], edge[3])
end

-- Pone la bolsa del cursor en ese hueco. Devuelve true si había algo en el cursor.
function BagSlots.Put(button)
  if InCombatLockdown() or not CursorHasItem() then
    return false
  end
  PutItemInBag(button.healsilusInventorySlot)
  return true
end

-- Coge la bolsa de ese hueco (para quitarla o moverla a otro).
function BagSlots.Pickup(button)
  if InCombatLockdown() or not button.healsilusEquipped then
    return
  end
  PickupBagFromSlot(button.healsilusInventorySlot)
end

function BagSlots.OnClick(button)
  local link = button.healsilusEquipped and GetInventoryItemLink("player", button.healsilusInventorySlot)
  if link and IsModifiedClick("CHATLINK") then
    HandleModifiedItemClick(link)
    return
  end
  BagSlots.Put(button)
end

function BagSlots.ShowTooltip(button)
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  local shown = button.healsilusEquipped and GameTooltip:SetInventoryItem("player", button.healsilusInventorySlot)
  if not shown then
    GameTooltip:SetText(L.BAG_SLOT_EMPTY, 1, 1, 1)
  end
  GameTooltip:AddLine(L.BAG_SLOT_HINT, 0.8, 0.8, 0.8, true)
  GameTooltip:Show()
end

-- Icono (o el del hueco vacío), casillas de la bolsa y gris mientras está cogida.
function BagSlots.Update(button)
  local slot = button.healsilusInventorySlot
  local texture = GetInventoryItemTexture("player", slot)
  button.healsilusEquipped = texture ~= nil
  button.icon:SetTexture(texture or BagSlots.EMPTY_ICON)
  button.icon:SetDesaturated(IsInventoryItemLocked(slot) == true)
  local size = 0
  if texture then
    size = C_Container.GetContainerNumSlots(button.healsilusBag) or 0
  end
  button.Count:SetText(size > 0 and tostring(size) or "")
end

local function CreateSlot(row, parent, bag)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(BagSlots.SIZE, BagSlots.SIZE)
  button:SetBackdrop(SLOT_BACKDROP)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  button.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  button.healsilusBag = bag
  button.healsilusInventorySlot = C_Container.ContainerIDToInventoryID(bag)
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
      row.onFocus(self.healsilusBag)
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
function BagSlots.New(parent, left, onFocus)
  local row = setmetatable({ buttons = {}, onFocus = onFocus, shown = true }, Row)
  for position, bag in ipairs(BagSlots.BagIDs()) do
    local button = CreateSlot(row, parent, bag)
    button:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", left + (position - 1) * (BagSlots.SIZE + BagSlots.SPACING),
      BagSlots.BOTTOM)
    row.buttons[position] = button
  end
  return row
end

-- Ancho de la fila (0 sin bolsas).
function Row:Width()
  local count = #self.buttons
  if count == 0 then
    return 0
  end
  return count * BagSlots.SIZE + (count - 1) * BagSlots.SPACING
end

function Row:Update()
  for _, button in ipairs(self.buttons) do
    BagSlots.Update(button)
  end
end

function Row:SetShown(shown)
  self.shown = shown
  for _, button in ipairs(self.buttons) do
    button:SetShown(shown)
  end
end
