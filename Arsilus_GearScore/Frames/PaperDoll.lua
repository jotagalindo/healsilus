-- El GearScore y el nivel de objeto medio a la izquierda del arma, en la hoja de personaje y en la ventana de
-- inspeccionar de Blizzard. Marcos de la rama forever de wow-ui-source:
-- - hoja de personaje (Blizzard_UIPanels_Game, siempre cargada): CharacterFrame, PaperDollItemsFrame y
--   CharacterMainHandSlot (Camelot/PaperDollFrame.xml);
-- - inspeccionar (Blizzard_InspectUI, se carga a demanda): InspectFrame, con la unidad en InspectFrame.unit,
--   InspectPaperDollItemsFrame e InspectMainHandSlot (Camelot/InspectPaperDollFrame.xml).
-- Se pone al día al abrirse cada ventana, con PLAYER_EQUIPMENT_CHANGED, con GET_ITEM_INFO_RECEIVED si a tu hoja le
-- faltaba algún objeto y con cada inspección de quien enseña la ventana. Nada de esto es protegido.
local _, ns = ...
local L = ns.L

local PaperDoll = {
  -- Bloque de cada ventana ({ frame, score, itemLevel }), creado al engancharla.
  blocks = {},
  -- La ventana de inspeccionar de Blizzard, cuando ya está cargada y enganchada.
  inspectWindow = nil,
  -- A tu hoja le faltaba algún objeto por cargar la última vez que se pintó.
  characterIncomplete = false,
}
ns.PaperDoll = PaperDoll

PaperDoll.INSPECT_ADDON = "Blizzard_InspectUI"
-- Las dos ventanas: la ventana, el marco de sus casillas (padre del bloque) y la casilla del arma (ancla).
PaperDoll.WINDOWS = {
  character = { window = "CharacterFrame", items = "PaperDollItemsFrame", anchor = "CharacterMainHandSlot" },
  inspect = { window = "InspectFrame", items = "InspectPaperDollItemsFrame", anchor = "InspectMainHandSlot" },
}
-- Separación del bloque respecto a la casilla del arma, y de las dos líneas respecto a su centro.
PaperDoll.GAP = 8
PaperDoll.LINE_OFFSET = 1
PaperDoll.ITEM_LEVEL_COLOR = { 1, 0.82, 0 }

-- Ajustes (perfil → gear), o nil con el módulo apagado, el apartado sin preparar o sin perfil activo.
function PaperDoll.Settings()
  if not ns.IsEnabled() or not ns.SectionReady() then
    return nil
  end
  local active = ns.Profiles.active
  return active and active.gear or nil
end

-- ¿Está a la vista la ventana de inspeccionar de Blizzard?
function PaperDoll:InspectWindowOpen()
  return self.inspectWindow ~= nil and self.inspectWindow:IsShown() == true
end

-- La unidad que enseña la ventana de inspeccionar, o nil si no está abierta.
function PaperDoll:InspectWindowUnit()
  if not self:InspectWindowOpen() then
    return nil
  end
  return rawget(self.inspectWindow, "unit")
end

-- El bloque: dos textos a la izquierda de la casilla del arma, el GS encima y el nivel de objeto debajo.
function PaperDoll.NewBlock(parent, anchor)
  local frame = CreateFrame("Frame", nil, parent)
  local score = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  score:SetPoint("BOTTOMRIGHT", anchor, "LEFT", -PaperDoll.GAP, PaperDoll.LINE_OFFSET)
  local itemLevel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  itemLevel:SetPoint("TOPRIGHT", anchor, "LEFT", -PaperDoll.GAP, -PaperDoll.LINE_OFFSET)
  return { frame = frame, score = score, itemLevel = itemLevel }
end

-- Pinta un bloque con { score, itemLevel } o, sin nada aún (entry nil o GS 0), "GS …" en gris.
function PaperDoll.Paint(block, entry, settings)
  if entry and entry.score > 0 then
    block.score:SetText(string.format(L.SHEET_GEARSCORE, entry.score))
    block.score:SetTextColor(ns.Score.Color(entry.score))
    if settings.itemLevel then
      local gold = PaperDoll.ITEM_LEVEL_COLOR
      block.itemLevel:SetText(string.format(L.SHEET_ITEM_LEVEL, entry.itemLevel))
      block.itemLevel:SetTextColor(gold[1], gold[2], gold[3])
      block.itemLevel:Show()
    else
      block.itemLevel:Hide()
    end
  else
    block.score:SetText(L.SHEET_WAITING)
    block.score:SetTextColor(unpack(ns.Score.NO_SCORE_COLOR))
    block.itemLevel:Hide()
  end
  block.frame:Show()
end

-- Tu hoja: tu GS leído ahora. Escondido si no se quiere.
function PaperDoll:RefreshCharacter()
  local block = self.blocks.character
  if not block then
    return
  end
  local settings = PaperDoll.Settings()
  if not settings or not settings.character then
    block.frame:Hide()
    self.characterIncomplete = false
    return
  end
  local entry = ns.Score.Unit("player")
  self.characterIncomplete = not entry.complete
  PaperDoll.Paint(block, entry, settings)
end

-- La ventana de inspeccionar: lo que se recuerda de quien enseña ("GS …" mientras llega su inspección).
function PaperDoll:RefreshInspect()
  local block = self.blocks.inspect
  if not block then
    return
  end
  local settings = PaperDoll.Settings()
  if not settings or not settings.inspect then
    block.frame:Hide()
    return
  end
  local unit = self:InspectWindowUnit()
  local guid = unit and ns.Inspect.GUID(unit)
  PaperDoll.Paint(block, guid and ns.Inspect.known[guid], settings)
end

function PaperDoll:Refresh()
  self:RefreshCharacter()
  self:RefreshInspect()
end

-- Engancha una de las dos ventanas (WINDOWS[kind]) una vez: crea su bloque y se pinta al abrirse. Sin alguno de sus
-- marcos (otra versión de la ventana) lo anota en /ars diag y no hace nada. Devuelve la ventana o nil.
function PaperDoll:Hook(kind)
  if self.blocks[kind] then
    return _G[PaperDoll.WINDOWS[kind].window]
  end
  local names = PaperDoll.WINDOWS[kind]
  local window, items, anchor = _G[names.window], _G[names.items], _G[names.anchor]
  if not window or not items or not anchor then
    ns.RecordError("GearScore:Hook", kind .. " window frames are missing")
    return nil
  end
  self.blocks[kind] = PaperDoll.NewBlock(items, anchor)
  local refresh = kind == "character" and PaperDoll.RefreshCharacter or PaperDoll.RefreshInspect
  window:HookScript("OnShow", function()
    ns.Protect("GearScore:PaperDoll", refresh, PaperDoll)
  end)
  return window
end

-- La ventana de inspeccionar, cuando se carga su addon de Blizzard.
function PaperDoll:HookInspect()
  self.inspectWindow = self:Hook("inspect")
  self:RefreshInspect()
end

-- ¿Está cargado el addon de la ventana de inspeccionar? C_AddOns.IsAddOnLoaded da (cargándose o cargado, cargado).
function PaperDoll.IsInspectLoaded()
  local _, loaded = C_AddOns.IsAddOnLoaded(PaperDoll.INSPECT_ADDON)
  return loaded == true
end

-- Llega una inspección: si la ventana de inspeccionar enseña a ese jugador, se pinta.
function PaperDoll:Inspected(guid)
  local unit = self:InspectWindowUnit()
  if unit and ns.Inspect.GUID(unit) == guid then
    self:RefreshInspect()
  end
end

-- Lo que dice /ars diag: si cada ventana está enganchada.
function PaperDoll:Summary()
  return { character = self.blocks.character ~= nil, inspect = self.blocks.inspect ~= nil }
end

-- Marco propio: la carga de la ventana de inspeccionar, tu equipo y los objetos que llegan, protegidos.
local eventFrame = CreateFrame("Frame")
PaperDoll.eventFrame = eventFrame
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:SetScript("OnEvent", function(_, event, first)
  if event == "ADDON_LOADED" then
    if first == PaperDoll.INSPECT_ADDON then
      ns.Protect("GearScore:HookInspect", PaperDoll.HookInspect, PaperDoll)
    end
    return
  end
  local block = PaperDoll.blocks.character
  if not block or not block.frame:IsVisible() then
    return
  end
  if event == "PLAYER_EQUIPMENT_CHANGED" or PaperDoll.characterIncomplete then
    ns.Protect("GearScore:PaperDoll", PaperDoll.RefreshCharacter, PaperDoll)
  end
end)

-- Del núcleo: perfil listo (se engancha la hoja y, si ya estaba cargada, la ventana de inspeccionar), otro perfil y
-- otros ajustes.
ns.Events:Register("READY", function()
  PaperDoll:Hook("character")
  if PaperDoll.IsInspectLoaded() then
    PaperDoll.inspectWindow = PaperDoll:Hook("inspect")
  end
  PaperDoll:Refresh()
end)
ns.Events:Register("PROFILE_CHANGED", function()
  PaperDoll:Refresh()
end)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "gear" then
    PaperDoll:Refresh()
  end
end)
