-- Barras de recurso del jugador debajo del marco de jugador de Blizzard: maná, energía e ira, cada una si está
-- marcada, si el personaje tiene ese recurso y, con "solo cuando no es mi recurso de ahora", si no es el de su forma
-- (el maná del druida en gato u oso: Forever no carga AlternatePowerBar y Blizzard no lo enseña). Cada barra se
-- pinta como las del marco de jugador de Forever: su textura de ese recurso, el % en un extremo y el valor en el otro
-- (solo el valor en la energía y la ira, como el texto de estado "ambos" de Blizzard), dentro de un marco dorado como el
-- que rodea su vida y su recurso.
-- Los valores pueden llegar secretos en combate (UnitPower: SecretWhenUnitPowerRestricted): van directos a la barra
-- (SetValue) y al texto (string.format del cliente), sin compararlos. Nada de esto es protegido: se enseña, se
-- esconde y se recoloca también en combate. Con "barras suaves", la barra se desliza hasta el valor nuevo
-- (Enum.StatusBarInterpolation.ExponentialEaseOut del cliente, SimpleStatusBarConstantsDocumentation.lua).
local _, ns = ...

local PowerBars = {
  -- Barra de cada recurso (clave de Database.BAR_KEYS → StatusBar con .background y .text), creadas con el marco.
  bars = {},
  -- Barras que se ven ahora (clave → true).
  shown = {},
  -- Dónde se ancló el marco: "container" (debajo de PlayerBottomManagedFrameContainer), "player" (debajo de
  -- PlayerFrame), "none" (no hay PlayerFrame) o nil (aún no se ha intentado).
  anchor = nil,
  -- Marco y punto de serie del ancla, y desplazamiento con que se colocó (para no recolocar si no cambia).
  anchorFrame = nil,
  baseX = 0,
  baseY = 0,
  placedX = nil,
  placedY = nil,
  -- Interpolación con la que se pone el valor de las barras que ya se veían (nil: al momento).
  interpolation = nil,
  -- Formas de escribir el texto que el cliente rechazó (se anotan una vez y no se vuelven a intentar).
  formatFailed = false,
  formattedFailed = false,
  listening = false,
}
ns.PowerBars = PowerBars

-- Tipo de recurso de cada barra (Enum.PowerType de Forever, PowerTypeConstantsDocumentation.lua: Mana 0, Rage 1,
-- Energy 3), su nombre en PowerBarColor y en UNIT_POWER_FREQUENT, el final de su textura en el marco de jugador
-- (PowerBarColor[token].atlasElementName de Mainline/PowerBarColorUtil.lua) y si lleva el %: TextStatusBar.lua de
-- Forever, con el texto "ambos", solo lo pone en el maná.
PowerBars.TYPES = {
  mana = { powerType = 0, token = "MANA", atlasElement = "Mana", percent = true },
  energy = { powerType = 3, token = "ENERGY", atlasElement = "Energy", percent = false },
  rage = { powerType = 1, token = "RAGE", atlasElement = "Rage", percent = false },
}
PowerBars.KEY_BY_TOKEN = {}
for key, entry in pairs(PowerBars.TYPES) do
  PowerBars.KEY_BY_TOKEN[entry.token] = key
end

-- Ancho de la barra de maná de Blizzard en el marco de jugador (Camelot/PlayerFrame.lua,
-- PlayerFrame_UpdateManaBarVisuals).
PowerBars.WIDTH = 124
-- Textura de la barra de cada recurso en el marco de jugador (UnitFrameManaBar_UpdateType de Mainline/UnitFrame.lua:
-- "UI-HUD-UnitFrame-" .. "Player" .. "-" .. "PortraitOn" .. "-Bar-" .. atlasElementName).
PowerBars.ATLAS_PREFIX = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-"
-- Marco dorado alrededor de las barras, como el del marco de jugador alrededor de su vida y su recurso (colores medidos
-- en una captura del juego): de fuera adentro, 1 px oscuro, 3 px dorados y 1 px marrón pegado a las barras. Entre dos
-- barras, como entre la vida y el recurso de Blizzard: 1 px marrón, 2 px dorados y 1 px marrón (GAP).
PowerBars.FRAME_LAYERS = {
  { inset = 5, color = { 0.05, 0.03, 0.01, 1 } },
  { inset = 4, color = { 0.71, 0.59, 0.42, 1 } },
  { inset = 1, color = { 0.29, 0.21, 0.12, 1 } },
}
PowerBars.FRAME_SIZE = PowerBars.FRAME_LAYERS[1].inset
PowerBars.SEPARATOR_COLOR = PowerBars.FRAME_LAYERS[2].color
PowerBars.GAP = 4
-- Hueco de cada barra (lo que no llena el recurso): oscuro, como dentro del marco de jugador. Sin las texturas de
-- Blizzard, la barra lisa lleva además su color apagado de fondo.
PowerBars.SHADE_COLOR = { 0, 0, 0, 0.7 }
PowerBars.BACKGROUND_ALPHA = 0.25
-- Textos de las barras de Blizzard (TextStatusBar, AlternatePowerBarBase.xml): su fuente y a 2 px de cada extremo.
PowerBars.TEXT_FONT = "TextStatusBarText"
PowerBars.TEXT_INSET = 2
-- Sin PlayerBottomManagedFrameContainer, el sitio que le da Blizzard (Mainline/PlayerFrame.xml: TOP al BOTTOM de
-- PlayerFrame, +30, +25).
PowerBars.CONTAINER_OFFSET_X, PowerBars.CONTAINER_OFFSET_Y = 30, 25

-- Avisos del jugador que escucha el marco mientras el módulo está encendido. UNIT_POWER_FREQUENT llega con cada cambio
-- del recurso; UNIT_POWER_UPDATE, el que usa la curación, es la versión no frecuente (el marco de jugador de Blizzard,
-- con frequentUpdates, no la usa: lee en cada fotograma). El maná y la energía suben a tics: la interpolación desliza la
-- barra entre uno y otro.
PowerBars.POWER_EVENT = "UNIT_POWER_FREQUENT"
PowerBars.UNIT_EVENTS = { PowerBars.POWER_EVENT, "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }
PowerBars.FORM_EVENT = "UPDATE_SHAPESHIFT_FORM"

-- Ajustes de las barras, o nil si no se ve ninguna: módulo apagado en este personaje, apartado sin preparar o sin
-- perfil activo.
local function Settings()
  if not ns.IsEnabled() or not ns.SectionReady() then
    return nil
  end
  local active = ns.Profiles.active
  return active and active.playerBars or nil
end
PowerBars.Settings = Settings

-- Recurso de ahora del jugador (Enum.PowerType), o nil si llega secreto o no llega.
function PowerBars.CurrentType()
  local powerType = UnitPowerType("player")
  if ns.IsSecret(powerType) or powerType == nil then
    return nil
  end
  return powerType
end

-- Interpolación para las barras suaves, o nil (al momento) si están apagadas o el cliente no la tiene.
function PowerBars.Interpolation(settings)
  local interpolations = Enum and Enum.StatusBarInterpolation
  if not settings.smooth or not interpolations then
    return nil
  end
  return interpolations.ExponentialEaseOut
end

-- ¿Se ve la barra key? Marcada, el personaje tiene ese recurso (máximo mayor que 0; secreto cuenta como que sí) y, con
-- NOT_CURRENT, no es el recurso de ahora (sin saber el de ahora, se ve).
function PowerBars.Wants(settings, key, currentType)
  local bar = settings[key]
  if not bar.show then
    return false
  end
  local powerType = PowerBars.TYPES[key].powerType
  local maximum = UnitPowerMax("player", powerType)
  if not ns.IsSecret(maximum) and (maximum == nil or maximum <= 0) then
    return false
  end
  if bar.when == "ALWAYS" or currentType == nil then
    return true
  end
  return currentType ~= powerType
end

-- Textura de la barra del recurso key en el marco de jugador, o nil si el cliente no la tiene.
function PowerBars.Atlas(key)
  local atlas = PowerBars.ATLAS_PREFIX .. PowerBars.TYPES[key].atlasElement
  if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
    return atlas
  end
  return nil
end

local function ColorTexture(texture, color)
  texture:SetColorTexture(color[1], color[2], color[3], color[4])
end

-- Relleno de la barra: la textura de Blizzard de ese recurso (ya lleva su color) o, si no está, la lisa teñida con su
-- color y su color apagado de fondo.
local function PaintFill(bar, key)
  local atlas = PowerBars.Atlas(key)
  if atlas then
    bar:SetStatusBarTexture(atlas)
    bar.background:Hide()
    return
  end
  local color = ns.Media.PowerColor(PowerBars.TYPES[key].token)
  bar:SetStatusBarTexture(ns.Media.Texture("BLIZZARD"))
  bar:GetStatusBarTexture():SetVertexColor(color.r, color.g, color.b, 1)
  bar.background:SetColorTexture(color.r, color.g, color.b, PowerBars.BACKGROUND_ALPHA)
  bar.background:Show()
end

local function CreateText(bar, point, x)
  local text = bar:CreateFontString(nil, "OVERLAY", PowerBars.TEXT_FONT)
  text:SetPoint(point, bar, point, x, 0)
  return text
end

-- Raya dorada encima de la barra, en el hueco que la separa de la de arriba (solo se ve si hay otra encima): del ancho
-- del marco, para unirse a sus lados dorados.
local function CreateSeparator(bar)
  local gold = PowerBars.FRAME_LAYERS[2].inset
  local separator = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
  separator:SetPoint("TOPLEFT", bar, "TOPLEFT", -gold, PowerBars.GAP - 1)
  separator:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", gold, 1)
  ColorTexture(separator, PowerBars.SEPARATOR_COLOR)
  separator:Hide()
  return separator
end

local function CreateBar(holder, key)
  local bar = CreateFrame("StatusBar", nil, holder)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  local shade = bar:CreateTexture(nil, "BACKGROUND", nil, 0)
  shade:SetAllPoints(bar)
  ColorTexture(shade, PowerBars.SHADE_COLOR)
  local background = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
  background:SetAllPoints(bar)
  bar.shade, bar.background, bar.separator = shade, background, CreateSeparator(bar)
  bar.leftText = CreateText(bar, "LEFT", PowerBars.TEXT_INSET)
  bar.rightText = CreateText(bar, "RIGHT", -PowerBars.TEXT_INSET)
  PaintFill(bar, key)
  bar:Hide()
  return bar
end

-- El marco de las barras, hijo de PlayerFrame (sigue su escala y se esconde con él) y debajo de la zona que Blizzard
-- deja bajo el marco de jugador (los puntos de combo del druida en gato van ahí): así no los tapa. Se crea la primera
-- vez que hace falta; sin PlayerFrame, nil (y se vuelve a intentar la próxima vez). Lo coloca PlaceHolder.
function PowerBars:EnsureHolder()
  if self.holder then
    return self.holder
  end
  local playerFrame = PlayerFrame
  if not playerFrame then
    self.anchor = "none"
    return nil
  end
  local holder = CreateFrame("Frame", nil, playerFrame)
  holder:SetSize(PowerBars.WIDTH, 1)
  -- El marco dorado: un recuadro de color por capa, cada uno más adentro y encima del anterior.
  holder.frameLayers = {}
  for position, layer in ipairs(PowerBars.FRAME_LAYERS) do
    local texture = holder:CreateTexture(nil, "BACKGROUND", nil, position - 4)
    texture:SetPoint("TOPLEFT", holder, "TOPLEFT", -layer.inset, layer.inset)
    texture:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", layer.inset, -layer.inset)
    ColorTexture(texture, layer.color)
    holder.frameLayers[position] = texture
  end
  local container = PlayerBottomManagedFrameContainer
  if container then
    self.anchorFrame, self.baseX, self.baseY = container, 0, 0
    self.anchor = "container"
  else
    self.anchorFrame, self.baseX, self.baseY = playerFrame, PowerBars.CONTAINER_OFFSET_X, PowerBars.CONTAINER_OFFSET_Y
    self.anchor = "player"
  end
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    self.bars[key] = CreateBar(holder, key)
  end
  holder:Hide()
  self.holder = holder
  return holder
end

-- Coloca el marco en su sitio de serie más el desplazamiento del perfil, bajado lo que mide el marco dorado (que va por
-- fuera y si no pisaría lo de encima); si no cambió, no lo toca.
function PowerBars:PlaceHolder(settings)
  local x, y = self.baseX + settings.offsetX, self.baseY + settings.offsetY - PowerBars.FRAME_SIZE
  if self.placedX == x and self.placedY == y then
    return
  end
  self.holder:ClearAllPoints()
  self.holder:SetPoint("TOP", self.anchorFrame, "BOTTOM", x, y)
  self.placedX, self.placedY = x, y
end

-- Lo que lleva cada texto: el patrón y su valor. A la derecha, el valor que ya tiene la barra; a la izquierda, el %
-- (con la curva del núcleo, de 0 a 100), leído aquí, dentro de la llamada protegida: un fallo del cliente al darlo
-- también se anota.
local function ValueParts(value)
  return "%.0f", value
end

local function PercentParts(powerType)
  return "%.0f%%", UnitPowerPercent("player", powerType, false, ns.Curves:Percent())
end

-- ¿Lleva el % la barra key? El texto encendido, un recurso con % (el maná) y un cliente con curvas.
local function ShowsPercent(settings, key)
  return settings.text and PowerBars.TYPES[key].percent and ns.Curves.IsSupported() and UnitPowerPercent ~= nil
end

-- Con valores secretos, string.format del cliente da un texto secreto que SetText acepta.
local function FormatText(text, parts, argument)
  text:SetText(string.format(parts(argument)))
end

local function FormattedText(text, parts, argument)
  text:SetFormattedText(parts(argument))
end

-- Un texto de la barra con lo que da parts(argument): primero string.format; si el cliente lo rechaza,
-- FontString:SetFormattedText, que formatea dentro del cliente. Cada forma que falla se anota una vez en /ars diag y
-- no se vuelve a intentar; sin ninguna, sin texto.
function PowerBars:WriteText(text, parts, argument)
  if not self.formatFailed then
    if ns.Protect("PowerBars:Text", FormatText, text, parts, argument) then
      return true
    end
    self.formatFailed = true
  end
  if not self.formattedFailed and text.SetFormattedText then
    if ns.Protect("PowerBars:TextFormatted", FormattedText, text, parts, argument) then
      return true
    end
    self.formattedFailed = true
  end
  text:SetText("")
  return false
end

-- Valor y textos de una barra que se ve, con una sola lectura (UNIT_POWER_FREQUENT llega con cada cambio del
-- recurso). interpolation: la de las barras suaves, o nil para ponerlo al momento.
function PowerBars:UpdateValue(key, interpolation)
  local bar = self.bars[key]
  local powerType = PowerBars.TYPES[key].powerType
  local value = UnitPower("player", powerType)
  if interpolation then
    bar:SetValue(value, interpolation)
  else
    bar:SetValue(value)
  end
  if bar.rightText:IsShown() then
    self:WriteText(bar.rightText, ValueParts, value)
  end
  if bar.leftText:IsShown() then
    self:WriteText(bar.leftText, PercentParts, powerType)
  end
end

-- Escucha los avisos del jugador solo con el módulo encendido.
function PowerBars:SetListening(listening)
  if self.listening == listening then
    return
  end
  self.listening = listening
  local frame = self.eventFrame
  for _, event in ipairs(PowerBars.UNIT_EVENTS) do
    if ns.IsEventValid(event) then
      if listening then
        frame:RegisterUnitEvent(event, "player")
      else
        frame:UnregisterEvent(event)
      end
    end
  end
  if ns.IsEventValid(PowerBars.FORM_EVENT) then
    if listening then
      frame:RegisterEvent(PowerBars.FORM_EVENT)
    else
      frame:UnregisterEvent(PowerBars.FORM_EVENT)
    end
  end
end

-- Qué barras se ven, su sitio (una debajo de otra, en el orden de Database.BAR_KEYS), su alto, su texto, su máximo y
-- su valor. Sin ajustes (módulo apagado o sin perfil) se esconde todo y se deja de escuchar. Una barra que aparece
-- toma su valor al momento (si no, se deslizaría desde el que tenía al esconderse); las que ya se veían, suaves.
function PowerBars:Refresh()
  local settings = Settings()
  self:SetListening(settings ~= nil)
  local before = self.shown
  self.shown = {}
  if not settings then
    if self.holder then
      self.holder:Hide()
    end
    return
  end
  local holder = self:EnsureHolder()
  if not holder then
    return
  end
  self:PlaceHolder(settings)
  self.interpolation = PowerBars.Interpolation(settings)
  local currentType = PowerBars.CurrentType()
  local offset = 0
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    local bar = self.bars[key]
    local wanted = PowerBars.Wants(settings, key, currentType)
    bar:SetShown(wanted)
    if wanted then
      self.shown[key] = true
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -offset)
      bar:SetSize(PowerBars.WIDTH, settings.height)
      bar.separator:SetShown(offset > 0)
      bar.rightText:SetShown(settings.text)
      bar.leftText:SetShown(ShowsPercent(settings, key))
      bar:SetMinMaxValues(0, UnitPowerMax("player", PowerBars.TYPES[key].powerType))
      self:UpdateValue(key, before[key] and self.interpolation or nil)
      offset = offset + settings.height + PowerBars.GAP
    end
  end
  holder:SetHeight(math.max(1, offset - PowerBars.GAP))
  holder:SetShown(offset > 0)
end

-- Avisos del marco. UNIT_POWER_FREQUENT solo pone al día la barra de ese recurso (si llega secreto o sin recurso, todas
-- las que se ven); el máximo, el recurso de ahora y la forma pueden cambiar qué barras se ven: todo.
function PowerBars:OnEvent(event, _, token)
  if event == PowerBars.POWER_EVENT then
    if not ns.IsSecret(token) and token ~= nil then
      local key = PowerBars.KEY_BY_TOKEN[token]
      if key and self.shown[key] then
        self:UpdateValue(key, self.interpolation)
      end
      return
    end
    for key in pairs(self.shown) do
      self:UpdateValue(key, self.interpolation)
    end
    return
  end
  self:Refresh()
end

-- Interruptor del módulo (Modules.Register en Core/Bootstrap.lua), al momento también en combate. Modules ya guardó
-- la elección, así que Settings la ve.
function PowerBars:ApplyEnabled()
  self:Refresh()
end

-- Lo que dice /ars diag: dónde se ancló, el recurso de ahora y, por cada barra marcada, si se ve, su valor y su
-- máximo como llegan (pueden ser secretos). enabled: hay ajustes (módulo encendido y perfil activo).
function PowerBars:Summary()
  local settings = Settings()
  local summary = { enabled = settings ~= nil, anchor = self.anchor, currentType = PowerBars.CurrentType(), bars = {} }
  if not settings then
    return summary
  end
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    if settings[key].show then
      local powerType = PowerBars.TYPES[key].powerType
      summary.bars[#summary.bars + 1] = {
        key = key, shown = self.shown[key] == true,
        value = UnitPower("player", powerType), maximum = UnitPowerMax("player", powerType),
      }
    end
  end
  return summary
end

-- Marco propio: los avisos del jugador (SetListening) y la entrada al mundo, cada uno protegido (un fallo se anota
-- una vez en /ars diag; UNIT_POWER_FREQUENT llega con cada cambio del recurso).
local eventFrame = CreateFrame("Frame")
PowerBars.eventFrame = eventFrame
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:SetScript("OnEvent", function(_, event, ...)
  ns.ProtectOnce("PowerBars:" .. event, PowerBars.OnEvent, PowerBars, event, ...)
end)

-- Del núcleo: perfil listo (READY), otro perfil y otros ajustes de las barras.
ns.Events:Register("READY", function()
  PowerBars:Refresh()
end)
ns.Events:Register("PROFILE_CHANGED", function()
  PowerBars:Refresh()
end)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "playerBars" then
    PowerBars:Refresh()
  end
end)
