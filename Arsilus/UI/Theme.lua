-- Estilo general de las ventanas de Arsilus (opciones, bolsas, banco, texto de importar y barra de mover): el plano
-- de serie y el vanilla. Cada pieza de Widgets dice qué papel tiene (ventana, botón, casilla...) con Theme:Skin y
-- queda apuntada; cada estilo sabe pintar cada papel. Cambiar de estilo (Theme:Set) rellena la paleta y vuelve a
-- pintar todo lo apuntado al momento, sin /reload. Los marcos de curación y las placas tienen sus propios estilos y
-- no pasan por aquí.
-- Las texturas de cada estilo se crean la primera vez que hacen falta (Theme.Piece) y después solo se esconden o se
-- enseñan: un segundo cambio de estilo no crea nada.
local _, ns = ...

local Theme = {
  themes = {}, order = {}, registry = {}, activeKey = "flat", applying = nil,
  -- La paleta del estilo activo: la misma tabla que Widgets.THEME, que se rellena con los colores de cada estilo.
  colors = {},
}
ns.Theme = Theme

Theme.DEFAULT = "flat"

-- definition: { label, colors = { clave = { r, g, b, a } }, skins = { papel = { apply = f(marco, opciones),
-- paint = f(marco, opciones) } } }. apply pone la piel (texturas, fondo, borde) y paint el estado (ratón encima,
-- elegido, pulsado). Un estilo con la misma clave que otro se rechaza.
function Theme.Register(key, definition)
  if Theme.themes[key] then
    error("Arsilus: theme " .. tostring(key) .. " registered twice")
  end
  definition.key = key
  Theme.themes[key] = definition
  Theme.order[#Theme.order + 1] = key
  if key == Theme.activeKey then
    Theme.FillColors(key)
  end
end

-- Dónde se guarda la clave: ArsilusDB.global.core.theme, de toda la cuenta. Sin ArsilusDB (no se pudo cargar:
-- /ars diag lo dice) vale la de serie y lo que se cambie dura solo esta sesión.
local unsavedSettings = nil
local function Settings()
  local db = ns.Database and ns.Database.db
  if db then
    return db.global.core
  end
  if not unsavedSettings then
    unsavedSettings = { theme = Theme.DEFAULT }
  end
  return unsavedSettings
end

function Theme:Active()
  return self.themes[self.activeKey]
end

-- Copia los colores del estilo en la paleta compartida, sin cambiar de tabla: quien la guardó (Widgets.THEME, las
-- bolsas) lee siempre los del activo.
function Theme.FillColors(key)
  local colors = Theme.colors
  for name in pairs(colors) do
    colors[name] = nil
  end
  for name, color in pairs(Theme.themes[key].colors) do
    colors[name] = color
  end
end

-- Los campos del estilo en cada marco (arsilusSkins, arsilusRole, arsilusSkinOptions) se leen con rawget: son de este
-- fichero y nunca métodos, aunque el marco (o el de las pruebas) responda a cualquier clave.
local function Field(frame, name)
  return rawget(frame, name)
end

-- Pieza propia del estilo que se está aplicando (textura o marco): la crea create(marco) la primera vez y la enseña.
-- Las de los demás estilos las esconde Theme:Skin antes de aplicar.
function Theme.Piece(frame, name, create)
  local key = Theme.applying or Theme.activeKey
  local skins = Field(frame, "arsilusSkins")
  if not skins then
    skins = {}
    frame.arsilusSkins = skins
  end
  local pieces = skins[key]
  if not pieces then
    pieces = {}
    skins[key] = pieces
  end
  local piece = pieces[name]
  if not piece then
    piece = create(frame)
    pieces[name] = piece
  end
  piece:Show()
  return piece
end

-- La pieza name del estilo activo si ya existe (nil si no): para pintar el estado sin crear nada.
function Theme.Existing(frame, name)
  local skins = Field(frame, "arsilusSkins")
  local pieces = skins and skins[Theme.activeKey]
  return pieces and pieces[name]
end

local function HideOtherThemes(frame, activeKey)
  local skins = Field(frame, "arsilusSkins")
  if not skins then
    return
  end
  for key, pieces in pairs(skins) do
    if key ~= activeKey then
      for _, piece in pairs(pieces) do
        piece:Hide()
      end
    end
  end
end

-- Pone la piel del estilo activo y pinta su estado. Un papel que el estilo no conoce, o una piel que falla, se anota en
-- /ars diag y el marco se queda como estaba.
local function Apply(frame)
  local theme = Theme:Active()
  local role = Field(frame, "arsilusRole")
  HideOtherThemes(frame, theme.key)
  local skin = theme.skins[role]
  if not skin then
    ns.RecordError("Theme:" .. tostring(role), "theme " .. theme.key .. " has no skin for this role")
    return
  end
  Theme.applying = theme.key
  ns.Protect("Theme:" .. role, skin.apply, frame, Field(frame, "arsilusSkinOptions"))
  Theme.applying = nil
  Theme:Paint(frame)
end

-- Da a frame el papel role con sus opciones (cada papel dice las suyas) y le pone la piel del estilo activo. Un marco
-- se apunta una sola vez: llamarlo otra vez cambia su papel o sus opciones y lo vuelve a pintar.
function Theme:Skin(frame, role, options)
  if not Field(frame, "arsilusRole") then
    self.registry[#self.registry + 1] = frame
  end
  frame.arsilusRole = role
  frame.arsilusSkinOptions = options or Field(frame, "arsilusSkinOptions") or {}
  Apply(frame)
  return frame
end

-- Vuelve a pintar el estado de un marco apuntado (al entrar o salir el ratón, al elegirse, al cambiar de variante).
-- Se repite sin parar: cada fallo distinto se anota una vez.
function Theme:Paint(frame)
  local role = Field(frame, "arsilusRole")
  local skin = role and self:Active().skins[role]
  if skin and skin.paint then
    ns.ProtectOnce("Theme:paint:" .. role, skin.paint, frame, Field(frame, "arsilusSkinOptions"))
  end
end

-- Pasa al estilo key: paleta y piel de todo lo apuntado.
function Theme:Activate(key)
  self.activeKey = key
  Theme.FillColors(key)
  for _, frame in ipairs(self.registry) do
    Apply(frame)
  end
end

function Theme:Key()
  return self.activeKey
end

-- Elige el estilo key para toda la cuenta y lo aplica al momento. Devuelve false con una clave que no existe.
function Theme:Set(key)
  if not self.themes[key] then
    return false
  end
  Settings().theme = key
  if key ~= self.activeKey then
    self:Activate(key)
    ns.Events:FireProtected("THEME_CHANGED", key)
  end
  return true
end

-- Las opciones con que se apuntó un marco (nil si no se apuntó): Widgets.Tint añade el color a las de un texto.
function Theme.SkinOptions(frame)
  return Field(frame, "arsilusSkinOptions")
end

-- Al cargar ArsilusDB: el estilo guardado (Database ya corrigió una clave que no existe).
function Theme:Load()
  local key = Settings().theme
  if not self.themes[key] then
    key = Theme.DEFAULT
  end
  if key ~= self.activeKey then
    self:Activate(key)
  end
end

-- Opciones para el desplegable de la pestaña Apariencia, en el orden en que se registraron.
function Theme.Options()
  local options = {}
  for _, key in ipairs(Theme.order) do
    options[#options + 1] = { value = key, label = Theme.themes[key].label }
  end
  return options
end
