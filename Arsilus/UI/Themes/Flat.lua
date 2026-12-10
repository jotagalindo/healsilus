-- Estilo plano (el de serie): fondo oscuro, bordes de 1 px y un acento verde. Son los colores y las formas que tenían
-- los controles antes de que hubiera estilos; aquí solo se separa cada papel en su piel (apply) y su estado (paint).
local _, ns = ...
local L = ns.L
local Theme = ns.Theme

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FLAT_BACKDROP = {
  bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
  insets = { left = 1, right = 1, top = 1, bottom = 1 },
}
local EDGE_BACKDROP = { edgeFile = WHITE, edgeSize = 1 }
local FILL_BACKDROP = { bgFile = WHITE }

local COLORS = {
  window = { 0.055, 0.06, 0.075, 0.97 },
  sidebar = { 0.075, 0.082, 0.1, 1 },
  card = { 0.095, 0.103, 0.125, 0.96 },
  control = { 0.13, 0.14, 0.17, 1 },
  controlHover = { 0.17, 0.185, 0.22, 1 },
  border = { 0.2, 0.22, 0.27, 1 },
  accent = { 0.27, 0.84, 0.56, 1 },
  accentSoft = { 0.27, 0.84, 0.56, 0.16 },
  hover = { 1, 1, 1, 0.05 },
  danger = { 0.92, 0.36, 0.36, 1 },
  badge = { 1, 0.6, 0, 1 },
  text = { 0.93, 0.94, 0.96, 1 },
  heading = { 0.45, 0.9, 0.66, 1 },
  muted = { 0.62, 0.66, 0.72, 1 },
  dim = { 0.45, 0.48, 0.53, 1 },
  section = { 1, 1, 1, 0.025 },
  sectionBorder = { 0.2, 0.22, 0.27, 0.7 },
  pickerBoard = { 0.2, 0.42, 0.3, 0.55 },
}

local function Values(color)
  return color[1], color[2], color[3], color[4]
end

-- Cada plantilla de texto tiene su papel: GameFontNormal son los títulos de sección (acento), las pequeñas son
-- etiquetas y ayudas (gris), GameFontDisableSmall son notas (gris oscuro). Otra plantilla conserva su color.
local LABEL_COLORS = {
  GameFontNormal = "heading",
  GameFontNormalSmall = "muted",
  GameFontHighlightSmall = "muted",
  GameFontDisableSmall = "dim",
  GameFontHighlight = "text",
  GameFontNormalLarge = "text",
}

-- Variantes de botón: normal (gris), primary (verde, la acción principal) y danger (rojo). Un botón elegido de un
-- grupo (Widgets.Segmented) se pinta como primary.
local BUTTON_VARIANTS = {
  normal = { fill = COLORS.control, hover = COLORS.controlHover, border = COLORS.border, hoverBorder = COLORS.accent },
  primary = {
    fill = { 0.13, 0.38, 0.26, 1 }, hover = { 0.17, 0.48, 0.33, 1 },
    border = COLORS.accent, hoverBorder = { 0.6, 1, 0.78, 1 },
  },
  danger = {
    fill = { 0.36, 0.12, 0.12, 1 }, hover = { 0.48, 0.16, 0.16, 1 },
    border = COLORS.danger, hoverBorder = { 1, 0.6, 0.6, 1 },
  },
}

local function Surface(frame, fill, border)
  frame:SetBackdrop(FLAT_BACKDROP)
  frame:SetBackdropColor(Values(fill))
  frame:SetBackdropBorderColor(Values(border))
end

local function ColorTexture(layer, color, sublevel)
  return function(frame)
    local texture = frame:CreateTexture(nil, layer, nil, sublevel)
    texture:SetColorTexture(Values(color))
    return texture
  end
end

-- Coloca de nuevo un texto donde lo puso quien lo creó (Widgets guarda sus puntos al crear la pieza).
local function RestorePoints(fontString, points)
  if not points then
    return
  end
  fontString:ClearAllPoints()
  for _, point in ipairs(points) do
    fontString:SetPoint(point[1], point[2], point[3], point[4], point[5])
  end
end

local function ButtonFonts(button)
  button:SetNormalFontObject("GameFontHighlightSmall")
  button:SetHighlightFontObject("GameFontHighlightSmall")
  button:SetDisabledFontObject("GameFontDisableSmall")
end

local function PaintButton(button)
  local variant = button.selected and "primary" or button.variant
  local colors = BUTTON_VARIANTS[variant] or BUTTON_VARIANTS.normal
  local lit = button.hovered == true
  button:SetBackdropColor(Values(lit and colors.hover or colors.fill))
  button:SetBackdropBorderColor(Values(lit and colors.hoverBorder or colors.border))
end

local function ApplyButton(button)
  button:SetBackdrop(FLAT_BACKDROP)
  ButtonFonts(button)
  button:SetPushedTextOffset(0, -1)
end

local skins = {}

-- Texto. options: template (la plantilla de fuente) y color (una clave de la paleta, si se tiñó a mano).
skins.label = {
  apply = function(label, options)
    local key = options.color or LABEL_COLORS[options.template]
    if key then
      label:SetTextColor(Values(COLORS[key]))
    end
  end,
}

-- Línea de color sólido. options: color (clave de la paleta).
skins.line = {
  apply = function(line, options)
    line:SetColorTexture(Values(COLORS[options.color]))
  end,
}

-- Ventana: fondo y borde de 1 px y una franja de acento de 2 px arriba. options.title: el título, en su sitio.
skins.window = {
  apply = function(frame, options)
    Surface(frame, COLORS.window, COLORS.border)
    local strip = Theme.Piece(frame, "strip", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetPoint("TOPLEFT", owner, "TOPLEFT", 1, -1)
      texture:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -1, -1)
      texture:SetHeight(2)
      return texture
    end)
    strip:SetColorTexture(Values(COLORS.accent))
    if options.title then
      RestorePoints(options.title, options.titlePoints)
    end
  end,
}

-- Barra lateral de la ventana de opciones: fondo propio y una línea a la derecha. options.points: donde la puso la
-- ventana (el vanilla la mete dentro de su borde).
skins.sidebar = {
  apply = function(frame, options)
    RestorePoints(frame, options.points)
    frame:SetBackdrop(FILL_BACKDROP)
    frame:SetBackdropColor(Values(COLORS.sidebar))
    Theme.Piece(frame, "edge", function(owner)
      local texture = owner:CreateTexture(nil, "BORDER")
      texture:SetColorTexture(Values(COLORS.border))
      texture:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, 0)
      texture:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0)
      texture:SetWidth(1)
      return texture
    end)
  end,
}

-- Tarjeta de la pestaña elegida. options.title: su título, con una raya de acento debajo.
skins.card = {
  apply = function(frame, options)
    Surface(frame, COLORS.card, COLORS.border)
    if options.title then
      Theme.Piece(frame, "underline", function(owner)
        local texture = owner:CreateTexture(nil, "ARTWORK")
        texture:SetColorTexture(Values(COLORS.accent))
        texture:SetPoint("TOPLEFT", options.title, "BOTTOMLEFT", 0, -6)
        texture:SetSize(36, 2)
        return texture
      end)
    end
  end,
}

-- Recuadro de opciones con título (Widgets.Section). options.heading: el título, en su sitio.
skins.section = {
  apply = function(frame, options)
    Surface(frame, COLORS.section, COLORS.sectionBorder)
    if options.heading then
      RestorePoints(options.heading, options.headingPoints)
    end
  end,
}

-- Campo de texto de una línea (el buscador de las bolsas) y el fondo del texto largo.
skins.input = {
  apply = function(box)
    Surface(box, COLORS.control, COLORS.border)
  end,
}

skins.field = {
  apply = function(frame)
    Surface(frame, COLORS.card, COLORS.card)
  end,
}

skins.button = {
  apply = ApplyButton,
  paint = PaintButton,
}

-- Botón de cerrar de las bolsas: un botón con una X.
skins.close = {
  apply = function(button)
    ApplyButton(button)
    button:SetText("X")
  end,
  paint = PaintButton,
}

-- Desplegable: un botón con el texto a la izquierda y una flecha hacia abajo a la derecha.
skins.dropdown = {
  apply = function(button)
    ApplyButton(button)
    local caption = button.caption
    caption:ClearAllPoints()
    caption:SetPoint("LEFT", button, "LEFT", 8, 0)
    caption:SetPoint("RIGHT", button, "RIGHT", -22, 0)
    caption:SetJustifyH("LEFT")
    local arrow = Theme.Piece(button, "arrow", function(owner)
      local texture = owner:CreateTexture(nil, "OVERLAY")
      texture:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
      texture:SetSize(12, 12)
      texture:SetPoint("RIGHT", owner, "RIGHT", -6, 0)
      texture:SetRotation(-math.pi / 2)
      return texture
    end)
    arrow:SetVertexColor(Values(COLORS.muted))
  end,
  paint = PaintButton,
}

-- Casilla cuadrada con un relleno de acento cuando está marcada.
skins.checkbox = {
  apply = function(checkbox)
    Surface(checkbox, COLORS.control, COLORS.border)
    Theme.Piece(checkbox, "mark", function(owner)
      local texture = owner:CreateTexture(nil, "ARTWORK")
      texture:SetPoint("TOPLEFT", owner, "TOPLEFT", 4, -4)
      texture:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -4, 4)
      texture:SetColorTexture(Values(COLORS.accent))
      return texture
    end)
  end,
  paint = function(checkbox)
    checkbox:SetBackdropBorderColor(Values(checkbox.hovered and COLORS.accent or COLORS.border))
    Theme.Existing(checkbox, "mark"):SetShown(checkbox:GetChecked() == true)
  end,
}

-- Pestaña de la barra lateral: icono (blanco, de Media/Icons, que se tiñe) y nombre; la elegida lleva fondo verde
-- suave, una raya de acento y el icono en verde.
skins.sidebarTab = {
  apply = function(tab)
    Theme.Piece(tab, "background", function(owner)
      local texture = owner:CreateTexture(nil, "BACKGROUND")
      texture:SetAllPoints(owner)
      return texture
    end)
    Theme.Piece(tab, "marker", function(owner)
      local texture = ColorTexture("ARTWORK", COLORS.accent)(owner)
      texture:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
      texture:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 0, 0)
      texture:SetWidth(3)
      return texture
    end)
  end,
  paint = function(tab)
    local background = Theme.Existing(tab, "background")
    background:SetColorTexture(Values(tab.selected and COLORS.accentSoft or COLORS.hover))
    background:SetShown(tab.selected == true or tab.hovered == true)
    Theme.Existing(tab, "marker"):SetShown(tab.selected == true)
    tab.text:SetTextColor(Values((tab.selected or tab.hovered) and COLORS.text or COLORS.muted))
    local iconColor = COLORS.muted
    if tab.selected then
      iconColor = COLORS.accent
    elseif tab.hovered then
      iconColor = COLORS.text
    end
    tab.icon:SetVertexColor(Values(iconColor))
  end,
}

-- Deslizador: riel gris, tramo lleno en acento hasta el tirador y tirador claro. options.valueText: el número de la
-- derecha, en el color de los títulos.
skins.slider = {
  apply = function(slider, options)
    slider:SetBackdrop(nil)
    slider:SetHitRectInsets(0, 0, 0, 0)
    Theme.Piece(slider, "track", function(owner)
      local texture = ColorTexture("BACKGROUND", COLORS.control)(owner)
      texture:SetPoint("LEFT", owner, "LEFT", 0, 0)
      texture:SetPoint("RIGHT", owner, "RIGHT", 0, 0)
      texture:SetHeight(4)
      return texture
    end)
    local thumb = Theme.Piece(slider, "thumb", function(owner)
      local texture = ColorTexture("OVERLAY", COLORS.text)(owner)
      texture:SetSize(8, 14)
      return texture
    end)
    slider:SetThumbTexture(thumb)
    Theme.Piece(slider, "filled", function(owner)
      local texture = ColorTexture("ARTWORK", COLORS.accent)(owner)
      texture:SetPoint("LEFT", owner, "LEFT", 0, 0)
      texture:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
      texture:SetHeight(4)
      return texture
    end)
    if options.valueText then
      options.valueText:SetTextColor(Values(COLORS.heading))
    end
  end,
}

-- Selector de posición: tablero verde y celdas que se encienden.
skins.pickerBoard = {
  apply = function(board)
    Surface(board, COLORS.pickerBoard, COLORS.border)
  end,
}

skins.pickerCell = {
  apply = function(cell)
    cell:SetBackdrop(FLAT_BACKDROP)
  end,
  paint = function(cell)
    local color = COLORS.control
    if cell.selected then
      color = COLORS.accent
    elseif cell.hovered then
      color = COLORS.muted
    end
    cell:SetBackdropColor(Values(color))
    cell:SetBackdropBorderColor(Values(cell.selected and COLORS.accent or COLORS.border))
  end,
}

-- Cuadro de color: borde gris que se enciende con el ratón.
skins.swatch = {
  apply = function(swatch)
    swatch:SetBackdrop(EDGE_BACKDROP)
  end,
  paint = function(swatch)
    swatch:SetBackdropBorderColor(Values(swatch.hovered and COLORS.accent or COLORS.muted))
  end,
}

-- Casilla de objeto de las bolsas y del banco: fondo del tema debajo del icono y borde de 1 px por encima, del color
-- que diga quien la usa (calidad o misión). options: background (textura de fondo), border (marco del borde) y
-- borderColor() (r, g, b), los tres de ItemButton.
skins.itemSlot = {
  apply = function(_, options)
    options.background:Show()
    options.background:SetColorTexture(Values(COLORS.control))
    options.background:SetTexCoord(0, 1, 0, 1)
    options.border:SetBackdrop(EDGE_BACKDROP)
  end,
  paint = function(_, options)
    options.border:SetBackdropBorderColor(options.borderColor())
  end,
}

-- Casilla de una bolsa equipada o de un hueco del banco (BagSlots): fondo del tema y borde que se enciende con el
-- ratón o si el hueco se puede comprar.
skins.bagSlot = {
  apply = function(button)
    button:SetBackdrop(FLAT_BACKDROP)
  end,
  paint = function(button)
    button:SetBackdropColor(Values(COLORS.control))
    local edge = (button.healsilusHovered or button.healsilusBuyable) and COLORS.accent or COLORS.border
    button:SetBackdropBorderColor(edge[1], edge[2], edge[3])
  end,
}

Theme.Register("flat", { label = L.THEME_FLAT, colors = COLORS, skins = skins })
