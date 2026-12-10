-- Controles del panel hechos con piezas básicas (Button, CheckButton, Slider, EditBox) y MenuUtil para menús.
-- Cada control expone :Refresh() para releer el valor del perfil activo.
-- La apariencia es del estilo general (UI/Theme.lua): cada pieza dice su papel con Theme:Skin (ventana, botón,
-- casilla...) y pinta su estado con Theme:Paint; cambiar de estilo las vuelve a pintar todas al momento.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme

local Widgets = {}
ns.Widgets = Widgets

-- La paleta del estilo activo: siempre la misma tabla, con los colores del estilo que se use.
local THEME = Theme.colors
Widgets.THEME = THEME

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FLAT_BACKDROP = {
  bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
  insets = { left = 1, right = 1, top = 1, bottom = 1 },
}
Widgets.FLAT_BACKDROP = FLAT_BACKDROP

-- Color del tema como cuatro números, para SetColorTexture, SetTextColor y compañía.
function Widgets.ColorValues(color)
  return color[1], color[2], color[3], color[4]
end
local ColorValues = Widgets.ColorValues

-- Línea de color sólido. color: una clave de la paleta ("border", "accent"...), que sigue al estilo general, o un
-- color fijo { r, g, b, a } (las guías de Mover marcos).
function Widgets.Line(parent, color, layer)
  local line = parent:CreateTexture(nil, layer or "BORDER")
  if type(color) == "table" then
    line:SetColorTexture(ColorValues(color))
  else
    Theme:Skin(line, "line", { color = color or "border" })
  end
  return line
end

-- Puntos de un texto tal como los puso quien lo creó, para devolverlo a su sitio si un estilo lo mueve.
local MAX_POINTS = 8
local function SavedPoints(region)
  local points = {}
  for index = 1, MAX_POINTS do
    local point, relativeTo, relativePoint, x, y = region:GetPoint(index)
    if not point then
      break
    end
    points[#points + 1] = { point, relativeTo, relativePoint, x, y }
  end
  return points
end
Widgets.SavedPoints = SavedPoints

-- Ventana con la piel del estilo general (BackdropTemplate). title (opcional): su título, ya colocado; el estilo
-- vanilla lo pasa a la cabecera dorada si header es true. headerText (opcional): texto de la cabecera de una
-- ventana sin título propio.
function Widgets.Window(frame, title, header, headerText)
  return Theme:Skin(frame, "window", {
    title = title, titlePoints = title and SavedPoints(title), header = header == true, headerText = headerText,
  })
end

Widgets.MAX_LIST_ROWS = 12

-- Los nueve puntos de un marco y, para lo que se coloca fuera de él (iconos de auras de Curación, textos de las
-- placas de Tanque), además sus cuatro lados. Los valores son los que acepta Database.POSITIONS.
Widgets.POINT_OPTIONS = {
  { value = "TOPLEFT", label = L.POINT_TOPLEFT },
  { value = "TOP", label = L.POINT_TOP },
  { value = "TOPRIGHT", label = L.POINT_TOPRIGHT },
  { value = "LEFT", label = L.POINT_LEFT },
  { value = "CENTER", label = L.POINT_CENTER },
  { value = "RIGHT", label = L.POINT_RIGHT },
  { value = "BOTTOMLEFT", label = L.POINT_BOTTOMLEFT },
  { value = "BOTTOM", label = L.POINT_BOTTOM },
  { value = "BOTTOMRIGHT", label = L.POINT_BOTTOMRIGHT },
}
Widgets.POSITION_OPTIONS = {}
for _, option in ipairs(Widgets.POINT_OPTIONS) do
  Widgets.POSITION_OPTIONS[#Widgets.POSITION_OPTIONS + 1] = option
end
for _, option in ipairs({
  { value = "ABOVE", label = L.AURA_POSITION_ABOVE },
  { value = "BELOW", label = L.AURA_POSITION_BELOW },
  { value = "OUTSIDE_LEFT", label = L.AURA_POSITION_OUTSIDE_LEFT },
  { value = "OUTSIDE_RIGHT", label = L.AURA_POSITION_OUTSIDE_RIGHT },
}) do
  Widgets.POSITION_OPTIONS[#Widgets.POSITION_OPTIONS + 1] = option
end

StaticPopupDialogs.ARSILUS_CONFIRM = {
  text = "%s",
  button1 = YES,
  button2 = NO,
  OnAccept = function(_, action)
    action()
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

function Widgets.Label(parent, text, template)
  local chosen = template or "GameFontHighlight"
  local label = parent:CreateFontString(nil, "OVERLAY", chosen)
  label:SetText(text)
  label:SetJustifyH("LEFT")
  Theme:Skin(label, "label", { template = chosen })
  return label
end

-- Número que da el cliente sobre un texto, o nil si no da uno que se pueda usar.
local function Measure(value)
  if type(value) == "number" and not ns.IsSecret(value) and value > 0 then
    return value
  end
  return nil
end

-- Alto de un texto tal como se ve: con ancho propio (SetWidth), todas sus líneas (GetStringHeight). fallback (o
-- LINE_HEIGHT, una línea) si el cliente no da un número.
Widgets.LINE_HEIGHT = 14
function Widgets.TextHeight(text, fallback)
  return Measure(text:GetStringHeight()) or fallback or Widgets.LINE_HEIGHT
end

-- Lo que un texto partido en líneas ocupa de más sobre la primera (GetNumLines): 0 si cabe en una. Las filas de casillas
-- y deslizadores crecen solo esto, así lo que cabe en una línea queda donde estaba.
function Widgets.ExtraLinesHeight(text)
  local lines = Measure(text:GetNumLines())
  if not lines or lines <= 1 then
    return 0
  end
  local height = Widgets.TextHeight(text)
  return height - height / lines
end

-- Nota de varias líneas con su ancho: el alto lo da el texto, así que quien la coloque debajo de otra cosa debe
-- anclarla solo por un punto (con dos, el segundo fija también su alto y las líneas de más se salen por abajo).
-- RowHeight(mínimo): lo que ocupa en una columna (Stack, Section), su alto y NOTE_GAP de separación.
Widgets.NOTE_GAP = 8
function Widgets.Note(parent, text, width, template)
  local note = Widgets.Label(parent, text, template or "GameFontHighlightSmall")
  note:SetWidth(width)
  note:SetWordWrap(true)
  note.RowHeight = function(self, minimum)
    return math.max(minimum, Widgets.TextHeight(self) + Widgets.NOTE_GAP)
  end
  return note
end

-- Lo que ocupa un control en una columna de ancho width (o sin ancho, nil): si sabe ajustarse (FitWidth), se ajusta a
-- él; si su alto depende de su texto (RowHeight), nunca menos de lo que ocupa. Un alto 0 (el siguiente va en la misma
-- fila) se respeta. Son campos propios del control: se leen con rawget (los marcos falsos de las pruebas responden a
-- cualquier clave con una función).
local function FitRow(control, width, height)
  local fitWidth, rowHeight = rawget(control, "FitWidth"), rawget(control, "RowHeight")
  if width and fitWidth then
    fitWidth(control, width)
  end
  if height > 0 and rowHeight then
    return rowHeight(control, height)
  end
  return height
end

-- Tiñe un texto con un color de la paleta (clave: "badge", "accent"...), que sigue al estilo general.
function Widgets.Tint(label, colorKey)
  local options = Theme.SkinOptions(label) or {}
  options.color = colorKey
  Theme:Skin(label, "label", options)
  return label
end

-- Vuelve a pintar el estado de un control (Theme:Paint) cuando el ratón entra o sale, y al pulsarlo y soltarlo
-- (pressed: el estilo vanilla cambia la textura del botón mientras se pulsa, como UIPanelButton_OnMouseDown).
local function Repaint(frame)
  Theme:Paint(frame)
end

local function TrackHover(frame)
  frame:HookScript("OnEnter", function(self)
    self.hovered = true
    Repaint(self)
  end)
  frame:HookScript("OnLeave", function(self)
    self.hovered = false
    self.pressed = false
    Repaint(self)
  end)
end
Widgets.TrackHover = TrackHover

local function TrackPress(frame)
  frame:HookScript("OnMouseDown", function(self)
    self.pressed = true
    Repaint(self)
  end)
  frame:HookScript("OnMouseUp", function(self)
    self.pressed = false
    Repaint(self)
  end)
  frame:HookScript("OnShow", function(self)
    self.pressed = false
    Repaint(self)
  end)
  frame:HookScript("OnEnable", Repaint)
  frame:HookScript("OnDisable", Repaint)
end

-- Botón con texto. Variantes (SetVariant): normal, primary (la acción principal) y danger; SetSelected lo marca como
-- el elegido de un grupo (Widgets.Segmented). role: el papel en el estilo ("button" si no se da; "close" y "dropdown"
-- para los suyos).
function Widgets.Button(parent, text, width, onClick, role)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(width, 22)
  local caption = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  caption:SetPoint("LEFT", button, "LEFT", 6, 0)
  caption:SetPoint("RIGHT", button, "RIGHT", -6, 0)
  caption:SetWordWrap(false)
  button:SetFontString(caption)
  button:SetText(text)
  button.caption = caption
  button.variant = "normal"
  function button:SetVariant(variant)
    self.variant = variant
    Repaint(self)
  end
  function button:SetSelected(selected)
    self.selected = selected == true
    Repaint(self)
  end
  TrackHover(button)
  TrackPress(button)
  button:SetScript("OnClick", onClick)
  Theme:Skin(button, role or "button")
  return button
end

-- Botón de cerrar de una ventana (bolsas y banco): una X en el plano y el de Blizzard en el vanilla.
function Widgets.CloseButton(parent, onClick)
  local button = Widgets.Button(parent, "X", 22, onClick, "close")
  return button
end

-- Casilla cuadrada que se marca al pulsarla; pulsar el texto también la cambia. FitWidth(ancho) parte su texto en
-- líneas para que la fila (casilla, hueco y texto) no pase de ese ancho; RowHeight(mínimo), el alto de la fila con
-- todas sus líneas. Las columnas con ancho (Stack, Section) las usan solas.
Widgets.CHECKBOX_SIZE = 18
Widgets.CHECKBOX_LABEL_GAP = 8

function Widgets.Checkbox(parent, text, getValue, setValue)
  local checkbox = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
  checkbox:SetSize(Widgets.CHECKBOX_SIZE, Widgets.CHECKBOX_SIZE)
  local label = Widgets.Label(parent, text)
  label:SetPoint("LEFT", checkbox, "RIGHT", Widgets.CHECKBOX_LABEL_GAP, 0)
  checkbox.label = label
  -- Pulsar el texto también cuenta: el sitio de pulsar llega hasta donde acaba (o hasta su ancho, si se partió).
  local function ReachLabel(maximumWidth)
    local labelWidth = label:GetStringWidth()
    if type(labelWidth) ~= "number" then
      return
    end
    if maximumWidth then
      labelWidth = math.min(labelWidth, maximumWidth)
    end
    checkbox:SetHitRectInsets(0, -(labelWidth + Widgets.CHECKBOX_LABEL_GAP), 0, 0)
  end
  ReachLabel(nil)
  function checkbox:FitWidth(width)
    local labelWidth = width - Widgets.CHECKBOX_SIZE - Widgets.CHECKBOX_LABEL_GAP
    label:SetWidth(labelWidth)
    label:SetWordWrap(true)
    ReachLabel(labelWidth)
  end
  function checkbox:RowHeight(minimum)
    return minimum + Widgets.ExtraLinesHeight(label)
  end
  TrackHover(checkbox)
  TrackPress(checkbox)
  checkbox:SetScript("OnClick", function(self)
    setValue(self:GetChecked() == true)
    Repaint(self)
  end)
  checkbox.Refresh = function(self)
    self:SetChecked(getValue() == true)
    Repaint(self)
  end
  Theme:Skin(checkbox, "checkbox", { label = label })
  return checkbox
end

-- Pestaña de la barra lateral: icono (blanco, de Media/Icons, que el estilo tiñe) y nombre; la elegida se marca.
function Widgets.SidebarTab(parent, text, icon, width, onClick)
  local tab = CreateFrame("Button", nil, parent)
  tab:SetSize(width, 32)
  tab.icon = tab:CreateTexture(nil, "ARTWORK")
  tab.icon:SetSize(18, 18)
  tab.icon:SetPoint("LEFT", tab, "LEFT", 12, 0)
  tab.icon:SetTexture(icon)
  tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 10, 0)
  tab.text:SetPoint("RIGHT", tab, "RIGHT", -6, 0)
  tab.text:SetJustifyH("LEFT")
  tab.text:SetWordWrap(false)
  tab.text:SetText(text)
  tab.selected = false
  function tab:SetSelected(selected)
    self.selected = selected == true
    Repaint(self)
  end
  TrackHover(tab)
  tab:SetScript("OnClick", onClick)
  Theme:Skin(tab, "sidebarTab")
  return tab
end

Widgets.SLIDER_APPLY_DELAY = 0.15

local function RoundToStep(value, step)
  return tonumber(string.format("%.2f", math.floor(value / step + 0.5) * step))
end

-- Deslizador con su texto encima y el valor arriba a la derecha. El texto se parte en líneas antes de llegar al valor
-- (SLIDER_VALUE_SPACE) y el control crece con ellas; RowHeight(mínimo) da lo que ocupa en una columna.
Widgets.SLIDER_WIDTH = 220
Widgets.SLIDER_VALUE_SPACE = 36
local SLIDER_BAR_HEIGHT, SLIDER_LABEL_GAP, SLIDER_HEIGHT = 16, 4, 40

function Widgets.Slider(parent, text, minimum, maximum, step, getValue, setValue, format)
  local container = CreateFrame("Frame", nil, parent)
  local label = Widgets.Label(container, text, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  label:SetWidth(Widgets.SLIDER_WIDTH - Widgets.SLIDER_VALUE_SPACE)
  label:SetWordWrap(true)
  container:SetSize(Widgets.SLIDER_WIDTH, SLIDER_HEIGHT + Widgets.ExtraLinesHeight(label))
  container.RowHeight = function(_, minimumHeight)
    return minimumHeight + Widgets.ExtraLinesHeight(label)
  end
  local valueText = Widgets.Label(container, "", "GameFontHighlightSmall")
  valueText:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)
  Widgets.Tint(valueText, "heading")
  local slider = CreateFrame("Slider", nil, container, "BackdropTemplate")
  slider:SetOrientation("HORIZONTAL")
  slider:SetSize(Widgets.SLIDER_WIDTH, SLIDER_BAR_HEIGHT)
  slider:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -SLIDER_LABEL_GAP)
  Theme:Skin(slider, "slider")
  slider:SetMinMaxValues(minimum, maximum)
  slider:SetValueStep(step)
  slider:SetObeyStepOnDrag(true)
  slider:EnableMouseWheel(true)
  local updating = false
  local shownFormat = format or "%d"
  -- Al arrastrar, el número cambia al momento, pero el valor se aplica como mucho una vez cada
  -- SLIDER_APPLY_DELAY segundos (siempre el último) y al soltar: aplicarlo en cada paso recolocaba
  -- todas las barras decenas de veces por segundo y hundía los FPS.
  local pendingValue, appliedValue = nil, nil
  local applyScheduled = false
  local function ApplyPending()
    applyScheduled = false
    local value = pendingValue
    pendingValue = nil
    if value == nil or value == appliedValue then
      return
    end
    appliedValue = value
    setValue(value)
  end
  slider:SetScript("OnValueChanged", function(_, value)
    if updating then
      return
    end
    local rounded = RoundToStep(value, step)
    valueText:SetText(string.format(shownFormat, rounded))
    pendingValue = rounded
    if not applyScheduled then
      applyScheduled = true
      C_Timer.After(Widgets.SLIDER_APPLY_DELAY, ApplyPending)
    end
  end)
  slider:SetScript("OnMouseUp", ApplyPending)
  slider:SetScript("OnMouseWheel", function(self, delta)
    self:SetValue(self:GetValue() + delta * step)
  end)
  container.Refresh = function()
    -- A medio arrastre manda la posición del tirador, no el valor guardado (aún sin aplicar).
    if pendingValue ~= nil then
      return
    end
    updating = true
    local current = getValue()
    appliedValue = current
    slider:SetValue(current)
    valueText:SetText(string.format(shownFormat, current))
    updating = false
  end
  container.ApplyPending = ApplyPending
  container.slider = slider
  return container
end

-- Abre un menú contextual; devuelve false (y avisa) si el cliente no tiene MenuUtil.
function Widgets.OpenMenu(owner, build)
  if not MenuUtil or not MenuUtil.CreateContextMenu then
    ns.Print(L.MENU_UNAVAILABLE)
    return false
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    build(root)
  end)
  return true
end

-- options: { { value = ..., label = ... } }. Sin MenuUtil, cada clic pasa a la opción siguiente.
function Widgets.Dropdown(parent, text, width, getOptions, getValue, setValue)
  local container = CreateFrame("Frame", nil, parent)
  container:SetSize(width, 44)
  local label = Widgets.Label(container, text, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  local button = Widgets.Button(container, "", width, function(self)
    local options = getOptions()
    if MenuUtil and MenuUtil.CreateContextMenu then
      MenuUtil.CreateContextMenu(self, function(_, root)
        for _, option in ipairs(options) do
          root:CreateRadio(option.label, function()
            return getValue() == option.value
          end, function()
            setValue(option.value)
            container:Refresh()
          end)
        end
      end)
      return
    end
    local current = getValue()
    local nextOption = options[1]
    for position, option in ipairs(options) do
      if option.value == current then
        nextOption = options[position % #options + 1]
      end
    end
    if nextOption then
      setValue(nextOption.value)
      container:Refresh()
    end
  end, "dropdown")
  -- El texto (button.caption) y la flecha los coloca cada estilo, en el papel "dropdown".
  button:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
  container.button = button
  container.Refresh = function()
    local current = getValue()
    local shown = tostring(current)
    for _, option in ipairs(getOptions()) do
      if option.value == current then
        shown = option.label
      end
    end
    button:SetText(shown)
  end
  return container
end

-- Lectura y escritura de un campo del apartado de un módulo en el perfil editado (el activo, o el elegido en la
-- pestaña Perfiles), para los controles de sus pestañas. moduleNs: la tabla del módulo; su Profiles.editing (la vista
-- con solo su apartado) y su Config se leen al usarlas, así siguen al perfil del momento. Devuelve Getter(part, key) y Setter(part, key, afterChange): part es la
-- parte del apartado ("frames", "plates"…), la que se avisa al cambiar (Config:Changed); key, el campo, o una lista
-- de claves para bajar más dentro de part ({ "threat", "size" } es plates.threat.size). afterChange(valor),
-- opcional, va antes del aviso.
function Widgets.SectionControls(moduleNs)
  local function Container(part, key)
    local current = moduleNs.Profiles.editing[part]
    if type(key) ~= "table" then
      return current, key
    end
    for position = 1, #key - 1 do
      current = current[key[position]]
    end
    return current, key[#key]
  end
  local function Getter(part, key)
    return function()
      local container, field = Container(part, key)
      return container[field]
    end
  end
  local function Setter(part, key, afterChange)
    return function(value)
      local container, field = Container(part, key)
      container[field] = value
      if afterChange then
        afterChange(value)
      end
      moduleNs.Config:Changed(part)
    end
  end
  return Getter, Setter
end

-- Columna de controles: cada Add coloca el control debajo del anterior y baja height (o lo que ocupe de verdad, si su
-- texto da para más: RowHeight). width (opcional): el ancho de la columna, al que se ajustan las casillas (FitWidth).
function Widgets.Stack(parent, x, y, width)
  local stack = { parent = parent, x = x, y = y, width = width, controls = {} }
  function stack:Add(control, height)
    control:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x, self.y)
    self.y = self.y - FitRow(control, self.width, height)
    self.controls[#self.controls + 1] = control
    return control
  end
  function stack:Refresh()
    for _, control in ipairs(self.controls) do
      if control.Refresh then
        control:Refresh()
      end
    end
  end
  return stack
end

-- Grupo de opciones con título: un recuadro suave que crece con lo que se le añade. Los controles se
-- crean con section.frame como padre y se colocan uno debajo de otro con section:Add(control, alto).
Widgets.SECTION_WIDTH = 240
Widgets.SECTION_PADDING = 10
local SECTION_TITLE_HEIGHT = 30

function Widgets.Section(parent, title, width)
  local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  local sectionWidth = width or Widgets.SECTION_WIDTH
  frame:SetSize(sectionWidth, SECTION_TITLE_HEIGHT)
  local heading = Widgets.Label(frame, title, "GameFontNormal")
  heading:SetPoint("TOPLEFT", frame, "TOPLEFT", Widgets.SECTION_PADDING, -10)
  Theme:Skin(frame, "section", { heading = heading, headingPoints = SavedPoints(heading) })
  local section = { frame = frame, heading = heading, width = sectionWidth, y = -SECTION_TITLE_HEIGHT, controls = {} }
  -- Las casillas se ajustan al recuadro (sin su margen ni el sangrado) y la fila baja lo que ocupen sus líneas.
  function section:Add(control, height, indent)
    control:SetPoint("TOPLEFT", self.frame, "TOPLEFT", Widgets.SECTION_PADDING + (indent or 0), self.y)
    self.y = self.y - FitRow(control, self.width - 2 * Widgets.SECTION_PADDING - (indent or 0), height)
    self.frame:SetHeight(-self.y + 4)
    self.controls[#self.controls + 1] = control
    return control
  end
  function section:Refresh()
    for _, control in ipairs(self.controls) do
      if control.Refresh then
        control:Refresh()
      end
    end
  end
  return section
end

-- Columna de secciones: cada Add coloca la sección debajo de la anterior con gap de separación.
function Widgets.Column(parent, x, y, gap)
  local column = { parent = parent, x = x, y = y, gap = gap or 12, sections = {} }
  function column:Add(section)
    section.frame:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x, self.y)
    self.sections[#self.sections + 1] = section
    self.last = section
    return section
  end
  -- Coloca la sección siguiente debajo de la última (las alturas crecen al añadir controles).
  function column:Next(section)
    if self.last then
      section.frame:SetPoint("TOPLEFT", self.last.frame, "BOTTOMLEFT", 0, -self.gap)
      self.sections[#self.sections + 1] = section
      self.last = section
      return section
    end
    return self:Add(section)
  end
  function column:Refresh()
    for _, section in ipairs(self.sections) do
      section:Refresh()
    end
  end
  return column
end

-- Botones unidos para elegir una opción (subpáginas o el texto a editar). options: { { value, label } }.
function Widgets.Segmented(parent, options, width, getValue, setValue)
  local container = CreateFrame("Frame", nil, parent)
  local count = #options
  local buttonWidth = math.floor((width - (count - 1) * 4) / count)
  container:SetSize(width, 24)
  container.buttons = {}
  for position, option in ipairs(options) do
    local button = Widgets.Button(container, option.label, buttonWidth, function()
      setValue(option.value)
      container:Refresh()
    end)
    button:SetHeight(24)
    button:SetPoint("TOPLEFT", container, "TOPLEFT", (position - 1) * (buttonWidth + 4), 0)
    button.value = option.value
    container.buttons[position] = button
  end
  container.Refresh = function(self)
    local current = getValue()
    for _, button in ipairs(self.buttons) do
      button:SetSelected(button.value == current)
    end
  end
  return container
end

-- Selector de posición: una barra en miniatura con nueve puntos (esquinas, lados y centro) y, si las
-- opciones lo incluyen, cuatro más por fuera (encima, debajo, a la izquierda y a la derecha). Pulsar uno
-- lo elige; a la derecha se lee su nombre. options: { { value = "TOPLEFT", label = ... }, ... }. extraCells
-- (opcional): celdas de fuera que añade quien lo usa, con la forma de OUTSIDE_CELLS (las placas de Tanque ponen
-- una encima de la esquina de la derecha, encima del recuadro del nivel).
local PICKER_COLUMNS = { LEFT = 0, CENTER = 1, RIGHT = 2 }
local PICKER_ROWS = { TOP = 0, CENTER = 1, BOTTOM = 2 }
local PICKER_WIDTH, PICKER_HEIGHT, PICKER_CELL = 96, 42, 10
-- Celdas de fuera: { ancho, alto, punto de la celda, punto del tablero, x, y }. PICKER_OUTSIDE_GAP: su separación
-- del tablero, también para las que añade quien lo usa.
local OUTSIDE_GAP = 4
Widgets.PICKER_OUTSIDE_GAP = OUTSIDE_GAP
local OUTSIDE_CELLS = {
  ABOVE = { 40, 7, "BOTTOM", "TOP", 0, OUTSIDE_GAP },
  BELOW = { 40, 7, "TOP", "BOTTOM", 0, -OUTSIDE_GAP },
  OUTSIDE_LEFT = { 7, 26, "RIGHT", "LEFT", -OUTSIDE_GAP, 0 },
  OUTSIDE_RIGHT = { 7, 26, "LEFT", "RIGHT", OUTSIDE_GAP, 0 },
}
local OUTSIDE_MARGIN = 14

local function PickerCell(point)
  local column = string.find(point, "LEFT") and "LEFT" or string.find(point, "RIGHT") and "RIGHT" or "CENTER"
  local row = string.find(point, "TOP") and "TOP" or string.find(point, "BOTTOM") and "BOTTOM" or "CENTER"
  return PICKER_COLUMNS[column], PICKER_ROWS[row]
end

function Widgets.PointPicker(parent, text, options, getValue, setValue, extraCells)
  local function OutsideCell(value)
    return extraCells and extraCells[value] or OUTSIDE_CELLS[value]
  end
  local hasOutside = false
  for _, option in ipairs(options) do
    hasOutside = hasOutside or OutsideCell(option.value) ~= nil
  end
  local margin = hasOutside and OUTSIDE_MARGIN or 0
  local container = CreateFrame("Frame", nil, parent)
  container:SetSize(220, PICKER_HEIGHT + 18 + 2 * margin)
  local label = Widgets.Label(container, text, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  local board = CreateFrame("Frame", nil, container, "BackdropTemplate")
  board:SetSize(PICKER_WIDTH, PICKER_HEIGHT)
  board:SetPoint("TOPLEFT", label, "BOTTOMLEFT", margin, -4 - margin)
  Theme:Skin(board, "pickerBoard")
  local chosen = Widgets.Label(container, "", "GameFontHighlight")
  chosen:SetPoint("LEFT", board, "RIGHT", 12 + margin, 0)
  chosen:SetPoint("RIGHT", container, "RIGHT", 0, 0)
  chosen:SetWordWrap(true)
  container.cells = {}
  local stepX = (PICKER_WIDTH - PICKER_CELL - 8) / 2
  local stepY = (PICKER_HEIGHT - PICKER_CELL - 8) / 2
  for _, option in ipairs(options) do
    local outside = OutsideCell(option.value)
    local cell = CreateFrame("Button", nil, outside and container or board, "BackdropTemplate")
    if outside then
      cell:SetSize(outside[1], outside[2])
      cell:SetPoint(outside[3], board, outside[4], outside[5], outside[6])
    else
      cell:SetSize(PICKER_CELL, PICKER_CELL)
      local column, row = PickerCell(option.value)
      cell:SetPoint("TOPLEFT", board, "TOPLEFT", 4 + column * stepX, -(4 + row * stepY))
    end
    cell.value, cell.label = option.value, option.label
    TrackHover(cell)
    Theme:Skin(cell, "pickerCell")
    cell:SetScript("OnClick", function()
      setValue(option.value)
      container:Refresh()
    end)
    container.cells[#container.cells + 1] = cell
  end
  container.Refresh = function(self)
    local current = getValue()
    for _, cell in ipairs(self.cells) do
      cell.selected = cell.value == current
      Repaint(cell)
      if cell.selected then
        chosen:SetText(cell.label)
      end
    end
  end
  return container
end

function Widgets.SpellRow(parent, width)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(width, 24)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(18, 18)
  row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.text:SetJustifyH("LEFT")
  row.remove = Widgets.Button(row, L.REMOVE, 70, function()
    if row.onRemove then
      row.onRemove()
    end
  end)
  row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  return row
end

-- Reutiliza filas: Render(items, pintar, x, y, alto de fila) muestra tantas filas como elementos.
function Widgets.RowPool(parent, createRow)
  local pool = { rows = {} }
  function pool:Render(items, paintRow, x, top, rowHeight)
    for position, item in ipairs(items) do
      local row = self.rows[position]
      if not row then
        row = createRow(parent)
        self.rows[position] = row
      end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, top - (position - 1) * rowHeight)
      paintRow(row, item)
      row:Show()
    end
    for position = #items + 1, #self.rows do
      self.rows[position]:Hide()
    end
  end
  return pool
end

-- Agrupa cambios rápidos (selector de color, deslizadores) en uno solo, para no reconstruir marcos
-- y auras en cada movimiento. La última acción de cada clave gana.
local DEBOUNCE_DELAY = 0.3
local pendingActions = {}
local debounceScheduled = false

function Widgets.Debounce(key, action)
  pendingActions[key] = action
  if debounceScheduled then
    return
  end
  debounceScheduled = true
  C_Timer.After(DEBOUNCE_DELAY, function()
    debounceScheduled = false
    local actions = pendingActions
    pendingActions = {}
    for _, run in pairs(actions) do
      run()
    end
  end)
end

-- Abre el selector de color del juego; Cancelar devuelve el color que había.
function Widgets.OpenColorPicker(color, setColor)
  if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then
    ns.Print(L.COLOR_PICKER_UNAVAILABLE)
    return
  end
  local previous = { r = color.r, g = color.g, b = color.b }
  ColorPickerFrame:SetupColorPickerAndShow({
    r = color.r, g = color.g, b = color.b, hasOpacity = false,
    swatchFunc = function()
      local red, green, blue = ColorPickerFrame:GetColorRGB()
      setColor(red, green, blue)
    end,
    cancelFunc = function()
      setColor(previous.r, previous.g, previous.b)
    end,
  })
end

-- Cuadrado de color: muestra el color actual y al pulsarlo abre el selector.
Widgets.SWATCH_SIZE = 22
function Widgets.ColorSwatch(parent, getColor, setColor)
  local swatch = CreateFrame("Button", nil, parent, "BackdropTemplate")
  swatch:SetSize(Widgets.SWATCH_SIZE, Widgets.SWATCH_SIZE)
  TrackHover(swatch)
  Theme:Skin(swatch, "swatch")
  swatch.fill = swatch:CreateTexture(nil, "ARTWORK")
  swatch.fill:SetPoint("TOPLEFT", swatch, "TOPLEFT", 2, -2)
  swatch.fill:SetPoint("BOTTOMRIGHT", swatch, "BOTTOMRIGHT", -2, 2)
  swatch.Refresh = function(self)
    local color = getColor()
    self.fill:SetColorTexture(color.r, color.g, color.b, 1)
  end
  swatch:SetScript("OnClick", function(self)
    Widgets.OpenColorPicker(getColor(), function(red, green, blue)
      self.fill:SetColorTexture(red, green, blue, 1)
      setColor(red, green, blue)
    end)
  end)
  return swatch
end

local function BuildTextDialog()
  local dialog = CreateFrame("Frame", "ArsilusTextDialog", UIParent, "BackdropTemplate")
  dialog:SetSize(480, 320)
  dialog:SetPoint("CENTER")
  dialog:SetFrameStrata("FULLSCREEN_DIALOG")
  dialog:EnableMouse(true)
  dialog:Hide()
  dialog.title = Widgets.Label(dialog, "", "GameFontNormal")
  dialog.title:SetPoint("TOPLEFT", dialog, "TOPLEFT", 20, -18)
  Widgets.Window(dialog, dialog.title, true)
  -- Fondo detrás del texto, siempre por debajo del cuadro de texto.
  local field = CreateFrame("Frame", nil, dialog, "BackdropTemplate")
  field:SetFrameLevel(dialog:GetFrameLevel())
  field:SetPoint("TOPLEFT", dialog, "TOPLEFT", 14, -36)
  field:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -14, 46)
  Theme:Skin(field, "field")
  local scroll = CreateFrame("ScrollFrame", nil, dialog, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", dialog, "TOPLEFT", 20, -42)
  scroll:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -38, 52)
  local editBox = CreateFrame("EditBox", nil, scroll)
  editBox:SetMultiLine(true)
  editBox:SetAutoFocus(false)
  editBox:SetFontObject(ChatFontNormal)
  editBox:SetWidth(410)
  editBox:SetScript("OnEscapePressed", function()
    dialog:Hide()
  end)
  scroll:SetScrollChild(editBox)
  dialog.editBox = editBox
  dialog.accept = Widgets.Button(dialog, L.ACCEPT, 120, function()
    local handler = dialog.onAccept
    dialog:Hide()
    if handler then
      handler(editBox:GetText())
    end
  end)
  dialog.accept:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -4, 14)
  dialog.accept:SetVariant("primary")
  local close = Widgets.Button(dialog, L.CLOSE, 120, function()
    dialog:Hide()
  end)
  close:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 4, 14)
  table.insert(UISpecialFrames, "ArsilusTextDialog")
  return dialog
end

-- Ventana de texto multilínea: macros, exportar (solo copiar) e importar.
function Widgets.TextDialog(title, initialText, acceptLabel, onAccept)
  local dialog = Widgets.textDialog
  if not dialog then
    dialog = BuildTextDialog()
    Widgets.textDialog = dialog
  end
  dialog.title:SetText(title)
  dialog.editBox:SetText(initialText or "")
  dialog.onAccept = onAccept
  dialog.accept:SetText(acceptLabel or L.ACCEPT)
  dialog.accept:SetShown(onAccept ~= nil)
  dialog:Show()
  dialog.editBox:SetFocus()
  dialog.editBox:HighlightText()
end

function Widgets.Confirm(message, onAccept)
  StaticPopup_Show("ARSILUS_CONFIRM", message, nil, onAccept)
end
