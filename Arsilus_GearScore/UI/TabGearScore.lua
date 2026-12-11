-- Pestaña GearScore: dónde se ven el GearScore y el nivel de objeto medio (los tooltips de jugadores y objetos, la hoja
-- de personaje y la ventana de inspeccionar), si va el nivel de objeto al lado y si se inspecciona solo a quien pasa
-- por el tooltip, con una nota de cómo se calcula. Edita el perfil elegido (perfil → gear).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabGearScore = { stacks = {} }
ns.TabGearScore = TabGearScore

-- Las casillas de cada recuadro: { texto, campo de gear }.
TabGearScore.PLACES = {
  { L.GEAR_PLAYERS, "players" },
  { L.GEAR_ITEMS, "items" },
  { L.GEAR_CHARACTER, "character" },
  { L.GEAR_INSPECT, "inspect" },
}
TabGearScore.MORE = {
  { L.GEAR_ITEM_LEVEL, "itemLevel" },
  { L.GEAR_AUTO_INSPECT, "autoInspect" },
}

local SECTION_WIDTH = 300
local CHECKBOX_HEIGHT = 26
local NOTE_X = 330

-- Controles que editan el apartado (los del núcleo): Getter("gear", "players") lee gear.players del perfil editado y
-- Setter lo cambia y avisa "gear".
TabGearScore.Getter, TabGearScore.Setter = Widgets.SectionControls(ns)

local function BuildSection(panel, column, title, entries)
  local section = column:Next(Widgets.Section(panel, title, SECTION_WIDTH))
  for _, entry in ipairs(entries) do
    local text, field = entry[1], entry[2]
    section:Add(Widgets.Checkbox(section.frame, text, TabGearScore.Getter("gear", field),
      TabGearScore.Setter("gear", field)), CHECKBOX_HEIGHT)
  end
end

function TabGearScore.Build(panel)
  local column = Widgets.Column(panel, 0, 0, 12)
  BuildSection(panel, column, L.GEAR_PLACES_TITLE, TabGearScore.PLACES)
  BuildSection(panel, column, L.GEAR_MORE_TITLE, TabGearScore.MORE)
  local note = Widgets.Note(panel, L.GEAR_NOTE, SECTION_WIDTH, "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", panel, "TOPLEFT", NOTE_X, -10)
  TabGearScore.stacks = { column }
end

function TabGearScore.Refresh()
  for _, stack in ipairs(TabGearScore.stacks) do
    stack:Refresh()
  end
end

ns.RegisterTab("gearscore", L.TAB_GEARSCORE, TabGearScore.Build, TabGearScore.Refresh)
