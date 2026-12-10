-- Partida completa para las pruebas de punta a punta: los addons del repositorio cargados como el cliente (en
-- orden alfabético y cada uno después de sus dependencias; tras sus ficheros, sus datos guardados y su
-- ADDON_LOADED), la entrada al mundo (SavedData.EnterWorld, la misma de las pruebas de cada módulo) y la salida
-- (lo que el cliente escribe en SavedVariables).
-- Es el mundo de las bolsas (tests/lib/bags_world.lua) en un entorno permisivo: lo que nadie imita devuelve un
-- objeto falso, salvo lo que se pone aquí porque el código lo compara, lo cuenta o lo recorre. El entorno solo
-- da objetos falsos de los globales de FOREVER_GLOBALS (comprobados en Forever): cualquier otro que se lea queda
-- anotado (Game:Unreviewed) para que la prueba falle hasta revisarlo, y los de ABSENT_IN_FOREVER son nil, como en
-- el juego. Lo mismo con los eventos: solo existen los de FOREVER_EVENTS.
local Loader = require("loader")
local BagsWorld = require("bags_world")
local SavedData = require("saved_data")
local FakeFrames = require("fake_frames")
local GroupFinderWorld = require("group_finder_world")

local GameWorld = {}

-- Carpetas de los addons del repositorio. Las de un addon que no está instalado no se cargan, y sus datos
-- guardados no existen.
GameWorld.FOLDERS = {
  "Arsilus", "Arsilus_Bags", "Arsilus_Groups", "Arsilus_Healing", "Arsilus_Power", "Arsilus_Tank", "Healsilus",
}

-- Rutas dentro de Interface/AddOns de la rama forever de wow-ui-source (GitHub Gethe/wow-ui-source).
local API_DOCS = "Blizzard_APIDocumentationGenerated/"

-- Globales que el entorno permisivo puede dar como objeto falso, con dónde están en Forever. Solo los que el
-- código pasa, guarda o consulta para /ars diag sin que la prueba dependa de lo que devuelven. Un global que no
-- está aquí y se lee sale en Game:Unreviewed: antes de añadirlo, comprobar que existe en la rama forever.
GameWorld.FOREVER_GLOBALS = {
  AbbreviateLargeNumbers = API_DOCS .. "LocalizationDocumentation.lua",
  AuraContainerSortMethod = "Blizzard_AuraContainer/Blizzard_AuraContainerShared.lua",
  C_CurveUtil = API_DOCS .. "CurveUtilDocumentation.lua",
  C_NamePlate = API_DOCS .. "NamePlateDocumentation.lua",
  C_Secrets = API_DOCS .. "SecretPredicateAPIDocumentation.lua",
  C_UnitAuras = API_DOCS .. "UnitAuraDocumentation.lua",
  -- Lo crea CompactPartyFrame_Generate la primera vez que hacen falta los marcos de grupo de Blizzard.
  CompactPartyFrame = "Blizzard_UnitFrame/Shared/CompactPartyFrame.lua",
  CompactRaidFrameContainer = "Blizzard_CompactRaidFrames/Blizzard_CompactRaidFrameContainer.xml",
  CompactRaidFrameManager = "Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.xml",
  CreateUnitHealPredictionCalculator = API_DOCS .. "UnitDocumentation.lua",
  GetBuildInfo = API_DOCS .. "BuildDocumentation.lua",
  PartyFrame = "Blizzard_UnitFrame/Shared/PartyFrame.xml",
  RegisterStateDriver = "Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua",
  UnitDetailedThreatSituation = API_DOCS .. "UnitDocumentation.lua",
  UnitGetDetailedHealPrediction = API_DOCS .. "UnitDocumentation.lua",
  UnitHealthMissing = API_DOCS .. "UnitDocumentation.lua",
  UnitHealthPercent = API_DOCS .. "UnitDocumentation.lua",
  UnitThreatSituation = API_DOCS .. "UnitDocumentation.lua",
}

-- Globales que el código mira por si existen y que en Forever no están: nil, como en el juego.
-- GetMinimapShape: lo definen los addons que cambian la forma del minimapa, no Blizzard. GetCoinTextureString: solo
-- en C_CurrencyInfo.
GameWorld.ABSENT_IN_FOREVER = { GetMinimapShape = true, GetCoinTextureString = true }

-- Eventos que existen, con el fichero de la documentación de Forever donde está cada uno. Uno que no esté aquí
-- no existe para C_EventUtils.IsEventValid y sale en Game:Unreviewed.
GameWorld.FOREVER_EVENTS = {
  ACTIVE_TALENT_GROUP_CHANGED = "SpecializationInfoDocumentation.lua", ADDON_LOADED = "AddOnsDocumentation.lua",
  ADDON_RESTRICTION_STATE_CHANGED = "RestrictedActionsDocumentation.lua",
  AUCTION_HOUSE_CLOSED = "AuctionHouseDocumentation.lua", AUCTION_HOUSE_SHOW = "AuctionHouseDocumentation.lua",
  BAG_CONTAINER_UPDATE = "ContainerDocumentation.lua", BAG_NEW_ITEMS_UPDATED = "ContainerDocumentation.lua",
  BAG_UPDATE_COOLDOWN = "ContainerDocumentation.lua",
  BAG_UPDATE_DELAYED = "ContainerDocumentation.lua", BANKFRAME_CLOSED = "BankDocumentation.lua",
  BANKFRAME_OPENED = "BankDocumentation.lua", BANK_TABS_CHANGED = "BankDocumentation.lua",
  CURRENCY_DISPLAY_UPDATE = "CurrencyInfoDocumentation.lua",
  GET_ITEM_INFO_RECEIVED = "ItemDocumentation.lua", GROUP_ROSTER_UPDATE = "PartyInfoDocumentation.lua",
  INCOMING_RESURRECT_CHANGED = "UnitDocumentation.lua", ITEM_LOCK_CHANGED = "ContainerDocumentation.lua",
  MERCHANT_CLOSED = "MerchantFrameDocumentation.lua", MERCHANT_SHOW = "MerchantFrameDocumentation.lua",
  NAME_PLATE_UNIT_ADDED = "NamePlateManagerDocumentation.lua",
  NAME_PLATE_UNIT_REMOVED = "NamePlateManagerDocumentation.lua", PLAYERBANKSLOTS_CHANGED = "BankDocumentation.lua",
  PLAYER_ENTERING_WORLD = "SystemDocumentation.lua", PLAYER_FOCUS_CHANGED = "UnitDocumentation.lua",
  PLAYER_LOGIN = "SystemDocumentation.lua", PLAYER_MONEY = "CurrencyInfoDocumentation.lua",
  PLAYER_REGEN_DISABLED = "UnitDocumentation.lua", PLAYER_REGEN_ENABLED = "UnitDocumentation.lua",
  PLAYER_ROLES_ASSIGNED = "PartyInfoDocumentation.lua", PLAYER_SPECIALIZATION_CHANGED = "UnitDocumentation.lua",
  PLAYER_TALENT_UPDATE = "SpecializationInfoDocumentation.lua", PLAYER_TARGET_CHANGED = "UnitDocumentation.lua",
  QUEST_ACCEPTED = "QuestLogDocumentation.lua",
  QUEST_REMOVED = "QuestLogDocumentation.lua", SPELLS_CHANGED = "SpellBookDocumentation.lua",
  UNIT_ABSORB_AMOUNT_CHANGED = "UnitDocumentation.lua", UNIT_AURA = "UnitAuraDocumentation.lua",
  UNIT_CONNECTION = "UnitDocumentation.lua", UNIT_DISPLAYPOWER = "UnitDocumentation.lua",
  UNIT_FLAGS = "UnitDocumentation.lua", UNIT_HEALTH = "UnitDocumentation.lua",
  UNIT_HEAL_PREDICTION = "UnitDocumentation.lua", UNIT_IN_RANGE_UPDATE = "UnitDocumentation.lua",
  UNIT_MAXHEALTH = "UnitDocumentation.lua", UNIT_MAXPOWER = "UnitDocumentation.lua",
  UNIT_NAME_UPDATE = "UnitDocumentation.lua", UNIT_POWER_FREQUENT = "UnitDocumentation.lua",
  UNIT_POWER_UPDATE = "UnitDocumentation.lua",
  UNIT_QUEST_LOG_CHANGED = "UnitDocumentation.lua", UNIT_TARGET = "UnitDocumentation.lua",
  UNIT_THREAT_LIST_UPDATE = "UnitDocumentation.lua", UNIT_THREAT_SITUATION_UPDATE = "UnitDocumentation.lua",
  UPDATE_SHAPESHIFT_FORM = "SpellBookDocumentation.lua",
}

-- Campos del TOC que cambian cómo carga el cliente. Dependencias obligatorias: Dependencies, RequiredDeps y cualquier
-- campo que empiece por "Dep" (Dep1, DepAddon...); opcionales: OptionalDeps; datos guardados: SavedVariables.
-- Los demás de carga (datos por personaje, carga bajo demanda o junto a otro addon) no los entiende GameWorld:
-- si un TOC los declara, la prueba falla en vez de cargar en un orden o con unos datos distintos del juego.
local OPTIONAL_DEPENDENCY_FIELD = "OptionalDeps"
local SAVED_VARIABLE_FIELD = "SavedVariables"
local UNSUPPORTED_FIELDS = { "SavedVariablesPerCharacter", "LoadOnDemand", "LoadWith", "LoadManagers" }

local function IsRequiredDependencyField(name)
  return name == "RequiredDeps" or string.find(name, "^Dep") ~= nil
end

local function TocPath(folder)
  return folder .. "/" .. folder .. ".toc"
end

-- Valores de los campos de fields que cumplen accepts(nombre), con listas separadas por comas ("A, B"), juntos y
-- ordenados por nombre de campo; sin ninguno, vacía.
local function FieldList(fields, accepts)
  local names = {}
  for name in pairs(fields) do
    if accepts(name) then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  local list = {}
  for _, name in ipairs(names) do
    for entry in string.gmatch(fields[name], "[^,%s]+") do
      list[#list + 1] = entry
    end
  end
  return list
end

local function IsField(expected)
  return function(name)
    return name == expected
  end
end

-- Lo que el cliente usa para cargar un addon, de los campos de su TOC (fields, como los da Loader.TocFields; label
-- dice de quién son en el error): { required, optional, savedVariables }. Falla con los campos de carga que
-- GameWorld no entiende (UNSUPPORTED_FIELDS, o uno con "Dep" o "SavedVariables" en el nombre que no es de los de
-- arriba, como "OptionalDep").
function GameWorld.LoadFields(label, fields)
  for name in pairs(fields) do
    local understood = IsRequiredDependencyField(name) or name == OPTIONAL_DEPENDENCY_FIELD
      or name == SAVED_VARIABLE_FIELD
    local looksLikeLoadField = string.find(name, "Dep", 1, true) or string.find(name, "SavedVariables", 1, true)
    for _, unsupported in ipairs(UNSUPPORTED_FIELDS) do
      if name == unsupported then
        looksLikeLoadField, understood = true, false
      end
    end
    if looksLikeLoadField and not understood then
      error(label .. ": the game world does not understand the field " .. name, 2)
    end
  end
  return {
    required = FieldList(fields, IsRequiredDependencyField),
    optional = FieldList(fields, IsField(OPTIONAL_DEPENDENCY_FIELD)),
    savedVariables = FieldList(fields, IsField(SAVED_VARIABLE_FIELD)),
  }
end

local function TocLoadFields(folder)
  return GameWorld.LoadFields(folder .. ".toc", Loader.TocFields(TocPath(folder)))
end

-- Dependencias obligatorias y opcionales de un addon, según su TOC.
function GameWorld.Dependencies(folder)
  local fields = TocLoadFields(folder)
  return fields.required, fields.optional
end

-- Variables guardadas que declara el TOC de un addon.
function GameWorld.SavedVariableNames(folder)
  return TocLoadFields(folder).savedVariables
end

-- Valor de un campo del TOC de un addon (IconTexture, Version...), o nil si no lo tiene.
function GameWorld.TocField(folder, name)
  return Loader.TocFields(TocPath(folder))[name]
end

-- Orden en que el cliente carga las carpetas instaladas: alfabético, y cada una después de sus dependencias y de
-- sus dependencias opcionales que estén instaladas. Una dependencia obligatoria que falta es un error de la prueba.
-- El cliente solo asegura lo de las dependencias: entre addons que no dependen uno de otro, el orden puede ser
-- otro. reverse: alfabético al revés, para comprobar que nada depende de ese orden.
function GameWorld.LoadOrder(installed, reverse)
  local isInstalled = {}
  for _, folder in ipairs(installed) do
    isInstalled[folder] = true
  end
  local alphabetical = {}
  for position, folder in ipairs(installed) do
    alphabetical[position] = folder
  end
  table.sort(alphabetical, function(left, right)
    if reverse then
      return string.lower(left) > string.lower(right)
    end
    return string.lower(left) < string.lower(right)
  end)
  local order, placed = {}, {}
  local function Place(folder, visiting)
    if placed[folder] then
      return
    end
    if visiting[folder] then
      error("dependency loop at " .. folder)
    end
    visiting[folder] = true
    local required, optional = GameWorld.Dependencies(folder)
    for _, dependency in ipairs(required) do
      if not isInstalled[dependency] then
        error(folder .. " needs " .. dependency .. ", which is not installed")
      end
      Place(dependency, visiting)
    end
    for _, dependency in ipairs(optional) do
      if isInstalled[dependency] then
        Place(dependency, visiting)
      end
    end
    placed[folder] = true
    order[#order + 1] = folder
  end
  for _, folder in ipairs(alphabetical) do
    Place(folder, {})
  end
  return order
end

local Game = {}
Game.__index = Game

-- Bolsas de Blizzard como en Forever con las bolsas combinadas (Blizzard_UIPanels_Game/Mainline/ContainerFrame.xml y
-- ContainerFrame.lua): la mochila y cada bolsa se abren en ContainerFrameCombinedBags, escondida al entrar.
local function AddCombinedBags(environment)
  local combined = FakeFrames.New(environment.__state, "Frame", "ContainerFrameCombinedBags", environment.UIParent)
  combined.shown = false
  local function Open()
    combined:Show()
  end
  local function Close()
    combined:Hide()
  end
  local function Toggle()
    combined:SetShown(not combined:IsShown())
  end
  environment.OpenBackpack, environment.OpenBag = Open, Open
  environment.CloseBackpack, environment.CloseBag = Close, Close
  environment.ToggleBag = Toggle
  local closeAll = environment.CloseAllBags
  environment.CloseAllBags = function()
    closeAll()
    Close()
  end
end

-- El marco de jugador de Blizzard y la zona de debajo donde pone los puntos de combo (Mainline/PlayerFrame.xml, también
-- en Forever) y los recursos del jugador, un druida en forma normal (UnitDocumentation.lua: UnitPowerType, UnitPower,
-- UnitPowerMax y UnitPowerPercent; Enum.PowerType: Mana 0, Rage 1, Energy 3). game.power: currentType, el recurso de
-- ahora, y por tipo { value, maximum }; para cambiar de forma se cambia y se avisa UNIT_DISPLAYPOWER. Los colores de
-- cada recurso (PowerBarColor, de Mainline/PowerBarColorUtil.lua: se carga en la familia mainline, que incluye Forever;
-- los ficheros que Forever no carga llevan ExcludeLoadGameType camelot). Las barras de estado se pueden deslizar hasta
-- su valor (Enum.StatusBarInterpolation, SimpleStatusBarConstantsDocumentation.lua). C_Texture.GetAtlasInfo
-- (TextureUtilsDocumentation.lua) conoce las texturas de las barras del marco de jugador ("UI-HUD-UnitFrame-Player-
-- PortraitOn-Bar-" con Mana, Energy o Rage, las que pone UnitFrameManaBar_UpdateType de Mainline/UnitFrame.lua).
local PLAYER_FRAME_BAR_ATLASES = {
  ["UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana"] = true, ["UI-HUD-UnitFrame-Player-PortraitOn-Bar-Energy"] = true,
  ["UI-HUD-UnitFrame-Player-PortraitOn-Bar-Rage"] = true,
}

local function AddPlayerFrame(game)
  local environment = game.environment
  environment.Enum.StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 }
  environment.C_Texture = {
    GetAtlasInfo = function(atlas)
      if PLAYER_FRAME_BAR_ATLASES[atlas] then
        return { width = 124, height = 10 }
      end
      return nil
    end,
  }
  environment.PowerBarColor = {
    MANA = { r = 0, g = 0, b = 1 }, RAGE = { r = 1, g = 0, b = 0 }, ENERGY = { r = 1, g = 1, b = 0 },
  }
  local playerFrame = environment.CreateFrame("Frame", "PlayerFrame", environment.UIParent)
  local container = environment.CreateFrame("Frame", "PlayerBottomManagedFrameContainer", environment.UIParent)
  container:SetPoint("TOP", playerFrame, "BOTTOM", 30, 25)
  local power = { currentType = 0, [0] = { 1884, 5000 }, [1] = { 0, 100 }, [3] = { 100, 100 } }
  game.power = power
  local function Entry(unit, powerType)
    if unit ~= "player" then
      return { 0, 0 }
    end
    return power[powerType or power.currentType] or { 0, 0 }
  end
  environment.UnitPowerType = function(unit)
    if unit ~= "player" then
      return nil
    end
    return power.currentType
  end
  environment.UnitPower = function(unit, powerType)
    return Entry(unit, powerType)[1]
  end
  environment.UnitPowerMax = function(unit, powerType)
    return Entry(unit, powerType)[2]
  end
  environment.UnitPowerPercent = function(unit, powerType)
    local entry = Entry(unit, powerType)
    return entry[2] > 0 and entry[1] / entry[2] or 0
  end
end

-- Partida nueva, sin ningún addon cargado. Los datos guardados de todos los addons del repositorio empiezan sin
-- existir (false y no nil: en el entorno permisivo un global ausente devuelve un objeto falso).
function GameWorld.New()
  local world = BagsWorld.New({ permissive = true })
  local environment = world.environment
  local game = setmetatable({
    world = world, environment = environment, hooked = {}, installed = {}, served = {}, unknownEvents = {},
  }, Game)
  -- Sin grupo ni objetivo (solo existe el jugador); cuatro bolsas equipadas; las bolsas combinadas; el minimapa;
  -- y las direcciones de crecimiento de los contenedores de auras, con sus valores de Forever
  -- (Blizzard_SharedXMLBase/AnchorUtil.lua).
  environment.C_EventUtils = {
    IsEventValid = function(event)
      if GameWorld.FOREVER_EVENTS[event] then
        return true
      end
      game.unknownEvents[event] = true
      return false
    end,
  }
  environment.IsInRaid = function()
    return false
  end
  environment.IsInGroup = function()
    return false
  end
  environment.UnitExists = function(unit)
    return unit == "player"
  end
  environment.NUM_TOTAL_EQUIPPED_BAG_SLOTS = environment.NUM_BAG_SLOTS
  AddCombinedBags(environment)
  AddPlayerFrame(game)
  -- La ventana de Buscar grupo (tests/lib/group_finder_world.lua), sin cargar hasta game.groupFinder:Load().
  game.groupFinder = GroupFinderWorld.Install(environment)
  environment.CreateFrame("Frame", "Minimap", environment.UIParent):SetSize(140, 140)
  environment.AnchorUtil = { FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } }
  for _, folder in ipairs(GameWorld.FOLDERS) do
    for _, name in ipairs(GameWorld.SavedVariableNames(folder)) do
      environment[name] = false
    end
  end
  -- Lo que no imita nadie: un objeto falso si está en FOREVER_GLOBALS, nil si en Forever no existe, y si no,
  -- anotado como sin revisar (con un objeto falso, para que la partida siga y la prueba diga todos los nombres).
  local metatable = getmetatable(environment)
  local serve = metatable.__index
  metatable.__index = function(target, key)
    if GameWorld.ABSENT_IN_FOREVER[key] then
      return nil
    end
    game.served[key] = true
    return serve(target, key)
  end
  -- Lo que se engancha con hooksecurefunc lo cambia el cliente, no el addon: se apunta cómo quedó, y solo eso
  -- deja de contar como escrito por el addon.
  local hook = environment.hooksecurefunc
  environment.hooksecurefunc = function(target, ...)
    local result = hook(target, ...)
    -- Lo enganchado dentro de una tabla (hooksecurefunc(C_CurrencyInfo, nombre, gancho)) no es un global.
    if type(target) == "string" then
      game.hooked[target] = rawget(environment, target)
    end
    return result
  end
  game.before = {}
  for key, value in pairs(environment) do
    game.before[key] = value
  end
  return game
end

-- Carga las carpetas instaladas en el orden del cliente: los ficheros de cada una, sus datos guardados (saved:
-- nombre de la variable → tabla; las que no se dan, sin datos) y su ADDON_LOADED. Después, la entrada al mundo
-- (SavedData.EnterWorld). reverse: los addons independientes entre sí, en el otro orden (GameWorld.LoadOrder).
-- Devuelve { stub, core, healing, tank, bags } con las tablas de los addons cargados.
function Game:Start(installed, saved, reverse)
  saved = saved or {}
  self.installed = GameWorld.LoadOrder(installed, reverse)
  local environment = self.environment
  for _, folder in ipairs(self.installed) do
    self.addons = Loader.LoadAddons(environment, Loader.TocFiles(TocPath(folder)))
    for _, name in ipairs(GameWorld.SavedVariableNames(folder)) do
      environment[name] = saved[name] or false
      -- Lo pone el cliente: un addon que lo cambie después sí lo escribe él.
      self.before[name] = environment[name]
    end
    environment.__fireEvent("ADDON_LOADED", folder)
  end
  SavedData.EnterWorld(environment)
  return self.addons
end

-- Lo que el cliente escribe al salir: una copia de cada variable guardada de los addons cargados que es una tabla.
function Game:SavedVariables()
  local saved = {}
  for _, folder in ipairs(self.installed) do
    for _, name in ipairs(GameWorld.SavedVariableNames(folder)) do
      local value = self.environment[name]
      if type(value) == "table" then
        saved[name] = self.addons.core.DeepCopy(value)
      end
    end
  end
  return saved
end

-- /ars con el texto dado, como si se escribiera en el chat.
function Game:Command(text)
  self.environment.SlashCmdList.ARSILUS(text)
end

-- Acepta el último diálogo de confirmación que se abrió, como un clic en Sí.
function Game:AcceptConfirmation()
  local confirmations = self.world.confirmations
  local confirmation = assert(confirmations[#confirmations], "no confirmation dialog was shown")
  self.environment.StaticPopupDialogs[confirmation.name].OnAccept(nil, confirmation.data)
end

-- Lo escrito en el chat desde el principio de la partida.
function Game:Printed()
  return self.environment.__state.printed
end

-- Errores anotados para /ars diag, como "contexto: mensaje".
function Game:Errors()
  local errors = {}
  for _, entry in ipairs(self.addons.core.Diagnostics.errors) do
    errors[#errors + 1] = entry.context .. ": " .. tostring(entry.message)
  end
  return errors
end

-- Lo que la partida ha leído sin revisar, ordenado: "global Nombre" por cada global que el entorno permisivo dio
-- como objeto falso sin estar en FOREVER_GLOBALS y "event NOMBRE" por cada evento por el que se preguntó y que no
-- está en FOREVER_EVENTS.
function Game:Unreviewed()
  local unreviewed = {}
  for name in pairs(self.served) do
    if not GameWorld.FOREVER_GLOBALS[name] then
      unreviewed[#unreviewed + 1] = "global " .. tostring(name)
    end
  end
  for event in pairs(self.unknownEvents) do
    unreviewed[#unreviewed + 1] = "event " .. event
  end
  table.sort(unreviewed)
  return unreviewed
end

-- Globales que el entorno permisivo ha dado como objeto falso desde que empezó la partida, ordenados.
function Game:ServedGlobals()
  local served = {}
  for name in pairs(self.served) do
    served[#served + 1] = tostring(name)
  end
  table.sort(served)
  return served
end

-- Globales que los addons han creado, cambiado o quitado desde que empezó la partida, ordenados. No cuentan los
-- marcos con nombre nuevos (el cliente pone el marco en el global de su nombre; un marco que ocupa un global que ya
-- existía sí cuenta), lo enganchado con hooksecurefunc mientras siga siendo lo que dejó el enganche, ni lo que
-- guarda el cargador de las pruebas (__addons, __ran).
function Game:WrittenGlobals()
  local frames = {}
  for _, frame in ipairs(self.environment.__state.frames) do
    frames[frame] = true
  end
  local written = {}
  local function Check(key)
    local value = rawget(self.environment, key)
    local isLoaderState = type(key) == "string" and string.sub(key, 1, 2) == "__"
    local isNewNamedFrame = frames[value] and value.name == key and self.before[key] == nil
    local isHooked = self.hooked[key] ~= nil and value == self.hooked[key]
    if value ~= self.before[key] and not isLoaderState and not isNewNamedFrame and not isHooked then
      written[#written + 1] = tostring(key)
    end
  end
  for key in pairs(self.environment) do
    Check(key)
  end
  for key in pairs(self.before) do
    if rawget(self.environment, key) == nil then
      Check(key)
    end
  end
  table.sort(written)
  return written
end

return GameWorld
