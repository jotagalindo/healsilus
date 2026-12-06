-- Pestaña Módulos (grupo General): un interruptor por módulo cargado, que se aplica al momento y se guarda en este
-- personaje, y el botón del minimapa, que es de toda la cuenta. Las pestañas de un módulo apagado siguen en la
-- ventana: sus opciones se pueden cambiar igual.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabModules = { column = nil, noneLabel = nil }
ns.TabModules = TabModules

local CHECKBOX_HEIGHT, NOTE_HEIGHT = 26, 40
local WIDTH = 2 * Widgets.SECTION_WIDTH

function TabModules.Build(panel)
  local column = Widgets.Column(panel, 0, 0)
  local modules = column:Add(Widgets.Section(panel, L.MODULES_TITLE, WIDTH))
  local keys = ns.Modules.KeyList()
  for _, key in ipairs(keys) do
    modules:Add(Widgets.Checkbox(modules.frame, ns.Modules.Label(key), function()
      return ns.Modules.IsEnabled(key)
    end, function(enabled)
      ns.Modules.SetEnabled(key, enabled)
    end), CHECKBOX_HEIGHT)
  end
  if #keys == 0 then
    TabModules.noneLabel = modules:Add(Widgets.Label(modules.frame, L.MODULES_NONE, "GameFontHighlightSmall"), CHECKBOX_HEIGHT)
  end
  local note = modules:Add(Widgets.Label(modules.frame, L.MODULES_NOTE, "GameFontDisableSmall"), NOTE_HEIGHT)
  note:SetWidth(WIDTH - 2 * Widgets.SECTION_PADDING)
  local account = column:Next(Widgets.Section(panel, L.MODULES_ACCOUNT, WIDTH))
  account:Add(Widgets.Checkbox(account.frame, L.MINIMAP_SHOW, function()
    return not ns.MinimapButton:IsHidden()
  end, function(shown)
    ns.MinimapButton:SetHidden(not shown)
  end), CHECKBOX_HEIGHT)
  TabModules.column = column
end

function TabModules.Refresh()
  TabModules.column:Refresh()
end

ns.Config:RegisterTab("modules", L.TAB_MODULES, TabModules.Build, TabModules.Refresh)
