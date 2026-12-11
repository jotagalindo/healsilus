-- Ventanas de bolsas y de banco: cabecera (título, buscador, modo vender, personajes, banco, Limpiar y cerrar), los objetos en
-- apartados (apilados, o uno al lado de otro si caben con "Compactar los apartados"), el apartado Libres (las
-- bolsas normales y, aparte, cada bolsa de profesión), las monedas que sigues en la mochila (CurrencyRow, solo en la de
-- bolsas) y el pie (huecos de bolsa: BagSlots en la de bolsas y BankSlots en la del banco; huecos libres y
-- oro). Muestran lo que lleva el personaje
-- ahora mismo (botones de Blizzard, uno por hueco) o lo guardado (botones de solo lectura): otro
-- personaje, o tu banco lejos del banquero. Cerradas no se rehacen: se marcan (dirty) y se rehacen al
-- abrirse o justo antes de entrar en combate, para abrirse ya hechas en combate.
-- En combate no se crean ni se mueven botones: cada uno se repinta en su sitio con lo que haya en su
-- hueco y todo se reordena al salir (Core.CombatQueue).
-- Lo que el cliente marca como nuevo brilla en su sitio (ItemButton.PaintNew) hasta pasar el ratón, aunque se cierre
-- la ventana. En la de bolsas, el botón de la moneda (al lado del buscador) enciende el modo vender: un clic en un
-- objeto lo marca o lo desmarca para venderlo al abrir un mercader (Junk), y se apaga al cerrar la ventana.
-- Cada ventana se mueve arrastrando cualquier parte que no sea un botón, un objeto o el buscador (el
-- cursor lo avisa), también en combate: la plantilla de los botones de objeto no es protegida.
local _, ns = ...
local L = ns.L

-- all: las ventanas creadas (una marca para vender cambia la moneda en todas).
local BagWindow = { all = {} }
ns.BagWindow = BagWindow

BagWindow.PADDING = 10
BagWindow.HEADER_HEIGHT = 68
BagWindow.SEARCH_TOP = 40
BagWindow.SECTION_TITLE_HEIGHT = 20
BagWindow.SECTION_GAP = 6
-- Entre dos apartados de la misma fila (compactados) y entre el nombre y el recuento de un título.
BagWindow.BLOCK_GAP = 12
BagWindow.TITLE_COUNT_GAP = 8
BagWindow.SPACING = 4
-- Opacidad del icono de la bolsa de profesión en su casilla de Libres, debajo del número.
BagWindow.FREE_ICON_ALPHA = 0.45
-- El pie lleva las bolsas equipadas (BagSlots), los huecos y el oro.
BagWindow.FOOTER_HEIGHT = 34
BagWindow.FOOTER_TEXT_BOTTOM = 11
BagWindow.FOOTER_GAP = 6
BagWindow.MESSAGE_HEIGHT = 30
BagWindow.MIN_WIDTH = 300
-- Botón del modo vender, a la derecha del buscador, y su moneda.
BagWindow.SELL_BUTTON_SIZE = 22
BagWindow.SELL_ICON_SIZE = 14
BagWindow.SELL_ATLAS = "bags-junkcoin"
BagWindow.FRAME_NAMES = { bags = "HealsilusBagsFrame", bank = "HealsilusBankFrame" }

-- sections: los de Inventory.Sections. free: el de FreeSection (nil: sin apartado Libres). options: { columns, size,
-- compact, titleWidth(clave, recuento) }: titleWidth da el ancho del título de un apartado (nombre y recuento) y solo
-- hace falta al compactar.
-- Cada apartado es un bloque: el título (el nombre a la izquierda y el recuento a la derecha) y sus casillas en filas
-- de `columns`. Sin compactar, cada bloque va en su fila con el ancho de la ventana. Compactando, los bloques van uno
-- detrás de otro en la misma fila mientras quepan, cada uno del ancho de sus casillas o de su título si es más largo.
-- Devuelve { width, height, titles = { { key, count, x, y, width } }, cells = { { item, x, y } }, free = { { x, y } } }
-- con x e y desde la esquina de arriba a la izquierda de la ventana (y hacia abajo, en positivo); count es el texto
-- del recuento y free, una posición por casilla de Libres (las de free.tiles, en su orden).
function BagWindow.ComputeLayout(sections, free, options)
  local padding, spacing, columns = BagWindow.PADDING, BagWindow.SPACING, options.columns
  local step = options.size + spacing
  local contentWidth = math.max(columns * step - spacing, BagWindow.MIN_WIDTH - padding * 2)
  local blocks = {}
  for _, section in ipairs(sections) do
    blocks[#blocks + 1] = { key = section.key, count = tostring(#section.items), items = section.items }
  end
  if free then
    blocks[#blocks + 1] = { key = "free", count = free.text, tiles = #free.tiles }
  end
  local layout = { width = contentWidth + padding * 2, titles = {}, cells = {}, free = {} }
  local x, y, rowHeight = padding, BagWindow.HEADER_HEIGHT, 0
  for _, block in ipairs(blocks) do
    local tiles = block.items and #block.items or block.tiles
    local width = contentWidth
    if options.compact then
      local cellsWidth = math.min(tiles, columns) * step - spacing
      local titleWidth = options.titleWidth and options.titleWidth(block.key, block.count) or 0
      width = math.min(contentWidth, math.max(cellsWidth, titleWidth))
    end
    if x > padding and x + width > padding + contentWidth then
      x = padding
      y = y + rowHeight + BagWindow.SECTION_GAP
      rowHeight = 0
    end
    layout.titles[#layout.titles + 1] = { key = block.key, count = block.count, x = x, y = y, width = width }
    local top = y + BagWindow.SECTION_TITLE_HEIGHT
    for position = 1, tiles do
      local column = (position - 1) % columns
      local row = math.floor((position - 1) / columns)
      local cell = { x = x + column * step, y = top + row * step }
      if block.items then
        cell.item = block.items[position]
        layout.cells[#layout.cells + 1] = cell
      else
        layout.free[#layout.free + 1] = cell
      end
    end
    rowHeight = math.max(rowHeight, BagWindow.SECTION_TITLE_HEIGHT + math.ceil(tiles / columns) * step - spacing)
    x = x + width + BagWindow.BLOCK_GAP
  end
  if #blocks > 0 then
    y = y + rowHeight
  end
  layout.height = y + padding + BagWindow.FOOTER_HEIGHT
  return layout
end

-- Nombre del tipo de una bolsa de profesión ("Hierbas").
function BagWindow.FamilyName(family)
  return L["FAMILY_" .. string.upper(ns.Inventory.FamilyKey(family))]
end

-- Icono de una bolsa equipada (las del banco no tienen hueco de inventario propio en Forever: sin icono).
function BagWindow.BagIcon(bag)
  local equipped = false
  for _, equippedBag in ipairs(ns.Inventory.EquippedBagIDs()) do
    equipped = equipped or equippedBag == bag
  end
  if not equipped then
    return nil
  end
  return GetInventoryItemTexture("player", C_Container.ContainerIDToInventoryID(bag))
end

-- Apartado Libres de lo de ahora (data: el de ReadData). El recuento dice los huecos libres de las bolsas normales y,
-- detrás, los de cada bolsa de profesión con su tamaño ("38 · Hierbas 3/12"): en ella solo cabe lo suyo. Una casilla
-- por sitio con hueco, con su número encima: el primer hueco libre de las normales y el de cada bolsa de profesión
-- con sitio (special: esa bolsa, para su icono). nil sin ninguna casilla: todo lleno.
-- Devuelve { text, tiles = { { count, bag, slot, special } } }.
function BagWindow.FreeSection(data)
  local parts = { tostring(data.freeCount) }
  local tiles = {}
  if data.firstFree then
    tiles[1] = { count = data.freeCount, bag = data.firstFree.bag, slot = data.firstFree.slot }
  end
  for _, special in ipairs(data.special or {}) do
    parts[#parts + 1] = string.format(L.FREE_SPECIAL, BagWindow.FamilyName(special.family), special.freeCount,
      special.total)
    if special.firstFree then
      tiles[#tiles + 1] = {
        count = special.freeCount, bag = special.firstFree.bag, slot = special.firstFree.slot, special = special,
      }
    end
  end
  if #tiles == 0 then
    return nil
  end
  return { text = table.concat(parts, " · "), tiles = tiles }
end

-- Oro con sus iconos. En Forever está en C_CurrencyInfo (la global GetCoinTextureString de otros
-- clientes no existe); sin ninguna de las dos, el número a secas.
function BagWindow.MoneyText(money)
  if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
    return C_CurrencyInfo.GetCoinTextureString(money)
  end
  if GetCoinTextureString then
    return GetCoinTextureString(money)
  end
  return tostring(money)
end

-- Nombre del personaje con el color de su clase.
function BagWindow.ColoredName(key, class)
  local red, green, blue = ns.Media.ClassColor(class)
  local function Byte(value)
    return math.floor(value * 255 + 0.5)
  end
  return string.format("|cff%02x%02x%02x%s|r", Byte(red), Byte(green), Byte(blue), ns.CharacterStore.DisplayName(key))
end

local Window = {}
Window.__index = Window

-- Cursor de mover sobre las partes de la ventana que se pueden arrastrar.
local function ShowMoveCursor()
  if SetCursor then
    SetCursor("UI_MOVE_CURSOR")
  end
end

local function ResetMoveCursor()
  if ResetCursor then
    ResetCursor()
  end
end

-- kind: "bags" o "bank". options (todo opcional): onClosed(window), onShowBank(characterKey o nil),
-- onChanged() (algo cambió para todas las ventanas: apartados, personajes) y anchor (marco al que se
-- pega la ventana del banco mientras no tenga posición guardada). Necesita ns.db.
function BagWindow.New(kind, options)
  local window = setmetatable({
    kind = kind, options = options or {}, characterKey = nil, query = "", holders = {}, liveButtons = {},
    liveCount = 0, savedButtons = {}, sectionTitles = {}, freeOverlays = {}, showingLive = false, dirty = true,
    stale = {}, moving = false, marking = false,
  }, Window)
  window:Build()
  BagWindow.all[#BagWindow.all + 1] = window
  return window
end

function Window:Build()
  local Widgets = ns.Widgets
  local padding = BagWindow.PADDING
  local name = BagWindow.FRAME_NAMES[self.kind]
  local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetSize(BagWindow.MIN_WIDTH, BagWindow.HEADER_HEIGHT + padding + BagWindow.FOOTER_HEIGHT)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  -- La posición la guarda el módulo (ArsilusBagsDB), no la caché de marcos del cliente.
  if frame.SetDontSavePosition then
    frame:SetDontSavePosition(true)
  end
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function()
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function()
    self:StopMoving()
  end)
  frame:SetScript("OnEnter", ShowMoveCursor)
  frame:SetScript("OnLeave", ResetMoveCursor)
  frame:Hide()
  frame:SetScript("OnShow", function()
    if self.dirty then
      ns.Protect("Bags:Window:Show", self.Refresh, self)
    else
      ns.Protect("Bags:Window:Show", self.Reopen, self)
    end
  end)
  frame:SetScript("OnHide", function()
    ns.Protect("Bags:Window:Hide", self.OnClosed, self)
  end)
  table.insert(UISpecialFrames, name)
  self.frame = frame

  self.title = Widgets.Label(frame, "", "GameFontNormalLarge")
  self.title:SetPoint("TOPLEFT", frame, "TOPLEFT", padding, -14)
  -- La piel del estilo general (Theme): el título se queda en su sitio, sin cabecera.
  Widgets.Window(frame, self.title, false)
  self.closeButton = Widgets.CloseButton(frame, function()
    self:Close()
  end)
  self.closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -9)
  self.charactersButton = Widgets.Button(frame, L.CHARACTERS_BUTTON, 76, function(button)
    self:OpenCharacterMenu(button)
  end)
  self.charactersButton:SetPoint("RIGHT", self.closeButton, "LEFT", -4, 0)
  if self.kind == "bags" then
    self.bankButton = Widgets.Button(frame, L.BANK_BUTTON, 56, function()
      if self.options.onShowBank then
        self.options.onShowBank(self.characterKey)
      end
    end)
    self.bankButton:SetPoint("RIGHT", self.charactersButton, "LEFT", -4, 0)
    self:BuildCleanup()
    self:BuildSellToggle()
  end
  self:BuildSearch()

  self.message = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.message:SetPoint("TOPLEFT", frame, "TOPLEFT", padding, -(BagWindow.HEADER_HEIGHT + 4))
  self.message:SetPoint("RIGHT", frame, "RIGHT", -padding, 0)
  self.message:Hide()
  self.footerSlots = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.footerMoney = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.footerMoney:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -padding, BagWindow.FOOTER_TEXT_BOTTOM)
  self.footerMoney:SetJustifyH("RIGHT")
  local function Focus(bag)
    self:FocusBag(bag)
  end
  if self.kind == "bags" then
    self.bagSlots = ns.BagSlots.New(frame, padding, Focus)
  else
    self.bagSlots = ns.BankSlots.New(frame, padding, Focus)
  end
  self:PlaceFooterText(self.bagSlots ~= nil)
  -- Las monedas, encima del pie: como en las bolsas de Blizzard, solo en la de bolsas.
  if self.kind == "bags" then
    self.currencyRow = ns.CurrencyRow.New(frame, padding, BagWindow.FOOTER_HEIGHT)
  end

  -- Textos escondidos para medir el ancho de los títulos al compactar los apartados, con las fuentes de los títulos.
  self.measureName = Widgets.Label(frame, "", "GameFontNormal")
  self.measureName:Hide()
  self.measureCount = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.measureCount:Hide()
  self:RestorePosition()
end

-- Limpiar (solo en la de bolsas): como el botón de Blizzard (BagItemAutoSortButton), C_Container.SortBags, que
-- junta los montones, ordena y mete en cada bolsa de profesión lo que cabe en ella. Fuera de combate.
function Window:BuildCleanup()
  local button = ns.Widgets.Button(self.frame, L.CLEANUP_BUTTON, 56, function()
    BagWindow.Cleanup()
  end)
  button:SetPoint("RIGHT", self.bankButton, "LEFT", -4, 0)
  button:HookScript("OnEnter", function(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L.CLEANUP_TOOLTIP, nil, nil, nil, nil, true)
    GameTooltip:Show()
  end)
  button:HookScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  self.cleanupButton = button
end

function BagWindow.Cleanup()
  if ns.CombatQueue:InCombat() then
    ns.Print(L.CLEANUP_IN_COMBAT)
    return
  end
  if SOUNDKIT and SOUNDKIT.UI_BAG_SORTING_01 then
    PlaySound(SOUNDKIT.UI_BAG_SORTING_01)
  end
  C_Container.SortBags()
end

-- Modo vender (solo en la de bolsas): botón con la moneda de Blizzard a la derecha del buscador. Encendido, se pinta
-- como el elegido de un grupo (SetSelected): verde en el estilo plano y hundido y con brillo en el vanilla, que no
-- distingue la variante primary de un botón normal.
function Window:BuildSellToggle()
  local size = BagWindow.SELL_BUTTON_SIZE
  local button = ns.Widgets.Button(self.frame, "", size, function()
    self:SetMarking(not self.marking)
  end)
  button:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -BagWindow.PADDING, -BagWindow.SEARCH_TOP)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAtlas(BagWindow.SELL_ATLAS)
  icon:SetSize(BagWindow.SELL_ICON_SIZE, BagWindow.SELL_ICON_SIZE)
  icon:SetPoint("CENTER", button, "CENTER", 0, 0)
  button:HookScript("OnEnter", function(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L.SELL_MODE_TITLE)
    GameTooltip:AddLine(L.SELL_MODE_TOOLTIP, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  button:HookScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  self.sellButton = button
end

-- Enciende o apaga el modo vender: la capa de cada objeto se queda los clics (ItemButton.AddMarker).
function Window:SetMarking(marking)
  if self.marking == marking then
    return
  end
  self.marking = marking
  for _, button in pairs(self.liveButtons) do
    ns.ItemButton.SetMarking(button, marking)
  end
  if self.sellButton then
    self.sellButton:SetSelected(marking)
  end
end

-- Un clic en el modo vender: marca o desmarca el objeto y todos los iguales, y la moneda cambia en todas las ventanas.
-- Un objeto que el mercader no compra no se marca: lo dice el chat.
function Window:ToggleJunk(button)
  local item = button.healsilusItem
  if item == nil then
    return
  end
  if ns.Junk.Toggle(item) == nil then
    ns.Print(L.JUNK_NO_VALUE)
    return
  end
  for _, window in ipairs(BagWindow.all) do
    window:RepaintJunk()
  end
end

-- La moneda de lo que se vende, en los objetos de ahora de la ventana.
function Window:RepaintJunk()
  for _, button in pairs(self.liveButtons) do
    ns.ItemButton.UpdateJunk(button)
  end
end

-- Ancho de un título de apartado: su nombre, el hueco y su recuento.
function Window:TitleWidth(key, count)
  self.measureName:SetText(ns.Categories.Label(key))
  self.measureCount:SetText(count)
  return math.ceil(self.measureName:GetStringWidth() + BagWindow.TITLE_COUNT_GAP + self.measureCount:GetStringWidth())
end

-- Número de huecos libres (y el icono de la bolsa de profesión) encima de una casilla de Libres; no recoge el ratón,
-- así que soltar un objeto ahí lo suelta en el botón de debajo (el primer hueco libre de ese sitio).
function Window:FreeOverlay(position)
  local overlay = self.freeOverlays[position]
  if not overlay then
    overlay = CreateFrame("Frame", nil, self.frame)
    overlay:SetFrameLevel(self.frame:GetFrameLevel() + 20)
    overlay.icon = overlay:CreateTexture(nil, "ARTWORK")
    overlay.icon:SetAllPoints(overlay)
    overlay.icon:SetAlpha(BagWindow.FREE_ICON_ALPHA)
    overlay.label = ns.Widgets.Label(overlay, "", "GameFontHighlight")
    overlay.label:SetPoint("CENTER", overlay, "CENTER", 0, 0)
    self.freeOverlays[position] = overlay
  end
  return overlay
end

function Window:BuildSearch()
  local Widgets = ns.Widgets
  local padding = BagWindow.PADDING
  local box = CreateFrame("EditBox", nil, self.frame, "BackdropTemplate")
  box:SetHeight(22)
  box:SetPoint("TOPLEFT", self.frame, "TOPLEFT", padding, -BagWindow.SEARCH_TOP)
  if self.sellButton then
    box:SetPoint("TOPRIGHT", self.sellButton, "TOPLEFT", -4, 0)
  else
    box:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -padding, -BagWindow.SEARCH_TOP)
  end
  box:SetAutoFocus(false)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetTextInsets(8, 8, 0, 0)
  ns.Theme:Skin(box, "input")
  local hint = Widgets.Label(box, L.SEARCH_HINT, "GameFontDisableSmall")
  hint:SetPoint("LEFT", box, "LEFT", 8, 0)
  box:SetScript("OnTextChanged", function(edited)
    local text = edited:GetText() or ""
    hint:SetShown(text == "")
    self:SetSearch(text)
  end)
  box:SetScript("OnEscapePressed", function(edited)
    edited:SetText("")
    edited:ClearFocus()
  end)
  box:SetScript("OnEnterPressed", function(edited)
    edited:ClearFocus()
  end)
  self.searchBox = box
  self.searchHint = hint
end

function Window:StartMoving()
  self.moving = true
  self.frame:StartMoving()
end

-- Suelta la ventana donde esté y guarda el sitio.
function Window:StopMoving()
  self.moving = false
  self.frame:StopMovingOrSizing()
  self:SavePosition()
end

function Window:SavePosition()
  local point, _, relativePoint, x, y = self.frame:GetPoint(1)
  if point then
    ns.db.positions[self.kind] = { point = point, relativePoint = relativePoint, x = x, y = y }
  end
end

-- Olvida el sitio guardado y vuelve al de serie.
function Window:ResetPosition()
  ns.db.positions[self.kind] = nil
  self:RestorePosition()
end

function Window:RestorePosition()
  local saved = ns.db.positions[self.kind]
  local frame = self.frame
  frame:ClearAllPoints()
  if saved then
    frame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
  elseif self.kind == "bank" and self.options.anchor then
    frame:SetPoint("TOPRIGHT", self.options.anchor, "TOPLEFT", -12, 0)
  else
    frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
  end
end

function Window:Open()
  self.frame:Show()
end

function Window:Close()
  self.frame:Hide()
end

function Window:IsOpen()
  return self.frame:IsShown() == true
end

function Window:SetOpen(open)
  if open ~= self:IsOpen() then
    self.frame:SetShown(open)
  end
end

function Window:Toggle()
  self:SetOpen(not self:IsOpen())
end

-- Abierta sin nada que rehacer: lo que va encima de los huecos de bolsa y el brillo de lo que se volvió nuevo
-- mientras estaba cerrada.
function Window:Reopen()
  self:ApplyStale()
  self:ArrangeBagSlots()
  self:RepaintNewItems()
end

-- Cerrada, apunta lo que pidió pending (NewPending de Bootstrap) sin repintar nada: cooldowns, money, bagSlots,
-- quests, slots (algún candado) y currencies. Lo repinta ApplyStale al abrirse; si antes hay que rehacerla entera
-- (dirty), Refresh repinta todo lo que cambió salvo los enfriamientos, que también aplica.
function Window:MarkStale(pending, hasSlots)
  local stale = self.stale
  stale.cooldowns = stale.cooldowns or pending.cooldowns or nil
  stale.money = stale.money or pending.money or nil
  stale.bagSlots = stale.bagSlots or pending.bagSlots or pending.money or nil
  stale.quests = stale.quests or pending.quests or nil
  stale.slots = stale.slots or hasSlots or nil
  -- Solo la ventana que lleva monedas (la de las bolsas).
  stale.currencies = stale.currencies or (self.currencyRow ~= nil and pending.currencies) or nil
end

-- Repinta lo apuntado con MarkStale (la ventana ya se ve): solo lo de ahora tiene objetos, monedas y enfriamientos
-- que se queden viejos; el oro y los huecos de bolsa, también lo guardado.
function Window:ApplyStale()
  local stale = self.stale
  if next(stale) == nil then
    return
  end
  self.stale = {}
  if self.showingLive then
    if stale.slots then
      self:RepaintInPlace()
    elseif stale.quests then
      self:RepaintQuestMarks()
    end
    if stale.cooldowns then
      self:RefreshCooldowns()
    end
    if stale.currencies then
      self:UpdateCurrencies()
    end
  end
  if stale.bagSlots then
    self:UpdateBagSlots()
  end
  if stale.money then
    self:UpdateMoney()
  end
end

-- Cerrada a mitad de arrastre (Esc), se suelta donde esté, y el modo vender se apaga. Lo nuevo sigue brillando hasta
-- pasar el ratón. Si mostraba otro personaje, al abrirse vuelve al actual.
function Window:OnClosed()
  if self.moving then
    self:StopMoving()
  end
  self:SetMarking(false)
  self:ReleaseBagSlots()
  if self.characterKey ~= nil then
    self.dirty = true
  end
  self.characterKey = nil
  if self.options.onClosed then
    self.options.onClosed(self)
  end
end

-- Algo cambió que afecta a todas las ventanas (apartados a mano, personajes borrados).
function Window:Changed()
  if self.options.onChanged then
    self.options.onChanged()
  else
    self:Refresh()
  end
end

-- key: clave de un personaje guardado; la del actual (o nil) vuelve a lo que lleva ahora.
function Window:ShowCharacter(key)
  if key == ns.CharacterKey() then
    key = nil
  end
  self.characterKey = key
  self:Refresh()
end

-- Lo de ahora mismo: las bolsas del personaje actual, o su banco mientras habla con el banquero.
function Window:IsLive()
  if self.characterKey ~= nil then
    return false
  end
  if self.kind == "bank" then
    return ns.bankOpen == true
  end
  return true
end

function Window:TitleText()
  local base = self.kind == "bank" and L.BANK_TITLE or L.BAGS_TITLE
  if self.characterKey then
    return string.format(L.TITLE_OTHER, base, ns.CharacterStore.DisplayName(self.characterKey))
  end
  return base
end

-- Oro del pie: el tuyo de ahora o el guardado del personaje que se muestra.
function Window:Money()
  if self:IsLive() then
    return GetMoney()
  end
  local character = ns.db.characters[self.characterKey or ns.CharacterKey()]
  return character and character.money or 0
end

-- read: lo que ya leyó Inventory.Read de estas bolsas (Bags:Update lo lee una vez para guardar y pintar);
-- sin él, se leen aquí.
-- Devuelve { live, items, bagIDs, total, freeCount, firstFree, special, money } de lo de ahora (los de
-- Inventory.Read), o
-- { live = false, items, money, key, missing } de lo guardado (missing: ese banco no se ha guardado).
function Window:ReadData(read)
  if self:IsLive() then
    local bagIDs = self.kind == "bank" and ns.Inventory.BankIDs() or ns.Inventory.BagIDs()
    read = read or ns.Inventory.Read(bagIDs)
    return {
      live = true, bagIDs = bagIDs, items = read.items, total = read.total, freeCount = read.freeCount,
      firstFree = read.firstFree, special = read.special, money = GetMoney(),
    }
  end
  local key = self.characterKey or ns.CharacterKey()
  local character = ns.db.characters[key]
  local saved = character and character[self.kind]
  local money = self:Money()
  if saved == nil then
    return { live = false, items = {}, money = money, key = key, missing = true }
  end
  return { live = false, items = ns.Inventory.FromSaved(saved), money = money, key = key }
end

-- read: opcional, el de ReadData.
-- Rehacerla repinta cada botón cuyo objeto cambió (ItemButton.UpdateLive), no los enfriamientos de los que siguen
-- igual: si alguno se quedó viejo con la ventana cerrada (MarkStale), se pone al día aquí.
function Window:Refresh(read)
  if not ns.db then
    return
  end
  self.dirty = false
  local staleCooldowns = self.stale.cooldowns
  self.stale = {}
  local data = self:ReadData(read)
  self.title:SetText(self:TitleText())
  if InCombatLockdown() and (data.live or self.showingLive) then
    if data.live then
      self:RepaintInPlace(data.items)
      self:UpdateCurrencies()
      if staleCooldowns then
        self:RefreshCooldowns()
      end
    end
    self:UpdateFooter(data)
    -- Al salir de combate se recoloca solo si sigue abierta (se pudo cerrar en combate, también al apagar las
    -- bolsas); cerrada, se marca y se rehace al abrirse.
    ns.CombatQueue:Run("bags:layout:" .. self.kind, function()
      if self:IsOpen() then
        self:Refresh()
      else
        self.dirty = true
      end
    end)
    return
  end
  self:Layout(data)
  if staleCooldowns and data.live then
    self:RefreshCooldowns()
  end
end

-- Cada botón a la vista se repinta con lo que haya ahora en su hueco, sin moverse (en combate, o un candado con la
-- ventana cerrada). items: lo que ya se leyó de estas bolsas (Inventory.Read), para no volver a leer cada hueco; un
-- hueco que no está en items está vacío. Sin items, se lee cada hueco.
function Window:RepaintInPlace(items)
  local bySlot = nil
  if items then
    bySlot = {}
    for _, item in ipairs(items) do
      local slots = bySlot[item.bag]
      if not slots then
        slots = {}
        bySlot[item.bag] = slots
      end
      slots[item.slot] = item
    end
  end
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      local bag, slot = button.healsilusBag, button:GetID()
      local item
      if bySlot then
        item = bySlot[bag] and bySlot[bag][slot]
      else
        item = ns.Inventory.ReadSlot(bag, slot)
      end
      ns.ItemButton.UpdateLive(button, item)
    end
  end
  self:UpdateBagSlots()
  self:ApplySearch()
end

-- Cambió el diario de misiones: solo la marca de misión (y el borde que va con ella) de cada objeto a la vista.
function Window:RepaintQuestMarks()
  for _, button in pairs(self.liveButtons) do
    local item = button.healsilusItem
    if item and button:IsShown() then
      local mark = ns.Inventory.QuestMark(button.healsilusBag, button:GetID())
      if mark ~= item.questMark then
        ns.Inventory.SetQuestMark(item, mark)
        ns.ItemButton.PaintBorder(button, item.quality, mark)
        ns.ItemButton.PaintQuest(button, mark)
      end
    end
  end
end

-- Solo esos huecos (claves "bolsa:hueco"), sin mover nada: un objeto cogido o soltado (candado).
function Window:RepaintSlots(keys)
  for key in pairs(keys) do
    local button = self.liveButtons[key]
    if button and button:IsShown() then
      ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(button.healsilusBag, button:GetID()))
      ns.ItemButton.SetMatched(button, self:Matches(button.healsilusItem))
    end
  end
end

-- Solo los enfriamientos de los botones a la vista.
function Window:RefreshCooldowns()
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.UpdateCooldown(button)
    end
  end
end

-- Solo el brillo de objeto nuevo de los botones a la vista (cambió lo que el cliente marca como nuevo).
function Window:RepaintNewItems()
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.UpdateNew(button)
    end
  end
end

-- Los huecos del pie van detrás de las bolsas equipadas cuando se ven.
function Window:PlaceFooterText(withBagSlots)
  local left = BagWindow.PADDING
  if withBagSlots and self.bagSlots then
    left = left + self.bagSlots:Width() + BagWindow.FOOTER_GAP
  end
  self.footerSlots:ClearAllPoints()
  self.footerSlots:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", left, BagWindow.FOOTER_TEXT_BOTTOM)
end

-- Huecos de bolsa del pie (bolsas equipadas o del banco): solo con lo de ahora.
function Window:ShowBagSlots(live)
  if not self.bagSlots then
    return
  end
  self.bagSlots:SetShown(live)
  if live then
    self.bagSlots:Update()
  end
  self:PlaceFooterText(live)
end

-- Solo los huecos de bolsa (una cogida o soltada, o el oro para comprar uno del banco).
function Window:UpdateBagSlots()
  if self.bagSlots and self.bagSlots.shown then
    self.bagSlots:Update()
  end
end

-- Lo que va encima de los huecos (el botón de comprar del banco): al abrirse y al salir de combate.
function Window:ArrangeBagSlots()
  if self.bagSlots then
    self.bagSlots:Arrange()
  end
end

-- Lo quita al cerrarse y justo antes de entrar en combate.
function Window:ReleaseBagSlots()
  if self.bagSlots then
    self.bagSlots:Release()
  end
end

-- bag: con el ratón encima de esa bolsa del pie, solo sus objetos encendidos; nil vuelve al buscador.
function Window:FocusBag(bag)
  if bag == nil then
    self:ApplySearch()
    return
  end
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.SetMatched(button, button.healsilusBag == bag)
    end
  end
end

-- Monedas de lo de ahora encima del pie (ninguna con lo guardado). Devuelve el alto que ocupan.
function Window:PlaceCurrencies(live, width)
  if not self.currencyRow then
    return 0
  end
  if not live then
    return self.currencyRow:Clear()
  end
  return self.currencyRow:Show(ns.CurrencyRow.Read(), width)
end

-- Solo las monedas (cambió una o se marcó o desmarcó una): si cambian sus filas, la ventana crece o encoge por
-- abajo sin mover ningún objeto, así que vale también en combate. Cerrada solo se apunta (MarkStale).
function Window:UpdateCurrencies()
  if not self.currencyRow then
    return
  end
  if not self:IsOpen() then
    self.stale.currencies = true
    return
  end
  if not self.showingLive then
    return
  end
  local before = self.currencyRow:Height()
  local after = self:PlaceCurrencies(true, self.frame:GetWidth())
  if after ~= before then
    self.frame:SetHeight(self.frame:GetHeight() + after - before)
  end
end

-- Solo el oro del pie.
function Window:UpdateMoney()
  self.footerMoney:SetText(BagWindow.MoneyText(self:Money()))
end

function Window:Holder(bag)
  local holder = self.holders[bag]
  if not holder then
    holder = CreateFrame("Frame", nil, self.frame)
    holder:SetID(bag)
    holder:SetAllPoints(self.frame)
    self.holders[bag] = holder
  end
  return holder
end

-- Botón fijo del hueco (bag, slot); se crea si falta (solo fuera de combate).
function Window:LiveButton(bag, slot)
  local key = bag .. ":" .. slot
  local button = self.liveButtons[key]
  if not button then
    button = ns.ItemButton.CreateLive(self:Holder(bag), slot, ns.db.settings.itemSize)
    ns.ItemButton.HookMove(button, function(clicked)
      self:OpenMoveMenu(clicked)
    end)
    if self.sellButton then
      ns.ItemButton.AddMarker(button, function(clicked)
        self:ToggleJunk(clicked)
      end)
      ns.ItemButton.SetMarking(button, self.marking)
    end
    button:Hide()
    self.liveButtons[key] = button
    self.liveCount = self.liveCount + 1
  end
  return button
end

-- Un botón para cada hueco de esas bolsas. Solo fuera de combate.
function Window:EnsureButtons(bagIDs)
  for _, bag in ipairs(bagIDs) do
    for slot = 1, ns.Inventory.NumSlots(bag) do
      self:LiveButton(bag, slot)
    end
  end
end

function Window:SavedButton(position)
  local button = self.savedButtons[position]
  if not button then
    button = ns.ItemButton.CreateSaved(self.frame, ns.db.settings.itemSize, function(clicked)
      self:OpenMoveMenu(clicked)
    end)
    self.savedButtons[position] = button
  end
  return button
end

-- Solo se ancla de nuevo si cambia de sitio o de tamaño: rehacer la ventana sin que nada se mueva (vender, apilar,
-- gastar munición) no recoloca los botones ni sus capas.
function Window:Place(button, x, y, size)
  if button.healsilusX ~= x or button.healsilusY ~= y or button.healsilusSize ~= size then
    button.healsilusX, button.healsilusY, button.healsilusSize = x, y, size
    button:SetSize(size, size)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
  end
  button:Show()
end

function Window:PlaceTitles(titles)
  local Widgets = ns.Widgets
  for position, title in ipairs(titles) do
    local labels = self.sectionTitles[position]
    if not labels then
      labels = {
        name = Widgets.Label(self.frame, "", "GameFontNormal"),
        count = Widgets.Label(self.frame, "", "GameFontHighlightSmall"),
      }
      self.sectionTitles[position] = labels
    end
    labels.name:ClearAllPoints()
    labels.name:SetPoint("TOPLEFT", self.frame, "TOPLEFT", title.x, -(title.y + 4))
    labels.name:SetText(ns.Categories.Label(title.key))
    labels.name:Show()
    labels.count:ClearAllPoints()
    labels.count:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", title.x + title.width, -(title.y + 5))
    labels.count:SetText(title.count)
    labels.count:Show()
  end
  for position = #titles + 1, #self.sectionTitles do
    self.sectionTitles[position].name:Hide()
    self.sectionTitles[position].count:Hide()
  end
end

-- Fuera de combate (o sin botones de Blizzard de por medio): reparte y coloca todo.
function Window:Layout(data)
  local settings = ns.db.settings
  local size = settings.itemSize
  if data.live then
    self:EnsureButtons(data.bagIDs)
  end
  local sections = ns.Inventory.Sections(data.items, ns.db.overrides)
  local free = nil
  if data.live then
    free = BagWindow.FreeSection(data)
  end
  local layout = BagWindow.ComputeLayout(sections, free, {
    columns = settings.columns, size = size, compact = settings.compactSections,
    titleWidth = function(key, count)
      return self:TitleWidth(key, count)
    end,
  })
  local width = layout.width
  local height = layout.height + self:PlaceCurrencies(data.live, width)
  if data.missing then
    height = height + BagWindow.MESSAGE_HEIGHT
  end
  self.frame:SetSize(width, height)
  self:PlaceTitles(layout.titles)

  local used = {}
  for position, cell in ipairs(layout.cells) do
    local button
    if data.live then
      button = self:LiveButton(cell.item.bag, cell.item.slot)
      ns.ItemButton.UpdateLive(button, cell.item)
    else
      button = self:SavedButton(position)
      ns.ItemButton.UpdateSaved(button, cell.item)
    end
    self:Place(button, cell.x, cell.y, size)
    used[button] = true
  end
  for position, cell in ipairs(layout.free) do
    local tile = free.tiles[position]
    local button = self:LiveButton(tile.bag, tile.slot)
    ns.ItemButton.UpdateLive(button, nil)
    self:Place(button, cell.x, cell.y, size)
    used[button] = true
    local overlay = self:FreeOverlay(position)
    overlay:ClearAllPoints()
    overlay:SetAllPoints(button)
    overlay.label:SetText(tostring(tile.count))
    local icon = tile.special and BagWindow.BagIcon(tile.bag) or nil
    overlay.icon:SetTexture(icon)
    overlay.icon:SetShown(icon ~= nil)
    overlay:Show()
  end
  for position = #layout.free + 1, #self.freeOverlays do
    self.freeOverlays[position]:Hide()
  end
  for _, button in pairs(self.liveButtons) do
    if not used[button] then
      button:Hide()
    end
  end
  for _, button in ipairs(self.savedButtons) do
    if not used[button] then
      button:Hide()
    end
  end

  self.message:SetShown(data.missing == true)
  if data.missing then
    self.message:SetText(string.format(L.NO_BANK_SAVED, ns.CharacterStore.DisplayName(data.key)))
  end
  self.showingLive = data.live
  if self.cleanupButton then
    self.cleanupButton:SetShown(data.live)
  end
  self:UpdateFooter(data)
  self:ShowBagSlots(data.live)
  self:ApplySearch()
end

function Window:UpdateFooter(data)
  if data.live then
    self.footerSlots:SetText(string.format(L.FOOTER_SLOTS, data.freeCount, data.total))
  else
    self.footerSlots:SetText(string.format(L.FOOTER_SAVED, #data.items))
  end
  self.footerMoney:SetText(BagWindow.MoneyText(data.money or 0))
end

function Window:SetSearch(text)
  local query = ns.Search.Normalize(text)
  if query == self.query then
    return
  end
  self.query = query
  self:ApplySearch()
end

-- Sin búsqueda todo coincide (sin sacar ningún nombre); con búsqueda, un hueco vacío (Libres) no. El nombre se guarda
-- en el objeto (searchName): cada tecla no lo vuelve a sacar del enlace. Un nombre que el cliente aún no tiene no se
-- guarda y se vuelve a pedir; cada lectura trae objetos nuevos, sin él.
function Window:Matches(item)
  if self.query == "" then
    return true
  end
  if item == nil then
    return false
  end
  local name = item.searchName
  if name == nil then
    name = ns.Search.ItemName(item)
    if type(name) == "string" then
      item.searchName = name
    end
  end
  return ns.Search.Matches(self.query, name)
end

function Window:ApplySearch()
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.SetMatched(button, self:Matches(button.healsilusItem))
    end
  end
  for _, button in ipairs(self.savedButtons) do
    if button:IsShown() then
      ns.ItemButton.SetMatched(button, self:Matches(button.healsilusItem))
    end
  end
end

-- Alt + clic derecho: menú con los apartados y "Automático". Vale para todos los personajes.
function Window:OpenMoveMenu(button)
  local item = button.healsilusItem
  if not item or not item.itemID then
    return
  end
  local itemID = item.itemID
  local overrides = ns.db.overrides
  ns.Widgets.OpenMenu(button, function(root)
    root:CreateTitle(L.MOVE_MENU_TITLE)
    for _, category in ipairs(ns.Categories.ORDER) do
      root:CreateRadio(ns.Categories.Label(category), function()
        return overrides[itemID] == category
      end, function()
        ns.Categories.SetOverride(overrides, itemID, category)
        self:Changed()
      end)
    end
    root:CreateDivider()
    root:CreateRadio(ns.Categories.Label(ns.Categories.AUTOMATIC), function()
      return overrides[itemID] == nil
    end, function()
      ns.Categories.SetOverride(overrides, itemID, ns.Categories.AUTOMATIC)
      self:Changed()
    end)
  end)
end

-- Menú del botón de personajes: cada personaje guardado (el actual primero) y "Borrar personaje…" con
-- los demás; borrar pide confirmación.
function Window:OpenCharacterMenu(owner)
  local characters = ns.db.characters
  local current = ns.CharacterKey()
  local keys = ns.CharacterStore.Keys(characters, current)
  ns.Widgets.OpenMenu(owner, function(root)
    for _, key in ipairs(keys) do
      root:CreateRadio(BagWindow.ColoredName(key, characters[key].class), function()
        return (self.characterKey or current) == key
      end, function()
        self:ShowCharacter(key)
      end)
    end
    local others = {}
    for _, key in ipairs(keys) do
      if key ~= current then
        others[#others + 1] = key
      end
    end
    if #others == 0 then
      return
    end
    root:CreateDivider()
    local delete = root:CreateButton(L.DELETE_CHARACTER)
    for _, key in ipairs(others) do
      delete:CreateButton(BagWindow.ColoredName(key, characters[key].class), function()
        local message = string.format(L.DELETE_CONFIRM, ns.CharacterStore.DisplayName(key))
        ns.Widgets.Confirm(message, function()
          ns.CharacterStore.Delete(characters, key, current)
          if self.characterKey == key then
            self.characterKey = nil
          end
          self:Changed()
        end)
      end)
    end
  end)
end
