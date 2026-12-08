-- Cada barra de unidad: construcción visual (vale también para la vista previa) y actualización por eventos.
-- Lo que pueda ser secreto va directo a un widget; solo se ramifica sobre valores legibles.
local _, ns = ...
local L = ns.L

local UnitButton = { buttons = {}, alphaFromBooleanWorks = false }
ns.UnitButton = UnitButton

local UNIT_EVENTS = {
  "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS",
  "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "UNIT_IN_RANGE_UPDATE", "UNIT_HEAL_PREDICTION",
  "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_AURA", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
  "INCOMING_RESURRECT_CHANGED",
}

-- Los de maná/energía: llegan con cada tic de cada barra y solo se escuchan en las barras que enseñan su barra de
-- recurso (UpdatePower, SetPowerEvents). Con "solo sanadores", en una banda casi ninguna.
local POWER_EVENTS = { UNIT_POWER_UPDATE = true, UNIT_MAXPOWER = true }

-- Los de UNIT_EVENTS que conoce este cliente, sin los de POWER_EVENTS, y los de POWER_EVENTS que conoce: se
-- comprueba una vez y no en cada cambio de unidad de cada barra (en una banda, decenas de barras cambian de unidad
-- a la vez).
local validUnitEvents, validPowerEvents

local function ValidUnitEvents()
  if not validUnitEvents then
    validUnitEvents, validPowerEvents = {}, {}
    for _, event in ipairs(UNIT_EVENTS) do
      if ns.IsEventValid(event) then
        local list = POWER_EVENTS[event] and validPowerEvents or validUnitEvents
        list[#list + 1] = event
      end
    end
  end
  return validUnitEvents, validPowerEvents
end

-- Margen de las barras dentro del botón y hueco entre la barra de vida y la de maná/energía. El anillo
-- de dispel (Auras/Containers.lua) ocupa justo ese margen.
local BAR_INSET = 2
UnitButton.BAR_INSET = BAR_INSET
local POWER_GAP = 1
-- Opacidad del fondo de la barra de maná/energía (su mismo color, apagado).
local POWER_BACKGROUND_ALPHA = 0.25

-- Maná más claro que el azul puro de Blizzard (0, 0, 1), que sobre el fondo oscuro apenas contrasta.
-- Gana siempre a PowerBarColor.
UnitButton.MANA_COLOR = { r = 0.3, g = 0.55, b = 1 }

-- Colores por tipo de recurso si el cliente no trae PowerBarColor (los mismos que usa Blizzard, salvo
-- el maná).
UnitButton.POWER_COLORS = {
  MANA = UnitButton.MANA_COLOR,
  RAGE = { r = 1, g = 0, b = 0 },
  FOCUS = { r = 1, g = 0.5, b = 0.25 },
  ENERGY = { r = 1, g = 1, b = 0 },
  RUNIC_POWER = { r = 0, g = 0.82, b = 1 },
  LUNAR_POWER = { r = 0.3, g = 0.52, b = 0.9 },
}

local AGGRO_COLOR = { 0.89, 0.29, 0.29 }
local MISSING_COLOR = { 0.94, 0.62, 0.15 }

-- Puntos de aggro: tantos como el nivel de amenaza (1 = mucha amenaza, 2 = tanquea sin seguridad,
-- 3 = tanquea). Textura redonda roja de Blizzard.
local AGGRO_DOTS = 3
local AGGRO_DOT_TEXTURE = "Interface\\COMMON\\Indicator-Red"
local AGGRO_DOT_GAP = 1
-- A partir de este nivel la unidad tiene el aggro: se pinta el borde rojo.
local AGGRO_BORDER_LEVEL = 2
-- Parpadeo del borde: de opaco a esta opacidad y vuelta, en este tiempo cada medio ciclo.
local BLINK_MIN_ALPHA, BLINK_SECONDS = 0.15, 0.45

-- Iconos de rol del buscador de grupo (los mismos que usa Blizzard en sus marcos, TextureUtil.lua).
UnitButton.ROLE_ATLASES = {
  TANK = "UI-LFG-RoleIcon-Tank-Micro-GroupFinder",
  HEALER = "UI-LFG-RoleIcon-Healer-Micro-GroupFinder",
  DAMAGER = "UI-LFG-RoleIcon-DPS-Micro-GroupFinder",
}

local function Frames()
  return ns.Profiles.active.frames
end

-- Todo lo visual (textura, fondo, textos, colores, opacidad) sale del estilo activo.
local function Style()
  return ns.Styles.active
end

local JUSTIFY = {
  TOPLEFT = "LEFT", LEFT = "LEFT", BOTTOMLEFT = "LEFT",
  TOP = "CENTER", CENTER = "CENTER", BOTTOM = "CENTER",
  TOPRIGHT = "RIGHT", RIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT",
}

local function PlaceText(fontString, anchor, fontPath, element)
  local flags = element.outline == "NONE" and "" or element.outline
  fontString:ClearAllPoints()
  fontString:SetPoint(element.point, anchor, element.point, element.x, element.y)
  if not fontString:SetFont(fontPath, element.size, flags) then
    fontString:SetFont(ns.Media.DEFAULT_FONT, element.size, flags)
  end
  fontString:SetJustifyH(JUSTIFY[element.point])
end

local function CreateEdge(parent)
  local texture = parent:CreateTexture(nil, "OVERLAY")
  texture:SetColorTexture(AGGRO_COLOR[1], AGGRO_COLOR[2], AGGRO_COLOR[3], 1)
  return texture
end

-- Borde de aggro: cuatro líneas de 2 px por fuera del botón (el anillo interior es para el dispel).
local function BuildAggroFrame(frame)
  local aggroFrame = CreateFrame("Frame", nil, frame)
  aggroFrame:SetAllPoints(frame)
  aggroFrame:SetFrameLevel(frame:GetFrameLevel() + 6)
  local top = CreateEdge(aggroFrame)
  top:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -2, 0)
  top:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 2, 0)
  top:SetHeight(2)
  local bottom = CreateEdge(aggroFrame)
  bottom:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -2, 0)
  bottom:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 2, 0)
  bottom:SetHeight(2)
  local left = CreateEdge(aggroFrame)
  left:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
  left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
  left:SetWidth(2)
  local right = CreateEdge(aggroFrame)
  right:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
  right:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
  right:SetWidth(2)
  aggroFrame:Hide()
  -- Parpadeo opcional (style.aggro.blink): la opacidad del borde va y viene.
  local pulse = aggroFrame.CreateAnimationGroup and aggroFrame:CreateAnimationGroup()
  if pulse then
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(BLINK_MIN_ALPHA)
    fade:SetDuration(BLINK_SECONDS)
    fade:SetSmoothing("IN_OUT")
    aggroFrame.pulse = pulse
  end
  return aggroFrame
end

function UnitButton:BuildVisuals(frame)
  local visual = {}
  frame.healsilus = visual

  local background = frame:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints(frame)
  visual.background = background

  local healthBar = CreateFrame("StatusBar", nil, frame)
  healthBar:SetFrameLevel(frame:GetFrameLevel() + 2)
  healthBar:SetMinMaxValues(0, 1)
  healthBar:SetValue(1)
  visual.healthBar = healthBar
  visual.owner = frame

  -- Barra de maná/energía pegada abajo; ShowPowerBar decide si se ve y sube la de vida para dejarle sitio.
  local powerBar = CreateFrame("StatusBar", nil, frame)
  powerBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", BAR_INSET, BAR_INSET)
  powerBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -BAR_INSET, BAR_INSET)
  powerBar:SetFrameLevel(frame:GetFrameLevel() + 2)
  powerBar:SetMinMaxValues(0, 1)
  powerBar:SetValue(1)
  local powerBackground = powerBar:CreateTexture(nil, "BACKGROUND")
  powerBackground:SetAllPoints(powerBar)
  visual.powerBar, visual.powerBackground = powerBar, powerBackground
  UnitButton.ShowPowerBar(visual, false, 0)

  local textFrame = CreateFrame("Frame", nil, frame)
  textFrame:SetAllPoints(healthBar)
  textFrame:SetFrameLevel(frame:GetFrameLevel() + 5)
  visual.textFrame = textFrame

  -- Posición, fuente y tamaño de los textos los pone ApplyStyle según el estilo activo.
  local nameText = textFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  nameText:SetWordWrap(false)
  visual.nameText = nameText

  local healthText = textFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  visual.healthText = healthText

  local statusText = textFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  visual.statusText = statusText

  -- Aviso de buff que falta: el icono del buff con un marco naranja (o un cuadrado naranja si no se
  -- conoce el icono). Posición y tamaño, del estilo (auras.buffs).
  local missingBorder = textFrame:CreateTexture(nil, "OVERLAY", nil, 1)
  missingBorder:SetColorTexture(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3], 1)
  missingBorder:Hide()
  local missingMark = textFrame:CreateTexture(nil, "OVERLAY", nil, 2)
  missingMark:SetPoint("TOPLEFT", missingBorder, "TOPLEFT", 1, -1)
  missingMark:SetPoint("BOTTOMRIGHT", missingBorder, "BOTTOMRIGHT", -1, 1)
  missingMark:Hide()
  visual.missingMark, visual.missingBorder = missingMark, missingBorder

  UnitButton.NewNativeMark(visual)

  local roleIcon = textFrame:CreateTexture(nil, "OVERLAY")
  roleIcon:Hide()
  visual.roleIcon = roleIcon

  visual.aggroFrame = BuildAggroFrame(frame)
  local aggroDots = {}
  for position = 1, AGGRO_DOTS do
    local dot = textFrame:CreateTexture(nil, "OVERLAY")
    dot:SetTexture(AGGRO_DOT_TEXTURE)
    dot:Hide()
    aggroDots[position] = dot
  end
  visual.aggroDots = aggroDots
  self:ApplyStyle(frame)
  return visual
end

function UnitButton:ApplyStyle(frame)
  local style = Style()
  local visual = frame.healsilus
  -- Tras cambiar texturas y textos se vuelve a pintar la opacidad entera (ver PaintReadableFade).
  visual.fadeKnown = nil
  visual.healthBar:SetStatusBarTexture(ns.Media.Texture(style.bar.texture))
  visual.powerBar:SetStatusBarTexture(ns.Media.Texture(style.bar.texture))
  local background = style.bar.background
  visual.background:SetColorTexture(background.r, background.g, background.b, background.a)
  local fontPath = ns.Media.Font(style.text.font)
  PlaceText(visual.nameText, visual.healthBar, fontPath, style.text.name)
  visual.nameText:SetWidth(ns.StyleData.NameWidth(style))
  PlaceText(visual.healthText, visual.healthBar, fontPath, style.text.health)
  PlaceText(visual.statusText, visual.healthBar, fontPath, style.text.status)
  UnitButton.PlaceMissingMark(visual, style.auras.buffs)
  local role = style.role
  visual.roleIcon:ClearAllPoints()
  visual.roleIcon:SetSize(role.size, role.size)
  visual.roleIcon:SetPoint(role.point, visual.healthBar, role.point, role.x, role.y)
  UnitButton.PlaceAggroDots(visual, style.aggro)
end

-- Coloca el marco de un aviso de buff que falta como un grupo de un icono (ver StyleData.AuraAnchor).
local function PlaceMarkBorder(visual, border, group)
  local anchor = ns.StyleData.AuraAnchor(group)
  local relative = anchor.relativeTo == "BUTTON" and visual.owner or visual.healthBar
  border:ClearAllPoints()
  border:SetSize(group.iconSize, group.iconSize)
  border:SetPoint(anchor.point, relative, anchor.relativePoint, anchor.x, anchor.y)
end

function UnitButton.PlaceMissingMark(visual, group)
  PlaceMarkBorder(visual, visual.missingBorder, group)
  PlaceMarkBorder(visual, visual.nativeBorder, group)
end

-- El mismo aviso para la marca nativa (partida PvP, ver MissingBuffs:NativeMode), en un marco propio que se
-- enseña o esconde entero. La tapa del contenedor de buffs le pone un agujero (una máscara, ver
-- Auras/Containers.lua) en quien lleva el buff: ahí no se ve nada. Va aparte para que esa máscara nunca toque el
-- aviso normal. Cada tapa nueva estrena aviso: una textura admite como mucho 3 máscaras y la de una tapa ya no
-- se puede quitar (es del botón de aura, prohibido para el addon), así que agujerear siempre el mismo daba
-- "Texture already has the maximum number of mask textures" al rehacerse la tapa por cuarta vez (en el juego,
-- 2026-12-08). El aviso nuevo se ve como el anterior, que se esconde para siempre. Devuelve el icono y el marco
-- del aviso nuevo.
function UnitButton.NewNativeMark(visual)
  local previous = visual.nativeFrame
  local nativeFrame = CreateFrame("Frame", nil, visual.textFrame)
  nativeFrame:SetAllPoints(visual.textFrame)
  local nativeBorder = nativeFrame:CreateTexture(nil, "OVERLAY", nil, 1)
  nativeBorder:SetColorTexture(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3], 1)
  local nativeMark = nativeFrame:CreateTexture(nil, "OVERLAY", nil, 2)
  nativeMark:SetPoint("TOPLEFT", nativeBorder, "TOPLEFT", 1, -1)
  nativeMark:SetPoint("BOTTOMRIGHT", nativeBorder, "BOTTOMRIGHT", -1, 1)
  nativeMark:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if previous then
    nativeFrame:SetShown(previous:IsShown())
    previous:Hide()
    if visual.nativeIcon then
      nativeMark:SetTexture(visual.nativeIcon)
    end
    PlaceMarkBorder(visual, nativeBorder, Style().auras.buffs)
  else
    -- Al construir el botón lo coloca ApplyStyle.
    nativeFrame:Hide()
  end
  visual.nativeFrame, visual.nativeMark, visual.nativeBorder = nativeFrame, nativeMark, nativeBorder
  return nativeMark, nativeBorder
end

-- icon: textura del buff que falta (o nil: cuadrado naranja). native: el aviso de la marca nativa (el que
-- el juego agujerea en quien lleva el buff) en vez del normal.
function UnitButton.ShowMissing(visual, shown, icon, native)
  local nativeShown = shown and native == true
  visual.nativeFrame:SetShown(nativeShown)
  if nativeShown then
    shown = false
    if icon and visual.nativeIcon ~= icon then
      visual.nativeMark:SetTexture(icon)
      visual.nativeIcon = icon
    end
  end
  visual.missingBorder:SetShown(shown)
  visual.missingMark:SetShown(shown)
  if not shown then
    return
  end
  if icon then
    visual.missingMark:SetTexture(icon)
    visual.missingMark:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  else
    visual.missingMark:SetColorTexture(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3], 1)
  end
end

-- El primer punto va en el punto elegido; los demás crecen hacia dentro de la barra.
function UnitButton.PlaceAggroDots(visual, aggro)
  local towardsLeft = string.find(aggro.point, "RIGHT") ~= nil
  local step = (aggro.size + AGGRO_DOT_GAP) * (towardsLeft and -1 or 1)
  for position, dot in ipairs(visual.aggroDots) do
    dot:ClearAllPoints()
    dot:SetSize(aggro.size, aggro.size)
    dot:SetPoint(aggro.point, visual.healthBar, aggro.point, aggro.x + (position - 1) * step, aggro.y)
  end
end

-- Coloca la barra de vida y la de maná/energía: con la de maná visible, la de vida termina
-- thickness + 1 px más arriba. Solo se recolocan si cambia algo.
function UnitButton.ShowPowerBar(visual, shown, thickness)
  if visual.powerShown == shown and visual.powerThickness == thickness then
    return
  end
  visual.powerShown, visual.powerThickness = shown, thickness
  local bottom = BAR_INSET
  if shown then
    bottom = BAR_INSET + thickness + POWER_GAP
    visual.powerBar:SetHeight(thickness)
  end
  visual.healthBar:ClearAllPoints()
  visual.healthBar:SetPoint("TOPLEFT", visual.owner, "TOPLEFT", BAR_INSET, -BAR_INSET)
  visual.healthBar:SetPoint("BOTTOMRIGHT", visual.owner, "BOTTOMRIGHT", -BAR_INSET, bottom)
  visual.powerBar:SetShown(shown)
end

-- Con "solo sanadores" la barra sale únicamente con el rol de sanador (un rol secreto llega como nil).
function UnitButton.WantsPower(style, role)
  local power = style.power
  if not power.show then
    return false
  end
  if power.healersOnly then
    return role == "HEALER"
  end
  return true
end

-- ¿Se muestra este tipo de recurso? Un tipo desconocido o secreto (nil) cuenta como maná, que es el
-- color con el que se pinta; los que no tienen casilla propia siguen a "Otros".
function UnitButton.WantsPowerType(style, token)
  local types = style.power.types
  local key = token or "MANA"
  if types[key] == nil then
    key = "OTHER"
  end
  return types[key] == true
end

-- token: "MANA", "RAGE", "ENERGY"… o nil si no se sabe (entonces, color de maná).
function UnitButton.PowerColor(token)
  if token == nil or token == "MANA" then
    return UnitButton.MANA_COLOR
  end
  local color = (PowerBarColor and PowerBarColor[token]) or UnitButton.POWER_COLORS[token]
  return color or UnitButton.MANA_COLOR
end

function UnitButton.PaintPower(visual, token)
  local color = UnitButton.PowerColor(token)
  visual.powerColor = color
  local alpha = visual.fadeAlpha or 1
  visual.powerBar:GetStatusBarTexture():SetVertexColor(color.r, color.g, color.b, alpha)
  visual.powerBackground:SetColorTexture(color.r, color.g, color.b, POWER_BACKGROUND_ALPHA)
  visual.powerBackground:SetVertexColor(1, 1, 1, alpha)
end

-- Color del relleno de la barra de vida, con la opacidad de "vida llena" que toque. r, g, b pueden ser
-- secretos (color según la vida): solo se guardan y se pasan al widget. Se guardan siempre en la misma
-- tabla: se pinta en cada cambio de vida y crear una tabla cada vez llenaría la memoria de basura.
function UnitButton.PaintFill(visual, red, green, blue)
  local fill = visual.fillColor
  if not fill then
    fill = {}
    visual.fillColor = fill
  end
  fill[1], fill[2], fill[3] = red, green, blue
  visual.healthBar:GetStatusBarTexture():SetVertexColor(red, green, blue, visual.fadeAlpha or 1)
end

-- Color del nombre (blanco, o el de visual.nameColor: verde si le están resucitando) con la opacidad
-- de la barra. Los componentes pueden ser secretos: solo se pasan al widget.
function UnitButton.PaintName(visual)
  local alpha = visual.fadeAlpha or 1
  local color = visual.nameColor
  if color then
    visual.nameText:SetTextColor(color[1], color[2], color[3], alpha)
  else
    visual.nameText:SetTextColor(1, 1, 1, alpha)
  end
end

-- Opacidad de la barra (relleno, fondo, maná/energía, nombre y vida). alpha puede ser secreto: solo se
-- pasa a los widgets como canal alfa de su color. El aggro, el rol y las auras no se atenúan.
function UnitButton.PaintFade(visual, alpha)
  visual.fadeAlpha = alpha
  visual.fadeKnown = nil
  visual.background:SetVertexColor(1, 1, 1, alpha)
  UnitButton.PaintName(visual)
  visual.healthText:SetTextColor(1, 1, 1, alpha)
  visual.healthTextTinted = nil
  local fill = visual.fillColor
  if fill then
    visual.healthBar:GetStatusBarTexture():SetVertexColor(fill[1], fill[2], fill[3], alpha)
  end
  local power = visual.powerColor
  if power then
    visual.powerBar:GetStatusBarTexture():SetVertexColor(power.r, power.g, power.b, alpha)
    visual.powerBackground:SetVertexColor(1, 1, 1, alpha)
  end
end

-- Alfa de "vida llena" de una unidad: fullHealthAlpha si está a tope y 1 si no. Con la vida legible se
-- compara; si es secreta, lo decide el cliente con una curva (ver Curves:FullHealthFade). La curva va
-- con la vida predicha, la de UnitHealth y la barra: con la real (usePredicted false) llega tarde, porque
-- UNIT_HEALTH avisa del cambio predicho y la real se pone al día después sin aviso, así que la barra se
-- quedaba atenuada con la vida bajando o opaca a tope.
function UnitButton.FullHealthFade(unit, style)
  local fullAlpha = style.bar.fullHealthAlpha
  if fullAlpha >= 1 then
    return 1
  end
  local health, maximum = UnitHealth(unit), UnitHealthMax(unit)
  if not ns.IsSecret(health) and not ns.IsSecret(maximum) then
    return (maximum > 0 and health >= maximum) and fullAlpha or 1
  end
  if not ns.Curves.IsSupported() then
    return 1
  end
  local color = UnitHealthPercent(unit, true, ns.Curves:FullHealthFade(fullAlpha))
  local _, _, _, alpha = color:GetRGBA()
  return alpha
end

-- role: "TANK", "HEALER", "DAMAGER" o nil. Lo usan las barras reales y la vista previa.
function UnitButton.ShowRole(visual, role, style)
  local atlas = role and UnitButton.ROLE_ATLASES[role]
  if not style.role.show or not atlas or (role == "DAMAGER" and not style.role.showDamager) then
    visual.roleIcon:Hide()
    return
  end
  visual.roleIcon:SetAtlas(atlas)
  visual.roleIcon:Show()
end

-- Arranca o para el parpadeo de un borde (si el cliente tiene animaciones).
function UnitButton.SetBlinking(frame, blinking)
  local pulse = frame.pulse
  if not pulse then
    return
  end
  if blinking then
    if not pulse:IsPlaying() then
      pulse:Play()
    end
  elseif pulse:IsPlaying() then
    pulse:Stop()
    frame:SetAlpha(1)
  end
end

-- status: nivel de amenaza legible (0-3) o nil. Lo usan las barras reales y la vista previa.
function UnitButton.ShowThreat(visual, status, style)
  local level = status or 0
  local border = style.aggro.border and level >= AGGRO_BORDER_LEVEL
  visual.aggroFrame:SetShown(border)
  UnitButton.SetBlinking(visual.aggroFrame, border and style.aggro.blink)
  for position, dot in ipairs(visual.aggroDots) do
    dot:SetShown(style.aggro.dots and level >= position)
  end
end

-- SecureActionButtonTemplate (SecureTemplates.lua:810-811 en Forever) solo actúa en el flanco que dice
-- useOnKeyDown, que por defecto sigue la opción del juego "lanzar al pulsar". Se registran los dos
-- flancos y se fija useOnKeyDown para que el hechizo salga una sola vez, en el momento elegido.
function UnitButton:ApplyClickRegistration(button)
  ns.CombatQueue:Run("clicks:" .. tostring(button), function()
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", Frames().castOnDown == true)
  end)
end

-- Se llama desde la initialConfigFunction de una cabecera o al crear objetivo/foco.
function UnitButton:Init(button, kind)
  if button.healsilus then
    return
  end
  self:BuildVisuals(button)
  button.healsilusKind = kind
  local eventFrame = CreateFrame("Frame", nil, button)
  eventFrame:SetScript("OnEvent", function(_, event)
    UnitButton:OnUnitEvent(button, event)
  end)
  button.healsilusEvents = eventFrame
  button:HookScript("OnAttributeChanged", function(self, name, value)
    if name == "unit" then
      UnitButton:SetUnit(self, value)
    end
  end)
  button:HookScript("OnEnter", function(self)
    UnitButton:ShowTooltip(self)
  end)
  button:HookScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  self.buttons[button] = true
  ns.ClickCast:AdoptButton(button)
  self:ApplyClickRegistration(button)
  ns.Prediction:Attach(button)
  self:SetUnit(button, button:GetAttribute("unit"))
end

-- La cabecera vuelve a dar a cada barra su unidad con cada cambio de grupo (OnAttributeChanged llega aunque sea la
-- misma): con el mismo token y sus avisos ya apuntados no se rehace nada aquí. Quién hay detrás de ese token lo
-- repasa RefreshRoster con GROUP_ROSTER_UPDATE.
function UnitButton:SetUnit(button, unit)
  local same = unit == button.unit and button.healsilusEventsUnit == unit
  button.unit = unit
  if unit and button.healsilusStyleStale then
    button.healsilusStyleStale = nil
    self:ApplyStyle(button)
  end
  if same then
    return
  end
  button.healsilusEventsUnit = unit
  local eventFrame = button.healsilusEvents
  eventFrame:UnregisterAllEvents()
  button.healsilusPowerEvents = false
  if unit then
    for _, event in ipairs((ValidUnitEvents())) do
      eventFrame:RegisterUnitEvent(event, unit)
    end
  end
  self:RefreshUnit(button)
end

-- Lo que hay que rehacer cuando el token de una barra pasa a ser otra persona (otra unidad, o la misma tras un
-- cambio de grupo): sus auras nativas, el override de clics y todo lo que se pinta.
function UnitButton:RefreshUnit(button)
  ns.Containers:SetUnit(button, button.unit)
  ns.DispelOverride:MarkDirty(button)
  self:UpdateAll(button)
end

-- Escucha o deja de escuchar el maná/energía de la barra (POWER_EVENTS) según si enseña su barra de recurso.
local function SetPowerEvents(button, wanted)
  local eventFrame = button.healsilusEvents
  wanted = wanted == true and button.healsilusEventsUnit ~= nil
  if eventFrame == nil or (button.healsilusPowerEvents == true) == wanted then
    return
  end
  button.healsilusPowerEvents = wanted
  local _, powerEvents = ValidUnitEvents()
  for _, event in ipairs(powerEvents) do
    if wanted then
      eventFrame:RegisterUnitEvent(event, button.healsilusEventsUnit)
    else
      eventFrame:UnregisterEvent(event)
    end
  end
end

function UnitButton:UpdateAll(button)
  local unit = button.unit
  if not unit or not UnitExists(unit) then
    ns.Prediction:Hide(button)
    return
  end
  self:UpdateName(button)
  self:UpdateStatus(button)
  self:UpdateResurrect(button)
  self:UpdateFade(button)
  self:UpdateHealth(button)
  self:UpdateColor(button)
  self:UpdateRange(button)
  self:UpdateThreat(button)
  self:UpdateRole(button)
  self:UpdatePower(button)
  ns.Prediction:Update(button)
  ns.MissingBuffs:Evaluate(button)
end

function UnitButton:UpdateName(button)
  local name = UnitName(button.unit)
  button.healsilus.nameText:SetText(name)
end

-- Nombre en verde mientras alguien le lanza una resurrección (como HealBot). Si el juego da el dato como
-- secreto, el color lo elige el cliente (C_CurveUtil.EvaluateColorFromBoolean); si eso no existe o
-- falla, el nombre se queda blanco y el fallo se anota una vez en /ars diag.
UnitButton.RESURRECT_COLOR = { r = 0.25, g = 1, b = 0.25 }
-- El mismo verde como { r, g, b } para visual.nameColor (PaintName lo lee y nadie lo modifica).
local RESURRECT_NAME_COLOR = {
  UnitButton.RESURRECT_COLOR.r, UnitButton.RESURRECT_COLOR.g, UnitButton.RESURRECT_COLOR.b,
}

function UnitButton:SecretResurrectColor(incoming)
  if self.resurrectColorFailed or not (C_CurveUtil and C_CurveUtil.EvaluateColorFromBoolean and CreateColor) then
    return nil
  end
  local ok, result = ns.Protect("UnitButton:ResurrectColor", function()
    local green = UnitButton.RESURRECT_COLOR
    self.resurrectColors = self.resurrectColors or {
      yes = CreateColor(green.r, green.g, green.b, 1),
      no = CreateColor(1, 1, 1, 1),
    }
    local color = C_CurveUtil.EvaluateColorFromBoolean(incoming, self.resurrectColors.yes, self.resurrectColors.no)
    local red, greenValue, blue = color:GetRGB()
    return { red, greenValue, blue }
  end)
  if not ok then
    self.resurrectColorFailed = true
    return nil
  end
  return result
end

function UnitButton:UpdateResurrect(button)
  local visual = button.healsilus
  local incoming = UnitHasIncomingResurrection and UnitHasIncomingResurrection(button.unit)
  if ns.IsSecret(incoming) then
    visual.nameColor = self:SecretResurrectColor(incoming)
  elseif incoming then
    visual.nameColor = RESURRECT_NAME_COLOR
  else
    visual.nameColor = nil
  end
  UnitButton.PaintName(visual)
end

function UnitButton:UpdateHealth(button)
  local unit = button.unit
  local healthBar = button.healsilus.healthBar
  healthBar:SetMinMaxValues(0, UnitHealthMax(unit))
  healthBar:SetValue(UnitHealth(unit))
  self:UpdateHealthText(button)
end

-- Una opacidad legible ya pintada (visual.fadeKnown) no se vuelve a pintar: llega igual en casi cada
-- cambio de vida y repintarla son seis llamadas al cliente. Una secreta se pinta siempre (PaintFade
-- borra fadeKnown) porque no se puede comparar.
local function PaintReadableFade(visual, alpha)
  if visual.fadeKnown == alpha then
    return
  end
  UnitButton.PaintFade(visual, alpha)
  visual.fadeKnown = alpha
end

local function PaintFullHealthFade(visual, unit, style)
  local alpha = UnitButton.FullHealthFade(unit, style)
  if ns.IsSecret(alpha) then
    UnitButton.PaintFade(visual, alpha)
  else
    PaintReadableFade(visual, alpha)
  end
end

-- Muertos y desconectados no están "llenos": siempre opacos. Si el cliente rechaza el alfa secreto, se
-- anota una vez en /ars diag y la opción deja de aplicarse (barras opacas).
-- Sin atenuar a vida llena (fullHealthAlpha 1, lo de serie) no se pregunta nada: opaca.
function UnitButton:UpdateFade(button)
  local visual = button.healsilus
  local style = Style()
  if self.fadeFailed or button.healsilusState or style.bar.fullHealthAlpha >= 1 then
    PaintReadableFade(visual, 1)
    return
  end
  if not ns.Protect("UnitButton:FullHealthFade", PaintFullHealthFade, visual, button.unit, style) then
    self.fadeFailed = true
    UnitButton.PaintFade(visual, 1)
    visual.fadeKnown = 1
  end
end

-- Si el cliente no deja escribir un número de vida (secreto que AbbreviateLargeNumbers rechaza), esa
-- barra pasa a porcentaje hasta el próximo cambio de estilo (el error ya está en /ars diag: lo anota Protect).
function UnitButton:FallBackToPercent(button)
  button.healsilusTextMode = "PERCENT"
  self:UpdateHealthText(button)
end

-- Modos: NONE, DEFICIT (-2,5 mil; vacío con la vida llena), PERCENT (75%), CURRENT (7,5 mil),
-- CURRENT_MAX (7,5 mil / 10 mil) y CURRENT_PERCENT (7,5 mil · 75%). Los números pueden ser secretos
-- en combate: solo se abrevian y se unen en texto, nunca se comparan ni se opera con ellos.
function UnitButton:UpdateHealthText(button)
  local text = button.healsilus.healthText
  -- Muerto o desconectado: el texto de estado ocupa su sitio (pueden ir en el mismo punto sin pisarse).
  if button.healsilusState then
    text:SetText("")
    return
  end
  local mode = button.healsilusTextMode or Style().text.health.mode
  local curvesSupported = ns.Curves.IsSupported()
  if mode == "DEFICIT" and not UnitHealthMissing then
    mode = "PERCENT"
  end
  if mode == "CURRENT_PERCENT" and not curvesSupported then
    mode = "CURRENT"
  end
  if mode == "PERCENT" and not curvesSupported then
    mode = "NONE"
  end
  if mode == "NONE" then
    text:SetText("")
    return
  end
  -- El déficit secreto se vuelve transparente a vida llena (FadeDeficitWhenFull lo tiñe); el resto de textos siguen
  -- la opacidad de la barra, que pinta PaintFade: solo hay que devolverle ese color si se tiñó.
  local visual = button.healsilus
  if visual.healthTextTinted then
    visual.healthTextTinted = nil
    text:SetTextColor(1, 1, 1, visual.fadeAlpha or 1)
  end
  local unit = button.unit
  local percentText
  if mode == "PERCENT" or mode == "CURRENT_PERCENT" then
    percentText = string.format("%.0f%%", UnitHealthPercent(unit, true, ns.Curves:Percent()))
  end
  if mode == "PERCENT" then
    text:SetText(percentText)
    return
  end
  if mode == "DEFICIT" then
    local missing = UnitHealthMissing(unit)
    if not ns.IsSecret(missing) and missing <= 0 then
      text:SetText("")
      return
    end
    local ok, abbreviated = ns.Protect("UnitButton:DeficitText", AbbreviateLargeNumbers, missing)
    if not ok then
      self:FallBackToPercent(button)
      return
    end
    text:SetText("-" .. abbreviated)
    if ns.IsSecret(missing) then
      self:FadeDeficitWhenFull(button)
    end
    return
  end
  -- Abreviar y unir textos secretos va protegido: si el cliente lo rechaza, la barra pasa a porcentaje.
  local ok, result = ns.Protect("UnitButton:HealthNumberText", UnitButton.HealthNumberText, mode, unit, percentText)
  if not ok then
    self:FallBackToPercent(button)
    return
  end
  text:SetText(result)
end

-- Con la vida secreta no se sabe si falta algo: el color del texto sale de una curva que el cliente
-- evalúa con la vida predicha (la misma de la barra, del número y de UNIT_HEALTH) y lo deja transparente
-- cuando la unidad está a tope.
-- Si el cliente no lo permite, se anota una vez en /ars diag y se deja de intentar.
local function PaintDeficitFade(button)
  local color = UnitHealthPercent(button.unit, true, ns.Curves:DeficitVisibility())
  local visual = button.healsilus
  visual.healthText:SetTextColor(color:GetRGBA())
  visual.healthTextTinted = true
end

function UnitButton:FadeDeficitWhenFull(button)
  if self.deficitFadeFailed or not ns.Curves.IsSupported() then
    return
  end
  if not ns.Protect("UnitButton:DeficitFade", PaintDeficitFade, button) then
    self.deficitFadeFailed = true
  end
end

-- Texto de los modos con número de vida (CURRENT, CURRENT_MAX, CURRENT_PERCENT).
function UnitButton.HealthNumberText(mode, unit, percentText)
  local current = AbbreviateLargeNumbers(UnitHealth(unit))
  if mode == "CURRENT_MAX" then
    return current .. " / " .. AbbreviateLargeNumbers(UnitHealthMax(unit))
  end
  if mode == "CURRENT_PERCENT" then
    return current .. " · " .. percentText
  end
  return current
end

-- Al morir o revivir cambian los iconos visibles y el override de clics (resucitar con un clic). Devuelve true si
-- cambió el estado (muerta, desconectada o ninguno).
function UnitButton:UpdateStatus(button)
  local previous = button.healsilusState
  self:ReadStatus(button)
  if previous == button.healsilusState then
    return false
  end
  ns.Containers:UpdateVisibility(button)
  ns.DispelOverride:MarkDirty(button)
  return true
end

-- Se mira en cada cambio de vida: el texto solo se escribe cuando cambia.
local function ShowStatusText(button, text)
  if button.healsilusStatusText ~= text then
    button.healsilusStatusText = text
    button.healsilus.statusText:SetText(text)
  end
end

function UnitButton:ReadStatus(button)
  local unit = button.unit
  local connected = UnitIsConnected(unit)
  local dead = UnitIsDeadOrGhost(unit)
  if ns.IsSecret(connected) or ns.IsSecret(dead) then
    button.healsilusState = nil
    ShowStatusText(button, "")
    return
  end
  if not connected then
    button.healsilusState = "OFFLINE"
    ShowStatusText(button, L.STATUS_OFFLINE)
  elseif dead then
    button.healsilusState = "DEAD"
    ShowStatusText(button, L.STATUS_DEAD)
  else
    button.healsilusState = nil
    ShowStatusText(button, "")
  end
end

function UnitButton:UpdateColor(button)
  local visual = button.healsilus
  if button.healsilusState then
    local color = ns.Media.OFFLINE_COLOR
    UnitButton.PaintFill(visual, color.r, color.g, color.b)
    return
  end
  -- Le falta un buff tuyo: solo fuera de combate, como HealBot (en combate manda la vida).
  local buffs = ns.Profiles.active.buffs
  local missing = button.healsilusMissing
  if buffs.colorBar and missing and #missing > 0 and not ns.CombatQueue:InCombat() then
    local color = buffs.barColor
    UnitButton.PaintFill(visual, color.r, color.g, color.b)
    return
  end
  if Style().bar.colorMode == "HEALTH" and ns.Curves.IsSupported() then
    local color = UnitHealthPercent(button.unit, true, ns.Curves:HealthColor(Style().bar))
    UnitButton.PaintFill(visual, color:GetRGB())
    return
  end
  if button.healsilusKind == "pets" then
    local color = ns.Media.PET_COLOR
    UnitButton.PaintFill(visual, color.r, color.g, color.b)
    return
  end
  local _, classToken = UnitClass(button.unit)
  UnitButton.PaintFill(visual, ns.Media.ClassColor(classToken))
end

-- ¿Está la unidad en tu grupo o banda (o es la mascota de alguien que lo está)? Las barras de las
-- cabeceras (party1, raid12, raidpet3…) siempre lo están; objetivo y foco se preguntan al juego. Un
-- valor secreto o una API que falte cuenta como "sí": entonces manda UnitInRange, como en el grupo.
function UnitButton.IsGroupUnit(unit)
  if string.find(unit, "^party") or string.find(unit, "^raid") then
    return true
  end
  if not UnitPlayerOrPetInParty or not UnitPlayerOrPetInRaid then
    return true
  end
  local inParty, inRaid = UnitPlayerOrPetInParty(unit), UnitPlayerOrPetInRaid(unit)
  if ns.IsSecret(inParty) or ns.IsSecret(inRaid) then
    return true
  end
  return inParty == true or inRaid == true
end

-- Hechizo para medir la distancia a quien no está en tu grupo: el del clic izquierdo (o el primer clic
-- sin modificador que lance un hechizo). nil si no hay ninguno.
function UnitButton.RangeSpell()
  local bindings = ns.Profiles.active.bindings
  for _, mouseButton in ipairs(ns.MOUSE_BUTTONS) do
    local binding = bindings[mouseButton]
    if binding and binding.kind == "spell" then
      local name = ns.Spells:GetName(binding.spellID)
      if name then
        return name
      end
    end
  end
  return nil
end

-- UnitInRange solo sabe de tu grupo: para un objetivo o un foco de fuera (otro jugador al que le das
-- al botón de objetivo), el juego devuelve "fuera de alcance" aunque lo tengas al lado. A esos se les
-- mide con el alcance de tu hechizo; si no se puede saber, la barra se ve entera.
function UnitButton:UpdateOutsiderRange(button, fadedAlpha)
  local spell = UnitButton.RangeSpell()
  local inRange = spell and C_Spell and C_Spell.IsSpellInRange and C_Spell.IsSpellInRange(spell, button.unit)
  if ns.IsSecret(inRange) then
    if self.alphaFromBooleanWorks then
      button:SetAlphaFromBoolean(inRange, 1, fadedAlpha)
    else
      button:SetAlpha(1)
    end
    return
  end
  if inRange == false or inRange == 0 then
    button:SetAlpha(fadedAlpha)
    return
  end
  button:SetAlpha(1)
end

-- Barras de fuera del grupo que se vuelven a medir cada RANGE_CHECK_SECONDS: el juego no avisa con
-- UNIT_IN_RANGE_UPDATE para ellas.
UnitButton.RANGE_CHECK_SECONDS = 0.5
UnitButton.outsiders = {}

local function WatchOutsidersTick(watcher, elapsed)
  watcher.elapsed = watcher.elapsed + elapsed
  if watcher.elapsed < UnitButton.RANGE_CHECK_SECONDS then
    return
  end
  watcher.elapsed = 0
  UnitButton:CheckOutsiders()
end

-- El reloj solo corre mientras haya alguna barra de fuera del grupo que vigilar.
function UnitButton:WatchOutsider(button, watched)
  if (self.outsiders[button] == true) == (watched == true) then
    return
  end
  self.outsiders[button] = watched and true or nil
  local frame = self.rangeFrame
  if not frame then
    frame = CreateFrame("Frame")
    frame.elapsed = 0
    self.rangeFrame = frame
  end
  local running = next(self.outsiders) ~= nil
  if running ~= (frame.running == true) then
    frame.running = running
    frame.elapsed = 0
    frame:SetScript("OnUpdate", running and WatchOutsidersTick or nil)
  end
end

function UnitButton:CheckOutsiders()
  for button in pairs(self.outsiders) do
    if button.unit and UnitExists(button.unit) then
      self:UpdateRange(button)
    else
      self:WatchOutsider(button, false)
    end
  end
end

function UnitButton:UpdateRange(button)
  local unit = button.unit
  local fadedAlpha = Style().bar.outOfRangeAlpha
  local isPlayer = UnitIsUnit(unit, "player")
  if not ns.IsSecret(isPlayer) and isPlayer then
    self:WatchOutsider(button, false)
    button:SetAlpha(1)
    return
  end
  if not UnitButton.IsGroupUnit(unit) then
    self:WatchOutsider(button, true)
    self:UpdateOutsiderRange(button, fadedAlpha)
    return
  end
  self:WatchOutsider(button, false)
  local inRange, checked = UnitInRange(unit)
  if not ns.IsSecret(checked) and not checked then
    button:SetAlpha(1)
    return
  end
  if ns.IsSecret(inRange) then
    if self.alphaFromBooleanWorks then
      button:SetAlphaFromBoolean(inRange, 1, fadedAlpha)
    else
      button:SetAlpha(1)
    end
    return
  end
  button:SetAlpha(inRange and 1 or fadedAlpha)
end

-- En zonas o combates restringidos la amenaza llega como secreto: no se puede comparar ni convertir
-- en puntos, así que se oculta (lo mismo hace HealBot en Forever). /ars diag dice si se puede leer.
function UnitButton:UpdateThreat(button)
  local status = UnitThreatSituation(button.unit)
  if ns.IsSecret(status) then
    status = nil
  end
  UnitButton.ShowThreat(button.healsilus, status, Style())
end

-- El rol también puede ser secreto (identidad restringida): entonces cuenta como desconocido (nil).
local ReadableRole = ns.ReadableRole

function UnitButton:UpdateRole(button)
  UnitButton.ShowRole(button.healsilus, ReadableRole(button.unit), Style())
end

-- Maná, ira, energía…: el tipo decide el color (si es secreto, color de maná) y los valores, que pueden
-- ser secretos en combate, van directos a la barra sin compararlos.
function UnitButton:UpdatePower(button)
  local visual = button.healsilus
  local style = Style()
  local token
  local wanted = UnitButton.WantsPower(style, ReadableRole(button.unit))
  if wanted then
    local _
    _, token = UnitPowerType(button.unit)
    if ns.IsSecret(token) then
      token = nil
    end
    wanted = UnitButton.WantsPowerType(style, token)
  end
  UnitButton.ShowPowerBar(visual, wanted, style.power.thickness)
  SetPowerEvents(button, wanted)
  if not wanted then
    return
  end
  UnitButton.PaintPower(visual, token)
  self:UpdatePowerValue(button)
end

function UnitButton:UpdatePowerValue(button)
  local visual = button.healsilus
  if not visual.powerShown then
    return
  end
  visual.powerBar:SetMinMaxValues(0, UnitPowerMax(button.unit))
  visual.powerBar:SetValue(UnitPower(button.unit))
end

-- Solo el valor, para UNIT_POWER_UPDATE (llega a cada tic de maná de cada barra): el máximo cambia con
-- UNIT_MAXPOWER, al cambiar de recurso (UpdatePower) y al cambiar de unidad (UpdateAll).
function UnitButton:UpdatePowerCurrent(button)
  local visual = button.healsilus
  if not visual.powerShown then
    return
  end
  visual.powerBar:SetValue(UnitPower(button.unit))
end

-- Comprueba en un marco de prueba que SetAlphaFromBoolean existe y aplica los dos valores.
function UnitButton:ProbeAlphaFromBoolean()
  local probe = CreateFrame("Frame", nil, UIParent)
  local ok, works = ns.Protect("UnitButton:ProbeAlphaFromBoolean", function()
    probe:SetAlphaFromBoolean(false, 1, 0.25)
    if math.abs(probe:GetAlpha() - 0.25) > 0.01 then
      return false
    end
    probe:SetAlphaFromBoolean(true, 1, 0.25)
    return math.abs(probe:GetAlpha() - 1) <= 0.01
  end)
  probe:Hide()
  self.alphaFromBooleanWorks = ok and works == true
  return self.alphaFromBooleanWorks
end

function UnitButton:ShowTooltip(button)
  if not button.unit then
    return
  end
  GameTooltip_SetDefaultAnchor(GameTooltip, button)
  GameTooltip:SetUnit(button.unit)
  local missing = button.healsilusMissing
  if missing and #missing > 0 and not ns.CombatQueue:InCombat() then
    GameTooltip:AddLine(string.format(L.TOOLTIP_MISSING_BUFFS, table.concat(missing, ", ")),
      MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3])
  end
  GameTooltip:Show()
end

-- El color de la barra solo depende de la vida con colorMode HEALTH; si no, de la clase, del estado y de los buffs que
-- faltan, que se repintan por su lado (UpdateStatus devuelve si cambió; MissingBuffs:Render; RecolorAll).
local function UpdateHealthEvent(button)
  local stateChanged = UnitButton:UpdateStatus(button)
  UnitButton:UpdateFade(button)
  UnitButton:UpdateHealth(button)
  if stateChanged or Style().bar.colorMode == "HEALTH" then
    UnitButton:UpdateColor(button)
  end
  ns.Prediction:Update(button)
end

-- Conexión y banderas (UNIT_FLAGS llega a menudo, también al entrar o salir de combate cada uno): solo cambia algo
-- si cambia el estado.
local function UpdateStatusEvent(button)
  if not UnitButton:UpdateStatus(button) then
    return
  end
  UnitButton:UpdateFade(button)
  UnitButton:UpdateHealthText(button)
  UnitButton:UpdateColor(button)
end

local HANDLERS = {
  UNIT_HEALTH = UpdateHealthEvent,
  UNIT_MAXHEALTH = UpdateHealthEvent,
  -- El nombre y la clase de quien acaba de entrar pueden llegar después de su unidad: también el color de clase.
  UNIT_NAME_UPDATE = function(button)
    UnitButton:UpdateName(button)
    UnitButton:UpdateColor(button)
  end,
  UNIT_CONNECTION = UpdateStatusEvent,
  UNIT_FLAGS = UpdateStatusEvent,
  UNIT_THREAT_SITUATION_UPDATE = function(button)
    UnitButton:UpdateThreat(button)
  end,
  UNIT_THREAT_LIST_UPDATE = function(button)
    UnitButton:UpdateThreat(button)
  end,
  -- Al acercarse, la unidad vuelve a estar a la vista: lejos el cliente no tiene sus auras y no se
  -- sabía si le faltaba algún buff (ver MissingBuffs.IsVisible).
  UNIT_IN_RANGE_UPDATE = function(button)
    UnitButton:UpdateRange(button)
    ns.MissingBuffs:MarkDirty(button)
  end,
  UNIT_HEAL_PREDICTION = function(button)
    ns.Prediction:Update(button)
  end,
  UNIT_ABSORB_AMOUNT_CHANGED = function(button)
    ns.Prediction:Update(button)
  end,
  -- En combate no se leen auras (ni buffs que faltan ni override de clics) y al salir los dos lo repasan todo: el
  -- aviso más frecuente de una banda en combate no hace nada.
  UNIT_AURA = function(button)
    if ns.CombatQueue:InCombat() then
      return
    end
    ns.MissingBuffs:MarkDirty(button)
    ns.DispelOverride:MarkDirty(button)
  end,
  UNIT_POWER_UPDATE = function(button)
    UnitButton:UpdatePowerCurrent(button)
  end,
  UNIT_MAXPOWER = function(button)
    UnitButton:UpdatePowerValue(button)
  end,
  -- Cambia el tipo de recurso (un druida que pasa a felino usa energía; a oso, ira).
  UNIT_DISPLAYPOWER = function(button)
    UnitButton:UpdatePower(button)
  end,
  -- Alguien empieza o deja de lanzarle una resurrección.
  INCOMING_RESURRECT_CHANGED = function(button)
    UnitButton:UpdateResurrect(button)
  end,
}

function UnitButton:OnUnitEvent(button, event)
  local handler = HANDLERS[event]
  if handler and button.unit then
    handler(button)
  end
end

function UnitButton:UpdateAllButtons()
  for button in pairs(self.buttons) do
    self:UpdateAll(button)
  end
end

-- Objetivo y foco cambian de entidad sin cambiar de token.
function UnitButton:UpdateUnitToken(token)
  for button in pairs(self.buttons) do
    if button.unit == token then
      ns.Containers:SetUnit(button, token)
      self:UpdateAll(button)
    end
  end
end

function UnitButton:ApplyVisualSettings()
  for button in pairs(self.buttons) do
    button.healsilusTextMode = nil
    button.healsilusStyleStale = nil
    self:ApplyStyle(button)
    self:ApplyClickRegistration(button)
    self:UpdateAll(button)
  end
end

-- Lo que depende del estilo en una barra con unidad: colores, opacidades, textos, rol, aggro y maná.
-- No relee auras ni toca atributos seguros.
function UnitButton:RefreshLook(button)
  local unit = button.unit
  if not unit or not UnitExists(unit) then
    return
  end
  self:UpdateFade(button)
  self:UpdateHealthText(button)
  self:UpdateColor(button)
  self:UpdateRange(button)
  self:UpdateThreat(button)
  self:UpdateRole(button)
  self:UpdatePower(button)
end

-- Un cambio del estilo activo desde la ventana: se repintan las barras con unidad y las demás (los
-- botones de reserva de las cabeceras, ocultos) se repintan cuando reciban una.
function UnitButton:ApplyStyleSettings()
  for button in pairs(self.buttons) do
    button.healsilusTextMode = nil
    if button.unit then
      button.healsilusStyleStale = nil
      self:ApplyStyle(button)
      self:RefreshLook(button)
    else
      button.healsilusStyleStale = true
    end
  end
end

-- "Lanzar al pulsar" es lo único de la sección frames que va en cada botón.
function UnitButton:ApplyClickRegistrationAll()
  for button in pairs(self.buttons) do
    self:ApplyClickRegistration(button)
  end
end

-- Cambio de grupo o de zona: detrás de cada token puede haber otra persona (raid3 es otro tras un GROUP_ROSTER_UPDATE).
function UnitButton:RefreshRoster()
  for button in pairs(self.buttons) do
    if button.unit then
      self:RefreshUnit(button)
    end
  end
end

function UnitButton:Initialize()
  self:ProbeAlphaFromBoolean()
  ns.Events:RegisterGameEvent("GROUP_ROSTER_UPDATE", function()
    UnitButton:RefreshRoster()
  end)
  ns.Events:RegisterGameEvent("PLAYER_ENTERING_WORLD", function()
    UnitButton:RefreshRoster()
  end)
  ns.Events:RegisterGameEvent("PLAYER_TARGET_CHANGED", function()
    UnitButton:UpdateUnitToken("target")
  end)
  ns.Events:RegisterGameEvent("PLAYER_FOCUS_CHANGED", function()
    UnitButton:UpdateUnitToken("focus")
  end)
  -- El rol decide el icono y, con "solo sanadores", si se ve la barra de maná.
  ns.Events:RegisterGameEvent("PLAYER_ROLES_ASSIGNED", function()
    for button in pairs(UnitButton.buttons) do
      if button.unit then
        UnitButton:UpdateRole(button)
        UnitButton:UpdatePower(button)
      end
    end
  end)
end

ns.Events:Register("PROFILE_CHANGED", function()
  UnitButton:ApplyVisualSettings()
end)

ns.Events:Register("STYLE_CHANGED", function()
  UnitButton:ApplyVisualSettings()
end)

local function RecolorAll()
  for button in pairs(UnitButton.buttons) do
    if button.unit then
      UnitButton:UpdateColor(button)
    end
  end
end

-- El estado de combate lo lleva CombatQueue (cambia antes de estos avisos).
ns.Events:Register("COMBAT_STARTED", RecolorAll)
ns.Events:Register("COMBAT_ENDED", RecolorAll)

ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "frames" then
    UnitButton:ApplyClickRegistrationAll()
  elseif section == "style" then
    UnitButton:ApplyStyleSettings()
  end
end)
