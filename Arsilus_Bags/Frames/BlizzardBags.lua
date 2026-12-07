-- Sustituye las bolsas y el banco de Blizzard (opción replaceBlizzard, activada de serie).
-- Las ventanas de bolsa de Blizzard siguen funcionando, pero dentro de un marco oculto: la B, el botón
-- de la mochila y "abrir todas las bolsas" las abren y cierran como siempre y la ventana del módulo copia
-- su estado (hooksecurefunc: no se reemplaza ninguna función). Cerrar la nuestra cierra las suyas.
-- La ventana de banco de Blizzard se esconde en un marco diminuto, abierta y sin su OnHide: cerrarla
-- terminaría la visita al banco. Todo vuelve a su sitio si se apaga la opción o el módulo. Mover marcos de
-- Blizzard espera a salir de combate.
local _, ns = ...

local BlizzardBags = { installed = false, originalParents = {} }
ns.BlizzardBags = BlizzardBags

BlizzardBags.HOOKED_FUNCTIONS = {
  "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack", "ToggleBackpack", "OpenBag",
  "CloseBag", "ToggleBag",
}
BlizzardBags.DEFAULT_CONTAINER_FRAMES = 13
BlizzardBags.BANK_SCALE = 0.001

-- Se sustituyen las de Blizzard con la opción activada y las bolsas encendidas (enabled) en este personaje.
function BlizzardBags.IsReplacing(enabled)
  return ns.db ~= nil and ns.db.settings.replaceBlizzard == true and enabled == true
end

-- La ventana de bolsas combinadas (si el cliente la tiene) y las de cada bolsa.
function BlizzardBags.ContainerFrames()
  local frames = {}
  if ContainerFrameCombinedBags then
    frames[#frames + 1] = ContainerFrameCombinedBags
  end
  for index = 1, NUM_CONTAINER_FRAMES or BlizzardBags.DEFAULT_CONTAINER_FRAMES do
    local frame = _G["ContainerFrame" .. index]
    if frame then
      frames[#frames + 1] = frame
    end
  end
  return frames
end

function BlizzardBags.AnyOpen()
  for _, frame in ipairs(BlizzardBags.ContainerFrames()) do
    if frame:IsShown() then
      return true
    end
  end
  return false
end

-- bagsWindow: la ventana de bolsas del módulo. Una sola vez, al entrar.
function BlizzardBags:Initialize(bagsWindow)
  self.bagsWindow = bagsWindow
  self.hiddenParent = CreateFrame("Frame", nil, UIParent)
  self.hiddenParent:Hide()
  self.bankParent = CreateFrame("Frame", nil, UIParent)
  self.bankParent:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
  self.bankParent:SetSize(1, 1)
  self.bankParent:SetScale(BlizzardBags.BANK_SCALE)
  self.bankParent:SetAlpha(0)
  for _, name in ipairs(BlizzardBags.HOOKED_FUNCTIONS) do
    if type(_G[name]) == "function" then
      hooksecurefunc(name, function()
        ns.Protect("Bags:BlizzardBags:" .. name, BlizzardBags.Sync, BlizzardBags)
      end)
    end
  end
  if BankFrame then
    self.bankOnHide = BankFrame:GetScript("OnHide")
  end
  self:Apply()
end

-- Pone o quita la sustitución según la opción y el estado del interruptor que se da (enabled), ya: solo fuera de
-- combate (el interruptor la llama desde su propia espera de combate, Bags:ApplyEnabled).
function BlizzardBags:ApplyNow(enabled)
  self:SetInstalled(BlizzardBags.IsReplacing(enabled))
end

-- Lo mismo al cambiar la opción, con el interruptor guardado; en combate, al salir (con el de ese momento).
function BlizzardBags:Apply()
  ns.CombatQueue:Run("bags:blizzard", function()
    BlizzardBags:ApplyNow(ns.IsEnabled())
  end)
end

-- parent nil: el marco vuelve al padre que tenía antes.
function BlizzardBags:Reparent(frame, parent)
  if parent then
    if self.originalParents[frame] == nil then
      self.originalParents[frame] = frame:GetParent() or UIParent
    end
    frame:SetParent(parent)
  elseif self.originalParents[frame] then
    frame:SetParent(self.originalParents[frame])
    self.originalParents[frame] = nil
  end
end

-- El OnHide del banco de Blizzard solo se escribe al cambiar de estado: sin haber sustituido nada (arranque con
-- la opción o el módulo apagados), no se toca ningún script de un marco de Blizzard.
function BlizzardBags:SetInstalled(installed)
  local wasInstalled = self.installed
  for _, frame in ipairs(BlizzardBags.ContainerFrames()) do
    self:Reparent(frame, installed and self.hiddenParent or nil)
  end
  if BankFrame then
    self:Reparent(BankFrame, installed and self.bankParent or nil)
    if installed and not wasInstalled then
      BankFrame:SetScript("OnHide", nil)
    elseif wasInstalled and not installed then
      BankFrame:SetScript("OnHide", self.bankOnHide)
    end
  end
  self.installed = installed
  self:Sync()
end

-- Nuestra ventana abierta si alguna de Blizzard lo está.
function BlizzardBags:Sync()
  if self.installed and self.bagsWindow then
    self.bagsWindow:SetOpen(BlizzardBags.AnyOpen())
  end
end

-- La nuestra se cerró (X o Esc): se cierran las de Blizzard para que la B siga en sincronía.
function BlizzardBags:OwnWindowClosed()
  if self.installed and BlizzardBags.AnyOpen() then
    CloseAllBags()
  end
end
