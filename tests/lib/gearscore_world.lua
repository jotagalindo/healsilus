-- Lo que usa el módulo de GearScore, para sus pruebas y las de punta a punta. Solo lo que existe en la rama forever de
-- wow-ui-source:
--   * equipo: GetInventoryItemLink y GetInventoryItemID (los usa Camelot/PaperDollFrame.lua y
--     Camelot/Blizzard_InspectUI.lua); C_Item.GetItemInfo, GetDetailedItemLevelInfo y RequestLoadItemDataByID
--     (ItemDocumentation.lua);
--   * media: GetAverageItemLevel (Camelot/PaperDollFrame.lua) y C_PaperDollInfo.GetInspectItemLevel
--     (PaperDollInfoDocumentation.lua);
--   * inspeccionar: CanInspect, NotifyInspect y ClearInspectPlayer (Camelot/Blizzard_InspectUI.lua) e INSPECT_READY
--     (PaperDollInfoDocumentation.lua); UnitGUID, UnitIsPlayer, UnitIsUnit, UnitIsVisible y UnitIsConnected
--     (UnitDocumentation.lua); IsInRaid e IsInGroup;
--   * tooltips: TooltipDataProcessor.AddTooltipPostCall (Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua),
--     GameTooltip:GetUnit (Mainline/GameTooltip.lua: TooltipUtil.GetDisplayedUnit), GetItem, GetOwner, SetUnit y
--     OnTooltipCleared, NumLines y los textos de cada línea (<tooltip>TextLeftN y TextRightN, de
--     Blizzard_SharedXML/SharedTooltipTemplates.xml), y GameTooltip_SetDefaultAnchor (Blizzard_SharedXML/SharedTooltipTemplates.lua); los de
--     comparación ShoppingTooltip1/2 (Mainline/GameTooltip.xml) e ItemRefShoppingTooltip1/2 (Mainline/ItemRef.xml), sin
--     GetItem ni GetUnit (ShoppingTooltipTemplate solo lleva TooltipDataHandlerMixin), y C_Item.GetItemLinkByGUID
--     (ItemDocumentation.lua);
--   * ventanas: CharacterFrame, PaperDollItemsFrame y CharacterMainHandSlot (Camelot/PaperDollFrame.xml) y, al cargarse
--     Blizzard_InspectUI, InspectFrame (con .unit), InspectPaperDollItemsFrame e InspectMainHandSlot
--     (Camelot/InspectPaperDollFrame.xml).
-- Lo que ya hay en el entorno (el mundo de las bolsas en las pruebas de punta a punta) se sigue usando para lo que este
-- mundo no conoce. Se lee con rawget: en un entorno permisivo, lo que nadie puso es un objeto falso, no lo de antes.
local FakeFrames = require("fake_frames")
local Stubs = require("wow_stubs")
local Loader = require("loader")

local GearScoreWorld = {}

GearScoreWorld.INSPECT_ADDON = "Blizzard_InspectUI"

-- Objetos de prueba: { name, quality, itemLevel, equipLocation }.
GearScoreWorld.ITEMS = {
  [16900] = { name = "Stormrage Cover", quality = 4, itemLevel = 76, equipLocation = "INVTYPE_HEAD" },
  [17109] = { name = "Choker of Enlightenment", quality = 3, itemLevel = 63, equipLocation = "INVTYPE_NECK" },
  [16902] = { name = "Stormrage Pauldrons", quality = 4, itemLevel = 76, equipLocation = "INVTYPE_SHOULDER" },
  [16897] = { name = "Stormrage Chestguard", quality = 4, itemLevel = 76, equipLocation = "INVTYPE_CHEST" },
  [16828] = { name = "Cenarion Belt", quality = 4, itemLevel = 66, equipLocation = "INVTYPE_WAIST" },
  [16901] = { name = "Stormrage Legguards", quality = 4, itemLevel = 76, equipLocation = "INVTYPE_LEGS" },
  [10399] = { name = "Blackened Defias Boots", quality = 2, itemLevel = 40, equipLocation = "INVTYPE_FEET" },
  [18375] = { name = "Bracers of the Eclipse", quality = 3, itemLevel = 60, equipLocation = "INVTYPE_WRIST" },
  [16831] = { name = "Cenarion Gloves", quality = 4, itemLevel = 66, equipLocation = "INVTYPE_HAND" },
  [19140] = { name = "Cauterizing Band", quality = 4, itemLevel = 78, equipLocation = "INVTYPE_FINGER" },
  [13178] = { name = "Rosewine Circle", quality = 3, itemLevel = 62, equipLocation = "INVTYPE_FINGER" },
  [19395] = { name = "Rejuvenating Gem", quality = 4, itemLevel = 75, equipLocation = "INVTYPE_TRINKET" },
  [11819] = { name = "Second Wind", quality = 3, itemLevel = 60, equipLocation = "INVTYPE_TRINKET" },
  [18510] = { name = "Hide of the Wild", quality = 4, itemLevel = 71, equipLocation = "INVTYPE_CLOAK" },
  [19019] = { name = "Thunderfury", quality = 5, itemLevel = 80, equipLocation = "INVTYPE_WEAPON" },
  [18523] = { name = "Brightly Glowing Stone", quality = 4, itemLevel = 71, equipLocation = "INVTYPE_HOLDABLE" },
  [18713] = { name = "Rhok'delar", quality = 4, itemLevel = 75, equipLocation = "INVTYPE_RANGED" },
  [2575] = { name = "Red Linen Shirt", quality = 1, itemLevel = 10, equipLocation = "INVTYPE_BODY" },
  [3000] = { name = "Worn Leggings", quality = 0, itemLevel = 20, equipLocation = "INVTYPE_LEGS" },
  [2589] = { name = "Linen Cloth", quality = 1, itemLevel = 5, equipLocation = "" },
}

-- El equipo de un druida con todo lo de arriba (hueco → objeto): GearScore 963 y nivel de objeto medio 68 (1171 / 17,
-- sin la camisa); de cazador, 944.
GearScoreWorld.SET = {
  [1] = 16900, [2] = 17109, [3] = 16902, [4] = 2575, [5] = 16897, [6] = 16828, [7] = 16901, [8] = 10399,
  [9] = 18375, [10] = 16831, [11] = 19140, [12] = 13178, [13] = 19395, [14] = 11819, [15] = 18510, [16] = 19019,
  [17] = 18523, [18] = 18713,
}
GearScoreWorld.SET_SCORE, GearScoreWorld.SET_HUNTER_SCORE, GearScoreWorld.SET_ITEM_LEVEL = 963, 944, 68

function GearScoreWorld.Link(itemID)
  return "|cffa335ee|Hitem:" .. itemID .. "::::::::60:::::|h[" .. GearScoreWorld.ITEMS[itemID].name .. "]|h|r"
end

local function ItemIDFrom(item)
  if type(item) == "number" then
    return item
  end
  return tonumber(string.match(tostring(item), "item:(%d+)"))
end

-- Copia del equipo de prueba, para cambiarla en cada prueba.
function GearScoreWorld.CopySet()
  local copy = {}
  for slot, itemID in pairs(GearScoreWorld.SET) do
    copy[slot] = itemID
  end
  return copy
end

-- Pone la API en el entorno. Devuelve el mundo:
--   * world.units[unidad] = { guid, name, classFile, player, canInspect, equipment = { [hueco] = objeto } }: el
--     jugador ("player") lleva el equipo de prueba;
--   * world.uncached[objeto]: el cliente aún no lo tiene (GetItemInfo no da nada); world.linkless[objeto]: tampoco da
--     su enlace (sí su número); world.secretLinks: los enlaces llegan secretos; world.secretGuids: los GUID de los
--     demás llegan secretos;
--   * world.averageItemLevel (GetAverageItemLevel, la equipada) y world.inspectItemLevels[unidad];
--   * world.notified (unidades de NotifyInspect), world.cleared (ClearInspectPlayer), world.requested (objetos pedidos);
--   * world.time (GetTime), world.lines (lo añadido al tooltip; cambiar el texto de una línea cambia su entrada),
--     world.tooltipUnit y world.tooltipItem;
--   * world.group (nil, "party" o "raid") y, en cada unidad, visible y connected (de serie, ciertos);
--   * world:ShowUnit(unidad, { owner, tokenless }) y world:ShowItem(objeto, tooltip): un tooltip nuevo con sus llamadas
--     de después (owner: el marco dueño; tokenless: GetUnit no da unidad); world:CompareItem(objeto, tooltip): lo que
--     hace TooltipComparisonManager:SetItemTooltip con lo equipado (el aviso trae su número y su GUID de objeto,
--     world.itemGuids[guid] = objeto);
--   * world:Ready(unidad): INSPECT_READY con su GUID; world:LoadInspect() y world:OpenInspect(unidad): la ventana de
--     inspeccionar de Blizzard; world:OpenCharacter() y world:CloseCharacter(): la hoja de personaje.
function GearScoreWorld.Install(environment)
  local state = environment.__state
  local world = {
    units = {
      player = {
        guid = "Player-1-0001", name = "Arsilus", classFile = state.classToken, player = true, canInspect = false,
        equipment = GearScoreWorld.CopySet(),
      },
    },
    uncached = {}, linkless = {}, secretLinks = false, secretGuids = false, averageItemLevel = 70,
    inspectItemLevels = {}, notified = {}, cleared = 0, requested = {}, time = 1000, lines = {},
    postCalls = {}, inspectLoaded = false, itemGuids = {},
  }

  local function Unit(unit)
    return world.units[unit]
  end

  environment.GetTime = function()
    return world.time
  end
  local previousGUID = rawget(environment, "UnitGUID")
  local previousIsPlayer = rawget(environment, "UnitIsPlayer")
  local previousIsUnit = rawget(environment, "UnitIsUnit")
  environment.UnitGUID = function(unit)
    local entry = Unit(unit)
    if not entry then
      return previousGUID and previousGUID(unit) or nil
    end
    if world.secretGuids and unit ~= "player" then
      return Stubs.MakeSecret()
    end
    return entry.guid
  end
  environment.UnitIsPlayer = function(unit)
    local entry = Unit(unit)
    if not entry and previousIsPlayer then
      return previousIsPlayer(unit)
    end
    return entry ~= nil and entry.player == true
  end
  environment.UnitIsUnit = function(first, second)
    local one, other = Unit(first), Unit(second)
    if not (one and other) and previousIsUnit then
      return previousIsUnit(first, second)
    end
    return one ~= nil and one == other
  end
  local previousVisible, previousConnected = rawget(environment, "UnitIsVisible"), rawget(environment, "UnitIsConnected")
  environment.UnitIsVisible = function(unit)
    local entry = Unit(unit)
    if not entry then
      return previousVisible and previousVisible(unit) or false
    end
    return entry.visible ~= false
  end
  environment.UnitIsConnected = function(unit)
    local entry = Unit(unit)
    if not entry then
      return previousConnected and previousConnected(unit) or false
    end
    return entry.connected ~= false
  end
  environment.IsInRaid = function()
    return world.group == "raid"
  end
  environment.IsInGroup = function()
    return world.group ~= nil
  end
  local previousUnitClass = rawget(environment, "UnitClass")
  environment.UnitClass = function(unit)
    local entry = Unit(unit)
    if entry and unit ~= "player" then
      return entry.classFile, entry.classFile, 0
    end
    if unit == "player" then
      return "Druid", world.units.player.classFile, 11
    end
    return previousUnitClass and previousUnitClass(unit)
  end

  local previousLink, previousItemID = rawget(environment, "GetInventoryItemLink"), rawget(environment, "GetInventoryItemID")
  local function Equipped(unit, slot)
    local entry = Unit(unit)
    if not entry or slot < 0 or slot > 19 then
      return nil, false
    end
    return entry.equipment[slot], true
  end
  environment.GetInventoryItemLink = function(unit, slot)
    local itemID, known = Equipped(unit, slot)
    if not known then
      return previousLink and previousLink(unit, slot)
    end
    if not itemID or world.linkless[itemID] then
      return nil
    end
    if world.secretLinks then
      return Stubs.MakeSecret()
    end
    return GearScoreWorld.Link(itemID)
  end
  environment.GetInventoryItemID = function(unit, slot)
    local itemID, known = Equipped(unit, slot)
    if not known then
      return previousItemID and previousItemID(unit, slot)
    end
    return itemID
  end

  environment.C_Item = rawget(environment, "C_Item") or {}
  local items = environment.C_Item
  local previousItemInfo = items.GetItemInfo
  items.GetItemInfo = function(item)
    local itemID = ItemIDFrom(item)
    local info = itemID and GearScoreWorld.ITEMS[itemID]
    if not info then
      return previousItemInfo and previousItemInfo(item)
    end
    if world.uncached[itemID] then
      return nil
    end
    return info.name, GearScoreWorld.Link(itemID), info.quality, info.itemLevel, 1, "Armor", "Leather", 1,
      info.equipLocation, 136041, 1000, 4, 2
  end
  items.GetDetailedItemLevelInfo = function(item)
    local itemID = ItemIDFrom(item)
    local info = itemID and GearScoreWorld.ITEMS[itemID]
    if not info or world.uncached[itemID] then
      return nil
    end
    return info.itemLevel, false, info.itemLevel
  end
  items.RequestLoadItemDataByID = function(item)
    world.requested[#world.requested + 1] = ItemIDFrom(item)
  end
  items.GetItemLinkByGUID = function(guid)
    local itemID = world.itemGuids[guid]
    if not itemID or world.linkless[itemID] then
      return nil
    end
    return GearScoreWorld.Link(itemID)
  end

  environment.GetAverageItemLevel = function()
    return world.averageItemLevel, world.averageItemLevel, world.averageItemLevel
  end
  environment.C_PaperDollInfo = {
    GetInspectItemLevel = function(unit)
      return world.inspectItemLevels[unit] or 0
    end,
  }
  environment.CanInspect = function(unit)
    local entry = Unit(unit)
    return entry ~= nil and entry.canInspect == true
  end
  environment.NotifyInspect = function(unit)
    world.notified[#world.notified + 1] = unit
  end
  environment.ClearInspectPlayer = function()
    world.cleared = world.cleared + 1
  end

  -- Tooltips: GameTooltip (el de las bolsas si ya existe) recuerda lo que se le añade; las llamadas de después se
  -- guardan por tipo y siguen llegando al procesador que ya hubiera.
  local tooltip = rawget(environment, "GameTooltip")
    or FakeFrames.New(state, "GameTooltip", "GameTooltip", environment.UIParent)
  environment.GameTooltip = tooltip
  if not rawget(environment, "ItemRefTooltip") then
    environment.ItemRefTooltip = FakeFrames.New(state, "GameTooltip", "ItemRefTooltip", environment.UIParent)
  end
  -- Los de comparación no tienen GetItem ni GetUnit (en Forever, llamarlos falla): el marco falso no los inventa.
  local comparisons = {}
  for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
    local comparison = rawget(environment, name) or FakeFrames.New(state, "GameTooltip", name, environment.UIParent)
    environment[name] = comparison
    local frameIndex = getmetatable(comparison).__index
    setmetatable(comparison, {
      __index = function(self, key)
        if key == "GetItem" or key == "GetUnit" then
          return nil
        end
        return frameIndex(self, key)
      end,
    })
    comparisons[#comparisons + 1] = comparison
  end
  -- Las líneas de un tooltip y los textos de la última, con su nombre de Forever: cambiar su texto o su color cambia su
  -- entrada de world.lines.
  local function CountLines(target)
    local count = 0
    for _, line in ipairs(world.lines) do
      if line.tooltip == target then
        count = count + 1
      end
    end
    return count
  end
  local function NameTexts(target, line)
    local index = CountLines(target)
    environment[target:GetName() .. "TextLeft" .. index] = {
      SetText = function(_, text) line.left = text end,
      SetTextColor = function(_, red, green, blue) line.color = { red, green, blue } end,
    }
    environment[target:GetName() .. "TextRight" .. index] = {
      SetText = function(_, text) line.right = text end,
      SetTextColor = function(_, red, green, blue) line.rightColor = { red, green, blue } end,
      Show = function() end,
    }
  end
  for _, target in ipairs({ tooltip, environment.ItemRefTooltip, unpack(comparisons) }) do
    local previousAddLine, previousAddDoubleLine = target.AddLine, target.AddDoubleLine
    target.AddLine = function(self, text, red, green, blue)
      local line = { tooltip = self, left = text, color = { red, green, blue } }
      world.lines[#world.lines + 1] = line
      NameTexts(self, line)
      if previousAddLine then
        previousAddLine(self, text, red, green, blue)
      end
    end
    target.AddDoubleLine = function(self, left, right, red, green, blue, rightRed, rightGreen, rightBlue)
      local line = {
        tooltip = self, left = left, right = right, color = { red, green, blue },
        rightColor = { rightRed, rightGreen, rightBlue },
      }
      world.lines[#world.lines + 1] = line
      NameTexts(self, line)
      if previousAddDoubleLine then
        previousAddDoubleLine(self, left, right, red, green, blue, rightRed, rightGreen, rightBlue)
      end
    end
    target.GetOwner = function()
      return world.tooltipOwner
    end
    target.NumLines = function(self)
      return CountLines(self)
    end
  end
  for _, target in ipairs({ tooltip, environment.ItemRefTooltip }) do
    -- Como GetDisplayedUnit de Forever (TooltipUtil.lua): nombre, UnitTokenFromGUID(guid) y GUID. Con
    -- world.tokenless, UnitTokenFromGUID no da unidad (el tooltip de un marco de unidad, como las barras de curación).
    target.GetUnit = function()
      local entry = Unit(world.tooltipUnit)
      if not entry then
        return nil, nil, nil
      end
      return entry.name, not world.tokenless and world.tooltipUnit or nil, environment.UnitGUID(world.tooltipUnit)
    end
    target.GetItem = function()
      local item = world.tooltipItem
      if type(item) == "number" then
        return GearScoreWorld.ITEMS[item].name, GearScoreWorld.Link(item)
      end
      return nil, item
    end
  end
  environment.Enum = rawget(environment, "Enum") or {}
  environment.Enum.TooltipDataType = environment.Enum.TooltipDataType or {}
  environment.Enum.TooltipDataType.Item = 0
  environment.Enum.TooltipDataType.Unit = 2
  local previousProcessor = rawget(environment, "TooltipDataProcessor")
  environment.TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, callback)
      world.postCalls[kind] = world.postCalls[kind] or {}
      table.insert(world.postCalls[kind], callback)
      if previousProcessor then
        previousProcessor.AddTooltipPostCall(kind, callback)
      end
    end,
  }
  local function RunPostCalls(kind, target, data)
    for _, callback in ipairs(world.postCalls[kind] or {}) do
      callback(target, data)
    end
  end
  -- Un tooltip nuevo: se borra (OnTooltipCleared), se pone y se enseña.
  local function Reset(target)
    world.lines = {}
    target:RunScript("OnTooltipCleared")
    target:Show()
  end
  local function DisplayUnit(unit)
    world.tooltipUnit, world.tooltipItem = unit, nil
    Reset(tooltip)
    RunPostCalls(environment.Enum.TooltipDataType.Unit, tooltip, { guid = environment.UnitGUID(unit) })
  end
  -- options.owner: el marco dueño del tooltip (GameTooltip_SetDefaultAnchor); options.tokenless: GetUnit no da unidad.
  function world:ShowUnit(unit, options)
    options = options or {}
    self.tooltipOwner, self.tokenless = options.owner, options.tokenless == true
    DisplayUnit(unit)
  end
  -- Lo que hace un marco de unidad al pasar el ratón (las barras de curación): GameTooltip_SetDefaultAnchor
  -- (Blizzard_SharedXML/SharedTooltipTemplates.lua) le da dueño al tooltip y GameTooltip:SetUnit
  -- (Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua) lo pone con sus llamadas de después; world.tokenless sigue
  -- valiendo.
  local previousAnchor = rawget(environment, "GameTooltip_SetDefaultAnchor")
  environment.GameTooltip_SetDefaultAnchor = function(target, parent)
    if target == tooltip then
      world.tooltipOwner = parent
    end
    if previousAnchor then
      previousAnchor(target, parent)
    end
  end
  tooltip.SetUnit = function(_, unit)
    DisplayUnit(unit)
  end
  function world:ShowItem(item, target)
    target = target or tooltip
    self.tooltipItem, self.tooltipUnit = item, nil
    Reset(target)
    RunPostCalls(environment.Enum.TooltipDataType.Item, target, { id = ItemIDFrom(item) })
  end
  -- TooltipComparisonManager:SetItemTooltip: ClearLines y ProcessInfo con los datos de C_TooltipInfo.GetItemByGUID
  -- (su número y su GUID de objeto), en uno de los tooltips de comparación.
  function world:CompareItem(itemID, target)
    local guid = "Item-1-" .. itemID
    self.itemGuids[guid] = itemID
    self.tooltipItem, self.tooltipUnit = nil, nil
    Reset(target)
    RunPostCalls(environment.Enum.TooltipDataType.Item, target, { id = itemID, guid = guid })
  end

  -- Hoja de personaje (cerrada).
  local character = FakeFrames.New(state, "Frame", "CharacterFrame", environment.UIParent)
  character:Hide()
  local characterItems = FakeFrames.New(state, "Frame", "PaperDollItemsFrame", character)
  FakeFrames.New(state, "ItemButton", "CharacterMainHandSlot", characterItems)
  function world:OpenCharacter()
    character:Show()
  end
  function world:CloseCharacter()
    character:Hide()
  end

  -- Blizzard_InspectUI, a demanda.
  environment.C_AddOns = rawget(environment, "C_AddOns") or {}
  local previousLoaded = environment.C_AddOns.IsAddOnLoaded
  environment.C_AddOns.IsAddOnLoaded = function(name)
    if name == GearScoreWorld.INSPECT_ADDON then
      return world.inspectLoaded, world.inspectLoaded
    end
    if previousLoaded then
      return previousLoaded(name)
    end
    return false, false
  end
  function world:LoadInspect()
    local window = FakeFrames.New(state, "Frame", "InspectFrame", environment.UIParent)
    window:Hide()
    local inspectItems = FakeFrames.New(state, "Frame", "InspectPaperDollItemsFrame", window)
    FakeFrames.New(state, "ItemButton", "InspectMainHandSlot", inspectItems)
    self.inspectLoaded = true
    environment.__fireEvent("ADDON_LOADED", GearScoreWorld.INSPECT_ADDON)
  end
  -- Como InspectFrame_Show de Forever: pide la inspección, apunta la unidad y enseña la ventana.
  function world:OpenInspect(unit)
    environment.NotifyInspect(unit)
    environment.InspectFrame.unit = unit
    environment.InspectFrame:Show()
  end
  function world:Ready(unit)
    environment.__fireEvent("INSPECT_READY", self.units[unit].guid)
  end

  -- Otro jugador con el equipo de prueba (o el que se dé), al que se puede inspeccionar.
  function world:AddPlayer(unit, guid, classFile, equipment)
    self.units[unit] = {
      guid = guid, name = "Player" .. guid, classFile = classFile or "PRIEST", player = true, canInspect = true,
      equipment = equipment or GearScoreWorld.CopySet(),
    }
    return self.units[unit]
  end

  return world
end

-- Carga ficheros del módulo en un mundo nuevo con marcos falsos: un druida con el equipo de prueba, el módulo encendido
-- (world.enabled), su apartado listo y el perfil de serie como activo y editado. options.inspectLoaded: la ventana de
-- inspeccionar de Blizzard ya se cargó antes que el módulo. Devuelve ns, el entorno y el mundo.
function GearScoreWorld.LoadModule(files, options)
  options = options or {}
  local environment = Stubs.NewEnvironment({ classToken = options.classToken, locale = options.locale })
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  local world = GearScoreWorld.Install(environment)
  world.enabled = true
  if options.inspectLoaded then
    world:LoadInspect()
  end
  local ns = Loader.LoadAddons(environment, files).gearscore
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  ns.SectionReady = function()
    return true
  end
  ns.IsEnabled = function()
    return world.enabled
  end
  return ns, environment, world
end

return GearScoreWorld
