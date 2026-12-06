-- Partida completa para las pruebas de punta a punta: los addons del repositorio cargados como el cliente (en
-- orden alfabético y cada uno después de sus dependencias; tras sus ficheros, sus datos guardados y su
-- ADDON_LOADED), la entrada al mundo (PLAYER_LOGIN) y la salida (lo que el cliente escribe en SavedVariables).
-- Es el mundo de las bolsas (tests/lib/bags_world.lua) en un entorno permisivo: lo que nadie imita devuelve un
-- objeto falso, salvo lo que se pone aquí porque el código lo compara, lo cuenta o lo recorre.
local Loader = require("loader")
local BagsWorld = require("bags_world")

local GameWorld = {}

-- Carpetas de los addons del repositorio. Las de un addon que no está instalado no se cargan, y sus datos
-- guardados no existen.
GameWorld.FOLDERS = { "Arsilus", "Arsilus_Bags", "Arsilus_Healing", "Arsilus_Tank", "Healsilus" }

local function TocPath(folder)
  return folder .. "/" .. folder .. ".toc"
end

-- Valor de un campo del TOC con una lista separada por comas ("A, B") como tabla; sin el campo, vacía.
local function FieldList(fields, name)
  local list = {}
  for entry in string.gmatch(fields[name] or "", "[^,%s]+") do
    list[#list + 1] = entry
  end
  return list
end

-- Dependencias (Dependencies, obligatorias) y dependencias opcionales (OptionalDeps) de un addon, según su TOC.
function GameWorld.Dependencies(folder)
  local fields = Loader.TocFields(TocPath(folder))
  return FieldList(fields, "Dependencies"), FieldList(fields, "OptionalDeps")
end

-- Variables guardadas que declara el TOC de un addon.
function GameWorld.SavedVariableNames(folder)
  return FieldList(Loader.TocFields(TocPath(folder)), "SavedVariables")
end

-- Valor de un campo del TOC de un addon (IconTexture, Version...), o nil si no lo tiene.
function GameWorld.TocField(folder, name)
  return Loader.TocFields(TocPath(folder))[name]
end

-- Orden en que el cliente carga las carpetas instaladas: alfabético, y cada una después de sus dependencias y de
-- sus dependencias opcionales que estén instaladas. Una dependencia obligatoria que falta es un error de la prueba.
function GameWorld.LoadOrder(installed)
  local isInstalled = {}
  for _, folder in ipairs(installed) do
    isInstalled[folder] = true
  end
  local alphabetical = {}
  for position, folder in ipairs(installed) do
    alphabetical[position] = folder
  end
  table.sort(alphabetical, function(left, right)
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

-- Partida nueva, sin ningún addon cargado. Los datos guardados de todos los addons del repositorio empiezan sin
-- existir (false y no nil: en el entorno permisivo un global ausente devuelve un objeto falso).
function GameWorld.New()
  local world = BagsWorld.New({ permissive = true })
  local environment = world.environment
  -- Todos los eventos existen; sin grupo ni objetivo (nadie existe); cuatro bolsas equipadas; el minimapa,
  -- redondo; y las direcciones de crecimiento de los contenedores de auras, con sus valores de Forever
  -- (Blizzard_SharedXMLBase/AnchorUtil.lua).
  environment.C_EventUtils = {
    IsEventValid = function()
      return true
    end,
  }
  environment.IsInRaid = function()
    return false
  end
  environment.IsInGroup = function()
    return false
  end
  environment.UnitExists = function()
    return false
  end
  environment.NUM_TOTAL_EQUIPPED_BAG_SLOTS = environment.NUM_BAG_SLOTS
  environment.CreateFrame("Frame", "Minimap", environment.UIParent):SetSize(140, 140)
  environment.GetMinimapShape = function()
    return "ROUND"
  end
  environment.AnchorUtil = { FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } }
  for _, folder in ipairs(GameWorld.FOLDERS) do
    for _, name in ipairs(GameWorld.SavedVariableNames(folder)) do
      environment[name] = false
    end
  end
  local game = setmetatable({ world = world, environment = environment, hooked = {}, installed = {} }, Game)
  -- Lo que se engancha con hooksecurefunc lo cambia el cliente, no el addon.
  local hook = environment.hooksecurefunc
  environment.hooksecurefunc = function(name, ...)
    game.hooked[name] = true
    return hook(name, ...)
  end
  game.before = {}
  for key, value in pairs(environment) do
    game.before[key] = value
  end
  return game
end

-- Carga las carpetas instaladas en el orden del cliente: los ficheros de cada una, sus datos guardados (saved:
-- nombre de la variable → tabla; las que no se dan, sin datos) y su ADDON_LOADED. Después, la entrada al mundo y
-- el primer fotograma. Devuelve { stub, core, healing, tank, bags } con las tablas de los addons cargados.
function Game:Start(installed, saved)
  saved = saved or {}
  self.installed = GameWorld.LoadOrder(installed)
  local environment = self.environment
  for _, folder in ipairs(self.installed) do
    self.addons = Loader.LoadAddons(environment, Loader.TocFiles(TocPath(folder)))
    for _, name in ipairs(GameWorld.SavedVariableNames(folder)) do
      environment[name] = saved[name] or false
    end
    environment.__fireEvent("ADDON_LOADED", folder)
  end
  environment.__fireEvent("PLAYER_LOGIN")
  environment.__runTimers()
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

-- Globales que los addons han creado, cambiado o quitado desde que empezó la partida, ordenados. No cuentan los
-- marcos con nombre (el cliente pone el marco en el global de su nombre), lo enganchado con hooksecurefunc ni lo
-- que guarda el cargador de las pruebas (__addons, __ran).
function Game:WrittenGlobals()
  local frames = {}
  for _, frame in ipairs(self.environment.__state.frames) do
    frames[frame] = true
  end
  local written = {}
  local function Check(key)
    local value = rawget(self.environment, key)
    local isLoaderState = type(key) == "string" and string.sub(key, 1, 2) == "__"
    local isNamedFrame = frames[value] and value.name == key
    if value ~= self.before[key] and not isLoaderState and not isNamedFrame and not self.hooked[key] then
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
