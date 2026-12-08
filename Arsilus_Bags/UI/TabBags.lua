-- Pestaña "Bolsas" de la ventana de opciones de Arsilus. Sus opciones son de la cuenta
-- (ArsilusBagsDB.settings), no del perfil de curación: sustituir las bolsas de Blizzard, objetos por
-- fila, tamaño de los objetos, recuentos en los tooltips, ver el llavero y compactar los apartados. También abre
-- las bolsas y devuelve las ventanas a su sitio de serie.
local _, ns = ...
local L = ns.L

local TabBags = { controls = {} }
ns.TabBags = TabBags

-- El mismo icono que el del addon en su TOC (Media/Bags, no Media/Icons/bags).
TabBags.ICON = ns.MEDIA_PATH .. "Bags"
TabBags.SECTION_WIDTH = 360

local function Getter(key)
  return function()
    return ns.db.settings[key]
  end
end

local function Setter(key)
  return function(value)
    ns.db.settings[key] = value
    if TabBags.onChanged then
      TabBags.onChanged(key)
    end
  end
end

function TabBags.Build(panel)
  local Widgets = ns.Widgets
  local limits = ns.Database.LIMITS
  local controls = TabBags.controls
  local column = Widgets.Column(panel, 16, -16)
  local section = column:Add(Widgets.Section(panel, L.TAB_SECTION, TabBags.SECTION_WIDTH))
  local frame = section.frame
  controls.replace = section:Add(Widgets.Checkbox(frame, L.OPTION_REPLACE, Getter("replaceBlizzard"), Setter("replaceBlizzard")), 28)
  controls.columns = section:Add(Widgets.Slider(frame, L.OPTION_COLUMNS, limits.columns[1], limits.columns[2], 1,
    Getter("columns"), Setter("columns")), 48)
  controls.size = section:Add(Widgets.Slider(frame, L.OPTION_SIZE, limits.itemSize[1], limits.itemSize[2], 1,
    Getter("itemSize"), Setter("itemSize")), 48)
  controls.tooltips = section:Add(Widgets.Checkbox(frame, L.OPTION_TOOLTIPS, Getter("tooltipCounts"), Setter("tooltipCounts")), 28)
  controls.keyring = section:Add(Widgets.Checkbox(frame, L.OPTION_KEYRING, Getter("showKeyring"), Setter("showKeyring")), 28)
  controls.compact = section:Add(Widgets.Checkbox(frame, L.OPTION_COMPACT, Getter("compactSections"),
    Setter("compactSections")), 28)
  local help = Widgets.Label(frame, L.TAB_HELP, "GameFontHighlightSmall")
  help:SetWidth(TabBags.SECTION_WIDTH - 2 * Widgets.SECTION_PADDING)
  help:SetWordWrap(true)
  section:Add(help, 60)
  controls.open = section:Add(Widgets.Button(frame, L.OPEN_BAGS, 140, function()
    if TabBags.openBags then
      TabBags.openBags()
    end
  end), 30)
  controls.resetPositions = section:Add(Widgets.Button(frame, L.RESET_POSITIONS, 180, function()
    if TabBags.resetPositions then
      TabBags.resetPositions()
    end
  end), 30)
  TabBags.column = column
end

function TabBags.Refresh()
  if TabBags.column and ns.db then
    TabBags.column:Refresh()
  end
end

-- onChanged(clave de la opción) tras cada cambio; openBags() para el botón "Abrir las bolsas";
-- resetPositions() para "Recolocar las ventanas".
function TabBags.Register(onChanged, openBags, resetPositions)
  TabBags.onChanged = onChanged
  TabBags.openBags = openBags
  TabBags.resetPositions = resetPositions
  ns.RegisterTab("bags", L.TAB_LABEL, TabBags.Build, TabBags.Refresh, TabBags.ICON)
end
