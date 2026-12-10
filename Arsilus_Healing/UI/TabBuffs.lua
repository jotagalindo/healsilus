-- Pestaña Buffs (como en HealBot): qué buffs tuyos vigilar, a quién, su versión de grupo, colorear la
-- barra de quien no los tenga, avisar antes de que se acaben y con qué clic se pone cada versión. Todo se
-- revisa fuera de combate.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabBuffs = {
  options = nil, clicks = nil, help = nil, pool = nil, overrideCheckbox = nil, clickButtons = {}, clickLabels = {},
  listTitle = nil, listTop = nil,
}
ns.TabBuffs = TabBuffs

-- Dos columnas: a la izquierda los avisos, el color y los minutos; a la derecha la nota, la opción de cualquier clic y
-- los dos clics. Cada una baja lo que ocupen sus textos (Widgets.Stack con ancho: las casillas y la nota se parten en
-- líneas) y la lista de buffs empieza debajo de la más larga, así ningún texto pisa otro en ningún idioma.
TabBuffs.LEFT_WIDTH, TabBuffs.RIGHT_X = 310, 330
local CLICK_LABEL_WIDTH, CLICK_BUTTON_WIDTH, CLICK_GAP = 200, 200, 8
local OVERRIDE_ROW_HEIGHT, CLICK_ROW_HEIGHT, SWATCH_ROW_HEIGHT = 32, 28, 30
-- La lista: separación de las columnas, alto de su título (con el botón de añadir al lado) y de cada fila (24 px y
-- uno de hueco: las 12 filas que caben, Widgets.MAX_LIST_ROWS, entran en el panel aunque las columnas bajen).
local LIST_GAP, LIST_HEADER_HEIGHT, ROW_HEIGHT = 6, 28, 25

TabBuffs.TARGET_LABELS = {
  ALL = L.TARGETS_ALL,
  TANKS = L.TARGETS_TANKS,
  HEALERS = L.TARGETS_HEALERS,
  SELF = L.TARGETS_SELF,
}

local TARGET_CYCLE = { ALL = "TANKS", TANKS = "HEALERS", HEALERS = "SELF", SELF = "ALL" }

function TabBuffs.NextTargets(targets)
  return TARGET_CYCLE[targets] or "ALL"
end

local function Watched()
  return ns.Profiles.editing.buffs.watched
end

local function Bindings()
  return ns.Profiles.editing.bindings
end

-- Los dos clics que se eligen aquí: el que pone el buff que falta (la Marca) y el que pone su versión de
-- grupo (el Don). Son las mismas asignaciones que la pestaña Clics.
TabBuffs.CLICK_KINDS = {
  { kind = "buff", label = L.BUFFS_CLICK_BUFF },
  { kind = "buffGroup", label = L.BUFFS_CLICK_GROUP },
}

-- Primer clic, en el orden de la pestaña Clics, que tiene ese tipo; nil si ninguno.
function TabBuffs.KeyFor(kind)
  local bindings = Bindings()
  for _, prefix in ipairs(ns.BINDING_PREFIXES) do
    for _, button in ipairs(ns.MOUSE_BUTTONS) do
      local binding = bindings[prefix .. button]
      if binding and binding.kind == kind then
        return prefix .. button
      end
    end
  end
  return nil
end

-- Pone ese tipo en el clic elegido (sustituye lo que tuviera) y lo quita de los demás clics; con key nil
-- solo lo quita.
function TabBuffs.SetKey(kind, key)
  local bindings = Bindings()
  for bindingKey, binding in pairs(bindings) do
    if binding.kind == kind then
      bindings[bindingKey] = nil
    end
  end
  if key then
    bindings[key] = { kind = kind }
  end
  ns.Config:Changed("bindings")
end

-- Menú de clics: cada uno con lo que tiene ahora, para que se vea qué se va a sustituir.
local function OpenKeyChoices(owner, kind)
  local bindings = Bindings()
  Widgets.OpenMenu(owner, function(root)
    if root.SetScrollMode then
      root:SetScrollMode(400)
    end
    root:CreateButton(L.NONE, function()
      TabBuffs.SetKey(kind, nil)
    end)
    for _, prefix in ipairs(ns.BINDING_PREFIXES) do
      for _, button in ipairs(ns.MOUSE_BUTTONS) do
        local key = prefix .. button
        local label = ns.TabClicks.KeyLabel(key)
        if bindings[key] then
          label = label .. " · " .. (ns.TabClicks.Describe(bindings[key], key))
        end
        root:CreateButton(label, function()
          TabBuffs.SetKey(kind, key)
        end)
      end
    end
  end)
end

function TabBuffs.Items()
  local items = {}
  for position, entry in ipairs(Watched()) do
    local groupName = entry.groupSpellID and (ns.Spells:GetName(entry.groupSpellID) or ("#" .. entry.groupSpellID))
    items[#items + 1] = {
      position = position,
      entry = entry,
      name = ns.Spells:GetName(entry.spellID) or ("#" .. entry.spellID),
      groupName = groupName,
      icon = ns.Spells:GetIcon(entry.spellID),
    }
  end
  return items
end

local function CreateBuffRow(parent)
  local row = Widgets.SpellRow(parent, 700)
  row.targets = Widgets.Button(row, "", 110, function()
    if row.onTargets then
      row.onTargets()
    end
  end)
  row.targets:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
  row.group = Widgets.Button(row, L.BUFFS_SET_GROUP, 130, function(self)
    if row.onGroup then
      row.onGroup(self)
    end
  end)
  row.group:SetPoint("RIGHT", row.targets, "LEFT", -6, 0)
  return row
end

local function PaintRow(row, item)
  row.icon:SetTexture(item.icon)
  local suffix = item.groupName and (" · " .. string.format(L.BUFFS_GROUP_VARIANT, item.groupName)) or ""
  row.text:SetText(item.name .. suffix)
  row.targets:SetText(TabBuffs.TARGET_LABELS[item.entry.targets])
  row.onTargets = function()
    item.entry.targets = TabBuffs.NextTargets(item.entry.targets)
    ns.Config:Changed("buffs")
  end
  row.onGroup = function(owner)
    Widgets.OpenMenu(owner, function(root)
      root:CreateButton(L.NONE, function()
        item.entry.groupSpellID = nil
        ns.Config:Changed("buffs")
      end)
      for _, entry in ipairs(ns.Spells:KnownList()) do
        root:CreateButton(entry.name, function()
          item.entry.groupSpellID = ns.Spells.PreferredSpellID(entry)
          ns.Config:Changed("buffs")
        end)
      end
    end)
  end
  row.onRemove = function()
    table.remove(Watched(), item.position)
    ns.Config:Changed("buffs")
  end
end

-- Cuadrado del color con su texto al lado, partido en líneas si no cabe en la columna; la fila crece con él.
local function BuildSwatchRow(panel)
  local swatch = Widgets.ColorSwatch(panel, Widgets.SectionGetter("buffs", "barColor"), function(red, green, blue)
    Widgets.Debounce("buffs:barColor", function()
      Widgets.SectionSetter("buffs", "barColor")({ r = red, g = green, b = blue })
    end)
  end)
  local swatchLabel = Widgets.Label(panel, L.BUFFS_BAR_COLOR)
  swatchLabel:SetPoint("LEFT", swatch, "RIGHT", CLICK_GAP, 0)
  swatchLabel:SetWidth(TabBuffs.LEFT_WIDTH - Widgets.SWATCH_SIZE - CLICK_GAP)
  swatchLabel:SetWordWrap(true)
  swatch.label = swatchLabel
  swatch.RowHeight = function(_, minimum)
    return minimum + Widgets.ExtraLinesHeight(swatchLabel)
  end
  return swatch
end

-- Columna de la izquierda: avisar, colorear, el color y los minutos.
local function BuildOptions(panel)
  local options = Widgets.Stack(panel, 0, 0, TabBuffs.LEFT_WIDTH)
  options:Add(Widgets.Checkbox(panel, L.BUFFS_ENABLED, Widgets.SectionGetter("buffs", "enabled"), Widgets.SectionSetter("buffs", "enabled")), 28)
  options:Add(Widgets.Checkbox(panel, L.BUFFS_COLOR_BAR, Widgets.SectionGetter("buffs", "colorBar"), Widgets.SectionSetter("buffs", "colorBar")), 28)
  options:Add(BuildSwatchRow(panel), SWATCH_ROW_HEIGHT)
  local range = ns.Database.RANGES.refreshBelow
  options:Add(Widgets.Slider(panel, L.BUFFS_REFRESH_BELOW, range[1], range[2], 1,
    Widgets.SectionGetter("buffs", "refreshBelow"), Widgets.SectionSetter("buffs", "refreshBelow")), 48)
  return options
end

-- Columna de la derecha: la nota, cualquier clic pone el buff y el clic de cada versión, cada texto con su alto.
local function BuildClicks(panel)
  local width = ns.Config.SIZE.content[1] - TabBuffs.RIGHT_X
  local clicks = Widgets.Stack(panel, TabBuffs.RIGHT_X, -4, width)
  TabBuffs.help = clicks:Add(Widgets.Note(panel, L.BUFFS_HELP, width), Widgets.LINE_HEIGHT)
  -- Misma opción que en la pestaña Clics: fuera de combate, cualquier clic pone el buff que falta.
  TabBuffs.overrideCheckbox = clicks:Add(Widgets.Checkbox(panel, L.CLICKS_BUFF_OVERRIDE,
    Widgets.SectionGetter("clicks", "buffOverride"), Widgets.SectionSetter("clicks", "buffOverride")), OVERRIDE_ROW_HEIGHT)
  TabBuffs.clickButtons, TabBuffs.clickLabels = {}, {}
  for _, spec in ipairs(TabBuffs.CLICK_KINDS) do
    local label = clicks:Add(Widgets.Note(panel, spec.label, CLICK_LABEL_WIDTH), CLICK_ROW_HEIGHT)
    local button = Widgets.Button(panel, "", CLICK_BUTTON_WIDTH, function(self)
      OpenKeyChoices(self, spec.kind)
    end)
    button:SetPoint("LEFT", label, "RIGHT", CLICK_GAP, 0)
    TabBuffs.clickButtons[spec.kind], TabBuffs.clickLabels[spec.kind] = button, label
  end
  return clicks
end

function TabBuffs.Build(panel)
  TabBuffs.options = BuildOptions(panel)
  TabBuffs.clicks = BuildClicks(panel)
  -- La lista, debajo de la columna que más baje: su título con el botón de añadir al lado y las filas debajo.
  local top = math.min(TabBuffs.options.y, TabBuffs.clicks.y) - LIST_GAP
  TabBuffs.listTop = top - LIST_HEADER_HEIGHT
  local title = Widgets.Label(panel, L.BUFFS_LIST, "GameFontNormal")
  title:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, top - 4)
  TabBuffs.listTitle = title
  local add = Widgets.Button(panel, L.ADD_SPELL, 140, function(self)
    if #Watched() >= Widgets.MAX_LIST_ROWS then
      ns.Print(L.LIST_FULL)
      return
    end
    Widgets.OpenSpellMenu(self, function(entry)
      local list = Watched()
      list[#list + 1] = { spellID = ns.Spells.PreferredSpellID(entry), targets = "ALL" }
      ns.Config:Changed("buffs")
    end)
  end)
  add:SetPoint("LEFT", title, "RIGHT", 12, 0)
  TabBuffs.pool = Widgets.RowPool(panel, CreateBuffRow)
end

function TabBuffs.Refresh()
  TabBuffs.options:Refresh()
  TabBuffs.clicks:Refresh()
  for kind, button in pairs(TabBuffs.clickButtons) do
    local key = TabBuffs.KeyFor(kind)
    button:SetText(key and ns.TabClicks.KeyLabel(key) or L.NONE)
  end
  TabBuffs.pool:Render(TabBuffs.Items(), PaintRow, 0, TabBuffs.listTop, ROW_HEIGHT)
end

ns.RegisterTab("buffs", L.TAB_BUFFS, TabBuffs.Build, TabBuffs.Refresh)
