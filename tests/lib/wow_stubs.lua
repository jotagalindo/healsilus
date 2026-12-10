-- Entorno falso de WoW para las pruebas: solo lo que usa la lógica del addon.
-- Los secretos falsos lanzan error si se operan, comparan o indexan, como en el cliente real.
local Stubs = {}

local SecretMeta = {}
local function Forbidden()
  error("secret value misuse", 2)
end
for _, event in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__concat",
  "__len", "__lt", "__le", "__eq", "__call", "__index", "__newindex" }) do
  SecretMeta[event] = Forbidden
end

function Stubs.MakeSecret()
  return setmetatable({}, SecretMeta)
end

function Stubs.IsSecret(value)
  return type(value) == "table" and getmetatable(value) == SecretMeta
end

-- Transparencia que deja SetAlphaFromBoolean, que en Forever tienen los marcos y las regiones (texturas, textos):
-- SimpleFrameAPIDocumentation.lua y SimpleRegionAPIDocumentation.lua, (value, alphaIfTrue, alphaIfFalse). Con un
-- booleano legible, alphaIfTrue o alphaIfFalse (1 y 0 si no se dan: la documentación pone 255 y 0, el máximo y el
-- mínimo). Con uno secreto, la transparencia también pasa a ser secreta (SecretArgumentsAddAspect Alpha).
function Stubs.AlphaFromBoolean(value, alphaIfTrue, alphaIfFalse)
  if Stubs.IsSecret(value) then
    return Stubs.MakeSecret()
  end
  if value then
    return alphaIfTrue == nil and 1 or alphaIfTrue
  end
  return alphaIfFalse == nil and 0 or alphaIfFalse
end

-- API de curvas de Forever (C_CurveUtil, Enum.LuaCurveType y UnitHealthPercent) en un entorno: cada curva creada
-- recuerda su tipo y sus puntos. Devuelve la lista de curvas creadas. options.healthPercent: lo que devuelve
-- UnitHealthPercent (1 si no se da); options.withColor: además CreateColor, que da el color como { r, g, b, a }.
function Stubs.InstallCurveApi(environment, options)
  options = options or {}
  local created = {}
  local function Factory()
    local curve = { points = {} }
    function curve:SetType(kind)
      self.kind = kind
    end
    function curve:AddPoint(position, value)
      self.points[#self.points + 1] = { position, value }
    end
    created[#created + 1] = curve
    return curve
  end
  environment.C_CurveUtil = { CreateCurve = Factory, CreateColorCurve = Factory }
  environment.Enum.LuaCurveType = { Linear = 0, Step = 1 }
  local healthPercent = options.healthPercent or 1
  environment.UnitHealthPercent = function()
    return healthPercent
  end
  if options.withColor then
    environment.CreateColor = function(red, green, blue, alpha)
      return { r = red, g = green, b = blue, a = alpha }
    end
  end
  return created
end

-- Ficheros de fuente de Forever y qué letras traen, en un cliente que no es ruso (la tabla de LibSharedMedia-3.0 de
-- DBM-Core instalado y las familias de Blizzard_Fonts_Shared de la rama forever, cuyo miembro "russian" usa las
-- _CYR y ARIALN). Rutas en minúsculas: el cliente no distingue mayúsculas en las rutas.
Stubs.FONT_ALPHABETS = {
  ["fonts\\frizqt__.ttf"] = { latin = true },
  ["fonts\\frizqt___cyr.ttf"] = { latin = true, cyrillic = true },
  ["fonts\\arialn.ttf"] = { latin = true, cyrillic = true },
  ["fonts\\morpheus.ttf"] = { latin = true },
  ["fonts\\morpheus_cyr.ttf"] = { latin = true, cyrillic = true },
  ["fonts\\skurri.ttf"] = { latin = true },
  ["fonts\\skurri_cyr.ttf"] = { latin = true, cyrillic = true },
}

-- Alfabeto de un carácter UTF-8 por su primer byte: ASCII y Latin-1 (U+0000-U+00FF, primer byte hasta 0xC3) son
-- "latin"; U+0400-U+04FF (primer byte 0xD0-0xD3), "cyrillic"; lo demás, "other".
local function Alphabet(firstByte)
  if firstByte <= 0xC3 then
    return "latin"
  end
  if firstByte >= 0xD0 and firstByte <= 0xD3 then
    return "cyrillic"
  end
  return "other"
end

-- ¿Se ven todas las letras de text con el fichero de fuente fontPath? Falso si el fichero no existe en Forever.
function Stubs.FontShows(fontPath, text)
  local alphabets = type(fontPath) == "string" and Stubs.FONT_ALPHABETS[string.lower(fontPath)]
  if not alphabets or type(text) ~= "string" then
    return false
  end
  for character in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
    if not alphabets[Alphabet(string.byte(character))] then
      return false
    end
  end
  return true
end

-- Objeto permisivo: cualquier método existe y devuelve otro objeto permisivo.
local MockMeta = {}
MockMeta.__index = function(mock, key)
  local method = function()
    return Stubs.NewMock()
  end
  rawset(mock, key, method)
  return method
end
MockMeta.__call = function()
  return Stubs.NewMock()
end

-- Gestor de estilos de mentira para las pestañas de la curación: el estilo dado es el aplicado y el editado
-- (Styles:Editing, como cuando se edita el perfil activo).
function Stubs.EditingStyles(style)
  return {
    active = style, activeName = "Healsilus",
    Editing = function(self)
      return self.active, self.activeName
    end,
  }
end

function Stubs.NewMock()
  return setmetatable({}, MockMeta)
end

-- Funciones de texto y de números del entorno restringido de Forever (RESTRICTED_FUNCTIONS_SCOPE de
-- Blizzard_RestrictedAddOnEnvironment/RestrictedEnvironment.lua). Un fragmento seguro que use otra cosa falla aquí
-- como en el juego.
local RESTRICTED_FUNCTIONS = {
  math = math, string = string, select = select, tonumber = tonumber, tostring = tostring,
  format = string.format, gmatch = string.gmatch, gsub = string.gsub, strbyte = string.byte, strchar = string.char,
  strfind = string.find, strlower = string.lower,
  strlen = function(text)
    return #text
  end, strmatch = string.match, strrep = string.rep,
  strrev = string.reverse, strsub = string.sub, strupper = string.upper,
}

-- Ejecuta un fragmento seguro (código restringido en texto) sobre frame, como SecureHandler_Self_Execute de Forever:
-- self es un asa del marco que, como HANDLE en RestrictedFrames.lua, no lee atributos que empiezan por "_" y falla
-- al escribirlos; signature nombra los argumentos que siguen a self ("name,value").
function Stubs.RunRestricted(frame, body, signature, ...)
  local handle = {}
  function handle:GetAttribute(name)
    if type(name) ~= "string" or string.match(name, "^_") then
      return nil
    end
    return frame:GetAttribute(name)
  end
  function handle:SetAttribute(name, value)
    if type(name) ~= "string" or string.match(name, "^_") then
      error("Invalid attribute name", 2)
    end
    frame:SetAttribute(name, value)
  end
  local scope = {}
  for key, entry in pairs(RESTRICTED_FUNCTIONS) do
    scope[key] = entry
  end
  local chunk = assert(loadstring("local self, " .. signature .. " = ...\n" .. body, "restricted snippet"))
  setfenv(chunk, scope)
  return chunk(handle, ...)
end

local FrameFallback = {
  __index = function()
    return function()
      return nil
    end
  end,
}

local function NewFrame(state, frameType, name, parent)
  local frame = {
    frameType = frameType, name = name, parent = parent, events = {}, scripts = {},
    attributes = {}, shown = true, alpha = 1,
  }
  function frame:RegisterEvent(event)
    self.events[event] = true
  end
  function frame:RegisterUnitEvent(event, ...)
    self.events[event] = { ... }
  end
  function frame:UnregisterEvent(event)
    self.events[event] = nil
  end
  function frame:UnregisterAllEvents()
    self.events = {}
  end
  function frame:SetScript(kind, handler)
    self.scripts[kind] = handler
  end
  function frame:GetScript(kind)
    return self.scripts[kind]
  end
  function frame:HookScript(kind, handler)
    local previous = self.scripts[kind]
    self.scripts[kind] = function(...)
      if previous then
        previous(...)
      end
      handler(...)
    end
  end
  function frame:SetAttribute(key, value)
    self.attributes[key] = value
  end
  function frame:GetAttribute(key)
    return self.attributes[key]
  end
  -- Textos: como FontString:SetFont del cliente, da falso si el fichero de fuente no existe en Forever.
  function frame:SetFont(fontPath, size, flags)
    self.font = { fontPath, size, flags }
    return type(fontPath) == "string" and Stubs.FONT_ALPHABETS[string.lower(fontPath)] ~= nil
  end
  function frame:SetText(text)
    self.text = text
  end
  function frame:GetText()
    return self.text
  end
  function frame:Show()
    self.shown = true
  end
  function frame:Hide()
    self.shown = false
  end
  function frame:SetShown(shown)
    self.shown = shown and true or false
  end
  function frame:IsShown()
    return self.shown
  end
  function frame:SetAlpha(alpha)
    self.alpha = alpha
  end
  function frame:GetAlpha()
    return self.alpha
  end
  function frame:SetAlphaFromBoolean(value, alphaIfTrue, alphaIfFalse)
    self.alpha = Stubs.AlphaFromBoolean(value, alphaIfTrue, alphaIfFalse)
  end
  function frame:GetName()
    return self.name
  end
  -- Texturas y textos del marco: marcos de mentira que aceptan cualquier método.
  function frame:CreateTexture()
    return NewFrame(state, "Texture", nil, self)
  end
  function frame:CreateFontString()
    return NewFrame(state, "FontString", nil, self)
  end
  state.frames[#state.frames + 1] = frame
  if name then
    state.environment[name] = frame
  end
  return setmetatable(frame, FrameFallback)
end

local STANDARD_GLOBALS = {
  "assert", "error", "ipairs", "next", "pairs", "pcall", "select", "tonumber", "tostring", "type",
  "unpack", "xpcall", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal",
  "string", "table", "math",
}

-- options: locale, classToken, spells ({[id] = {name=, icon=, level=}}: level, el nivel al que se aprende),
-- spellbook ({ {spellID=, name=, subName=} }), unitLevels ({[unidad] = nivel}), permissive
function Stubs.NewEnvironment(options)
  options = options or {}
  local environment = {}
  local state = {
    inCombat = false, locale = options.locale or "enUS", playerName = "Arsilus", realm = "Bah",
    classToken = options.classToken or "DRUID", specGroup = 1, specGroupCount = 1, talents = {},
    spells = options.spells or {},
    spellbook = options.spellbook or {}, unitLevels = options.unitLevels or {}, printed = {}, frames = {}, timers = {},
    environment = environment,
  }
  for _, name in ipairs(STANDARD_GLOBALS) do
    environment[name] = _G[name]
  end
  environment._G = environment
  environment.print = function(...)
    local parts = {}
    for position = 1, select("#", ...) do
      parts[position] = tostring((select(position, ...)))
    end
    state.printed[#state.printed + 1] = table.concat(parts, " ")
  end
  environment.wipe = function(target)
    for key in pairs(target) do
      target[key] = nil
    end
    return target
  end
  environment.tinsert = table.insert
  environment.tremove = table.remove
  environment.strtrim = function(text)
    return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
  end
  environment.GetLocale = function()
    return state.locale
  end
  environment.InCombatLockdown = function()
    return state.inCombat
  end
  environment.UnitName = function(unit)
    if unit == "player" then
      return state.playerName
    end
    return nil
  end
  environment.GetRealmName = function()
    return state.realm
  end
  environment.GetNormalizedRealmName = function()
    return state.realm
  end
  -- Como en el juego: 0 para una unidad que no existe.
  environment.UnitLevel = function(unit)
    return state.unitLevels[unit] or 0
  end
  environment.UnitClass = function(unit)
    if unit == "player" then
      return "Druid", state.classToken, 11
    end
    return nil
  end
  environment.issecretvalue = Stubs.IsSecret
  environment.CreateFrame = function(frameType, name, parent)
    return NewFrame(state, frameType, name, parent)
  end
  environment.UIParent = NewFrame(state, "Frame", "UIParent")
  -- Lo que el núcleo toca al cargarse (diálogos, ventanas que cierra Esc, comandos y textos de botones).
  environment.StaticPopupDialogs = {}
  environment.UISpecialFrames = {}
  environment.SlashCmdList = {}
  environment.YES = "Yes"
  environment.NO = "No"
  -- El minimapa (su ancho coloca el botón de Arsilus) y la página de Opciones → AddOns: lo que el arranque del
  -- núcleo usa al entrar al mundo. settingsCategories recoge cada página registrada.
  state.settingsCategories = {}
  environment.Minimap = NewFrame(state, "Frame", "Minimap", environment.UIParent)
  function environment.Minimap:GetWidth()
    return 140
  end
  environment.Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
      return { panel = panel, name = name }
    end,
    RegisterAddOnCategory = function(category)
      state.settingsCategories[#state.settingsCategories + 1] = category
    end,
  }
  environment.C_Timer = {
    After = function(delay, callback)
      state.timers[#state.timers + 1] = { delay = delay, callback = callback }
    end,
  }
  environment.C_Spell = {
    GetSpellInfo = function(spellID)
      local spell = state.spells[spellID]
      if not spell then
        return nil
      end
      return { name = spell.name, spellID = spellID, iconID = spell.icon or 136041 }
    end,
    -- Un hechizo sin nivel en state.spells da 0, como uno que el cliente no conoce.
    GetSpellLevelLearned = function(spellID)
      local spell = state.spells[spellID]
      return spell and spell.level or 0
    end,
  }
  environment.Enum = {
    SpellBookSpellBank = { Player = 0, Pet = 1 },
    SpellBookItemType = { Spell = 1, FutureSpell = 2, Flyout = 4 },
  }
  environment.C_SpellBook = {
    GetNumSpellBookSkillLines = function()
      return 1
    end,
    GetSpellBookSkillLineInfo = function()
      return { name = "General", itemIndexOffset = 0, numSpellBookItems = #state.spellbook }
    end,
    GetSpellBookItemInfo = function(slot)
      local entry = state.spellbook[slot]
      if not entry then
        return nil
      end
      return {
        spellID = entry.spellID, name = entry.name, subName = entry.subName or "",
        itemType = entry.itemType or 1, isPassive = entry.isPassive or false, iconID = 136041,
      }
    end,
  }
  -- Talentos como en Forever: state.talents[grupo] = { { name = "Feral", spent = 31 }, ... }, una rama por grupo de
  -- nodos del árbol (configuración 1000 + grupo, árbol 2000 + grupo, grupo de nodos 10 × grupo + rama). Un grupo sin
  -- talentos no tiene configuración. GetNumSpecGroups da state.specGroupCount.
  local function Branches(group)
    return state.talents[group] or {}
  end
  environment.C_SpecializationInfo = {
    GetActiveSpecGroup = function()
      return state.specGroup
    end,
    GetCombatConfigIDForSpecGroup = function(group)
      return state.talents[group] and 1000 + group or nil
    end,
  }
  environment.GetNumSpecGroups = function()
    return state.specGroupCount
  end
  environment.C_Traits = {
    GetConfigInfo = function(configID)
      return { ID = configID, treeIDs = { configID + 1000 } }
    end,
    GetGroupDisplayInfoByTreeID = function(treeID)
      local group, displays = treeID - 2000, {}
      for position, branch in ipairs(Branches(group)) do
        displays[position] = { groupID = 10 * group + position, displayName = branch.name }
      end
      return displays
    end,
    GetGroupCurrencyInfo = function(configID, groupIDs)
      local group, infos = configID - 1000, {}
      for position, groupID in ipairs(groupIDs) do
        local branch = Branches(group)[groupID - 10 * group]
        infos[position] = { traitNodeGroupID = groupID, currencyInfos = { { spent = branch and branch.spent or 0 } } }
      end
      return infos
    end,
  }
  environment.__state = state
  -- Como el cliente: un evento apuntado con RegisterUnitEvent solo llega para esas unidades (primer argumento).
  local function Wants(registration, unit)
    if registration == true then
      return true
    end
    for _, wanted in ipairs(registration) do
      if wanted == unit then
        return true
      end
    end
    return false
  end
  environment.__fireEvent = function(event, ...)
    for _, frame in ipairs(state.frames) do
      local registration = frame.events[event]
      if registration and frame.scripts.OnEvent and Wants(registration, (...)) then
        frame.scripts.OnEvent(frame, event, ...)
      end
    end
  end
  environment.__runTimers = function()
    local timers = state.timers
    state.timers = {}
    for _, timer in ipairs(timers) do
      timer.callback()
    end
  end
  if options.permissive then
    setmetatable(environment, {
      __index = function()
        return Stubs.NewMock()
      end,
    })
  end
  return environment
end

return Stubs
