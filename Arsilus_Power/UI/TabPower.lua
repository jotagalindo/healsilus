-- Pestaña Recursos: qué barras de recurso del jugador se ven debajo de su marco (Frames/PowerBars.lua). Un recuadro
-- por recurso (maná, energía, ira) con si se ve y cuándo, y uno de aspecto con el alto y el texto. Edita el perfil
-- elegido (perfil → playerBars).
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabPower = { stacks = {} }
ns.TabPower = TabPower

-- Un recuadro por barra, en el orden de Database.BAR_KEYS.
TabPower.BARS = {
  { key = "mana", title = L.POWER_MANA },
  { key = "energy", title = L.POWER_ENERGY },
  { key = "rage", title = L.POWER_RAGE },
}

-- Valores de "Cuándo" (Database.WHEN), en el orden del desplegable.
TabPower.WHEN_OPTIONS = {
  { value = "NOT_CURRENT", label = L.POWER_WHEN_NOT_CURRENT },
  { value = "ALWAYS", label = L.POWER_WHEN_ALWAYS },
}

local COLUMN_X = { 0, 263, 526 }
local SECTION_WIDTH = 240
local DROPDOWN_WIDTH = 220
local CHECKBOX_HEIGHT, DROPDOWN_HEIGHT, SLIDER_HEIGHT = 26, 50, 46
local LOOK_TOP = -150
local NOTE_WIDTH = 500

-- Controles que editan el apartado (los del núcleo): Getter("playerBars", { "mana", "show" }) lee playerBars.mana.show
-- del perfil editado y Setter lo cambia y avisa "playerBars".
TabPower.Getter, TabPower.Setter = Widgets.SectionControls(ns)

local function WhenOptions()
  return TabPower.WHEN_OPTIONS
end

local function BuildBarSection(panel, column, entry)
  local section = column:Next(Widgets.Section(panel, entry.title, SECTION_WIDTH))
  section:Add(Widgets.Checkbox(section.frame, L.POWER_SHOW, TabPower.Getter("playerBars", { entry.key, "show" }),
    TabPower.Setter("playerBars", { entry.key, "show" })), CHECKBOX_HEIGHT)
  section:Add(Widgets.Dropdown(section.frame, L.POWER_WHEN, DROPDOWN_WIDTH, WhenOptions,
    TabPower.Getter("playerBars", { entry.key, "when" }), TabPower.Setter("playerBars", { entry.key, "when" })),
    DROPDOWN_HEIGHT)
end

local function BuildLookSection(panel)
  local column = Widgets.Column(panel, COLUMN_X[1], LOOK_TOP, 12)
  local section = column:Next(Widgets.Section(panel, L.POWER_LOOK_TITLE, SECTION_WIDTH))
  local range = ns.Database.RANGES.height
  section:Add(Widgets.Slider(section.frame, L.POWER_HEIGHT, range[1], range[2], 1,
    TabPower.Getter("playerBars", "height"), TabPower.Setter("playerBars", "height")), SLIDER_HEIGHT)
  section:Add(Widgets.Checkbox(section.frame, L.POWER_TEXT, TabPower.Getter("playerBars", "text"),
    TabPower.Setter("playerBars", "text")), CHECKBOX_HEIGHT)
  local note = Widgets.Label(panel, L.POWER_NOTE, "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", panel, "TOPLEFT", COLUMN_X[2], LOOK_TOP - 10)
  note:SetWidth(NOTE_WIDTH)
  note:SetWordWrap(true)
  return column
end

function TabPower.Build(panel)
  local columns = {}
  for position, entry in ipairs(TabPower.BARS) do
    columns[position] = Widgets.Column(panel, COLUMN_X[position], 0, 12)
    BuildBarSection(panel, columns[position], entry)
  end
  columns[#columns + 1] = BuildLookSection(panel)
  TabPower.stacks = columns
end

function TabPower.Refresh()
  for _, stack in ipairs(TabPower.stacks) do
    stack:Refresh()
  end
end

ns.RegisterTab("power", L.TAB_POWER, TabPower.Build, TabPower.Refresh)
