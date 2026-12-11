-- Click-casting: asignaciones del perfil → atributos de SecureActionButtonTemplate.
-- Solo se escriben atributos fuera de combate; los botones creados por una cabecera los copian de ella.
local _, ns = ...

-- levelAttributes: los atributos de current con rango por nivel (los que cada barra lleva con el suyo).
local ClickCast = { current = {}, levelAttributes = {} }
ns.ClickCast = ClickCast

-- Si el hechizo principal no está aprendido pero el alternativo sí, se usa el alternativo. Con byLevel, el rango
-- es el que toca a una unidad de nivel level (Spells:RankForLevel); sin level, el más alto.
function ClickCast.ResolveSpell(binding, level)
  local spellID = binding.spellID
  if binding.fallbackSpellID and not ns.Spells:IsKnown(spellID) and ns.Spells:IsKnown(binding.fallbackSpellID) then
    spellID = binding.fallbackSpellID
  end
  local rank = binding.rank
  if binding.byLevel then
    rank = ns.Spells:RankForLevel(spellID, level)
  end
  return (ns.Spells:CastString(spellID, rank))
end

-- Nivel de la unidad de una barra para elegir el rango, o nil: sin unidad, secreto o desconocido (UnitLevel da 0
-- si no existe y -1 si es "??").
function ClickCast.UnitLevel(unit)
  if not unit then
    return nil
  end
  local level = UnitLevel(unit)
  if ns.IsSecret(level) or type(level) ~= "number" or level <= 0 then
    return nil
  end
  return level
end

-- Las macros del módulo se guardan apuntando a [@mouseover] y cada barra las lleva con su propia unidad
-- ([@party1]), como HealBot para Forever (/target y /cast con el token de la barra, HealBot_Action.lua:5970).
-- Con [@mouseover], el clic sobre alguien fuera de alcance no lo seleccionaba; con el token de la barra,
-- /target lo selecciona esté donde esté (y el /cast que va detrás lanza sobre él: ver SpellMacro). La
-- cabecera cambia la unidad de una barra también en combate: UNIT_SNIPPET reescribe entonces sus macros en el entorno seguro.
ClickCast.ANY_UNIT = "[@mouseover]"
-- Atributo de cada barra con los nombres de sus macros del módulo, separados por comas. Las macros que escribe
-- el jugador (clic "Macro") no están: se quedan como las escribió.
ClickCast.UNIT_MACROS = "arsilus-unit-macros"
-- Cualquier "[@...]" de una macro del módulo (la unidad de un /target o un /cast).
local UNIT_PATTERN = "%[@[^%]]*%]"

-- Fragmento seguro (SecureHandlerAttributeTemplate, "_onattributechanged"): al cambiar la unidad de la barra,
-- sus macros del módulo pasan a apuntar a ella; sin unidad, vuelven a [@mouseover]. Solo usa funciones del
-- entorno restringido de Forever (gmatch, gsub). Si fallara en el juego, las macros siguen con [@mouseover].
ClickCast.UNIT_SNIPPET = string.format([[
  if name ~= "unit" then
    return
  end
  local names = self:GetAttribute("%s")
  if not names then
    return
  end
  local target = value and ("[@" .. value .. "]") or "%s"
  for attribute in gmatch(names, "[^,]+") do
    local macro = self:GetAttribute(attribute)
    if macro then
      local rewritten = gsub(macro, "%s", target)
      if rewritten ~= macro then
        self:SetAttribute(attribute, rewritten)
      end
    end
  end
]], ClickCast.UNIT_MACROS, ClickCast.ANY_UNIT, UNIT_PATTERN)

-- Lo mismo que UNIT_SNIPPET, desde el código del addon (fuera de combate): la macro apuntando a la unidad.
function ClickCast.ForUnit(macro, unit)
  local target = unit and ("[@" .. unit .. "]") or ClickCast.ANY_UNIT
  return (string.gsub(macro, UNIT_PATTERN, target))
end

-- "Seleccionar al lanzar" y "evitar el cursor azul" (técnica de HealBot, HealBot_Action.lua:5855).
-- Con "Seleccionar al lanzar", el /cast va sin unidad: lanza sobre el objetivo que el /target acaba de
-- seleccionar, como un botón de la barra de acción con un aliado seleccionado, y fuera de alcance el juego dice
-- "Fuera de alcance". Con la unidad escrita ([@party3]), Forever lanzaba el hechizo sobre ti si el compañero
-- estaba fuera de alcance (el lanzamiento automático sobre uno mismo cambia una unidad que no vale por ti).
function ClickCast.SpellMacro(castString, options)
  local lines = {}
  if options.targetOnClick then
    lines[#lines + 1] = "/target " .. ClickCast.ANY_UNIT
    lines[#lines + 1] = "/cast " .. castString
  else
    lines[#lines + 1] = "/cast " .. ClickCast.ANY_UNIT .. " " .. castString
  end
  if options.avoidBlueCursor then
    lines[#lines + 1] = "/stopspelltarget"
  end
  return table.concat(lines, "\n")
end

-- Opciones de clic del perfil activo (vacías si aún no hay perfil).
local function ActiveClickOptions()
  local profile = ns.Profiles and ns.Profiles.active
  return profile and profile.clicks or {}
end

-- Cierra una lista de atributos: si lleva macros del módulo (unitMacros, sus nombres), añade el atributo con
-- su lista para UNIT_SNIPPET.
local function WithUnitMacros(attributes, unitMacros)
  if #unitMacros > 0 then
    attributes[#attributes + 1] = { name = ClickCast.UNIT_MACROS, value = table.concat(unitMacros, ",") }
  end
  return attributes
end

-- Lista ordenada { name, value }: prefijos en orden canónico y botones 1..5.
-- Sin asignación propia, el clic izquierdo selecciona y el derecho abre el menú de unidad.
-- options (perfil.clicks) es opcional: sin opciones activas los hechizos usan el tipo "spell".
function ClickCast.BuildAttributes(bindings, resolveSpell, options)
  options = options or {}
  local useMacro = options.targetOnClick or options.avoidBlueCursor
  local attributes, unitMacros = {}, {}
  local function Add(name, value)
    local attribute = { name = name, value = value }
    attributes[#attributes + 1] = attribute
    return attribute
  end
  local function AddUnitMacro(name, value)
    unitMacros[#unitMacros + 1] = name
    return Add(name, value)
  end
  for _, prefix in ipairs(ns.BINDING_PREFIXES) do
    for _, button in ipairs(ns.MOUSE_BUTTONS) do
      local binding = bindings[prefix .. button]
      if binding then
        if binding.kind == "spell" then
          -- Con rango por nivel, la lista lleva el más alto (lo que copia la cabecera a una barra nueva) y el
          -- atributo, su asignación: cada barra lo escribe con el rango de su unidad (LevelValue).
          local castString, attribute = resolveSpell(binding), nil
          if castString and useMacro then
            Add(prefix .. "type" .. button, "macro")
            attribute = AddUnitMacro(prefix .. "macrotext" .. button, ClickCast.SpellMacro(castString, options))
          elseif castString then
            Add(prefix .. "type" .. button, "spell")
            attribute = Add(prefix .. "spell" .. button, castString)
          end
          if attribute and binding.byLevel then
            attribute.byLevel = binding
            attribute.macroOptions = useMacro and options or nil
          end
        elseif binding.kind == "macro" then
          Add(prefix .. "type" .. button, "macro")
          Add(prefix .. "macrotext" .. button, binding.text)
        elseif binding.kind == "target" then
          Add(prefix .. "type" .. button, "target")
        elseif binding.kind == "menu" then
          Add(prefix .. "type" .. button, "togglemenu")
        elseif binding.kind == "buff" or binding.kind == "buffGroup" then
          -- Macro vacía: MissingBuffs la rellena en cada barra, fuera de combate, con el buff que falta
          -- (buffGroup: su versión de grupo, como el Don de lo Salvaje en vez de la Marca).
          Add(prefix .. "type" .. button, "macro")
          AddUnitMacro(prefix .. "macrotext" .. button, "")
        end
      elseif prefix == "" and button == "1" then
        Add("type1", "target")
      elseif prefix == "" and button == "2" then
        Add("type2", "togglemenu")
      end
    end
  end
  return WithUnitMacros(attributes, unitMacros)
end

-- Huella de una lista de atributos: un botón que ya tiene la misma lista no se reescribe (cada cambio
-- del libro de hechizos vuelve a aplicar los clics a todas las barras). Un clic con rango por nivel lleva su marca:
-- el mismo valor sin ella es otra lista (la barra tenía escrito el rango de su unidad y debe volver al más alto).
function ClickCast.Signature(attributes)
  local parts = {}
  for position, attribute in ipairs(attributes) do
    parts[position] = attribute.name .. "\1" .. tostring(attribute.value) .. (attribute.byLevel and "\1level" or "")
  end
  return table.concat(parts, "\0")
end

-- Nombres de las macros del módulo de una lista de atributos, como conjunto (nombre → true).
local function UnitMacroSet(attributes)
  local set = {}
  for _, attribute in ipairs(attributes) do
    if attribute.name == ClickCast.UNIT_MACROS then
      for name in string.gmatch(attribute.value, "[^,]+") do
        set[name] = true
      end
    end
  end
  return set
end

-- Valor de un atributo con rango por nivel en la barra de unit: el hechizo con el rango de su nivel o, si es una
-- macro, la macro con ese rango apuntando a la unidad.
local function LevelValue(attribute, unit)
  local castString = ClickCast.ResolveSpell(attribute.byLevel, ClickCast.UnitLevel(unit))
  local value = attribute.value
  if castString then
    value = attribute.macroOptions and ClickCast.SpellMacro(castString, attribute.macroOptions) or castString
  end
  if attribute.macroOptions then
    value = ClickCast.ForUnit(value, unit)
  end
  return value
end

-- Atributos de una lista con rango por nivel.
local function LevelAttributes(attributes)
  local list = {}
  for _, attribute in ipairs(attributes) do
    if attribute.byLevel then
      list[#list + 1] = attribute
    end
  end
  return list
end

-- signature (opcional): la huella de attributes, para no volver a escribirlos si no cambian. Sin ella
-- (override de clics) el botón se reescribirá en el próximo Apply. Las macros del módulo se escriben ya con
-- la unidad de la barra, y los clics con rango por nivel, con el de su nivel (healsilusRankValues recuerda lo
-- escrito: WriteRanks solo cambia lo que difiera).
function ClickCast.ApplyToButton(button, attributes, signature)
  for _, name in ipairs(button.healsilusAttributeNames or {}) do
    button:SetAttribute(name, nil)
  end
  local unitMacros, unit = UnitMacroSet(attributes), button:GetAttribute("unit")
  local names, rankValues = {}, {}
  for _, attribute in ipairs(attributes) do
    local value = attribute.value
    if attribute.byLevel then
      value = LevelValue(attribute, unit)
      rankValues[attribute.name] = value
    elseif unitMacros[attribute.name] then
      value = ClickCast.ForUnit(value, unit)
    end
    button:SetAttribute(attribute.name, value)
    names[#names + 1] = attribute.name
  end
  button.healsilusAttributeNames = names
  button.healsilusRankValues = rankValues
  button.healsilusAttributeSignature = signature
  -- La macro de "Poner el buff que falta" ha vuelto a su valor de la lista: se reescribirá.
  button.healsilusBuffMacro = nil
end

-- Cada SetAttribute en una cabecera segura la reordena y reasigna sus botones: solo se escribe lo que cambia.
local function SetHeaderAttribute(header, name, value)
  if header:GetAttribute(name) ~= value then
    header:SetAttribute(name, value)
  end
end

-- La cabecera guarda la lista para su initialConfigFunction (ver Frames/Headers.lua).
function ClickCast.StoreOnHeader(header, attributes)
  local previous = header:GetAttribute("hs-attr-count") or 0
  for position, attribute in ipairs(attributes) do
    SetHeaderAttribute(header, "hs-attr-name-" .. position, attribute.name)
    SetHeaderAttribute(header, "hs-attr-value-" .. position, attribute.value)
  end
  for position = #attributes + 1, previous do
    SetHeaderAttribute(header, "hs-attr-name-" .. position, nil)
    SetHeaderAttribute(header, "hs-attr-value-" .. position, nil)
  end
  SetHeaderAttribute(header, "hs-attr-count", #attributes)
end

function ClickCast:Apply(profile)
  if InCombatLockdown() then
    error("ClickCast:Apply called in combat")
  end
  local attributes = ClickCast.BuildAttributes(profile.bindings, ClickCast.ResolveSpell, profile.clicks)
  local signature = ClickCast.Signature(attributes)
  self.current, self.currentSignature = attributes, signature
  self.levelAttributes = LevelAttributes(attributes)
  for button in pairs(ns.UnitButton.buttons) do
    if button.healsilusAttributeSignature ~= signature then
      ClickCast.ApplyToButton(button, attributes, signature)
    else
      -- Los mismos clics, pero el rango de una barra puede cambiar con el libro (un rango recién aprendido).
      self:WriteRanks(button)
    end
    button.healsilusOverride = nil
    button.healsilusOverrideGroup = nil
  end
  for _, header in ipairs(ns.Headers.list) do
    ClickCast.StoreOnHeader(header, attributes)
  end
  self.buffAttributes, self.buffGroupAttributes = {}, {}
  for key, binding in pairs(profile.bindings) do
    local list = (binding.kind == "buff" and self.buffAttributes)
      or (binding.kind == "buffGroup" and self.buffGroupAttributes) or nil
    if list then
      local prefix, button = string.match(key, "^(.-)(%d)$")
      list[#list + 1] = prefix .. "macrotext" .. button
    end
  end
  ns.Events:Fire("CLICKS_APPLIED")
end

-- Macro de un clic de buff: lanza spell con las opciones de clic del perfil (selecciona y evita el cursor azul
-- como los demás clics). Sin hechizo, vacía: el clic no hace nada.
function ClickCast.BuffMacro(spell, options)
  if not spell then
    return ""
  end
  return ClickCast.SpellMacro(spell, options)
end

-- Escribe en una barra la macro de sus clics "Poner el buff que falta" (spell) y la de sus clics "Poner la
-- versión de grupo" (groupSpell; sin él, la misma que la normal). Solo fuera de combate.
function ClickCast:SetBuffSpells(button, spell, groupSpell)
  if InCombatLockdown() then
    return false
  end
  -- Mientras el override de clics manda en esta barra, sus clics no se tocan.
  if button.healsilusOverride then
    return true
  end
  local options = ActiveClickOptions()
  local macro = ClickCast.BuffMacro(spell, options)
  local groupMacro = ClickCast.BuffMacro(groupSpell or spell, options)
  -- Se pide en cada repaso de buffs de cada barra: si las macros ya son esas, no se reescriben (si la barra
  -- cambia de unidad, UNIT_SNIPPET ya las ha puesto al día).
  local wanted = macro .. "\0" .. groupMacro
  if button.healsilusBuffMacro == wanted then
    return true
  end
  local unit = button:GetAttribute("unit")
  for _, name in ipairs(self.buffAttributes or {}) do
    button:SetAttribute(name, ClickCast.ForUnit(macro, unit))
  end
  for _, name in ipairs(self.buffGroupAttributes or {}) do
    button:SetAttribute(name, ClickCast.ForUnit(groupMacro, unit))
  end
  button.healsilusBuffMacro = wanted
  -- Con una macro escrita, sus atributos ya no son los de la lista: el próximo Apply los reescribe.
  if macro ~= "" or groupMacro ~= "" then
    button.healsilusAttributeSignature = nil
  end
  return true
end

-- Override de clics (Auras/DispelOverride.lua: quitar un debuff o poner el buff que falta): con
-- castString, todos los clics de la barra lanzan ese hechizo, salvo los clics "Poner la versión de
-- grupo", que lanzan groupCastString si llega (override de buff: la Marca con todos los clics y el Don
-- con esos). Con nil, la barra recupera sus clics normales. Solo fuera de combate.
function ClickCast:SetDispelOverride(button, castString, groupCastString)
  if InCombatLockdown() then
    return false
  end
  if castString then
    local profile = ns.Profiles.active
    local options = ActiveClickOptions()
    local bindings = profile and profile.bindings or {}
    local useMacro = options.targetOnClick or options.avoidBlueCursor
    local attributes, unitMacros = {}, {}
    for _, prefix in ipairs(ns.BINDING_PREFIXES) do
      for _, mouseButton in ipairs(ns.MOUSE_BUTTONS) do
        local binding = bindings[prefix .. mouseButton]
        local cast = castString
        if groupCastString and binding and binding.kind == "buffGroup" then
          cast = groupCastString
        end
        if useMacro then
          local macroName = prefix .. "macrotext" .. mouseButton
          attributes[#attributes + 1] = { name = prefix .. "type" .. mouseButton, value = "macro" }
          attributes[#attributes + 1] = { name = macroName, value = ClickCast.SpellMacro(cast, options) }
          unitMacros[#unitMacros + 1] = macroName
        else
          attributes[#attributes + 1] = { name = prefix .. "type" .. mouseButton, value = "spell" }
          attributes[#attributes + 1] = { name = prefix .. "spell" .. mouseButton, value = cast }
        end
      end
    end
    ClickCast.ApplyToButton(button, WithUnitMacros(attributes, unitMacros))
    button.healsilusOverride = castString
    button.healsilusOverrideGroup = groupCastString
    return true
  end
  if button.healsilusOverride then
    ClickCast.ApplyToButton(button, self.current, self.currentSignature)
    button.healsilusOverride = nil
    button.healsilusOverrideGroup = nil
    if button.healsilus then
      ns.MissingBuffs:Render(button)
    end
  end
  return true
end

-- Un botón recién creado por la cabecera ya copió los atributos en el entorno seguro:
-- solo hay que recordar sus nombres para poder limpiarlos en el próximo Apply. Sus clics con rango por nivel
-- llevan el más alto hasta que WriteRanks les pone el de su unidad (UnitButton lo pide al darle unidad).
function ClickCast:AdoptButton(button)
  local names = {}
  for position, attribute in ipairs(self.current) do
    names[position] = attribute.name
  end
  button.healsilusAttributeNames = names
  button.healsilusAttributeSignature = self.currentSignature
  button.healsilusRankValues = nil
end

-- Pone en los clics con rango por nivel de una barra el rango que toca a su unidad ahora; solo escribe lo que
-- cambia. Fuera de combate y sin override de clics (manda en todos; al acabar, ApplyToButton los pone).
function ClickCast:WriteRanks(button)
  if InCombatLockdown() then
    return false
  end
  if button.healsilusOverride then
    return true
  end
  local unit = button:GetAttribute("unit")
  local written = button.healsilusRankValues or {}
  for _, attribute in ipairs(self.levelAttributes) do
    local value = LevelValue(attribute, unit)
    if written[attribute.name] ~= value then
      button:SetAttribute(attribute.name, value)
      written[attribute.name] = value
    end
  end
  button.healsilusRankValues = written
  return true
end

-- La barra tiene otra unidad (o su unidad otra persona): su rango por nivel se pone al día, en combate al salir.
-- En combate el fragmento seguro solo cambia la unidad de sus macros: el entorno restringido no tiene UnitLevel.
function ClickCast:UpdateRanks(button)
  if #self.levelAttributes == 0 then
    return
  end
  ns.CombatQueue:Run("clickcast:ranks:" .. tostring(button), function()
    ClickCast:WriteRanks(button)
  end)
end

-- Alguien ha subido de nivel: se repasan todas las barras (solo se escribe la que cambie).
function ClickCast:UpdateAllRanks()
  if #self.levelAttributes == 0 then
    return
  end
  ns.CombatQueue:Run("clickcast:ranks", function()
    for button in pairs(ns.UnitButton.buttons) do
      ClickCast:WriteRanks(button)
    end
  end)
end

function ClickCast:Refresh()
  ns.CombatQueue:Run("clickcast", function()
    if ns.Profiles.active then
      ClickCast:Apply(ns.Profiles.active)
    end
  end)
end

ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "bindings" or section == "clicks" then
    ClickCast:Refresh()
  end
end)

ns.Events:Register("SPELLBOOK_UPDATED", function()
  ClickCast:Refresh()
end)

ns.Events:RegisterGameEvent("UNIT_LEVEL", function()
  ClickCast:UpdateAllRanks()
end)
