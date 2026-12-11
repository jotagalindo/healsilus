-- Pestaña Clics: tabla de 8 combinaciones de modificadores × 5 botones del ratón.
-- Cada casilla acepta arrastrar un hechizo, elegirlo de un menú (con rango: el más alto, uno fijo o según el nivel del
-- objetivo), escribir una macro, objetivo o menú. Una marca a la derecha dice qué rango lanza y el tooltip, todos.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabClicks = { cells = {} }
ns.TabClicks = TabClicks

local MACRO_ICON = "Interface\\Icons\\INV_Misc_Note_01"
local CELL_WIDTH, CELL_HEIGHT, LABEL_WIDTH, GRID_TOP = 118, 24, 100, -48
local MAX_MACRO_LENGTH = 1023

local MODIFIER_LABELS = {
  [""] = L.MODIFIER_NONE,
  ["alt-"] = "Alt",
  ["ctrl-"] = "Ctrl",
  ["shift-"] = "Shift",
  ["alt-ctrl-"] = "Alt+Ctrl",
  ["alt-shift-"] = "Alt+Shift",
  ["ctrl-shift-"] = "Ctrl+Shift",
  ["alt-ctrl-shift-"] = "Alt+Ctrl+Shift",
}

local BUTTON_LABELS = {
  ["1"] = L.BUTTON_LEFT,
  ["2"] = L.BUTTON_RIGHT,
  ["3"] = L.BUTTON_MIDDLE,
  ["4"] = L.BUTTON_4,
  ["5"] = L.BUTTON_5,
}

-- Nombre legible de una clave de clic: "1" → "Izquierdo", "shift-2" → "Shift + Derecho".
function TabClicks.KeyLabel(key)
  local prefix, button = string.match(key, "^(.-)(%d)$")
  if prefix == "" then
    return BUTTON_LABELS[button]
  end
  return MODIFIER_LABELS[prefix] .. " + " .. BUTTON_LABELS[button]
end

TabClicks.OPTIONS = {
  { key = "targetOnClick", label = L.CLICKS_TARGET_ON_CLICK },
  { key = "avoidBlueCursor", label = L.CLICKS_AVOID_BLUE_CURSOR },
  { key = "dispelOverride", label = L.CLICKS_DISPEL_OVERRIDE },
  { key = "buffOverride", label = L.CLICKS_BUFF_OVERRIDE },
  { key = "resurrectOverride", label = L.CLICKS_RESURRECT_OVERRIDE },
}

local function Bindings()
  return ns.Profiles.editing.bindings
end

local function SetBinding(key, binding)
  Bindings()[key] = binding
  ns.Config:Changed("bindings")
end

-- Marca corta del rango de un clic de hechizo: "R3" (fijo), "auto" (según el nivel del objetivo) o "máx" (el más
-- alto, si el hechizo tiene varios). nil para lo demás.
function TabClicks.RankBadge(binding)
  if binding.kind ~= "spell" then
    return nil
  end
  if binding.byLevel then
    return L.RANK_BADGE_LEVEL
  end
  if binding.rank then
    return string.format(L.RANK_BADGE, binding.rank)
  end
  local entry = ns.Spells:Entry(binding.spellID)
  if entry and entry.maxRank > 1 then
    return L.RANK_BADGE_MAX
  end
  return nil
end

-- Devuelve texto, icono, si la casilla es válida (false = se pinta en rojo) y la marca de su rango (RankBadge).
function TabClicks.Describe(binding, key)
  if not binding then
    if key == "1" then
      return L.BINDING_DEFAULT_TARGET, nil, true
    end
    if key == "2" then
      return L.BINDING_DEFAULT_MENU, nil, true
    end
    return L.BINDING_EMPTY, nil, true
  end
  if binding.kind == "spell" then
    local name = ns.Spells:GetName(binding.spellID) or ("#" .. binding.spellID)
    local known = ns.Spells:IsKnown(binding.spellID)
      or (binding.fallbackSpellID ~= nil and ns.Spells:IsKnown(binding.fallbackSpellID))
    local valid = known and ns.ClickCast.ResolveSpell(binding) ~= nil
    return name, ns.Spells:GetIcon(binding.spellID), valid, TabClicks.RankBadge(binding)
  elseif binding.kind == "macro" then
    return L.BINDING_MACRO, MACRO_ICON, true
  elseif binding.kind == "target" then
    return L.BINDING_TARGET, nil, true
  elseif binding.kind == "buff" then
    return L.BINDING_BUFF, nil, true
  elseif binding.kind == "buffGroup" then
    return L.BINDING_BUFF_GROUP, nil, true
  end
  return L.BINDING_MENU, nil, true
end

-- Texto de un clic en una sola línea, con su rango: "Toque de sanación (R3)" (menús de Buffs y Debuffs).
function TabClicks.Label(binding, key)
  local text, _, _, badge = TabClicks.Describe(binding, key)
  if badge then
    return string.format("%s (%s)", text, badge)
  end
  return text
end

-- Líneas del tooltip de un clic de hechizo con rangos: cómo elige el rango, cada rango aprendido con su nivel (de
-- más alto a más bajo; current, el que lanza siempre) y ayuda. { text, rank, current, note, hint }. Vacío si el
-- hechizo no tiene rangos o no es un hechizo.
function TabClicks.TooltipLines(binding)
  local lines = {}
  if binding.kind ~= "spell" then
    return lines
  end
  local entry = ns.Spells:Entry(binding.spellID)
  if not entry or (entry.maxRank <= 1 and not binding.rank) then
    return lines
  end
  local castRank
  if binding.byLevel then
    lines[1] = { text = L.RANK_TOOLTIP_LEVEL }
  elseif binding.rank then
    castRank = binding.rank
    local rankInfo = entry.ranks[castRank]
    lines[1] = { text = string.format(L.RANK_TOOLTIP_FIXED, rankInfo and rankInfo.subName or string.format(L.RANK_BADGE, castRank)) }
  else
    castRank = entry.maxRank
    lines[1] = { text = string.format(L.RANK_TOOLTIP_MAX, entry.ranks[castRank].subName) }
  end
  for rank = entry.maxRank, 1, -1 do
    local rankInfo = entry.ranks[rank]
    if rankInfo then
      lines[#lines + 1] = { text = TabClicks.RankText(rankInfo, L.RANK_TOOLTIP_RANK), rank = true, current = rank == castRank }
    end
  end
  if binding.byLevel then
    lines[#lines + 1] = { text = L.RANK_TOOLTIP_LEVEL_NOTE, note = true }
  end
  lines[#lines + 1] = { text = L.RANK_TOOLTIP_HINT, hint = true }
  return lines
end

-- "Rango 3" con el nivel al que se aprende, con el formato dado ("%s · nivel %d"), si el cliente lo sabe.
function TabClicks.RankText(rankInfo, format)
  if rankInfo.level then
    return string.format(format, rankInfo.subName, rankInfo.level)
  end
  return rankInfo.subName
end

function TabClicks:ShowTooltip(cell)
  local binding = Bindings()[cell.key]
  GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
  GameTooltip:SetText(cell.title)
  GameTooltip:AddLine((TabClicks.Describe(binding, cell.key)), 1, 1, 1)
  for _, line in ipairs(binding and TabClicks.TooltipLines(binding) or {}) do
    if line.current then
      GameTooltip:AddLine(line.text, 0.1, 1, 0.1)
    elseif line.rank then
      GameTooltip:AddLine(line.text, 0.7, 0.7, 0.7)
    elseif line.note or line.hint then
      GameTooltip:AddLine(line.text, 0.6, 0.8, 1, true)
    else
      GameTooltip:AddLine(line.text, 1, 0.82, 0)
    end
  end
  GameTooltip:Show()
end

-- Con "Ver todos los rangos" en el libro de Forever se arrastra un rango concreto: si no es el más alto, el clic
-- lanza ese. El más alto (o el libro con solo el más alto) sigue al más alto que se aprenda.
function TabClicks:ReceiveDrag(cell)
  local cursorType, _, _, spellID = GetCursorInfo()
  if cursorType ~= "spell" or not spellID then
    return
  end
  ClearCursor()
  local rank, entry = ns.Spells:RankOf(spellID)
  if rank and rank < entry.maxRank then
    SetBinding(cell.key, { kind = "spell", spellID = spellID, rank = rank })
  else
    SetBinding(cell.key, { kind = "spell", spellID = spellID })
  end
end

local function EditMacro(cell)
  local current = Bindings()[cell.key]
  local initial = (current and current.kind == "macro") and current.text or "/cast [@mouseover] "
  Widgets.TextDialog(L.MACRO_TITLE, initial, L.ACCEPT, function(text)
    text = strtrim(text)
    if text == "" then
      SetBinding(cell.key, nil)
    elseif #text > MAX_MACRO_LENGTH then
      ns.Print(L.MACRO_TOO_LONG)
    else
      SetBinding(cell.key, { kind = "macro", text = text })
    end
  end)
end

function TabClicks:OpenMenu(cell)
  Widgets.OpenMenu(cell, function(root)
    root:CreateTitle(cell.title)
    local spellMenu = root:CreateButton(L.MENU_SPELL)
    if spellMenu.SetScrollMode then
      spellMenu:SetScrollMode(400)
    end
    for _, entry in ipairs(ns.Spells:KnownList()) do
      local preferred = ns.Spells.PreferredSpellID(entry)
      local spellItem = spellMenu:CreateButton(entry.name, function()
        SetBinding(cell.key, { kind = "spell", spellID = preferred })
      end)
      if entry.maxRank > 1 then
        spellItem:CreateButton(L.MENU_MAX_RANK, function()
          SetBinding(cell.key, { kind = "spell", spellID = preferred })
        end)
        spellItem:CreateButton(L.MENU_RANK_BY_LEVEL, function()
          SetBinding(cell.key, { kind = "spell", spellID = preferred, byLevel = true })
        end)
        for rank = entry.maxRank, 1, -1 do
          local rankInfo = entry.ranks[rank]
          if rankInfo then
            spellItem:CreateButton(TabClicks.RankText(rankInfo, L.MENU_RANK_LEVEL), function()
              SetBinding(cell.key, { kind = "spell", spellID = rankInfo.spellID, rank = rank })
            end)
          end
        end
      end
    end
    root:CreateButton(L.MENU_MACRO, function()
      EditMacro(cell)
    end)
    root:CreateButton(L.BINDING_TARGET, function()
      SetBinding(cell.key, { kind = "target" })
    end)
    root:CreateButton(L.BINDING_MENU, function()
      SetBinding(cell.key, { kind = "menu" })
    end)
    root:CreateButton(L.BINDING_BUFF, function()
      SetBinding(cell.key, { kind = "buff" })
    end)
    root:CreateButton(L.BINDING_BUFF_GROUP, function()
      SetBinding(cell.key, { kind = "buffGroup" })
    end)
    root:CreateButton(L.MENU_CLEAR, function()
      SetBinding(cell.key, nil)
    end)
  end)
end

local CELL_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 }

local function CreateCell(panel, key, title)
  local cell = CreateFrame("Button", nil, panel, "BackdropTemplate")
  cell:SetSize(CELL_WIDTH - 4, CELL_HEIGHT - 2)
  cell:SetBackdrop(CELL_BACKDROP)
  cell.icon = cell:CreateTexture(nil, "ARTWORK")
  cell.icon:SetSize(18, 18)
  cell.icon:SetPoint("LEFT", cell, "LEFT", 3, 0)
  -- La marca del rango va a la derecha y no se corta: el nombre se corta antes que ella (vacía, no ocupa nada).
  cell.rank = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  cell.rank:SetPoint("RIGHT", cell, "RIGHT", -3, 0)
  cell.rank:SetJustifyH("RIGHT")
  cell.rank:SetWordWrap(false)
  cell.text = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  cell.text:SetPoint("LEFT", cell.icon, "RIGHT", 4, 0)
  cell.text:SetPoint("RIGHT", cell.rank, "LEFT", -2, 0)
  cell.text:SetJustifyH("LEFT")
  cell.text:SetWordWrap(false)
  cell.key, cell.title = key, title
  cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  cell:SetScript("OnClick", function(self, mouseButton)
    if GetCursorInfo() then
      TabClicks:ReceiveDrag(self)
    elseif mouseButton == "RightButton" then
      SetBinding(self.key, nil)
    else
      TabClicks:OpenMenu(self)
    end
  end)
  cell:SetScript("OnReceiveDrag", function(self)
    TabClicks:ReceiveDrag(self)
  end)
  cell:SetScript("OnEnter", function(self)
    TabClicks:ShowTooltip(self)
  end)
  cell:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  return cell
end

function TabClicks.Build(panel)
  local help = Widgets.Note(panel, L.CLICKS_HELP, ns.Config.SIZE.content[1])
  help:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
  TabClicks.help, TabClicks.headers = help, {}
  for column, button in ipairs(ns.MOUSE_BUTTONS) do
    local header = Widgets.Label(panel, BUTTON_LABELS[button], "GameFontNormalSmall")
    header:SetPoint("TOPLEFT", panel, "TOPLEFT", LABEL_WIDTH + (column - 1) * CELL_WIDTH, GRID_TOP + 16)
    TabClicks.headers[column] = header
  end
  for row, prefix in ipairs(ns.BINDING_PREFIXES) do
    local rowTop = GRID_TOP - (row - 1) * CELL_HEIGHT
    local rowLabel = Widgets.Label(panel, MODIFIER_LABELS[prefix], "GameFontNormalSmall")
    rowLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, rowTop - 5)
    for column, button in ipairs(ns.MOUSE_BUTTONS) do
      local key = prefix .. button
      local cell = CreateCell(panel, key, MODIFIER_LABELS[prefix] .. " + " .. BUTTON_LABELS[button])
      cell:SetPoint("TOPLEFT", panel, "TOPLEFT", LABEL_WIDTH + (column - 1) * CELL_WIDTH, rowTop)
      TabClicks.cells[key] = cell
    end
  end
  local optionsTop = GRID_TOP - #ns.BINDING_PREFIXES * CELL_HEIGHT - 12
  local options = Widgets.Stack(panel, 0, optionsTop)
  for _, spec in ipairs(TabClicks.OPTIONS) do
    options:Add(Widgets.Checkbox(panel, spec.label, Widgets.SectionGetter("clicks", spec.key), Widgets.SectionSetter("clicks", spec.key)), 28)
  end
  TabClicks.options = options
end

function TabClicks.Refresh()
  TabClicks.options:Refresh()
  for key, cell in pairs(TabClicks.cells) do
    local text, icon, valid, badge = TabClicks.Describe(Bindings()[key], key)
    cell.text:SetText(text)
    cell.rank:SetText(badge or "")
    cell.icon:SetTexture(icon)
    cell.icon:SetShown(icon ~= nil)
    if valid then
      cell:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
      cell:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    else
      cell:SetBackdropColor(0.35, 0.05, 0.05, 0.8)
      cell:SetBackdropBorderColor(0.9, 0.2, 0.2, 1)
    end
  end
end

ns.RegisterTab("clicks", L.TAB_CLICKS, TabClicks.Build, TabClicks.Refresh)

ns.Events:Register("SPELLBOOK_UPDATED", function()
  ns.Config:Refresh()
end)
