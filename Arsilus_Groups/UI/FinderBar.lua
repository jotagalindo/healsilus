-- Barra del filtro debajo de la ventana de Buscar grupo (hija de LFGBrowseFrame: se ve y se esconde con ella): la
-- casilla "Sin", el botón con la clase (menú con la del personaje y las nueve), Ocultar | Marcar y el recuento de la
-- última lista. Edita el perfil en uso: es el que filtra. Con la piel de recuadro del estilo general.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local FinderBar = { frame = nil }
ns.FinderBar = FinderBar

FinderBar.HEIGHT = 30
FinderBar.GAP = 2
FinderBar.CLASS_WIDTH = 104
FinderBar.MODE_WIDTH = 120

-- Botones de Ocultar | Marcar, en ese orden.
FinderBar.MODE_OPTIONS = {
  { value = "HIDE", label = L.FINDER_HIDE },
  { value = "MARK", label = L.FINDER_MARK },
}

-- Cambia un campo del filtro en el perfil en uso, vuelve a filtrar y pone al día la ventana de opciones (si está
-- abierta, enseña el mismo ajuste).
local function Getter(field)
  return function()
    return ns.Profiles.active.finder[field]
  end
end

local function Setter(field)
  return function(value)
    ns.Profiles.active.finder[field] = value
    ns.GroupFinder:Refresh()
    ns.Config:Refresh()
  end
end
FinderBar.Getter, FinderBar.Setter = Getter, Setter

-- Texto del recuento: cuántas se ocultaron o se marcaron en la última lista y, si alguna no se pudo leer (secreta
-- dentro de una mazmorra o banda), cuántas. Vacío con el filtro apagado o sin lista.
function FinderBar.CountText(settings, last)
  if not settings.filter or not last then
    return ""
  end
  local text
  if settings.mode == "HIDE" then
    text = string.format(L.FINDER_HIDDEN, last.hidden)
  else
    text = string.format(L.FINDER_MARKED, last.matched)
  end
  if last.unknown > 0 then
    text = text .. " · " .. string.format(L.FINDER_UNREAD, last.unknown)
  end
  return text
end

-- Menú de clase: una opción marcada por clase, y elegir una la guarda.
function FinderBar:OpenClassMenu(owner)
  local setClass = Setter("class")
  Widgets.OpenMenu(owner, function(root)
    for _, option in ipairs(ns.GroupFinder.ClassOptions()) do
      root:CreateRadio(option.label, function()
        return ns.Profiles.active.finder.class == option.value
      end, function()
        setClass(option.value)
      end)
    end
  end)
end

function FinderBar:Build(parent)
  local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  frame:SetHeight(FinderBar.HEIGHT)
  frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -FinderBar.GAP)
  frame:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -FinderBar.GAP)
  ns.Theme:Skin(frame, "section")
  local checkbox = Widgets.Checkbox(frame, L.FINDER_WITHOUT, Getter("filter"), Setter("filter"))
  checkbox:SetPoint("LEFT", frame, "LEFT", 10, 0)
  local classButton = Widgets.Button(frame, "", FinderBar.CLASS_WIDTH, function(button)
    FinderBar:OpenClassMenu(button)
  end, "dropdown")
  classButton:SetPoint("LEFT", checkbox.label, "RIGHT", 6, 0)
  local mode = Widgets.Segmented(frame, FinderBar.MODE_OPTIONS, FinderBar.MODE_WIDTH, Getter("mode"), Setter("mode"))
  mode:SetPoint("LEFT", classButton, "RIGHT", 8, 0)
  local count = Widgets.Label(frame, "", "GameFontHighlightSmall")
  count:SetPoint("LEFT", mode, "RIGHT", 8, 0)
  count:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
  self.frame, self.checkbox, self.classButton, self.mode, self.count = frame, checkbox, classButton, mode, count
  self:Refresh()
end

-- Se ve con el módulo encendido y perfil activo; enseña los ajustes del perfil en uso y el recuento.
function FinderBar:Refresh()
  if not self.frame then
    return
  end
  local settings = ns.GroupFinder.Settings()
  self.frame:SetShown(settings ~= nil)
  if not settings then
    return
  end
  self.checkbox:Refresh()
  self.mode:Refresh()
  self.classButton:SetText(ns.Config.ClassName(ns.GroupFinder.TargetClass(settings)))
  self.count:SetText(FinderBar.CountText(settings, ns.GroupFinder.last))
end
