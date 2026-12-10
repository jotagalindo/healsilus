-- Tus otras barras de recurso en el marco de jugador de Blizzard: maná, energía e ira (en ese orden), las que estén
-- marcadas, que el personaje tenga y, con "solo cuando no es mi recurso de ahora", que no sean las de su forma (el maná
-- del druida en gato u oso). La primera va dentro del marco, como su tercera barra; las demás, una debajo de otra justo
-- debajo del marco, alineadas con ella y con un hueco oscuro propio (ahí no hay marco que lo traiga), y los puntos de
-- combo bajan lo que ocupen. La tercera barra se hace como hace Blizzard la suya
-- (AlternatePowerBar, que en Forever no sale nunca: solo la piden recursos que vanilla no tiene): el marco cambia su
-- textura por la que tiene hueco para una tercera barra, el destello de combate y la máscara de su barra de recurso por
-- los de ese marco, y los puntos de combo bajan 10 px; la barra va en ese hueco con la textura de su recurso, su máscara
-- y el % en un extremo y el valor en el otro (solo el valor en la energía y la ira, como el texto de estado "ambos").
-- Lo de Blizzard solo se cambia mientras se ve la barra: al esconderse vuelve a como lo deja Blizzard sin tercera barra,
-- y si Blizzard rehace su marco (PlayerFrame_ToPlayerArt) se vuelve a cambiar. Son texturas y un marco sin protección:
-- se cambian también en combate.
-- Los valores pueden llegar secretos en combate (UnitPower: SecretWhenUnitPowerRestricted): van directos a la barra
-- (SetValue) y al texto (string.format del cliente), sin compararlos. Con "barras suaves", la barra se desliza hasta el
-- valor nuevo (Enum.StatusBarInterpolation.ExponentialEaseOut del cliente, SimpleStatusBarConstantsDocumentation.lua).
local _, ns = ...

local PowerBars = {
  -- Barra de cada recurso (clave de Database.BAR_KEYS → StatusBar con .shade, .background, .leftText, .rightText y
  -- .slot, su sitio: 1 en el hueco de la tercera barra, 2 y siguientes debajo del marco), creadas con el marco.
  bars = {},
  -- Barras que se ven ahora (clave → su sitio).
  shown = {},
  -- Dónde va la barra: "art" (dentro del marco de jugador, con su textura de tercera barra), "plain" (en el mismo
  -- hueco, pero al cliente le falta alguna pieza de ese marco y no se toca nada de Blizzard), "none" (no hay
  -- PlayerFrame) o nil (aún no se ha intentado).
  place = nil,
  -- Piezas del marco de jugador que cambian con la tercera barra (FramePieces), si las hay, si están cambiadas y
  -- cuántas barras van debajo del marco (los puntos de combo bajan lo que ocupen).
  pieces = nil,
  frameArtOn = false,
  frameArtBelow = 0,
  -- Interpolación con la que se pone el valor de la barra que ya se veía (nil: al momento).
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

-- Hueco de la tercera barra en el marco de jugador: 124 × 9 (AlternatePowerBarBase.xml de Forever). Blizzard la pone en
-- x 85, y −73, alineada con su barra de recurso de Mainline; Forever lleva esa barra a x 87 (Camelot/PlayerFrame.lua,
-- PlayerFrame_UpdateManaBarVisuals) y la tercera va con ella.
PowerBars.WIDTH, PowerBars.HEIGHT = 124, 9
PowerBars.LEFT, PowerBars.TOP = 87, -73
-- Textura de la barra de cada recurso en el marco de jugador (UnitFrameManaBar_UpdateType de Mainline/UnitFrame.lua:
-- "UI-HUD-UnitFrame-" .. "Player" .. "-" .. "PortraitOn" .. "-Bar-" .. atlasElementName).
PowerBars.ATLAS_PREFIX = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-"
-- Máscara que da a la barra la forma de su hueco, como la de AlternatePowerBarBase.xml: a −2, +3 de la barra.
PowerBars.MASK_ATLAS = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask"
PowerBars.MASK_X, PowerBars.MASK_Y = -2, 3
-- Lo que pone Blizzard en el marco de jugador con tercera barra ([true]) y sin ella ([false]): la textura del marco
-- (AlternatePowerFrameTexture o FrameTexture, PlayerFrame_ToPlayerArt de Mainline/PlayerFrame.lua), el destello de
-- combate (PlayerFrame_UpdateFlashTextureVisuals de Camelot/PlayerFrame.lua), la máscara de su barra de recurso, que
-- deja de ser la de abajo (PlayerFrame_UpdateManaBarVisuals de Camelot), y la zona de los puntos de combo, 10 px más
-- abajo con tercera barra (TOP al BOTTOM de PlayerFrame, +30 y +15 o +25).
PowerBars.FRAME_ART = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource"
PowerBars.FLASH_ATLAS = {
  [true] = "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource-InCombat",
  [false] = "UI-HUD-UnitFrame-Player-PortraitOn-InCombat",
}
PowerBars.RESOURCE_MASK_ATLAS = { [true] = "Unit_BarMask", [false] = PowerBars.MASK_ATLAS }
PowerBars.COMBO_X, PowerBars.COMBO_Y = 30, { [true] = 15, [false] = 25 }
-- Barras de debajo del marco: la primera empieza 1 px por debajo de donde Blizzard pone los puntos de combo con tercera
-- barra (ahí acaba el marco), en el X de la tercera barra, y cada una 1 px debajo de la anterior.
PowerBars.BELOW_TOP = PowerBars.COMBO_Y[true] - 1
PowerBars.BELOW_GAP = 1
-- Sin el marco con hueco para la tercera barra (al cliente le falta alguna pieza), la barra va en el mismo sitio con un
-- hueco oscuro detrás (el marco de Blizzard ya lo trae). Sin las texturas de las barras, además lisa y teñida, con su
-- color apagado de fondo.
PowerBars.SHADE_COLOR = { 0, 0, 0, 0.7 }
PowerBars.BACKGROUND_ALPHA = 0.25
-- Textos de las barras de Blizzard (TextStatusBar, AlternatePowerBarBase.xml): su fuente y a 2 px de cada extremo.
PowerBars.TEXT_FONT = "TextStatusBarText"
PowerBars.TEXT_INSET = 2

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

-- Las barras que se ven, en el orden de Database.BAR_KEYS (la primera va en el hueco de la tercera barra).
function PowerBars.Pick(settings, currentType)
  local keys = {}
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    if PowerBars.Wants(settings, key, currentType) then
      keys[#keys + 1] = key
    end
  end
  return keys
end

-- Y del borde de arriba de la barra del sitio slot (2 o más) respecto al borde de abajo de PlayerFrame.
function PowerBars.BelowTop(slot)
  return PowerBars.BELOW_TOP - (slot - 2) * (PowerBars.HEIGHT + PowerBars.BELOW_GAP)
end

-- Y de los puntos de combo (TOP respecto al BOTTOM de PlayerFrame) con tercera barra (on) o sin ella, y below barras
-- debajo del marco: bajan lo que ocupen.
function PowerBars.ComboY(on, below)
  if not on or below == 0 then
    return PowerBars.COMBO_Y[on]
  end
  return PowerBars.BelowTop(below + 1) - PowerBars.HEIGHT - PowerBars.BELOW_GAP
end

-- ¿Tiene el cliente la textura atlas? (C_Texture.GetAtlasInfo, TextureUtilsDocumentation.lua)
local function HasAtlas(atlas)
  return C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo(atlas) ~= nil
end

-- Textura de la barra del recurso key en el marco de jugador, o nil si el cliente no la tiene.
function PowerBars.Atlas(key)
  local atlas = PowerBars.ATLAS_PREFIX .. PowerBars.TYPES[key].atlasElement
  return HasAtlas(atlas) and atlas or nil
end

-- Pieza key de un marco de Blizzard (su parentKey del XML), o nil si no la tiene.
local function Child(frame, key)
  local child = type(frame) == "table" and frame[key] or nil
  return type(child) == "table" and child or nil
end

-- Piezas del marco de jugador que cambian con la tercera barra: su textura sin ella (frame) y con ella (alternate),
-- su destello de combate (flash), la máscara de su barra de recurso (resourceMask) y la zona de los puntos de combo
-- (combo, si existe). nil si al cliente le falta alguna o la textura del marco con tercera barra.
function PowerBars.FramePieces()
  local container = Child(PlayerFrame, "PlayerFrameContainer")
  local manaBar = type(PlayerFrame_GetManaBar) == "function" and PlayerFrame_GetManaBar() or nil
  local pieces = {
    frame = Child(container, "FrameTexture"), alternate = Child(container, "AlternatePowerFrameTexture"),
    flash = Child(container, "FrameFlash"), resourceMask = Child(manaBar, "ManaBarMask"),
    combo = PlayerBottomManagedFrameContainer,
  }
  if not (pieces.frame and pieces.alternate and pieces.flash and pieces.resourceMask) or not HasAtlas(PowerBars.FRAME_ART) then
    return nil
  end
  return pieces
end

-- Deja las piezas como las pone Blizzard con tercera barra (on) o sin ella, con los puntos de combo debajo de las below
-- barras de debajo del marco. true en SetAtlas: del tamaño de la textura (TextureKitConstants.UseAtlasSize), como
-- Blizzard.
local function ApplyFrameArt(pieces, on, below)
  pieces.frame:SetShown(not on)
  pieces.alternate:SetShown(on)
  pieces.flash:SetAtlas(PowerBars.FLASH_ATLAS[on], true)
  pieces.resourceMask:SetAtlas(PowerBars.RESOURCE_MASK_ATLAS[on], true)
  if pieces.combo then
    pieces.combo:ClearAllPoints()
    pieces.combo:SetPoint("TOP", PlayerFrame, "BOTTOM", PowerBars.COMBO_X, PowerBars.ComboY(on, below))
  end
end

-- Cambia el marco de jugador al de tercera barra (on), con below barras debajo, o lo devuelve al de Blizzard; sin
-- piezas, nada. Solo se toca lo de Blizzard cuando cambia: de serie está sin tercera barra.
function PowerBars:SetFrameArt(on, below)
  below = on and below or 0
  if not self.pieces or (self.frameArtOn == on and self.frameArtBelow == below) then
    return
  end
  self.frameArtOn, self.frameArtBelow = on, below
  ApplyFrameArt(self.pieces, on, below)
end

-- Tras PlayerFrame_ToPlayerArt, que deja el marco sin tercera barra (Blizzard no sabe de la nuestra): si se ve, se
-- vuelve a cambiar.
function PowerBars:ReapplyFrameArt()
  if self.frameArtOn then
    ApplyFrameArt(self.pieces, true, self.frameArtBelow)
  end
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

-- Máscara con la forma del hueco para el relleno y el fondo de la barra, si el cliente tiene su textura.
local function AddMask(bar)
  if not HasAtlas(PowerBars.MASK_ATLAS) then
    return
  end
  local mask = bar:CreateMaskTexture()
  mask:SetAtlas(PowerBars.MASK_ATLAS, true)
  mask:SetPoint("TOPLEFT", bar, "TOPLEFT", PowerBars.MASK_X, PowerBars.MASK_Y)
  for _, texture in ipairs({ bar:GetStatusBarTexture(), bar.shade, bar.background }) do
    texture:AddMaskTexture(mask)
  end
  bar.mask = mask
end

-- Pone la barra en el sitio slot (solo si cambia): 1, el hueco de la tercera barra del marco de jugador; 2 y siguientes,
-- debajo del marco. El hueco oscuro solo falta en el de la tercera barra con el marco de Blizzard (art): lo trae su
-- textura, como la tercera barra de Blizzard, que no tiene fondo.
local function PlaceBar(bar, slot, art)
  if bar.slot == slot then
    return
  end
  bar.slot = slot
  bar:ClearAllPoints()
  if slot == 1 then
    bar:SetPoint("TOPLEFT", PlayerFrame, "TOPLEFT", PowerBars.LEFT, PowerBars.TOP)
  else
    bar:SetPoint("TOPLEFT", PlayerFrame, "BOTTOMLEFT", PowerBars.LEFT, PowerBars.BelowTop(slot))
  end
  bar.shade:SetShown(slot > 1 or not art)
end

local function CreateBar(holder, key, art)
  local bar = CreateFrame("StatusBar", nil, holder)
  bar:SetSize(PowerBars.WIDTH, PowerBars.HEIGHT)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  local shade = bar:CreateTexture(nil, "BACKGROUND", nil, 0)
  shade:SetAllPoints(bar)
  ColorTexture(shade, PowerBars.SHADE_COLOR)
  local background = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
  background:SetAllPoints(bar)
  bar.shade, bar.background = shade, background
  bar.leftText = CreateText(bar, "LEFT", PowerBars.TEXT_INSET)
  bar.rightText = CreateText(bar, "RIGHT", -PowerBars.TEXT_INSET)
  PaintFill(bar, key)
  AddMask(bar)
  PlaceBar(bar, 1, art)
  bar:Hide()
  return bar
end

-- El marco de la barra, hijo de PlayerFrame (sigue su escala y se esconde con él), un nivel por encima de la textura
-- del marco para que la barra quede encima de ella. Se crea la primera vez que hace falta, con las piezas de Blizzard
-- que se cambian y el gancho de PlayerFrame_ToPlayerArt; sin PlayerFrame, nil (y se vuelve a intentar la próxima vez).
function PowerBars:EnsureHolder()
  if self.holder then
    return self.holder
  end
  local playerFrame = PlayerFrame
  if not playerFrame then
    self.place = "none"
    return nil
  end
  self.pieces = PowerBars.FramePieces()
  self.place = self.pieces and "art" or "plain"
  local holder = CreateFrame("Frame", nil, playerFrame)
  holder:SetAllPoints(playerFrame)
  local container = Child(playerFrame, "PlayerFrameContainer")
  if container then
    holder:SetFrameLevel(container:GetFrameLevel() + 1)
  end
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    self.bars[key] = CreateBar(holder, key, self.pieces ~= nil)
  end
  holder:Hide()
  self.holder = holder
  if self.pieces and hooksecurefunc and type(PlayerFrame_ToPlayerArt) == "function" then
    hooksecurefunc("PlayerFrame_ToPlayerArt", function()
      ns.ProtectOnce("PowerBars:ToPlayerArt", PowerBars.ReapplyFrameArt, PowerBars)
    end)
  end
  return holder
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

-- Qué barras se ven (PowerBars.Pick) y en qué sitio, su texto, su máximo y su valor, y el marco de jugador con o sin
-- tercera barra. Sin ajustes (módulo apagado o sin perfil) se esconde todo, el marco vuelve al de Blizzard y se deja de
-- escuchar. Una barra que aparece toma su valor al momento (si no, se deslizaría desde el que tenía al esconderse); la
-- que ya se veía, suave.
function PowerBars:Refresh()
  local settings = Settings()
  self:SetListening(settings ~= nil)
  local before = self.shown
  self.shown = {}
  local holder = settings and self:EnsureHolder() or self.holder
  if not holder then
    return
  end
  local keys = settings and PowerBars.Pick(settings, PowerBars.CurrentType()) or {}
  for slot, key in ipairs(keys) do
    self.shown[key] = slot
  end
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    self.bars[key]:SetShown(self.shown[key] ~= nil)
  end
  holder:SetShown(#keys > 0)
  self:SetFrameArt(#keys > 0, math.max(#keys - 1, 0))
  self.interpolation = settings and PowerBars.Interpolation(settings) or nil
  for slot, key in ipairs(keys) do
    local bar = self.bars[key]
    PlaceBar(bar, slot, self.pieces ~= nil)
    bar.rightText:SetShown(settings.text)
    bar.leftText:SetShown(ShowsPercent(settings, key))
    bar:SetMinMaxValues(0, UnitPowerMax("player", PowerBars.TYPES[key].powerType))
    self:UpdateValue(key, before[key] and self.interpolation or nil)
  end
end

-- Avisos del marco. UNIT_POWER_FREQUENT solo pone al día la barra de ese recurso (si llega secreto o sin recurso, la que
-- se ve); el máximo, el recurso de ahora y la forma pueden cambiar qué barra se ve: todo.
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

-- Lo que dice /ars diag: dónde van las barras, el recurso de ahora y, por cada barra marcada, si se ve, su valor y su
-- máximo como llegan (pueden ser secretos). enabled: hay ajustes (módulo encendido y perfil activo).
function PowerBars:Summary()
  local settings = Settings()
  local summary = { enabled = settings ~= nil, place = self.place, currentType = PowerBars.CurrentType(), bars = {} }
  if not settings then
    return summary
  end
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    if settings[key].show then
      local powerType = PowerBars.TYPES[key].powerType
      summary.bars[#summary.bars + 1] = {
        key = key, shown = self.shown[key] ~= nil,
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

-- Del núcleo: perfil listo (READY), otro perfil y otros ajustes de la barra.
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
