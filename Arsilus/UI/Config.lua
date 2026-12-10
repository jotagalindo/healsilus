-- Ventana de configuración: barra lateral con el logo y las pestañas agrupadas por módulo (Curación, Tanque,
-- Bolsas y General), cabecera con el perfil activo, el que se edita si es otro (con un botón para volver), el aviso
-- de cambios pendientes y lo que añadan los módulos (botones y notas), y una tarjeta con el contenido de la pestaña
-- elegida.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets
local THEME = Widgets.THEME
local ColorValues = Widgets.ColorValues

local Config = {
  tabs = {}, tabOrder = {}, groups = {}, groupLabels = {}, headerButtons = {}, headerNotes = {}, built = false,
  selected = nil,
}
ns.Config = Config

-- Área de contenido de cada pestaña (780 × 506: lo más alto, la pestaña Aggro del tanque con su placa de ejemplo
-- debajo de los recuadros de los textos, llega a 506 px); la tarjeta la rodea con su margen interior.
local CONTENT_WIDTH, CONTENT_HEIGHT = 780, 506
local SIDEBAR_WIDTH, HEADER_HEIGHT, MARGIN = 168, 60, 14
local CARD_PADDING, CARD_TITLE_HEIGHT = 16, 34
local CARD_WIDTH = CONTENT_WIDTH + 2 * CARD_PADDING
local CARD_HEIGHT = CONTENT_HEIGHT + CARD_TITLE_HEIGHT + 2 * CARD_PADDING
local WIDTH = SIDEBAR_WIDTH + MARGIN + CARD_WIDTH + MARGIN
local HEIGHT = HEADER_HEIGHT + CARD_HEIGHT + MARGIN
local TAB_HEIGHT, TAB_GAP, TABS_TOP, GROUP_HEIGHT = 32, 4, -70, 20
-- Las filas de la barra lateral acaban encima de la versión (abajo, a 12 px del borde) y las pestañas se encogen
-- hasta MIN_TAB_HEIGHT si no caben; la barra va de 3 px bajo el borde de arriba a 1 px sobre el de abajo.
local SIDEBAR_FOOTER, MIN_TAB_HEIGHT = 30, 22
local SIDEBAR_ROOM = HEIGHT - 4 + TABS_TOP - SIDEBAR_FOOTER
Config.SIZE = { width = WIDTH, height = HEIGHT, content = { CONTENT_WIDTH, CONTENT_HEIGHT } }

-- Logo e iconos propios (Media/, generados desde tools/icons con build.py). Los de las pestañas son
-- blancos y la barra lateral los tiñe: gris, claro al pasar el ratón y verde la pestaña elegida.
local LOGO = ns.MEDIA_PATH .. "Logo"

-- Nombre de la clase en el idioma del cliente; su código si el cliente no lo da.
function Config.ClassName(classToken)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classToken]) or tostring(classToken)
end
local ClassName = Config.ClassName

-- Una especialización con el nombre de su rama de talentos, si se sabe (Profiles.SpecName).
local function DescribeSpec(characterKey, specIndex)
  local name = ns.Profiles.SpecName(characterKey, specIndex)
  if name then
    return string.format(L.SOURCE_SPEC_NAMED, characterKey, specIndex, name)
  end
  return string.format(L.SOURCE_SPEC, characterKey, specIndex)
end

function Config.DescribeSource()
  local profiles = ns.Profiles
  if profiles.source == "spec" then
    return DescribeSpec(profiles.characterKey, ns.Profiles.ActiveSpecGroup())
  end
  if profiles.source == "character" then
    return string.format(L.SOURCE_CHARACTER, profiles.characterKey)
  end
  return string.format(L.SOURCE_CLASS, ClassName(profiles.classToken))
end

-- Un perfil guardado (entrada de ListCopySources, ListSaved o EntryOf).
function Config.DescribeCopySource(source)
  if source.kind == "class" then
    return string.format(L.SOURCE_CLASS, ClassName(source.classToken))
  end
  if source.kind == "character" then
    return string.format(L.SOURCE_CHARACTER, source.characterKey)
  end
  return DescribeSpec(source.characterKey, source.specIndex)
end

-- El perfil que enseñan las pestañas: el activo o, si se edita otro, ese.
function Config.DescribeEditing()
  if ns.Profiles:IsEditingActive() then
    return Config.DescribeSource()
  end
  return Config.DescribeCopySource(ns.Profiles.EntryOf(ns.Profiles:Editing()))
end

-- Grupo de la barra lateral: uno por módulo (Modules.Register lo registra) y General ("core") para el núcleo.
function Config:RegisterGroup(key, label, order)
  if self.groups[key] then
    error("Arsilus: settings group " .. tostring(key) .. " registered twice")
  end
  self.groups[key] = { key = key, label = label, order = order }
  if self.built then
    self:LayoutSidebar()
  end
end

-- icon (opcional): textura de la pestaña; sin ella, Media/Icons/<clave> del núcleo. group: su grupo ("core" si
-- no se da). options.needsProfile = false: la pestaña no lee el perfil activo (Módulos, Bolsas) y se refresca
-- también sin él; las demás solo con perfil (sus controles lo leen). Si la ventana ya está construida (un módulo
-- que carga más tarde), la pestaña se crea al momento. Una clave repetida se rechaza: saldría dos veces en la barra
-- lateral y taparía la pestaña de otro.
function Config:RegisterTab(key, label, build, refresh, icon, group, options)
  if self.tabs[key] then
    error("Arsilus: settings tab " .. tostring(key) .. " registered twice")
  end
  self.tabs[key] = {
    key = key, label = label, build = build, refresh = refresh, icon = icon or (ns.MEDIA_PATH .. "Icons\\" .. key),
    group = group or "core", needsProfile = not (options and options.needsProfile == false),
  }
  self.tabOrder[#self.tabOrder + 1] = key
  if self.built then
    self:BuildTab(key)
    self:LayoutSidebar()
  end
end

local function ByGroupOrder(left, right)
  if left.order ~= right.order then
    return left.order < right.order
  end
  return left.key < right.key
end

-- Filas de la barra lateral: por cada grupo con pestañas, en su orden, su título y sus pestañas en el orden en que
-- se registraron. Una pestaña de un grupo sin registrar va al final, con la clave del grupo como título.
function Config:SidebarRows()
  local byGroup, groups = {}, {}
  for _, key in ipairs(self.tabOrder) do
    local groupKey = self.tabs[key].group
    if not byGroup[groupKey] then
      byGroup[groupKey] = {}
      groups[#groups + 1] = self.groups[groupKey] or { key = groupKey, label = groupKey, order = math.huge }
    end
    table.insert(byGroup[groupKey], key)
  end
  table.sort(groups, ByGroupOrder)
  local rows = {}
  for _, group in ipairs(groups) do
    rows[#rows + 1] = { kind = "group", key = group.key, label = group.label }
    for _, key in ipairs(byGroup[group.key]) do
      rows[#rows + 1] = { kind = "tab", key = key }
    end
  end
  return rows
end

-- Desplazamiento desde arriba de cada fila: un título de grupo ocupa GROUP_HEIGHT; una pestaña, su alto y el hueco.
-- Si con TAB_HEIGHT no caben encima de la versión, las pestañas se encogen lo justo (nunca por debajo de
-- MIN_TAB_HEIGHT). Devuelve también el alto de cada pestaña y cuánto falta aún de sitio (0 si cabe): la ventana
-- crece eso.
function Config.SidebarOffsets(rows)
  local groupCount, tabCount = 0, 0
  for _, row in ipairs(rows) do
    if row.kind == "group" then
      groupCount = groupCount + 1
    else
      tabCount = tabCount + 1
    end
  end
  local tabHeight = TAB_HEIGHT
  local tabRoom = SIDEBAR_ROOM - groupCount * GROUP_HEIGHT
  if tabCount > 0 and tabCount * (TAB_HEIGHT + TAB_GAP) > tabRoom then
    tabHeight = math.max(MIN_TAB_HEIGHT, math.floor(tabRoom / tabCount) - TAB_GAP)
  end
  local offsets, y = {}, TABS_TOP
  for position, row in ipairs(rows) do
    offsets[position] = y
    y = y - (row.kind == "group" and GROUP_HEIGHT or (tabHeight + TAB_GAP))
  end
  return offsets, tabHeight, math.max(0, TABS_TOP - y - SIDEBAR_ROOM)
end

-- Coloca los títulos de grupo y los botones de las pestañas (también tras añadir una pestaña o un grupo tarde).
-- Un título ya creado toma de nuevo su nombre: el de un grupo que llega después que sus pestañas deja de ser la
-- clave. Ningún título se queda sin pestañas: las pestañas no se quitan ni cambian de grupo. Con tantas pestañas
-- que ni encogidas caben, la ventana crece por abajo (la tarjeta del contenido sigue arriba).
function Config:LayoutSidebar()
  local rows = self:SidebarRows()
  local offsets, tabHeight, overflow = Config.SidebarOffsets(rows)
  self.frame:SetHeight(HEIGHT + overflow)
  for position, row in ipairs(rows) do
    if row.kind == "group" then
      local label = self.groupLabels[row.key]
      if label then
        label:SetText(row.label)
      else
        label = Widgets.Label(self.sidebar, row.label, "GameFontDisableSmall")
        self.groupLabels[row.key] = label
      end
      label:ClearAllPoints()
      label:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 14, offsets[position] - 4)
    else
      local button = self.tabs[row.key].button
      button:SetHeight(tabHeight)
      button:ClearAllPoints()
      button:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 8, offsets[position])
    end
  end
end

-- Columna izquierda: logo, nombre con la etiqueta beta, una pestaña por fila y la versión abajo.
local function BuildSidebar(frame)
  local sidebar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  sidebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -3)
  sidebar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
  sidebar:SetWidth(SIDEBAR_WIDTH)
  sidebar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
  sidebar:SetBackdropColor(ColorValues(THEME.sidebar))
  local edge = Widgets.Line(sidebar, THEME.border)
  edge:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
  edge:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
  edge:SetWidth(1)

  local logo = sidebar:CreateTexture(nil, "ARTWORK")
  logo:SetSize(34, 34)
  logo:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 12, -14)
  logo:SetTexture(LOGO)
  local title = Widgets.Label(sidebar, L.CONFIG_TITLE, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -1)
  local badge = Widgets.Label(sidebar, "BETA", "GameFontHighlightSmall")
  badge:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
  badge:SetTextColor(ColorValues(THEME.badge))

  local version = Widgets.Label(sidebar, "v" .. tostring(ns.version) .. "  ·  /ars", "GameFontDisableSmall")
  version:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 14, 12)
  return sidebar
end

-- Franja superior derecha: perfil activo con las notas de los módulos y, debajo, el perfil editado si es otro (con
-- el botón para volver al activo) y el aviso de pendientes; a la derecha, el botón de cerrar (los botones de los
-- módulos se añaden con AddHeaderButton).
function Config:BuildHeader(frame)
  local sourceText = Widgets.Label(frame, "", "GameFontHighlight")
  sourceText:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR_WIDTH + MARGIN + 2, -18)
  sourceText:SetWordWrap(false)
  local editingText = Widgets.Label(frame, "", "GameFontHighlightSmall")
  editingText:SetPoint("TOPLEFT", sourceText, "BOTTOMLEFT", 0, -5)
  editingText:SetTextColor(ColorValues(THEME.accent))
  editingText:Hide()
  local editingBack = Widgets.Button(frame, L.PROFILES_EDITING_BACK, 130, function()
    ns.Profiles:Edit(nil)
  end)
  editingBack:SetHeight(18)
  editingBack:SetPoint("LEFT", editingText, "RIGHT", 8, 0)
  editingBack:Hide()
  local pendingText = Widgets.Label(frame, L.CONFIG_PENDING, "GameFontHighlightSmall")
  pendingText:SetPoint("TOPLEFT", sourceText, "BOTTOMLEFT", 0, -5)
  pendingText:SetTextColor(ColorValues(THEME.badge))
  pendingText:Hide()

  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -10)
  sourceText:SetPoint("RIGHT", close, "LEFT", -12, 0)

  local divider = Widgets.Line(frame, THEME.border)
  divider:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR_WIDTH + 1, -HEADER_HEIGHT + 4)
  divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -HEADER_HEIGHT + 4)
  divider:SetHeight(1)
  self.sourceText, self.pendingText = sourceText, pendingText
  self.editingText, self.editingBack = editingText, editingBack
end

-- Línea del perfil editado: solo si es otro que el activo; el aviso de pendientes va detrás de su botón.
function Config:UpdateEditing()
  local editingOther = not ns.Profiles:IsEditingActive()
  self.editingText:SetShown(editingOther)
  self.editingBack:SetShown(editingOther)
  self.pendingText:ClearAllPoints()
  if editingOther then
    self.editingText:SetText(string.format(L.PROFILES_EDITING, Config.DescribeEditing()))
    self.pendingText:SetPoint("LEFT", self.editingBack, "RIGHT", 12, 0)
  else
    self.pendingText:SetPoint("TOPLEFT", self.sourceText, "BOTTOMLEFT", 0, -5)
  end
end

-- Botón de cabecera de un módulo (Curación: "Mover marcos"), de derecha a izquierda desde el de cerrar. Si la
-- ventana ya existe se crea al momento.
function Config:AddHeaderButton(label, width, onClick, variant)
  local entry = { label = label, width = width, onClick = onClick, variant = variant }
  self.headerButtons[#self.headerButtons + 1] = entry
  if self.built then
    self:BuildHeaderButton(#self.headerButtons)
  end
end

function Config:BuildHeaderButton(position)
  local entry = self.headerButtons[position]
  local button = Widgets.Button(self.frame, entry.label, entry.width, entry.onClick)
  button:SetHeight(26)
  if entry.variant then
    button:SetVariant(entry.variant)
  end
  local previous = self.headerButtons[position - 1]
  if previous then
    button:SetPoint("RIGHT", previous.button, "LEFT", -8, 0)
  else
    button:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -44, -17)
  end
  entry.button = button
  self.sourceText:SetPoint("RIGHT", button, "LEFT", -12, 0)
end

-- provider() devuelve un texto para la línea del perfil activo (Curación: el estilo activo) o nil.
function Config:AddHeaderNote(provider)
  self.headerNotes[#self.headerNotes + 1] = provider
end

-- Línea de la cabecera: el perfil activo y las notas de los módulos. Una nota que falla se anota y se salta.
function Config.HeaderText()
  local parts = { string.format(L.PROFILES_ACTIVE, Config.DescribeSource()) }
  for _, provider in ipairs(Config.headerNotes) do
    local ok, note = ns.Protect("Config:note", provider)
    if ok and note then
      parts[#parts + 1] = note
    end
  end
  return table.concat(parts, " · ")
end

-- Tarjeta con el título de la pestaña elegida y el área donde se dibuja su contenido.
function Config:BuildCard(frame)
  local card = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  card:SetSize(CARD_WIDTH, CARD_HEIGHT)
  card:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR_WIDTH + MARGIN, -(HEADER_HEIGHT + 4))
  Widgets.Surface(card, THEME.card, THEME.border)
  local cardTitle = Widgets.Label(card, "", "GameFontNormalLarge")
  cardTitle:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PADDING, -CARD_PADDING)
  local underline = Widgets.Line(card, THEME.accent, "ARTWORK")
  underline:SetPoint("TOPLEFT", cardTitle, "BOTTOMLEFT", 0, -6)
  underline:SetSize(36, 2)
  local content = CreateFrame("Frame", nil, card)
  content:SetSize(CONTENT_WIDTH, CONTENT_HEIGHT)
  content:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PADDING, -(CARD_PADDING + CARD_TITLE_HEIGHT))
  self.cardTitle = cardTitle
  return content
end

-- Botón de la barra lateral y panel de una pestaña (LayoutSidebar coloca el botón en su fila). El contenido lo
-- dibuja el módulo, protegido: si falla se anota, la ventana se construye igual y esa pestaña no se refresca
-- (tab.ready falso: su refresh contaría con lo que no llegó a crearse).
function Config:BuildTab(key)
  local tab = self.tabs[key]
  tab.button = Widgets.SidebarTab(self.sidebar, tab.label, tab.icon, SIDEBAR_WIDTH - 16, function()
    Config:SelectTab(key)
  end)
  tab.panel = CreateFrame("Frame", nil, self.content)
  tab.panel:SetAllPoints(self.content)
  tab.panel:Hide()
  tab.ready = ns.Protect("Config:tab:" .. key, tab.build, tab.panel)
end

function Config:Build()
  local frame = CreateFrame("Frame", "ArsilusConfigFrame", UIParent, "BackdropTemplate")
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  Widgets.Surface(frame, THEME.window, THEME.border)
  Widgets.AccentStrip(frame)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  table.insert(UISpecialFrames, "ArsilusConfigFrame")
  -- Antes de construir nada: los botones de cabecera y las pestañas lo usan.
  self.frame = frame

  self.sidebar = BuildSidebar(frame)
  self:BuildHeader(frame)
  for position in ipairs(self.headerButtons) do
    self:BuildHeaderButton(position)
  end
  self.content = self:BuildCard(frame)
  for _, key in ipairs(self.tabOrder) do
    self:BuildTab(key)
  end
  self.built = true
  self:LayoutSidebar()
  frame:SetScript("OnShow", function()
    Config:Refresh()
  end)
  for _, row in ipairs(self:SidebarRows()) do
    if row.kind == "tab" then
      self:SelectTab(row.key)
      return
    end
  end
end

function Config:SelectTab(key)
  self.selected = key
  for tabKey, tab in pairs(self.tabs) do
    tab.panel:SetShown(tabKey == key)
    tab.button:SetSelected(tabKey == key)
  end
  if self.cardTitle and self.tabs[key] then
    self.cardTitle:SetText(self.tabs[key].label)
  end
  self:Refresh()
end

function Config:Toggle()
  if not self.built then
    self:Build()
  end
  self.frame:SetShown(not self.frame:IsShown())
end

function Config:UpdatePending()
  if self.built then
    self.pendingText:SetShown(ns.CombatQueue:Count() > 0)
  end
end

-- Sin perfil activo (aún no elegido, o no se pudo elegir: el error está en /ars diag) la línea del perfil no cambia
-- y solo se refrescan las pestañas que no lo necesitan (needsProfile falso).
function Config:Refresh()
  if not self.built or not self.frame:IsShown() then
    return
  end
  local hasProfile = ns.Profiles.active ~= nil
  if hasProfile then
    self.sourceText:SetText(Config.HeaderText())
    self:UpdateEditing()
  end
  self:UpdatePending()
  local tab = self.tabs[self.selected]
  if tab and tab.ready and tab.refresh and (hasProfile or not tab.needsProfile) then
    tab.refresh(tab.panel)
  end
end

-- part (opcional, para "style"): la parte del estilo que cambió ("bar", "text", "layout", "auras"…).
-- Sin part, los receptores rehacen todo lo de esa sección. Con otro perfil en edición, lo cambiado no está en uso y
-- no se avisa (los marcos y las placas no tienen nada que rehacer); los estilos son de la cuenta y siempre avisan.
function Config:Changed(section, part)
  if section == "style" or ns.Profiles:IsEditingActive() then
    ns.Events:Fire("SETTINGS_CHANGED", section, part)
  end
  self:Refresh()
end

-- Página en Opciones → AddOns con un botón que abre la ventana propia.
function Config:RegisterSettingsCategory()
  if not Settings or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then
    ns.RecordError("Config:Settings", "Settings API missing")
    return
  end
  local panel = CreateFrame("Frame")
  local description = Widgets.Label(panel, L.SETTINGS_DESCRIPTION, "GameFontHighlight")
  description:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
  description:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  local open = Widgets.Button(panel, L.SETTINGS_OPEN, 240, function()
    if SettingsPanel and SettingsPanel:IsShown() then
      HideUIPanel(SettingsPanel)
    end
    if not Config.built then
      Config:Build()
    end
    Config.frame:Show()
  end)
  open:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -12)
  local category = Settings.RegisterCanvasLayoutCategory(panel, "Arsilus")
  Settings.RegisterAddOnCategory(category)
  self.settingsCategory = category
end

ns.Events:Register("PROFILE_CHANGED", function()
  Config:Refresh()
end)

ns.Events:Register("EDITING_CHANGED", function()
  Config:Refresh()
end)

ns.Events:Register("COMBAT_QUEUE_CHANGED", function()
  Config:UpdatePending()
end)

ns.Events:Register("MODULE_TOGGLED", function()
  Config:Refresh()
end)

Config:RegisterGroup("core", L.GROUP_GENERAL, 100)
