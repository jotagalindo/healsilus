-- Botón del minimapa: clic izquierdo abre la configuración, clic derecho abre un menú con el interruptor de cada
-- módulo y arrastrándolo se mueve alrededor del minimapa. Si todos los módulos están apagados, el icono sale en
-- gris. También responde al desplegable de addons del minimapa (AddonCompartmentFunc en el TOC).
local _, ns = ...
local L = ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local ICON = ns.MEDIA_PATH .. "Logo"
local EDGE_OFFSET = 10
local SQUARE_FACTOR = math.sqrt(2)
local ON_COLOR, OFF_COLOR = { 0.2, 1, 0.2 }, { 1, 0.3, 0.3 }

-- Posición y si está oculto: de toda la cuenta (ArsilusDB.global.core.minimap).
local function Settings()
  return ns.Database.db.global.core.minimap
end

-- Posición del centro del botón respecto al centro del minimapa para un ángulo en grados.
-- En un minimapa cuadrado el botón se empuja hacia las esquinas sin salirse del borde.
function MinimapButton.Offset(angle, radius, square)
  local radians = math.rad(angle)
  local x, y = math.cos(radians) * radius, math.sin(radians) * radius
  if square then
    x = math.max(-radius, math.min(radius, x * SQUARE_FACTOR))
    y = math.max(-radius, math.min(radius, y * SQUARE_FACTOR))
  end
  return x, y
end

function MinimapButton.AngleFromOffset(x, y)
  local angle = math.deg(math.atan2(y, x))
  if angle < 0 then
    angle = angle + 360
  end
  return angle
end

-- Menú con una casilla por módulo, abierto sobre owner (el botón del minimapa o el del desplegable de addons).
function MinimapButton.OpenModulesMenu(owner)
  local keys = ns.Modules.KeyList()
  if #keys == 0 then
    ns.Print(L.MODULES_NONE)
    return
  end
  ns.Widgets.OpenMenu(owner, function(root)
    for _, key in ipairs(keys) do
      root:CreateCheckbox(ns.Modules.Label(key), function()
        return ns.Modules.IsEnabled(key)
      end, function()
        ns.Modules.Toggle(key)
      end)
    end
  end)
end

function MinimapButton.OnClick(mouseButton, owner)
  if mouseButton == "RightButton" then
    MinimapButton.OpenModulesMenu(owner)
  else
    ns.Config:Toggle()
  end
end

-- ¿Funciona el módulo ahora? Encendido, con su apartado de los perfiles preparado en esta sesión (Bolsas no tiene:
-- por eso Database.failed y no Database.IsReady) y con su último cambio aplicado. Lo mismo que /ars diag señala.
local function IsRunning(key)
  return ns.Modules.IsEnabled(key) and not ns.Database.failed[key] and not ns.Modules.notApplied[key]
end

-- Una línea por módulo, la misma de /ars diag (Diagnostics.ModuleLine): verde si funciona y roja si no.
function MinimapButton.ShowTooltip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:SetText("Arsilus")
  for _, key in ipairs(ns.Modules.KeyList()) do
    GameTooltip:AddLine(ns.Diagnostics.ModuleLine(key), unpack(IsRunning(key) and ON_COLOR or OFF_COLOR))
  end
  GameTooltip:AddLine(L.MINIMAP_TOOLTIP_LEFT, 1, 1, 1)
  GameTooltip:AddLine(L.MINIMAP_TOOLTIP_RIGHT, 1, 1, 1)
  GameTooltip:AddLine(L.MINIMAP_TOOLTIP_DRAG, 1, 1, 1)
  GameTooltip:Show()
end

local function IsSquareMinimap()
  return GetMinimapShape ~= nil and GetMinimapShape() == "SQUARE"
end

function MinimapButton:UpdatePosition()
  local radius = Minimap:GetWidth() / 2 + EDGE_OFFSET
  local x, y = MinimapButton.Offset(Settings().angle, radius, IsSquareMinimap())
  self.button:ClearAllPoints()
  self.button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function FollowCursor()
  local centerX, centerY = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local cursorX, cursorY = GetCursorPosition()
  Settings().angle = MinimapButton.AngleFromOffset(cursorX / scale - centerX, cursorY / scale - centerY)
  MinimapButton:UpdatePosition()
end

-- Medidas clásicas de los botones de minimapa (las mismas que usa LibDBIcon).
function MinimapButton:Create()
  local button = CreateFrame("Button", "ArsilusMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local background = button:CreateTexture(nil, "BACKGROUND")
  background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  background:SetSize(20, 20)
  background:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ICON)
  icon:SetSize(17, 17)
  icon:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -6)
  self.icon = icon
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
  button:SetScript("OnClick", function(self, mouseButton)
    MinimapButton.OnClick(mouseButton, self)
  end)
  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", FollowCursor)
  end)
  button:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)
  button:SetScript("OnEnter", function(self)
    MinimapButton.ShowTooltip(self)
  end)
  button:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  self.button = button
end

function MinimapButton:Refresh()
  self.button:SetShown(not Settings().hide)
  self.icon:SetDesaturated(ns.Modules.AllDisabled())
  self:UpdatePosition()
end

function MinimapButton:IsHidden()
  return Settings().hide
end

function MinimapButton:SetHidden(hidden)
  Settings().hide = hidden
  self:Refresh()
  ns.Print(hidden and L.MINIMAP_HIDDEN or L.MINIMAP_SHOWN)
end

function MinimapButton:Initialize()
  self:Create()
  self:Refresh()
end

ns.Events:Register("MODULE_TOGGLED", function()
  if MinimapButton.button then
    MinimapButton:Refresh()
  end
end)

-- Desplegable de addons del minimapa: el cliente llama a estas funciones globales por su nombre en el TOC, con
-- (nombre del addon, botón del ratón, botón del desplegable).
function Arsilus_OnAddonCompartmentClick(_, mouseButton, menuButton)
  MinimapButton.OnClick(mouseButton, menuButton)
end

function Arsilus_OnAddonCompartmentEnter(_, menuButton)
  MinimapButton.ShowTooltip(menuButton)
end

function Arsilus_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
