-- Lo que la curación añade a piezas del núcleo sin tocarlas (Arsilus.Extend): controles que editan su apartado
-- y el estilo activo y el menú de hechizos (Widgets), el mapa de colores de dispel (Media) y exportar e importar
-- estilos (Serializer). Los otros módulos siguen viendo las piezas del núcleo tal cual.
local _, ns = ...
local Core = ns.Core

-- Estilos exportados como texto: el prefijo de Healsilus se mantiene, así los ya compartidos se siguen pudiendo
-- importar.
local STYLE_PREFIX = "HSS1:"

ns.Widgets = ns.Extend(Core.Widgets, {})
ns.Media = ns.Extend(Core.Media, {})
ns.Serializer = ns.Extend(Core.Serializer, {})
local Widgets = ns.Widgets

function Widgets.SectionGetter(section, key)
  return function()
    return ns.Profiles.active[section][key]
  end
end

function Widgets.SectionSetter(section, key, afterChange)
  return function(value)
    ns.Profiles.active[section][key] = value
    if afterChange then
      afterChange(value)
    end
    ns.Config:Changed(section)
  end
end

-- Controles que editan el estilo activo: StyleGetter("text", "name", "size") lee style.text.name.size.
local function StyleTable(path, depth)
  local current = ns.Styles.active
  for position = 1, depth do
    current = current[path[position]]
  end
  return current
end

function Widgets.StyleGetter(...)
  local path = { ... }
  return function()
    return StyleTable(path, #path - 1)[path[#path]]
  end
end

-- Avisa con la parte del estilo que cambia (path[1]: "bar", "text", "layout", "auras"…): así cada
-- pieza rehace solo lo suyo (las auras, por ejemplo, solo con "auras").
function Widgets.StyleSetter(...)
  local path = { ... }
  return function(value)
    StyleTable(path, #path - 1)[path[#path]] = value
    ns.Config:Changed("style", path[1])
  end
end

function Widgets.OpenSpellMenu(owner, onPick)
  Widgets.OpenMenu(owner, function(root)
    if root.SetScrollMode then
      root:SetScrollMode(400)
    end
    for _, entry in ipairs(ns.Spells:KnownList()) do
      root:CreateButton(entry.name, function()
        onPick(entry)
      end)
    end
  end)
end

-- Mapa { Magic = color, ... } para AddDispelTypeTexture de los contenedores de auras.
-- Usa los colores del perfil (pestaña Debuffs); un tipo que falte toma su color de serie.
function ns.Media.DispelColorMap(colors)
  local defaults = ns.Database.DefaultDispelColors()
  local map = {}
  for _, dispelType in ipairs(ns.Database.DISPEL_TYPES) do
    local color = (colors and colors[dispelType]) or defaults[dispelType]
    map[dispelType] = CreateColor(color.r, color.g, color.b, 1)
  end
  return map
end

function ns.Serializer.ExportStyle(style)
  return Core.Serializer.Encode(STYLE_PREFIX, style)
end

-- Devuelve el estilo normalizado, o nil y un motivo legible.
function ns.Serializer.ImportStyle(text)
  local style, failure = Core.Serializer.Decode(text, STYLE_PREFIX)
  if failure == "wrong kind" then
    return nil, "not an Arsilus style"
  end
  if style == nil then
    return nil, failure
  end
  -- Estilos exportados por versiones anteriores: se pasan al formato actual antes de validar.
  ns.StyleData.UpgradeAuras(style)
  local valid, field = ns.StyleData.ValidateStyle(style)
  if not valid then
    return nil, "invalid field: " .. field
  end
  return ns.StyleData.NormalizeStyle(style, {})
end
