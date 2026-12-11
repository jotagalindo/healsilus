-- Marcos falsos para las pruebas del módulo de bolsas y las de punta a punta: recuerdan puntos, tamaño, texto, textura,
-- visibilidad, padre, ID, scripts y eventos. Show y Hide lanzan OnShow y OnHide como en el juego, y
-- SetText de una caja de texto lanza OnTextChanged; las cabeceras de grupo seguras nacen ocultas y crean sus botones
-- como las de Blizzard. Cualquier otro método (nombre en PascalCase) existe y no hace nada; un campo que nadie ha
-- puesto vale nil.
local Stubs = require("wow_stubs")

local FakeFrames = {}

local Methods = {}

-- Cabeceras de grupo seguras, como en Blizzard_RestrictedAddOnEnvironment de Forever: nacen ocultas
-- (SecureGroupHeaders.xml, hidden="true") y, al mostrarse o al cambiar un atributo estando a la vista, crean los
-- botones que les faltan (configureChildren de SecureGroupHeaders.lua).
local GROUP_HEADER_TEMPLATES = { SecureGroupHeaderTemplate = true, SecureGroupPetHeaderTemplate = true }

local function IsVisible(frame)
  while frame do
    if not frame.shown then
      return false
    end
    frame = frame.parent
  end
  return true
end

-- Las cuentas de configureChildren con una lista de unidades vacía (en los mundos de las pruebas no hay grupo): los
-- botones que se crean solo dependen de startingIndex (negativo para crearlos de antemano), unitsPerColumn y
-- maxColumns. Los botones nuevos se guardan en childN sin volver a actualizar la cabecera, como el cliente; su
-- initialConfigFunction (código restringido) no se ejecuta.
local function UpdateGroupHeader(header)
  local unitCount = 0
  local startingIndex = header:GetAttribute("startingIndex") or 1
  local displayed = unitCount - (startingIndex - 1)
  local unitsPerColumn = header:GetAttribute("unitsPerColumn")
  local columns = 1
  if unitsPerColumn and displayed > unitsPerColumn then
    columns = math.min(math.ceil(displayed / unitsPerColumn), header:GetAttribute("maxColumns") or 1)
  else
    unitsPerColumn = displayed
  end
  local loopFinish = math.min((startingIndex - 1) + unitsPerColumn * columns, unitCount)
  local needed = math.max(1, loopFinish - (startingIndex - 1))
  for position = 1, needed do
    local key = "child" .. position
    if not header:GetAttribute(key) then
      local name = header.name and (header.name .. "UnitButton" .. position)
      local button = FakeFrames.New(header.state, header:GetAttribute("templateType") or "Button", name, header,
        header:GetAttribute("template"))
      -- Como SetupUnitButtonConfiguration: los atributos de _initialAttributeNames pasan de la cabecera al botón.
      local copied = header:GetAttribute("_initialAttributeNames")
      if type(copied) == "string" then
        for attribute in string.gmatch(copied, "[^,]+") do
          button:SetAttribute(attribute, header:GetAttribute("_initialAttribute-" .. attribute))
        end
      end
      header[position] = button
      header.attributes[key] = button
    end
  end
end

function Methods:SetPoint(point, relativeTo, relativePoint, x, y)
  self.points[#self.points + 1] = { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y }
end

function Methods:ClearAllPoints()
  self.points = {}
end

-- No quita los puntos que ya tuviera: el código llama antes a ClearAllPoints, como el de Blizzard.
function Methods:SetAllPoints(target)
  self.points[#self.points + 1] = { point = "ALL", relativeTo = target }
end

function Methods:GetPoint(index)
  local point = self.points[index or 1]
  if not point then
    return nil
  end
  return point.point, point.relativeTo, point.relativePoint, point.x, point.y
end

function Methods:SetSize(width, height)
  self.width, self.height = width, height
end

function Methods:SetWidth(width)
  self.width = width
end

function Methods:SetHeight(height)
  self.height = height
end

function Methods:GetWidth()
  return self.width
end

function Methods:GetHeight()
  return self.height
end

-- Centro horizontal en pantalla (center, que pone la prueba; nil si no está colocado) y escala efectiva (1 si no
-- se dice otra).
function Methods:GetCenter()
  return self.center
end

function Methods:GetEffectiveScale()
  return self.effectiveScale or 1
end

function Methods:RunScript(kind, ...)
  local handler = self.scripts[kind]
  if handler then
    return handler(self, ...)
  end
end

function Methods:Show()
  if not self.shown then
    self.shown = true
    self:RunScript("OnShow")
    if GROUP_HEADER_TEMPLATES[self.template] and IsVisible(self) then
      UpdateGroupHeader(self)
    end
  end
end

function Methods:Hide()
  if self.shown then
    self.shown = false
    self:RunScript("OnHide")
  end
end

function Methods:SetShown(shown)
  if shown then
    self:Show()
  else
    self:Hide()
  end
end

function Methods:IsShown()
  return self.shown
end

-- Como el cliente: a la vista si él y todos sus padres se ven.
function Methods:IsVisible()
  return IsVisible(self)
end

function Methods:SetAlpha(alpha)
  self.alpha = alpha
end

function Methods:GetAlpha()
  return self.alpha
end

function Methods:SetAlphaFromBoolean(value, alphaIfTrue, alphaIfFalse)
  self.alpha = Stubs.AlphaFromBoolean(value, alphaIfTrue, alphaIfFalse)
end

function Methods:SetID(id)
  self.id = id
end

function Methods:GetID()
  return self.id
end

function Methods:SetParent(parent)
  self.parent = parent
end

function Methods:GetParent()
  return self.parent
end

function Methods:GetName()
  return self.name
end

function Methods:SetScript(kind, handler)
  self.scripts[kind] = handler
end

function Methods:GetScript(kind)
  return self.scripts[kind]
end

function Methods:HookScript(kind, handler)
  local previous = self.scripts[kind]
  self.scripts[kind] = function(...)
    if previous then
      previous(...)
    end
    handler(...)
  end
end

function Methods:RegisterEvent(event)
  self.events[event] = true
end

function Methods:UnregisterEvent(event)
  self.events[event] = nil
end

-- Como en wow_stubs: el evento solo llega para esas unidades.
function Methods:RegisterUnitEvent(event, ...)
  self.events[event] = { ... }
end

function Methods:UnregisterAllEvents()
  self.events = {}
end

function Methods:SetText(text)
  self.text = text
  if self.kind == "EditBox" then
    self:RunScript("OnTextChanged", true)
  end
end

function Methods:GetText()
  return self.text
end

-- Como FontString:SetFont del cliente: da falso si el fichero de fuente no existe en Forever (Stubs.FONT_ALPHABETS).
function Methods:SetFont(fontPath, size, flags)
  self.font = { fontPath, size, flags }
  return type(fontPath) == "string" and Stubs.FONT_ALPHABETS[string.lower(fontPath)] ~= nil
end

function Methods:SetTexture(texture)
  self.texture = texture
end

-- Recuerda también si toma el tamaño de la textura (atlasSize, TextureKitConstants.UseAtlasSize).
function Methods:SetAtlas(atlas, useAtlasSize)
  self.atlas, self.atlasSize = atlas, useAtlasSize
end

function Methods:SetBlendMode(mode)
  self.blendMode = mode
end

-- Grupos de animación: solo si están en marcha.
function Methods:Play()
  self.playing = true
end

function Methods:Stop()
  self.playing = false
end

function Methods:IsPlaying()
  return self.playing == true
end

function Methods:SetDesaturated(desaturated)
  self.desaturated = desaturated
end

-- Un marco con SecureHandlerAttributeTemplate ejecuta su fragmento "_onattributechanged" con cada atributo que no
-- empieza por "_" (SecureHandler_AttributeOnAttributeChanged de Forever), en el entorno restringido.
local function RunsAttributeSnippet(frame, name)
  return type(frame.template) == "string" and string.find(frame.template, "SecureHandlerAttributeTemplate", 1, true)
    and not string.match(name, "^_")
end

function Methods:SetAttribute(name, value)
  self.attributes = self.attributes or {}
  self.attributes[name] = value
  if GROUP_HEADER_TEMPLATES[self.template] and name ~= "_ignore" and not self.attributes._ignore and IsVisible(self) then
    UpdateGroupHeader(self)
  end
  local snippet = self.attributes._onattributechanged
  if snippet and RunsAttributeSnippet(self, name) then
    Stubs.RunRestricted(self, snippet, "name,value", name, value)
  end
end

function Methods:GetAttribute(name)
  return self.attributes and self.attributes[name]
end

function Methods:GetFrameLevel()
  return self.frameLevel
end

function Methods:SetFrameLevel(level)
  self.frameLevel = level
end

function Methods:SetBackdropBorderColor(red, green, blue)
  self.borderColor = { red, green, blue }
end

-- Fondo (BackdropTemplate), color sólido, recorte y color de texto: lo que pinta el estilo general.
function Methods:SetBackdrop(backdrop)
  self.backdrop = backdrop
end

function Methods:SetBackdropColor(red, green, blue, alpha)
  self.backdropColor = { red, green, blue, alpha }
end

function Methods:SetColorTexture(red, green, blue, alpha)
  self.colorTexture = { red, green, blue, alpha }
end

function Methods:SetTexCoord(...)
  self.texCoord = { ... }
end

function Methods:SetTextColor(red, green, blue, alpha)
  self.textColor = { red, green, blue, alpha }
end

function Methods:SetVertexColor(red, green, blue, alpha)
  self.vertexColor = { red, green, blue, alpha }
end

function Methods:SetChecked(checked)
  self.checked = checked
end

function Methods:GetChecked()
  return self.checked
end

-- interpolation: la de una barra de estado (Enum.StatusBarInterpolation), que se guarda tal cual (nil: al momento).
function Methods:SetValue(value, interpolation)
  self.value = value
  self.interpolation = interpolation
  self:RunScript("OnValueChanged", value)
end

function Methods:GetValue()
  return self.value
end

function Methods:GetStringWidth()
  return 50
end

-- Líneas y alto del texto como en el cliente (GetNumLines, GetStringHeight): una línea de FakeFrames.LINE_HEIGHT si no
-- tiene ancho (SetWidth) o no se parte, y si no, tantas como pida su largo con el ancho de letra de su plantilla
-- (FakeFrames.CharacterWidth; las "Small", más estrechas). Las cuentas se acercan a lo medido en el juego (Friz Quadrata: unos 6,6 px por letra a 12 px y 5,2 a 10).
FakeFrames.LINE_HEIGHT = 12
function FakeFrames.CharacterWidth(template)
  if type(template) == "string" and string.find(template, "Small", 1, true) then
    return 5.2
  end
  return 6.6
end

function FakeFrames.TextWidth(fontString)
  local text = fontString.text
  if type(text) ~= "string" then
    return 0
  end
  local letters = 0
  for _ in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
    letters = letters + 1
  end
  return letters * FakeFrames.CharacterWidth(fontString.fontTemplate)
end

function Methods:SetWordWrap(wrap)
  self.wordWrap = wrap
end

function Methods:GetNumLines()
  if type(self.text) ~= "string" or self.text == "" then
    return 0
  end
  if not self.width or self.width <= 0 or self.wordWrap == false then
    return 1
  end
  return math.max(1, math.ceil(FakeFrames.TextWidth(self) / self.width))
end

function Methods:GetStringHeight()
  return self:GetNumLines() * FakeFrames.LINE_HEIGHT
end

-- Barra de estado: como en el cliente, siempre tiene una textura de relleno que se puede teñir.
function Methods:GetStatusBarTexture()
  if not self.statusBarTexture then
    self.statusBarTexture = FakeFrames.New(self.state, "Texture", nil, self)
  end
  return self.statusBarTexture
end

function Methods:SetStatusBarTexture(texture)
  self:GetStatusBarTexture():SetTexture(texture)
end

-- Mínimo y máximo de la barra (pueden ser secretos: solo se guardan).
function Methods:SetMinMaxValues(minimum, maximum)
  self.range = { minimum, maximum }
end

-- Tinte de una textura y color liso de una textura, como { r, g, b, a }.
function Methods:SetVertexColor(red, green, blue, alpha)
  self.vertexColor = { red, green, blue, alpha }
end

function Methods:SetColorTexture(red, green, blue, alpha)
  self.colorTexture = { red, green, blue, alpha }
end

-- Recuerda su capa y subcapa (drawLayer), como GetDrawLayer del cliente.
function Methods:CreateTexture(_, layer, _, sublevel)
  local texture = FakeFrames.New(self.state, "Texture", nil, self)
  texture.drawLayer = { layer, sublevel }
  return texture
end

-- Máscara (kind "MaskTexture"); las texturas recuerdan las que se les añaden (masks), en orden.
function Methods:CreateMaskTexture()
  return FakeFrames.New(self.state, "MaskTexture", nil, self)
end

function Methods:AddMaskTexture(mask)
  self.masks = self.masks or {}
  self.masks[#self.masks + 1] = mask
end

-- Recuerda su plantilla de fuente (fontTemplate), como el objeto de fuente que hereda en el cliente.
function Methods:CreateFontString(_, _, template)
  local fontString = FakeFrames.New(self.state, "FontString", nil, self)
  fontString.fontTemplate = template
  return fontString
end

-- Clic de ratón: OnClick y después PostClick, como el cliente.
function Methods:Click(mouseButton)
  self:RunScript("OnClick", mouseButton)
  self:RunScript("PostClick", mouseButton)
end

-- Enfriamiento con valores secretos (CooldownFrame_Set no los acepta; el marco sí).
function Methods:SetCooldown(start, duration)
  self.cooldown = { start, duration }
end

local function DoNothing()
  return nil
end

local Meta = {
  __index = function(_, key)
    local method = Methods[key]
    if method then
      return method
    end
    if type(key) == "string" and string.match(key, "^%u") then
      return DoNothing
    end
    return nil
  end,
}

-- state: el de wow_stubs (para que __fireEvent llegue a los marcos y los nombres sean globales).
function FakeFrames.New(state, kind, name, parent, template)
  local object = {
    state = state, kind = kind, name = name, parent = parent, template = template,
    shown = not GROUP_HEADER_TEMPLATES[template], alpha = 1, id = 0, width = 0, height = 0, frameLevel = 1,
    points = {}, scripts = {}, events = {},
  }
  setmetatable(object, Meta)
  if template and string.find(template, "ItemButton", 1, true) then
    object.shown = false
    object.icon = FakeFrames.New(state, "Texture", nil, object)
    object.Count = FakeFrames.New(state, "FontString", nil, object)
    object.Cooldown = FakeFrames.New(state, "Cooldown", nil, object)
    object.IconBorder = FakeFrames.New(state, "Texture", nil, object)
    -- Como en ContainerFrame.xml de Forever: 37 x 38, anclada arriba del botón.
    object.IconQuestTexture = FakeFrames.New(state, "Texture", nil, object)
    object.IconQuestTexture:SetSize(37, 38)
    object.IconQuestTexture:SetPoint("TOP", object, "TOP", 0, 0)
    object.EmptyBagIcon = FakeFrames.New(state, "Texture", nil, object)
    -- Brillo de objeto nuevo y su destello, con sus animaciones (newitemglowAnim lo hace parpadear y flashAnim
    -- enciende el destello una vez), como en ContainerFrame.xml de Forever.
    object.NewItemTexture = FakeFrames.New(state, "Texture", nil, object)
    object.flash = FakeFrames.New(state, "Texture", nil, object)
    object.newitemglowAnim = FakeFrames.New(state, "AnimationGroup", nil, object)
    object.flashAnim = FakeFrames.New(state, "AnimationGroup", nil, object)
    object.BattlepayItemTexture = FakeFrames.New(state, "Texture", nil, object)
    -- La moneda de lo que se vende (atlas bags-junkcoin), escondida de serie, como JunkIcon en ContainerFrame.xml.
    object.JunkIcon = FakeFrames.New(state, "Texture", nil, object)
    object.JunkIcon:Hide()
    object.IconOverlay = FakeFrames.New(state, "Texture", nil, object)
    object.Stock = FakeFrames.New(state, "FontString", nil, object)
    -- Como ItemButtonMixin en Forever (Blizzard_ItemButton/Shared/ItemButtonTemplate.lua): el SetAlpha de la
    -- plantilla tapa el del marco y solo cambia estas cinco partes; el marco entero sigue igual.
    object.SetAlpha = function(self, alpha)
      for _, key in ipairs({ "icon", "IconBorder", "IconOverlay", "Stock", "Count" }) do
        self[key]:SetAlpha(alpha)
      end
    end
  end
  -- Como ContainerFrameItemButtonMixin en Forever (Mainline/ContainerFrame.lua): OnEnter llama a su OnUpdate, que
  -- también es su UpdateTooltip (GameTooltip lo llama cada poco mientras el botón es su dueño). El objeto deja de ser
  -- nuevo para el cliente (la bolsa es el ID del padre), su brillo se apaga y, sin mercader ni hechizo esperando
  -- objetivo, el cursor vuelve al de serie (ResetCursor), igual que al quitar el ratón (OnLeave).
  if template == "ContainerFrameItemButtonTemplate" then
    local function ResetUnlessTargeting()
      local environment = state and state.environment
      if environment and environment.ResetCursor and not (environment.SpellIsTargeting
        and environment.SpellIsTargeting()) then
        environment.ResetCursor()
      end
    end
    local function TemplateUpdate(self)
      local newItems = state and state.environment.C_NewItems
      if newItems then
        newItems.RemoveNewItem(self:GetParent():GetID(), self:GetID())
      end
      self.NewItemTexture:Hide()
      self.BattlepayItemTexture:Hide()
      self.flashAnim:Stop()
      self.newitemglowAnim:Stop()
      ResetUnlessTargeting()
    end
    object.UpdateTooltip = TemplateUpdate
    object.scripts.OnEnter = TemplateUpdate
    object.scripts.OnLeave = function()
      ResetUnlessTargeting()
    end
  end
  if state then
    state.frames[#state.frames + 1] = object
    if name then
      state.environment[name] = object
    end
  end
  return object
end

return FakeFrames
