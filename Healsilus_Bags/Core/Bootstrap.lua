-- Arranque del módulo de bolsas. ADDON_LOADED: datos guardados. PLAYER_LOGIN: ventanas, sustitución de
-- las bolsas de Blizzard, tooltips, pestaña de opciones, /hs bags y la línea de /hs diag. Guarda lo que
-- lleva el personaje cada vez que cambia (como mucho una vez por fotograma) y su banco mientras habla
-- con el banquero. Tiene su propio marco de eventos y cada manejador va protegido (ns.Protect).
local _, ns = ...
local L = ns.L

local Bags = { windows = {}, started = false, updateScheduled = false }
ns.Bags = Bags
ns.bankOpen = false

-- Eventos tras los que se guarda y se repinta.
Bags.UPDATE_EVENTS = {
  "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
  "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED",
}

local function CloseBankVisit()
  if C_Bank and C_Bank.CloseBankFrame then
    C_Bank.CloseBankFrame()
  elseif CloseBankFrame then
    CloseBankFrame()
  end
end

function Bags.CharacterInfo()
  local _, class = UnitClass("player")
  return { class = class, money = GetMoney() }
end

function Bags:SaveBags()
  local items = ns.Inventory.Read(ns.Inventory.BagIDs()).items
  ns.CharacterStore.Save(ns.db.characters, ns.Core.CharacterKey(), Bags.CharacterInfo(), "bags", items)
end

-- Solo mientras se habla con el banquero (lejos de él, el banco no se puede leer).
function Bags:SaveBank()
  if ns.bankOpen then
    local items = ns.Inventory.Read(ns.Inventory.BankIDs()).items
    ns.CharacterStore.Save(ns.db.characters, ns.Core.CharacterKey(), Bags.CharacterInfo(), "bank", items)
  end
end

function Bags:RefreshAll()
  for _, window in pairs(self.windows) do
    window:Refresh()
  end
end

function Bags:Update()
  self:SaveBags()
  self:SaveBank()
  self:RefreshAll()
end

function Bags:ScheduleUpdate()
  if self.updateScheduled then
    return
  end
  self.updateScheduled = true
  C_Timer.After(0, function()
    Bags.updateScheduled = false
    ns.Protect("Update", Bags.Update, Bags)
  end)
end

function Bags:ToggleBags()
  self.windows.bags:Toggle()
end

-- key: personaje guardado, o nil para el actual.
function Bags:ShowSavedBank(key)
  local bank = self.windows.bank
  bank:ShowCharacter(key)
  bank:Open()
end

function Bags:BankOpened()
  ns.bankOpen = true
  self:SaveBank()
  local bank = self.windows.bank
  if ns.BlizzardBags.IsReplacing() then
    bank:ShowCharacter(nil)
    bank:Open()
  else
    bank:Refresh()
  end
end

-- La visita ya terminó: cerrar la ventana no la vuelve a cerrar (ns.bankOpen ya es false).
function Bags:BankClosed()
  ns.bankOpen = false
  local bank = self.windows.bank
  bank:Close()
  bank:Refresh()
end

-- Cerrar nuestra ventana de banco junto al banquero termina la visita, como la de Blizzard.
function Bags:BankWindowClosed()
  if ns.bankOpen then
    CloseBankVisit()
  end
end

function Bags:SettingChanged(key)
  if key == "replaceBlizzard" then
    ns.BlizzardBags:Apply()
  end
  self:RefreshAll()
end

function Bags:DiagnosticLines()
  if not ns.db then
    return { L.DIAG_NOT_LOADED }
  end
  local characters = 0
  for _ in pairs(ns.db.characters) do
    characters = characters + 1
  end
  local read = ns.Inventory.Read(ns.Inventory.BagIDs())
  local unclassified = 0
  for _, item in ipairs(read.items) do
    if item.classID == nil then
      unclassified = unclassified + 1
    end
  end
  local buttons = self.windows.bags and self.windows.bags.liveCount or 0
  local replacing = ns.BlizzardBags.IsReplacing() and L.YES or L.NO
  return { string.format(L.DIAG_LINE, replacing, characters, unclassified, buttons, read.total) }
end

function Bags:Start()
  if not ns.db then
    ns.Database:Initialize()
  end
  local function RefreshAll()
    Bags:RefreshAll()
  end
  local bags = ns.BagWindow.New("bags", {
    onClosed = function()
      ns.BlizzardBags:OwnWindowClosed()
    end,
    onShowBank = function(key)
      Bags:ShowSavedBank(key)
    end,
    onChanged = RefreshAll,
  })
  local bank = ns.BagWindow.New("bank", {
    onClosed = function()
      Bags:BankWindowClosed()
    end,
    onChanged = RefreshAll,
    anchor = bags.frame,
  })
  self.windows.bags, self.windows.bank = bags, bank
  ns.TooltipCounts:Initialize()
  ns.BlizzardBags:Initialize(bags)
  ns.TabBags.Register(function(key)
    Bags:SettingChanged(key)
  end, function()
    Bags:ToggleBags()
  end)
  ns.Core.Commands.Register("bags", function()
    Bags:ToggleBags()
  end, L.COMMAND_HELP)
  ns.Core.Diagnostics.AddLines(function()
    return Bags:DiagnosticLines()
  end)
  self.started = true
  self:Update()
end

function Bags:OnEvent(event, ...)
  if event == "ADDON_LOADED" then
    local loadedName = ...
    if loadedName == ns.name then
      ns.Database:Initialize()
    end
  elseif event == "PLAYER_LOGIN" then
    self:Start()
  elseif not self.started then
    return
  elseif event == "BANKFRAME_OPENED" then
    self:BankOpened()
  elseif event == "BANKFRAME_CLOSED" then
    self:BankClosed()
  else
    self:ScheduleUpdate()
  end
end

local eventFrame = CreateFrame("Frame")
Bags.eventFrame = eventFrame
local events = { "ADDON_LOADED", "PLAYER_LOGIN", "BANKFRAME_OPENED", "BANKFRAME_CLOSED" }
for _, event in ipairs(Bags.UPDATE_EVENTS) do
  events[#events + 1] = event
end
for _, event in ipairs(events) do
  if ns.Core.IsEventValid(event) then
    eventFrame:RegisterEvent(event)
  end
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
  ns.Protect("Event:" .. event, Bags.OnEvent, Bags, event, ...)
end)
