-- Estilo vanilla: las ventanas y controles de la interfaz original de WoW (1.x), copiados de las plantillas de
-- Blizzard (rama classic_era de wow-ui-source) con sus texturas, recortes, tamaños y colores de letra. Solo usa
-- texturas que Forever también usa en su propia interfaz (rama forever), salvo la cabecera del diálogo
-- (UI-DialogBox-Header), que Forever solo nombra en sus ficheros de otras ediciones: si faltara, el título se ve igual
-- encima del borde. Recetas y procedencia de cada número: docs/superpowers/specs/2026-12-10-vanilla-recipes.md.
-- La colocación de las ventanas no cambia: solo la piel.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme

local DIALOG_BORDER = "Interface\\DialogFrame\\UI-DialogBox-Border"
local DIALOG_HEADER = "Interface\\DialogFrame\\UI-DialogBox-Header"
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local TOOLTIP_BACKGROUND = "Interface\\Tooltips\\UI-Tooltip-Background"
local PANEL_BUTTON = "Interface\\Buttons\\UI-Panel-Button-"
local CHECKBOX = "Interface\\Buttons\\UI-CheckBox-"
local DROPDOWN_FRAME = "Interface\\Glues\\CharacterCreate\\CharacterCreate-LabelFrame"
local DROPDOWN_ARROW = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-"
local INPUT_BORDER = "Interface\\Common\\Common-Input-Border"
local QUICKSLOT = "Interface\\Buttons\\UI-Quickslot2"
local EMPTY_SLOT = "Interface\\Buttons\\UI-EmptySlot-Disabled"
local SQUARE_HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square"
local ICON_FRAME = "Interface\\Common\\WhiteIconFrame"

-- BACKDROP_DARK_DIALOG_32_32 (Backdrop.lua): el diálogo oscuro, como la lista de los menús desplegables.
local DIALOG_BACKDROP = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = DIALOG_BORDER,
  tile = true, tileEdge = true, tileSize = 32, edgeSize = 32,
  insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
-- Recuadro de opciones: el borde y el fondo del tooltip, de 16 px (como ChatConfigBoxTemplate de Classic).
local BOX_BACKDROP = {
  bgFile = TOOLTIP_BACKGROUND, edgeFile = TOOLTIP_BORDER,
  tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
  insets = { left = 5, right = 5, top = 5, bottom = 5 },
}
-- Borde fino de un cuadro de color: el del tooltip a la mitad.
local SWATCH_BACKDROP = { edgeFile = TOOLTIP_BORDER, edgeSize = 8 }
-- BACKDROP_SLIDER_8_8 (Backdrop.lua): el riel del deslizador de las opciones.
local SLIDER_BACKDROP = {
  bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
  tile = true, tileEdge = true, tileSize = 8, edgeSize = 8,
  insets = { left = 3, right = 3, top = 6, bottom = 6 },
}
local CELL_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8" }

-- Colores de letra de FontStyles.xml: GameFontNormal (dorado), GameFontHighlight (blanco) y GameFontDisable (gris).
local GOLD = { 1, 0.82, 0, 1 }
local WHITE = { 1, 1, 1, 1 }
local GRAY = { 0.5, 0.5, 0.5, 1 }

local COLORS = {
  window = { 0, 0, 0, 1 },
  sidebar = { 0, 0, 0, 1 },
  card = { 0, 0, 0, 1 },
  control = { 0.15, 0.15, 0.15, 1 },
  controlHover = { 0.3, 0.3, 0.3, 1 },
  -- Borde de los recuadros: TOOLTIP_DEFAULT_COLOR con alfa 0,5 (ChatConfigFrame.xml de Classic).
  border = { 1, 1, 1, 0.5 },
  accent = GOLD,
  accentSoft = { 1, 0.82, 0, 0.16 },
  hover = { 1, 1, 1, 0.1 },
  danger = { 1, 0.1, 0.1, 1 },
  badge = { 1, 0.5, 0.25, 1 },
  text = WHITE,
  heading = GOLD,
  muted = WHITE,
  dim = GRAY,
  -- Fondo de los recuadros de opciones: 0,27 de gris (ChatConfigFrame.xml de Classic).
  section = { 0.27, 0.27, 0.27, 1 },
  sectionBorder = { 1, 1, 1, 0.5 },
  pickerBoard = { 0, 0, 0, 1 },
}

local function Values(color)
  return color[1], color[2], color[3], color[4]
end

-- Cada plantilla de texto con el color que tiene en la interfaz original.
local LABEL_COLORS = {
  GameFontNormal = GOLD,
  GameFontNormalSmall = GOLD,
  GameFontNormalLarge = GOLD,
  GameFontHighlight = WHITE,
  GameFontHighlightSmall = WHITE,
  GameFontDisableSmall = GRAY,
}

local function Box(frame, background, border)
  frame:SetBackdrop(BOX_BACKDROP)
  frame:SetBackdropColor(Values(background))
  frame:SetBackdropBorderColor(Values(border))
end

local function Enabled(frame)
  return not (frame.IsEnabled and frame:IsEnabled() == false)
end

-- Encaja una textura alrededor de un marco como en ItemButtonTemplate, donde el arte de 37 px de botón mide más
-- (ratio: tamaño del arte / 37) y baja 1 px. Solo se recoloca si el marco cambió de ancho (las bolsas cambian el
-- tamaño de sus casillas).
local SLOT_SIZE = 37
local function FitAround(texture, owner, artSize)
  local width = owner:GetWidth()
  if type(width) ~= "number" or width <= 0 then
    width = SLOT_SIZE
  end
  if rawget(texture, "arsilusFitWidth") == width then
    return
  end
  texture.arsilusFitWidth = width
  local extra = width * (artSize / SLOT_SIZE - 1) / 2
  texture:ClearAllPoints()
  texture:SetPoint("TOPLEFT", owner, "TOPLEFT", -extra, extra - 1)
  texture:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", extra, -extra - 1)
end

local skins = {}

-- Texto: el color de su plantilla en la interfaz original, o el de la paleta si se tiñó a mano.
skins.label = {
  apply = function(label, options)
    local color = options.color and COLORS[options.color] or LABEL_COLORS[options.template]
    if color then
      label:SetTextColor(Values(color))
    end
  end,
}

skins.line = {
  apply = function(line, options)
    line:SetColorTexture(Values(COLORS[options.color]))
  end,
}

-- Ventana: diálogo oscuro con su borde de 32 px. Con header, la cabecera dorada encima del borde (como la de
-- ColorPickerFrame: 256 × 64, arriba en el centro y 12 px por encima) con el título en GameFontNormal 14 px por debajo
-- de su borde de arriba; sin header, el título se queda en su sitio, en dorado.
skins.window = {
  apply = function(frame, options)
    frame:SetBackdrop(DIALOG_BACKDROP)
    frame:SetBackdropColor(1, 1, 1, 1)
    frame:SetBackdropBorderColor(1, 1, 1, 1)
    local title = options.title
    if not options.header then
      if title then
        title:ClearAllPoints()
        for _, point in ipairs(options.titlePoints or {}) do
          title:SetPoint(point[1], point[2], point[3], point[4], point[5])
        end
        title:SetTextColor(Values(GOLD))
      end
      return
    end
    local header = Theme.Piece(frame, "header", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetTexture(DIALOG_HEADER)
      texture:SetSize(256, 64)
      texture:SetPoint("TOP", owner, "TOP", 0, 12)
      return texture
    end)
    if title then
      title:ClearAllPoints()
      title:SetPoint("TOP", header, "TOP", 0, -14)
      title:SetTextColor(Values(GOLD))
    elseif options.headerText then
      local text = Theme.Piece(frame, "headerText", function(owner)
        local fontString = owner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fontString:SetPoint("TOP", header, "TOP", 0, -14)
        return fontString
      end)
      text:SetText(options.headerText)
      text:SetTextColor(Values(GOLD))
    end
  end,
}

-- Barra lateral de la ventana de opciones: un recuadro dentro del borde del diálogo (que mide 12 px), del alto de la
-- ventana.
local SIDEBAR_INSET = 12
skins.sidebar = {
  apply = function(frame)
    local window = frame:GetParent()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", window, "TOPLEFT", SIDEBAR_INSET, -SIDEBAR_INSET)
    frame:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", SIDEBAR_INSET, SIDEBAR_INSET)
    Box(frame, COLORS.sidebar, COLORS.border)
  end,
}

skins.card = {
  apply = function(frame)
    Box(frame, COLORS.card, COLORS.border)
  end,
}

-- Recuadro de opciones con título (Widgets.Section): como ChatConfigBoxTemplate, con su título dentro, en su sitio.
skins.section = {
  apply = function(frame)
    Box(frame, COLORS.section, COLORS.sectionBorder)
  end,
}

-- Campo de texto de una línea: Common-Input-Border en tres trozos (InputBoxTemplate de Classic), sin el margen de 5 px
-- de la izquierda porque el campo ya deja 8 px antes del texto.
skins.input = {
  apply = function(box)
    box:SetBackdrop(nil)
    local left = Theme.Piece(box, "left", function(owner)
      local texture = owner:CreateTexture(nil, "BACKGROUND")
      texture:SetTexture(INPUT_BORDER)
      texture:SetTexCoord(0, 0.0625, 0, 0.625)
      texture:SetSize(8, 20)
      texture:SetPoint("LEFT", owner, "LEFT", 0, 0)
      return texture
    end)
    local right = Theme.Piece(box, "right", function(owner)
      local texture = owner:CreateTexture(nil, "BACKGROUND")
      texture:SetTexture(INPUT_BORDER)
      texture:SetTexCoord(0.9375, 1, 0, 0.625)
      texture:SetSize(8, 20)
      texture:SetPoint("RIGHT", owner, "RIGHT", 0, 0)
      return texture
    end)
    Theme.Piece(box, "middle", function(owner)
      local texture = owner:CreateTexture(nil, "BACKGROUND")
      texture:SetTexture(INPUT_BORDER)
      texture:SetTexCoord(0.0625, 0.9375, 0, 0.625)
      texture:SetHeight(20)
      texture:SetPoint("LEFT", left, "RIGHT", 0, 0)
      texture:SetPoint("RIGHT", right, "LEFT", 0, 0)
      return texture
    end)
  end,
}

-- Fondo del texto largo: un recuadro negro.
skins.field = {
  apply = function(frame)
    Box(frame, COLORS.window, COLORS.border)
  end,
}

-- Botón de panel (UIPanelButtonTemplate): UI-Panel-Button en tres trozos de 12 px, el de pulsado mientras se pulsa (y
-- en el elegido de un grupo), el apagado si no se puede pulsar, y el brillo encima con el ratón. Letra dorada que se
-- vuelve blanca con el ratón; en el tamaño pequeño, para que los textos quepan en los mismos botones.
local BUTTON_LEFT = { 0, 0.09375, 0, 0.6875 }
local BUTTON_MIDDLE = { 0.09375, 0.53125, 0, 0.6875 }
local BUTTON_RIGHT = { 0.53125, 0.625, 0, 0.6875 }

local function ApplyButton(button)
  button:SetBackdrop(nil)
  button:SetNormalFontObject("GameFontNormalSmall")
  button:SetHighlightFontObject("GameFontHighlightSmall")
  button:SetDisabledFontObject("GameFontDisableSmall")
  local left = Theme.Piece(button, "left", function(owner)
    local texture = owner:CreateTexture(nil, "BACKGROUND")
    texture:SetTexCoord(Values(BUTTON_LEFT))
    texture:SetWidth(12)
    texture:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
    texture:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 0, 0)
    return texture
  end)
  local right = Theme.Piece(button, "right", function(owner)
    local texture = owner:CreateTexture(nil, "BACKGROUND")
    texture:SetTexCoord(Values(BUTTON_RIGHT))
    texture:SetWidth(12)
    texture:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, 0)
    texture:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0)
    return texture
  end)
  Theme.Piece(button, "middle", function(owner)
    local texture = owner:CreateTexture(nil, "BACKGROUND")
    texture:SetTexCoord(Values(BUTTON_MIDDLE))
    texture:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    texture:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    return texture
  end)
  Theme.Piece(button, "highlight", function(owner)
    local texture = owner:CreateTexture(nil, "OVERLAY")
    texture:SetTexture(PANEL_BUTTON .. "Highlight")
    texture:SetTexCoord(0, 0.625, 0, 0.6875)
    texture:SetBlendMode("ADD")
    texture:SetAllPoints(owner)
    return texture
  end)
end

local function PaintButton(button)
  local enabled = Enabled(button)
  local down = button.pressed == true or button.selected == true
  local file
  if enabled then
    file = down and "Down" or "Up"
  else
    file = down and "Disabled-Down" or "Disabled"
  end
  for _, name in ipairs({ "left", "middle", "right" }) do
    Theme.Existing(button, name):SetTexture(PANEL_BUTTON .. file)
  end
  Theme.Existing(button, "highlight"):SetShown(enabled and (button.hovered == true or button.selected == true))
end

skins.button = {
  apply = ApplyButton,
  paint = PaintButton,
}

-- Botón de cerrar de las bolsas: el de las ventanas de Forever (UIPanelCloseButton, atlas RedButton-Exit de 24 px).
-- El de la interfaz original (UI-Panel-MinimizeButton-Up y -Down) Forever no lo usa en ninguna parte.
skins.close = {
  apply = function(button)
    button:SetBackdrop(nil)
    button:SetText("")
    Theme.Piece(button, "art", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetSize(24, 24)
      texture:SetPoint("CENTER", owner, "CENTER", 0, 0)
      return texture
    end)
    Theme.Piece(button, "highlight", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY")
      texture:SetAtlas("RedButton-Highlight")
      texture:SetBlendMode("ADD")
      texture:SetSize(24, 24)
      texture:SetPoint("CENTER", owner, "CENTER", 0, 0)
      return texture
    end)
  end,
  paint = function(button)
    local atlas = "RedButton-Exit"
    if not Enabled(button) then
      atlas = "RedButton-Exit-Disabled"
    elseif button.pressed then
      atlas = "RedButton-exit-pressed"
    end
    Theme.Existing(button, "art"):SetAtlas(atlas)
    Theme.Existing(button, "highlight"):SetShown(button.hovered == true and Enabled(button))
  end,
}

-- Desplegable (UIDropDownMenuTemplate de Classic): CharacterCreate-LabelFrame en tres trozos de 64 px de alto, la
-- flecha del chat de 24 px a la derecha y el texto blanco pequeño ajustado a la derecha, 43 px antes del borde del
-- trozo derecho. Los trozos de los lados tienen 17 px transparentes por fuera: sobresalen eso del botón.
local DROPDOWN_OVERHANG = 17
skins.dropdown = {
  apply = function(button)
    button:SetBackdrop(nil)
    button:SetNormalFontObject("GameFontHighlightSmall")
    button:SetHighlightFontObject("GameFontHighlightSmall")
    button:SetDisabledFontObject("GameFontDisableSmall")
    local left = Theme.Piece(button, "left", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetTexture(DROPDOWN_FRAME)
      texture:SetTexCoord(0, 0.1953125, 0, 1)
      texture:SetSize(25, 64)
      texture:SetPoint("LEFT", owner, "LEFT", -DROPDOWN_OVERHANG, 1)
      return texture
    end)
    local right = Theme.Piece(button, "right", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetTexture(DROPDOWN_FRAME)
      texture:SetTexCoord(0.8046875, 1, 0, 1)
      texture:SetSize(25, 64)
      texture:SetPoint("RIGHT", owner, "RIGHT", DROPDOWN_OVERHANG, 1)
      return texture
    end)
    Theme.Piece(button, "middle", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetTexture(DROPDOWN_FRAME)
      texture:SetTexCoord(0.1953125, 0.8046875, 0, 1)
      texture:SetHeight(64)
      texture:SetPoint("LEFT", left, "RIGHT", 0, 0)
      texture:SetPoint("RIGHT", right, "LEFT", 0, 0)
      return texture
    end)
    local arrow = Theme.Piece(button, "arrow", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY")
      texture:SetSize(24, 24)
      texture:SetPoint("TOPRIGHT", right, "TOPRIGHT", -16, -18)
      return texture
    end)
    Theme.Piece(button, "arrowHighlight", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY", nil, 1)
      texture:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
      texture:SetBlendMode("ADD")
      texture:SetAllPoints(arrow)
      return texture
    end)
    local caption = button.caption
    caption:ClearAllPoints()
    caption:SetPoint("LEFT", button, "LEFT", 8, 3)
    caption:SetPoint("RIGHT", right, "RIGHT", -43, 2)
    caption:SetJustifyH("RIGHT")
  end,
  paint = function(button)
    local file = "Up"
    if not Enabled(button) then
      file = "Disabled"
    elseif button.pressed then
      file = "Down"
    end
    Theme.Existing(button, "arrow"):SetTexture(DROPDOWN_ARROW .. file)
    Theme.Existing(button, "arrowHighlight"):SetShown(button.hovered == true and Enabled(button))
  end,
}

-- Casilla (OptionsSmallCheckButtonTemplate): UI-CheckBox de 26 px, centrada en la casilla de siempre, con el visto, el
-- de pulsado y el brillo; su texto en dorado.
local CHECKBOX_SIZE = 26
local function CheckboxPiece(name, layer, file, blend)
  return function(checkbox)
    return Theme.Piece(checkbox, name, function(owner)
      local texture = owner:CreateTexture(nil, layer)
      if file then
        texture:SetTexture(CHECKBOX .. file)
      end
      if blend then
        texture:SetBlendMode(blend)
      end
      texture:SetSize(CHECKBOX_SIZE, CHECKBOX_SIZE)
      texture:SetPoint("CENTER", owner, "CENTER", 0, 0)
      return texture
    end)
  end
end
local CheckboxBox = CheckboxPiece("box", "ARTWORK")
local CheckboxHighlight = CheckboxPiece("highlight", "OVERLAY", "Highlight", "ADD")
local CheckboxCheck = CheckboxPiece("check", "OVERLAY")

skins.checkbox = {
  apply = function(checkbox, options)
    checkbox:SetBackdrop(nil)
    CheckboxBox(checkbox)
    CheckboxHighlight(checkbox)
    CheckboxCheck(checkbox)
    if options.label then
      options.label:SetTextColor(Values(GOLD))
    end
  end,
  paint = function(checkbox)
    local enabled = Enabled(checkbox)
    Theme.Existing(checkbox, "box"):SetTexture(CHECKBOX .. ((checkbox.pressed and enabled) and "Down" or "Up"))
    Theme.Existing(checkbox, "highlight"):SetShown(checkbox.hovered == true and enabled)
    local check = Theme.Existing(checkbox, "check")
    check:SetTexture(CHECKBOX .. (enabled and "Check" or "Check-Disabled"))
    check:SetShown(checkbox:GetChecked() == true)
  end,
}

-- Pestaña de la barra lateral (OptionsListButtonTemplate): nombre dorado que se vuelve blanco con el ratón y en la
-- elegida, y la franja de UI-QuestLogTitleHighlight en azul (0,196, 0,388, 0,8), fija en la elegida.
skins.sidebarTab = {
  apply = function(tab)
    Theme.Piece(tab, "highlight", function(owner)
      local texture = owner:CreateTexture(nil, "BACKGROUND")
      texture:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
      texture:SetBlendMode("ADD")
      texture:SetVertexColor(0.196, 0.388, 0.8)
      texture:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 1)
      texture:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 1)
      return texture
    end)
  end,
  paint = function(tab)
    local lit = tab.selected == true or tab.hovered == true
    Theme.Existing(tab, "highlight"):SetShown(lit)
    local color = lit and WHITE or GOLD
    tab.text:SetTextColor(Values(color))
    tab.icon:SetVertexColor(Values(color))
  end,
}

-- Deslizador (HorizontalSliderTemplate de Classic): riel de BACKDROP_SLIDER_8_8 y tirador de 32 px; el ratón lo coge
-- 10 px por encima y por debajo.
skins.slider = {
  apply = function(slider, options)
    slider:SetBackdrop(SLIDER_BACKDROP)
    slider:SetBackdropColor(1, 1, 1, 1)
    slider:SetBackdropBorderColor(1, 1, 1, 1)
    slider:SetHitRectInsets(0, 0, -10, -10)
    local thumb = Theme.Piece(slider, "thumb", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY")
      texture:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
      texture:SetSize(32, 32)
      return texture
    end)
    slider:SetThumbTexture(thumb)
    if options.valueText then
      options.valueText:SetTextColor(Values(WHITE))
    end
  end,
}

-- Selector de posición: un recuadro negro con las celdas grises que se encienden en blanco y la elegida en dorado.
skins.pickerBoard = {
  apply = function(board)
    Box(board, COLORS.pickerBoard, COLORS.border)
  end,
}

skins.pickerCell = {
  apply = function(cell)
    cell:SetBackdrop(CELL_BACKDROP)
  end,
  paint = function(cell)
    local color = GRAY
    if cell.selected then
      color = GOLD
    elseif cell.hovered then
      color = WHITE
    end
    cell:SetBackdropColor(Values(color))
  end,
}

skins.swatch = {
  apply = function(swatch)
    swatch:SetBackdrop(SWATCH_BACKDROP)
  end,
  paint = function(swatch)
    swatch:SetBackdropBorderColor(Values(swatch.hovered and GOLD or WHITE))
  end,
}

-- Casilla de objeto (ItemButtonTemplate): el hueco UI-EmptySlot-Disabled de 45 px debajo, el marco UI-Quickslot2 de
-- 64 px encima del icono (los dos para un botón de 37 px, 1 px más abajo) y, en lo que no es común o es de misión,
-- WhiteIconFrame teñido del color de su calidad. options: background y border (las piezas del plano, que aquí se
-- esconden), borderColor() (r, g, b) y colored() (si lleva color), de ItemButton.
local function SlotPieces(button, frameLayer, frameSublevel)
  local slot = Theme.Piece(button, "slot", function(owner)
    local texture = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
    texture:SetTexture(EMPTY_SLOT)
    texture:SetTexCoord(0.140625, 0.84375, 0.140625, 0.84375)
    return texture
  end)
  local frame = Theme.Piece(button, "frame", function(owner)
    local texture = owner:CreateTexture(nil, frameLayer, nil, frameSublevel)
    texture:SetTexture(QUICKSLOT)
    return texture
  end)
  slot.arsilusFitWidth, frame.arsilusFitWidth = nil, nil
  FitAround(slot, button, 45)
  FitAround(frame, button, 64)
end

local function RefitSlot(button)
  FitAround(Theme.Existing(button, "slot"), button, 45)
  FitAround(Theme.Existing(button, "frame"), button, 64)
end

skins.itemSlot = {
  apply = function(button, options)
    options.background:Hide()
    options.border:SetBackdrop(nil)
    SlotPieces(button, "ARTWORK")
    Theme.Piece(button, "quality", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY")
      texture:SetTexture(ICON_FRAME)
      texture:SetAllPoints(owner)
      return texture
    end)
  end,
  paint = function(button, options)
    RefitSlot(button)
    local quality = Theme.Existing(button, "quality")
    local colored = options.colored() == true
    quality:SetShown(colored)
    if colored then
      quality:SetVertexColor(options.borderColor())
    end
  end,
}

-- Casilla de una bolsa equipada o de un hueco del banco: la misma casilla de objeto, con el brillo cuadrado de los
-- botones (ButtonHilight-Square) con el ratón encima o si el hueco se puede comprar.
skins.bagSlot = {
  apply = function(button)
    button:SetBackdrop(nil)
    SlotPieces(button, "OVERLAY", -1)
    Theme.Piece(button, "highlight", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY", nil, 1)
      texture:SetTexture(SQUARE_HIGHLIGHT)
      texture:SetBlendMode("ADD")
      texture:SetAllPoints(owner)
      return texture
    end)
  end,
  paint = function(button)
    RefitSlot(button)
    Theme.Existing(button, "highlight"):SetShown((button.healsilusHovered or button.healsilusBuyable) and true or false)
  end,
}

Theme.Register("vanilla", { label = L.THEME_VANILLA, colors = COLORS, skins = skins })
