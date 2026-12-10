-- Pestaña Apariencia (grupo General): el estilo general de las ventanas de Arsilus, de toda la cuenta. Cambia al
-- momento (Theme:Set vuelve a pintar todo lo construido, esta pestaña incluida).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabTheme = { column = nil }
ns.TabTheme = TabTheme

local DROPDOWN_HEIGHT, NOTE_HEIGHT = 52, 56
local WIDTH = 2 * Widgets.SECTION_WIDTH
local TEXT_WIDTH = WIDTH - 2 * Widgets.SECTION_PADDING

function TabTheme.Build(panel)
  local column = Widgets.Column(panel, 0, 0)
  local section = column:Add(Widgets.Section(panel, L.THEME_TITLE, WIDTH))
  section:Add(Widgets.Dropdown(section.frame, L.THEME_DROPDOWN, 220, ns.Theme.Options, function()
    return ns.Theme:Key()
  end, function(key)
    ns.Theme:Set(key)
  end), DROPDOWN_HEIGHT)
  local note = section:Add(Widgets.Label(section.frame, L.THEME_NOTE, "GameFontDisableSmall"), NOTE_HEIGHT)
  note:SetWidth(TEXT_WIDTH)
  TabTheme.column = column
end

function TabTheme.Refresh()
  TabTheme.column:Refresh()
end

-- No lee el perfil activo: se refresca también sin él.
ns.Config:RegisterTab("theme", L.TAB_THEME, TabTheme.Build, TabTheme.Refresh, nil, nil, { needsProfile = false })
