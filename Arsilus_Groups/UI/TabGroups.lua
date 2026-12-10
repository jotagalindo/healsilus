-- Pestaña Grupos: el filtro por clase de Buscar grupo (Frames/GroupFinder.lua), con los mismos ajustes que la barra de
-- debajo de esa ventana (si filtra, qué clase y si oculta o marca) y una nota. Edita el perfil elegido (perfil →
-- finder).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabGroups = { stacks = {} }
ns.TabGroups = TabGroups

-- Valores de "Qué hacer" (Database.MODES), en el orden del desplegable.
TabGroups.MODE_OPTIONS = {
  { value = "HIDE", label = L.FINDER_MODE_HIDE },
  { value = "MARK", label = L.FINDER_MODE_MARK },
}

local SECTION_WIDTH = 300
local DROPDOWN_WIDTH = 280
local CHECKBOX_HEIGHT, DROPDOWN_HEIGHT = 26, 50
local NOTE_X = 330

-- Controles que editan el apartado (los del núcleo): Getter("finder", "class") lee finder.class del perfil editado y
-- Setter lo cambia y avisa "finder".
TabGroups.Getter, TabGroups.Setter = Widgets.SectionControls(ns)

local function ModeOptions()
  return TabGroups.MODE_OPTIONS
end

function TabGroups.Build(panel)
  local column = Widgets.Column(panel, 0, 0, 12)
  local section = column:Next(Widgets.Section(panel, L.FINDER_SECTION_TITLE, SECTION_WIDTH))
  section:Add(Widgets.Checkbox(section.frame, L.FINDER_FILTER, TabGroups.Getter("finder", "filter"),
    TabGroups.Setter("finder", "filter")), CHECKBOX_HEIGHT)
  section:Add(Widgets.Dropdown(section.frame, L.FINDER_CLASS, DROPDOWN_WIDTH, ns.GroupFinder.ClassOptions,
    TabGroups.Getter("finder", "class"), TabGroups.Setter("finder", "class")), DROPDOWN_HEIGHT)
  section:Add(Widgets.Dropdown(section.frame, L.FINDER_MODE, DROPDOWN_WIDTH, ModeOptions,
    TabGroups.Getter("finder", "mode"), TabGroups.Setter("finder", "mode")), DROPDOWN_HEIGHT)
  local note = Widgets.Label(panel, L.FINDER_NOTE, "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", panel, "TOPLEFT", NOTE_X, -10)
  note:SetWidth(SECTION_WIDTH)
  note:SetWordWrap(true)
  TabGroups.stacks = { column }
end

function TabGroups.Refresh()
  for _, stack in ipairs(TabGroups.stacks) do
    stack:Refresh()
  end
end

ns.RegisterTab("groups", L.TAB_GROUPS, TabGroups.Build, TabGroups.Refresh)
