-- Huecos de bolsa del banco en el pie de la ventana del banco, como el banco de Blizzard en Forever
-- (Blizzard_UIPanels_Game/Camelot/BankFrame.lua). Allí se llaman pestañas: la primera es el banco de
-- serie y cada una de las demás lleva una bolsa y hay que comprarla. Con el banquero:
--   - un hueco comprado se ve y se cambia como las bolsas equipadas (BagSlots): la bolsa está en
--     (Enum.BagIndex.Characterbanktab, pestaña) y sus objetos en la bolsa CharacterBankTab_1 + pestaña - 1;
--     soltar o coger es C_Container.PickupContainerItem con ese sitio, como Blizzard;
--   - el siguiente sin comprar lleva el borde de color: un clic lo compra. Comprar es una acción
--     protegida, así que el clic va al botón de comprar de Blizzard (su banco sigue abierto, escondido)
--     con un botón seguro invisible encima del hueco (SecureActionButtonTemplate, type "click"). Blizzard
--     pide confirmarlo y enseña el precio. Ese botón seguro solo se coloca fuera de combate: se quita
--     justo antes (PLAYER_REGEN_DISABLED) y vuelve al salir, para que la ventana se pueda seguir moviendo
--     y cerrando en combate;
--   - los demás sin comprar llevan el candado.
local _, ns = ...
local L = ns.L

local BankSlots = {}
ns.BankSlots = BankSlots

-- La pestaña 1 es el banco de serie: no lleva bolsa.
BankSlots.FIRST_TAB = 2
BankSlots.OVERLAY_NAME = "HealsilusBankPurchaseButton"

-- Si el cliente tiene el banco por pestañas de Forever.
function BankSlots.Available()
  return C_Bank ~= nil and C_Bank.FetchMaxNumBankTabs ~= nil and C_Bank.FetchPurchasedBankTabData ~= nil
    and Enum ~= nil and Enum.BagIndex ~= nil and Enum.BagIndex.Characterbanktab ~= nil
    and Enum.BagIndex.CharacterBankTab_1 ~= nil and Enum.BankType ~= nil and ItemLocation ~= nil
end

local function BankType()
  return Enum.BankType.Character
end

-- El botón de comprar del banco de Blizzard.
function BankSlots.BlizzardPurchaseButton()
  local panel = BankFrame and BankFrame.BankPanel
  return (panel and panel.PurchaseButton) or BankFramePurchaseButton
end

local Source = {}
BankSlots.SOURCE = Source

function Source.IDs()
  local ids = {}
  local maximum = C_Bank.FetchMaxNumBankTabs(BankType()) or 0
  for tab = BankSlots.FIRST_TAB, maximum do
    ids[#ids + 1] = tab
  end
  return ids
end

function Source.Setup(button, tab)
  button.healsilusTab = tab
  button.healsilusBag = Enum.BagIndex.CharacterBankTab_1 + tab - 1
  button.healsilusLocation = ItemLocation:CreateFromBagAndSlot(Enum.BagIndex.Characterbanktab, tab)
end

-- Pestañas compradas (purchased[pestaña], como Blizzard), la siguiente que se puede comprar y su precio.
function Source.Prepare()
  local bankType = BankType()
  local purchased = C_Bank.FetchPurchasedBankTabData(bankType) or {}
  local context = { purchased = purchased, nextTab = nil, cost = nil }
  if C_Bank.CanPurchaseBankTab and C_Bank.CanPurchaseBankTab(bankType) == true then
    context.nextTab = #purchased + 1
    context.cost = C_Bank.FetchNextPurchasableBankTabData and C_Bank.FetchNextPurchasableBankTabData(bankType)
  end
  return context
end

function Source.Update(button, context)
  local tab = button.healsilusTab
  local purchased = context.purchased[tab] ~= nil
  local location = button.healsilusLocation
  local hasBag = purchased and C_Item.DoesItemExist(location) == true
  button.healsilusEquipped = hasBag
  button.healsilusFocus = purchased and button.healsilusBag or nil
  button.healsilusBuyable = not purchased and tab == context.nextTab
  button.healsilusCost = button.healsilusBuyable and context.cost or nil
  local texture, locked, size = nil, false, 0
  if hasBag then
    texture = C_Item.GetItemIcon(location)
    locked = C_Item.IsLocked(location) == true
    size = C_Container.GetContainerNumSlots(button.healsilusBag) or 0
  end
  button.lock:SetShown(not purchased)
  ns.BagSlots.Paint(button, texture, locked or not purchased, size)
end

function Source.Link(button)
  return button.healsilusEquipped and C_Item.GetItemLink(button.healsilusLocation) or nil
end

function Source.Put(button)
  if InCombatLockdown() or not CursorHasItem() or button.healsilusFocus == nil then
    return false
  end
  C_Container.PickupContainerItem(Enum.BagIndex.Characterbanktab, button.healsilusTab)
  return true
end

function Source.Pickup(button)
  if InCombatLockdown() or not button.healsilusEquipped then
    return
  end
  C_Container.PickupContainerItem(Enum.BagIndex.Characterbanktab, button.healsilusTab)
end

function Source.Tooltip(button)
  if button.healsilusFocus ~= nil then
    ns.BagSlots.BagTooltip(button, function()
      return GameTooltip:SetBagItem(Enum.BagIndex.Characterbanktab, button.healsilusTab)
    end)
  elseif button.healsilusBuyable then
    GameTooltip:SetText(L.BANK_SLOT_BUY, 1, 1, 1)
    local cost = button.healsilusCost
    if cost and cost.tabCost then
      local green = cost.canAfford == false and 0.2 or 1
      GameTooltip:AddLine(string.format(L.BANK_SLOT_COST, ns.BagWindow.MoneyText(cost.tabCost)), 1, green, green)
    end
    local hint = InCombatLockdown() and L.BANK_SLOT_BUY_COMBAT or L.BANK_SLOT_BUY_CLICK
    GameTooltip:AddLine(hint, 0.8, 0.8, 0.8, true)
  else
    GameTooltip:SetText(L.BANK_SLOT_LOCKED, 1, 1, 1)
    GameTooltip:AddLine(L.BANK_SLOT_BUY_FIRST, 0.8, 0.8, 0.8, true)
  end
end

-- El hueco que se puede comprar, si la fila se ve en una ventana abierta.
local function BuyableSlot(row)
  if not row.shown or not row.parent:IsShown() then
    return nil
  end
  for position = 1, row.count do
    local button = row.buttons[position]
    if button.healsilusBuyable then
      return button
    end
  end
  return nil
end

-- Pone el botón seguro encima del hueco que se puede comprar, o lo quita. En combate no se toca (se
-- quitó antes de entrar y se vuelve a poner al salir).
function Source.Arrange(row)
  local overlay = row.purchaseOverlay
  if InCombatLockdown() or not overlay then
    return
  end
  local blizzard = BankSlots.BlizzardPurchaseButton()
  local target = blizzard and BuyableSlot(row)
  overlay:ClearAllPoints()
  if target then
    overlay:SetAttribute("clickbutton", blizzard)
    overlay:SetAllPoints(target)
    overlay.healsilusSlot = target
    overlay:Show()
  else
    overlay.healsilusSlot = nil
    overlay:Hide()
  end
end

function Source.Release(row)
  local overlay = row.purchaseOverlay
  if InCombatLockdown() or not overlay then
    return
  end
  overlay.healsilusSlot = nil
  overlay:Hide()
  overlay:ClearAllPoints()
end

-- Botón seguro invisible: su clic es el del botón de comprar de Blizzard. El ratón encima pinta el
-- hueco de debajo y su tooltip, como si estuviera sobre él.
local function CreatePurchaseOverlay()
  local overlay = CreateFrame("Button", BankSlots.OVERLAY_NAME, UIParent, "SecureActionButtonTemplate")
  overlay:SetFrameStrata("DIALOG")
  overlay:RegisterForClicks("LeftButtonUp")
  overlay:SetAttribute("type", "click")
  overlay:Hide()
  local function Forward(script)
    return function(self)
      local slot = self.healsilusSlot
      local handler = slot and slot:GetScript(script)
      if handler then
        handler(slot)
      end
    end
  end
  overlay:SetScript("OnEnter", Forward("OnEnter"))
  overlay:SetScript("OnLeave", Forward("OnLeave"))
  return overlay
end

-- Fila de huecos del banco (BagSlots.New con esta fuente) o nil si el cliente no tiene estas pestañas.
function BankSlots.New(parent, left, onFocus)
  if not BankSlots.Available() then
    return nil
  end
  local row = ns.BagSlots.New(parent, left, onFocus, Source)
  row.purchaseOverlay = CreatePurchaseOverlay()
  return row
end
