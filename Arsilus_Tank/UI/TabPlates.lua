-- Pestaña Aggro: los textos que Arsilus pone en la barra de vida de las placas de nombre (% de vida,
-- tu % de amenaza y a quién pega el mob). Para cada uno: si se ve, en cuál de los nueve puntos de la
-- barra o en qué lado por fuera va, su desplazamiento y su tamaño; para el de a quién pega, también a quién se
-- nombra (al tanque, a los demás y a ti). Edita el perfil activo (perfil →
-- plates); un ejemplo debajo los coloca con el mismo código que las placas de verdad
-- (NamePlateThreat.LayoutTexts).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabPlates = { stacks = {} }
ns.TabPlates = TabPlates

-- Un recuadro por texto, en el orden de Database.PLATE_TEXTS.
TabPlates.TEXTS = {
  { key = "health", title = L.PLATES_HEALTH_TITLE, showLabel = L.PLATES_HEALTH_SHOW },
  { key = "threat", title = L.PLATES_THREAT_TITLE, showLabel = L.PLATES_THREAT_SHOW },
  { key = "target", title = L.PLATES_TARGET_TITLE, showLabel = L.PLATES_TARGET_SHOW },
}

-- Posiciones de cada texto: las comunes (dentro y a los lados de la barra, Widgets.POSITION_OPTIONS) y, además,
-- justo encima del recuadro del nivel.
TabPlates.POSITION_OPTIONS = {}
for _, option in ipairs(Widgets.POSITION_OPTIONS) do
  TabPlates.POSITION_OPTIONS[#TabPlates.POSITION_OPTIONS + 1] = option
end
TabPlates.POSITION_OPTIONS[#TabPlates.POSITION_OPTIONS + 1] = { value = "ABOVE_LEVEL", label = L.PLATES_POSITION_ABOVE_LEVEL }
-- Su celda en el selector: encima de la esquina de la derecha del tablero, donde queda el recuadro del nivel.
local gap = Widgets.PICKER_OUTSIDE_GAP
TabPlates.PICKER_CELLS = { ABOVE_LEVEL = { 7, 7, "BOTTOMLEFT", "TOPRIGHT", gap, gap } }

-- A quién se nombra en "A quién pega el mob": campo de plates.target, en una fila de tres casillas debajo de la de
-- verlo (que termina en "si pega a:").
TabPlates.TARGET_CHOICES = {
  { key = "onTank", label = L.PLATES_TARGET_TANK },
  { key = "onOthers", label = L.PLATES_TARGET_OTHERS },
  { key = "onMe", label = L.PLATES_TARGET_ME },
}
-- Ancho de cada casilla de la fila (casilla, hueco y la palabra más larga, "Tanque").
local CHOICE_WIDTH = 76

-- Deslizadores de cada texto: campo de plates.<texto> y su rango en Database.RANGES.
TabPlates.SLIDERS = {
  { key = "x", label = L.APPEARANCE_OFFSET_X },
  { key = "y", label = L.APPEARANCE_OFFSET_Y },
  { key = "size", label = L.APPEARANCE_SIZE },
}

local COLUMN_X = { 0, 263, 526 }
local SECTION_WIDTH = 240
-- El selector lleva también las cuatro posiciones de fuera de la barra (como el de los iconos de auras).
local SLIDER_HEIGHT, CHECKBOX_HEIGHT, PICKER_HEIGHT = 46, 26, 96
-- Ejemplo: una barra de placa (tamaño aproximado al de las placas de Forever) dibujada al doble, con
-- sitio encima y debajo para los textos de fuera y el recuadro del nivel a la derecha. Llega hasta abajo
-- del panel (el recuadro más alto, el de a quién pega con su fila de a quién se nombra, mide 346 px).
-- A la izquierda, una columna con el título, la nota y el botón de restablecer; a la derecha, el marco de la barra,
-- de arriba abajo del recuadro, que recorta lo que se sale (un desplazamiento llega a 60 px, 120 al doble): un texto
-- movido nunca pisa la nota ni el botón. Con los valores de serie (tu % 3 px sobre el nivel y el nombre 4 px debajo
-- de la barra, con fondo) todo cabe sin recortar.
local SAMPLE_TOP, SAMPLE_WIDTH, SAMPLE_HEIGHT = -360, 780, 146
local SAMPLE_BAR_WIDTH, SAMPLE_BAR_HEIGHT, SAMPLE_SCALE = 130, 12, 2
local SAMPLE_SIDE_WIDTH, SAMPLE_HOLDER_INSET = 230, 6
local SAMPLE_LEVEL_WIDTH, SAMPLE_LEVEL = 18, 50
local SAMPLE_HEALTH, SAMPLE_THREAT, SAMPLE_NAME = 56, 85, "Velenna"

local function Plates()
  return ns.Profiles.editing.plates
end

-- Controles que editan el apartado del tanque (los del núcleo): Getter("plates", { "threat", "size" }) lee
-- plates.threat.size del perfil activo y Setter lo cambia y avisa "plates".
TabPlates.Getter, TabPlates.Setter = Widgets.SectionControls(ns)

-- Una posición nueva empieza sin desplazamiento: "Centro" queda justo en el centro de la barra y las de
-- los lados, a la distancia de serie del borde.
function TabPlates.PositionSetter(textKey)
  return function(position)
    local text = Plates()[textKey]
    text.position, text.x, text.y = position, 0, 0
    ns.Config:Changed("plates")
  end
end

-- Devuelve los textos a su posición, desplazamiento y tamaño de serie; si se ven o no, no cambia.
function TabPlates.ResetPositions()
  local defaults = ns.Database.DefaultPlates()
  for _, key in ipairs(ns.Database.PLATE_TEXTS) do
    local text, default = Plates()[key], defaults[key]
    text.position, text.x, text.y, text.size = default.position, default.x, default.y, default.size
  end
  ns.Config:Changed("plates")
end

local function BuildTextSection(panel, column, entry)
  local section = column:Next(Widgets.Section(panel, entry.title, SECTION_WIDTH))
  section:Add(Widgets.Checkbox(section.frame, entry.showLabel, TabPlates.Getter("plates", { entry.key, "show" }),
    TabPlates.Setter("plates", { entry.key, "show" })), CHECKBOX_HEIGHT)
  if entry.key == "target" then
    -- Las tres en la misma fila: solo la última baja a la siguiente.
    for position, choice in ipairs(TabPlates.TARGET_CHOICES) do
      local height = position == #TabPlates.TARGET_CHOICES and CHECKBOX_HEIGHT or 0
      section:Add(Widgets.Checkbox(section.frame, choice.label, TabPlates.Getter("plates", { "target", choice.key }),
        TabPlates.Setter("plates", { "target", choice.key })), height, (position - 1) * CHOICE_WIDTH)
    end
  end
  section:Add(Widgets.Checkbox(section.frame, L.PLATES_BACKGROUND, TabPlates.Getter("plates", { entry.key, "background" }),
    TabPlates.Setter("plates", { entry.key, "background" })), CHECKBOX_HEIGHT)
  section:Add(Widgets.PointPicker(section.frame, L.APPEARANCE_POINT, TabPlates.POSITION_OPTIONS,
    TabPlates.Getter("plates", { entry.key, "position" }), TabPlates.PositionSetter(entry.key), TabPlates.PICKER_CELLS),
    PICKER_HEIGHT)
  for _, spec in ipairs(TabPlates.SLIDERS) do
    local range = ns.Database.RANGES[spec.key]
    section:Add(Widgets.Slider(section.frame, spec.label, range[1], range[2], 1,
      TabPlates.Getter("plates", { entry.key, spec.key }), TabPlates.Setter("plates", { entry.key, spec.key })),
      SLIDER_HEIGHT)
  end
end

-- Barra de ejemplo: fondo oscuro, vida roja al 56 %, el recuadro del nivel a la derecha y los textos con
-- valores de muestra, cada uno con su fondo. La nota y el botón de restablecer van en la columna de la izquierda.
local function BuildSample(panel)
  local section = Widgets.Section(panel, L.PLATES_SAMPLE, SAMPLE_WIDTH)
  section.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, SAMPLE_TOP)
  section.frame:SetHeight(SAMPLE_HEIGHT)
  local holder = CreateFrame("Frame", nil, section.frame)
  local holderLeft = Widgets.SECTION_PADDING + SAMPLE_SIDE_WIDTH + Widgets.SECTION_PADDING
  holder:SetPoint("TOPLEFT", section.frame, "TOPLEFT", holderLeft, -SAMPLE_HOLDER_INSET)
  holder:SetSize(SAMPLE_WIDTH - holderLeft - Widgets.SECTION_PADDING, SAMPLE_HEIGHT - 2 * SAMPLE_HOLDER_INSET)
  holder:SetClipsChildren(true)
  local bar = CreateFrame("Frame", nil, holder)
  bar:SetScale(SAMPLE_SCALE)
  bar:SetSize(SAMPLE_BAR_WIDTH, SAMPLE_BAR_HEIGHT)
  bar:SetPoint("CENTER", holder, "CENTER", 0, 0)
  local background = bar:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints(bar)
  background:SetColorTexture(0.08, 0.08, 0.08, 0.9)
  local fill = bar:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
  fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
  fill:SetWidth(SAMPLE_BAR_WIDTH * SAMPLE_HEALTH / 100)
  fill:SetColorTexture(0.78, 0.1, 0.1, 1)
  local level = CreateFrame("Frame", nil, bar)
  level:SetSize(SAMPLE_LEVEL_WIDTH, SAMPLE_BAR_HEIGHT)
  level:SetPoint("LEFT", bar, "RIGHT", 3, 0)
  local levelBackground = level:CreateTexture(nil, "BACKGROUND")
  levelBackground:SetAllPoints(level)
  levelBackground:SetColorTexture(0.08, 0.08, 0.08, 0.9)
  local levelText = level:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  levelText:SetPoint("CENTER", level, "CENTER", 0, 0)
  levelText:SetText(tostring(SAMPLE_LEVEL))
  levelText:SetTextColor(0.3, 0.9, 0.4, 1)
  -- Con plantilla para que ya tengan fuente al escribirles el texto; PaintSample pone la de las placas.
  -- Los fondos van por encima de la vida (ARTWORK, subnivel 7) y por debajo de los textos.
  local texts, backgrounds = {}, {}
  local color = ns.NamePlateThreat.BACKGROUND_COLOR
  for _, key in ipairs(ns.Database.PLATE_TEXTS) do
    texts[key] = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    backgrounds[key] = bar:CreateTexture(nil, "ARTWORK", nil, 7)
    backgrounds[key]:SetColorTexture(color[1], color[2], color[3], color[4])
  end
  texts.health:SetText(string.format("%d%%", SAMPLE_HEALTH))
  texts.health:SetTextColor(1, 1, 1, 1)
  texts.threat:SetText(string.format("%d%%", SAMPLE_THREAT))
  local threatColor = ns.NamePlateThreat.StepColor(SAMPLE_THREAT)
  texts.threat:SetTextColor(threatColor[1], threatColor[2], threatColor[3], threatColor[4])
  texts.target:SetText(ns.NamePlateThreat.TARGET_PREFIX .. SAMPLE_NAME)
  texts.target:SetTextColor(1, 1, 1, 1)
  local note = Widgets.Label(section.frame, L.PLATES_NOTE, "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", section.heading, "BOTTOMLEFT", 0, -8)
  note:SetWidth(SAMPLE_SIDE_WIDTH)
  note:SetWordWrap(true)
  local reset = Widgets.Button(section.frame, L.PLATES_RESET, SAMPLE_SIDE_WIDTH, function()
    Widgets.Confirm(L.PLATES_RESET_CONFIRM, TabPlates.ResetPositions)
  end)
  reset:SetPoint("BOTTOMLEFT", section.frame, "BOTTOMLEFT", Widgets.SECTION_PADDING, Widgets.SECTION_PADDING)
  TabPlates.sample = { bar = bar, texts = texts, level = level, backgrounds = backgrounds }
end

-- Recoloca el ejemplo con los ajustes del perfil activo y oculta los textos desactivados (el de a quién pega,
-- también si no se nombra a nadie) y los fondos que no se piden.
function TabPlates.PaintSample()
  local sample = TabPlates.sample
  if not sample then
    return
  end
  local plates = Plates()
  ns.NamePlateThreat.LayoutTexts(sample.texts, sample.bar, plates,
    { level = sample.level, backgrounds = sample.backgrounds })
  for _, key in ipairs(ns.Database.PLATE_TEXTS) do
    local shown = plates[key].show
    if key == "target" then
      shown = ns.NamePlateThreat.ShowsTarget(plates.target)
    end
    sample.texts[key]:SetShown(shown)
    if sample.backgrounds then
      sample.backgrounds[key]:SetShown(shown and plates[key].background)
    end
  end
end

function TabPlates.Build(panel)
  local columns = {}
  for position, entry in ipairs(TabPlates.TEXTS) do
    columns[position] = Widgets.Column(panel, COLUMN_X[position], 0, 12)
    BuildTextSection(panel, columns[position], entry)
  end
  TabPlates.stacks = columns
  BuildSample(panel)
end

function TabPlates.Refresh()
  for _, stack in ipairs(TabPlates.stacks) do
    stack:Refresh()
  end
  TabPlates.PaintSample()
end

ns.RegisterTab("plates", L.TAB_PLATES, TabPlates.Build, TabPlates.Refresh)
