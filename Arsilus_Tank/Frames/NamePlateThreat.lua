-- Textos de Arsilus en la barra de vida de las placas de nombre (fuera, a la derecha está el recuadro
-- del nivel y a la izquierda la calavera o el icono de élite). De serie:
--   en el centro de la barra, el % de vida, en todas las placas y siempre;
-- y en las de los enemigos, solo en combate:
--   dentro, pegado a la derecha, tu % de amenaza con ese mob (100 % = lo tienes tú), con un color que
--   avisa de lo cerca que estás de quitárselo al tanque;
--   debajo de la barra, "» Nombre" de a quién pega el mob, en grupo y según a quién se elija nombrar
--   (plates.target: al tanque, a los demás y a ti; de serie, solo a los demás).
-- Cada texto se puede ocultar, llevar a uno de los nueve puntos de la barra o fuera de ella (encima,
-- debajo, a la izquierda, a la derecha o justo encima del recuadro del nivel), desplazar, agrandar y
-- poner sobre un fondo oscuro (perfil → plates, pestaña Aggro).
-- El % de amenaza puede llegar secreto en combate: el número lo escribe el cliente sin leerlo (ver
-- WriteSecretPercent) y el color sale del estado de amenaza (ver SecretPercentColor). A quién pega sale
-- de la amenaza de cada uno del grupo con el mob (ver AttackedMember); si llega secreta, el aviso no sale.
local _, ns = ...

-- layoutVersion sube con cada cambio de posición o tamaño: una placa reciclada con otra versión se recoloca.
-- combatReads: lo mejor que se supo de tu % en cada placa de enemigo del combate en curso o del último,
-- por número de placa (serial, uno nuevo cada vez que una placa pasa a otra unidad); sobrevive a que se
-- quite la placa, como al morir el mob.
-- Para /ars diag, del combate en curso o del último: joined, las placas de enemigo que aparecieron con el
-- combate ya empezado (por serial); recovered, cuántas placas tuvo que recoger o soltar el repaso porque no
-- llegó su aviso; unplaced, las placas en las que tu % se escribió pero no tenía sitio en pantalla.
local NamePlateThreat = {
  indicators = {}, elapsed = 0, layoutVersion = 1, combatReads = {}, serial = 0, joined = {}, recovered = 0,
  unplaced = {},
}
ns.NamePlateThreat = NamePlateThreat

-- Cada cuánto se repasan las placas en combate (además de los eventos de amenaza y de objetivo).
NamePlateThreat.UPDATE_SECONDS = 0.3
-- Margen de cada texto pegado a un lado respecto al borde de la barra y respecto al texto de al lado.
NamePlateThreat.GAP = 4
-- Textos con ancho limitado dentro de la barra: solo el nombre de a quién pega el mob, que puede ser
-- largo y nunca es secreto (si lo es, no sale). Los % no se limitan: llegan secretos en combate y el
-- cliente no sabe medir un texto secreto, así que con un límite lo aplastaba a casi nada (en el juego,
-- 2026-11-30, tu % salía como una marquita en el borde de la barra).
NamePlateThreat.LIMITED = { target = true }
-- Hueco a cada lado del centro que se deja al texto del centro, por punto de tamaño de su letra
-- ("100%" mide unas 2,6 veces el tamaño). Se calcula así para no anclarse a ese texto, que es secreto.
NamePlateThreat.CENTER_HALF_WIDTH = 1.3
-- Texto de cada clave de plates en el indicador de una placa.
NamePlateThreat.TEXT_FIELDS = { health = "healthText", threat = "percentText", target = "targetText" }
-- Posiciones fuera de la barra: punto del texto, punto de la barra, separación (x, y) y alineación.
NamePlateThreat.OUTSIDE = {
  ABOVE = { "BOTTOM", "TOP", 0, 2, "CENTER" },
  BELOW = { "TOP", "BOTTOM", 0, -2, "CENTER" },
  OUTSIDE_LEFT = { "RIGHT", "LEFT", -4, 0, "RIGHT" },
  OUTSIDE_RIGHT = { "LEFT", "RIGHT", 4, 0, "LEFT" },
  -- Justo encima del recuadro del nivel (fuera, a la derecha de la barra): se ancla a ese recuadro, con
  -- 6 px de aire (con 2 se pisaba con su borde en el juego, 2026-11-30).
  ABOVE_LEVEL = { "BOTTOM", "TOP", 0, 6, "CENTER", onLevel = true },
}
-- Si no se encuentra el recuadro del nivel, encima de donde suele estar: a esta distancia del borde
-- derecho de la barra (se puede afinar con el desplazamiento).
NamePlateThreat.LEVEL_FALLBACK_X = 14
-- Hasta qué profundidad se buscan, dentro de la placa de Blizzard, el texto del nivel y su recuadro.
NamePlateThreat.LEVEL_SEARCH_DEPTH = 4
-- Fondo opcional detrás de cada texto (perfil → plates.<texto>.background): negro semitransparente con
-- un margen de BACKGROUND_PADDING px. Detrás de un % el ancho sale de su tamaño de letra (cabe "100%"):
-- un texto secreto no se puede medir, así que ese fondo no se ancla a sus bordes. Detrás del nombre
-- (legible; si es secreto no sale) el fondo se ajusta al texto.
NamePlateThreat.BACKGROUND_COLOR = { 0, 0, 0, 0.6 }
NamePlateThreat.BACKGROUND_PADDING = 2
NamePlateThreat.PERCENT_WIDTH = 2.8
NamePlateThreat.FITTED_BACKGROUNDS = { target = true }
-- Delante del nombre de a quién pega el mob.
NamePlateThreat.TARGET_PREFIX = "» "
-- Color del % por tramos: desde "at" hasta el siguiente tramo. Van sobre la barra roja con contorno
-- negro: por debajo de 50 gris claro, y el rojo de "lo tienes tú" es claro para que se distinga.
NamePlateThreat.STEPS = {
  { at = 0, color = { 0.85, 0.85, 0.85, 0.85 } },
  { at = 50, color = { 1, 0.88, 0.2, 1 } },
  { at = 80, color = { 1, 0.55, 0.1, 1 } },
  { at = 100, color = { 1, 0.45, 0.45, 1 } },
}

-- Ajustes de las placas del perfil activo; nil sin perfil aún, con el apartado del tanque sin preparar en esta
-- sesión (su vista da false; el error está en /ars diag) o con el tanque apagado en este personaje: así todo lo
-- que se pinta se esconde (Update, UpdateHealth, SyncBackgrounds), nada se recoloca (Layout) y no se repasan las
-- placas (Tick).
local function Settings()
  local profile = ns.Profiles.active
  if not profile or not ns.IsEnabled() then
    return nil
  end
  return profile.plates
end

-- Color de un % legible según los tramos.
function NamePlateThreat.StepColor(percent)
  local chosen = NamePlateThreat.STEPS[1].color
  for _, step in ipairs(NamePlateThreat.STEPS) do
    if percent >= step.at then
      chosen = step.color
    end
  end
  return chosen
end

-- Con el % secreto no se puede usar su tramo: el cliente no deja que un addon evalúe una curva con un
-- secreto (ColorCurve:Evaluate solo lo admite en código de Blizzard, comprobado en el juego). El color
-- sale entonces del estado de amenaza (2.º valor de UnitDetailedThreatSituation): 0 = por debajo del
-- tanque, 1 = a punto de quitárselo, 2 y 3 = lo tienes tú.
NamePlateThreat.STATUS_COLORS = {
  [0] = NamePlateThreat.STEPS[1].color,
  [1] = NamePlateThreat.STEPS[3].color,
  [2] = NamePlateThreat.STEPS[4].color,
  [3] = NamePlateThreat.STEPS[4].color,
}
-- Si tampoco el estado se puede leer: blanco (no se sabe nada).
NamePlateThreat.UNKNOWN_COLOR = { 1, 1, 1, 1 }
-- Cómo llegó tu % en una placa, de menos a más: sin repasar en combate (la placa estaba pero nunca se
-- leyó tu %), fuera de su lista, secreto o legible. Para /ars diag cuenta lo mejor que se vio en cada
-- placa durante el combate.
NamePlateThreat.READ_RANK = { unread = 0, none = 1, secret = 2, readable = 3 }

-- Color de "lo tienes tú" secreto, elegido por el cliente. Se devuelve siempre en la misma tabla (se usa
-- al momento para pintar el texto): en combate se pide cada 0,3 s por placa.
function NamePlateThreat.EvaluateTankingColor(module, isTanking)
  if not module.tankingColors then
    local yes, no = NamePlateThreat.STATUS_COLORS[3], NamePlateThreat.STATUS_COLORS[0]
    module.tankingColors = {
      yes = CreateColor(yes[1], yes[2], yes[3], yes[4]),
      no = CreateColor(no[1], no[2], no[3], no[4]),
    }
  end
  local color = C_CurveUtil.EvaluateColorFromBoolean(isTanking, module.tankingColors.yes, module.tankingColors.no)
  local result = module.secretColor
  if not result then
    result = {}
    module.secretColor = result
  end
  result[1], result[2], result[3], result[4] = color:GetRGBA()
  return result
end

-- Color de un % secreto: por el estado si es legible; si no, por "lo tienes tú" (isTanking), que si
-- también es secreto lo elige el cliente con C_CurveUtil.EvaluateColorFromBoolean. Si eso falla, se
-- anota una vez en /ars diag y desde entonces el número sale en blanco.
function NamePlateThreat:SecretPercentColor(isTanking, status)
  if not ns.IsSecret(status) and NamePlateThreat.STATUS_COLORS[status] then
    return NamePlateThreat.STATUS_COLORS[status]
  end
  if not ns.IsSecret(isTanking) then
    if isTanking == nil then
      return NamePlateThreat.UNKNOWN_COLOR
    end
    return isTanking and NamePlateThreat.STATUS_COLORS[3] or NamePlateThreat.STATUS_COLORS[0]
  end
  if self.tankingColorFailed or not (C_CurveUtil and C_CurveUtil.EvaluateColorFromBoolean and CreateColor) then
    return NamePlateThreat.UNKNOWN_COLOR
  end
  local ok, result = ns.Protect("NamePlateThreat:Color", NamePlateThreat.EvaluateTankingColor, self, isTanking)
  if not ok then
    self.tankingColorFailed = true
    return NamePlateThreat.UNKNOWN_COLOR
  end
  return result
end

-- Barra de vida de la placa de Blizzard; si cambia su estructura, la propia placa.
local function HealthBarOf(plate)
  local unitFrame = plate.UnitFrame
  if not unitFrame then
    return plate
  end
  local container = unitFrame.HealthBarsContainer
  return (container and container.healthBar) or unitFrame.healthBar or unitFrame
end

-- Columna (LEFT, CENTER o RIGHT) y fila (TOP, "" o BOTTOM) de uno de los nueve puntos de anclaje.
function NamePlateThreat.ColumnOf(point)
  if string.find(point, "LEFT", 1, true) then
    return "LEFT"
  end
  if string.find(point, "RIGHT", 1, true) then
    return "RIGHT"
  end
  return "CENTER"
end

function NamePlateThreat.RowOf(point)
  if string.find(point, "TOP", 1, true) then
    return "TOP"
  end
  if string.find(point, "BOTTOM", 1, true) then
    return "BOTTOM"
  end
  return ""
end
local ColumnOf, RowOf = NamePlateThreat.ColumnOf, NamePlateThreat.RowOf
local OUTSIDE = NamePlateThreat.OUTSIDE

-- Punto de una fila y una columna: ("TOP", "LEFT") → "TOPLEFT"; ("", "CENTER") → "CENTER".
local function PointAt(row, column)
  if column == "CENTER" then
    return row == "" and "CENTER" or row
  end
  return row .. column
end

-- Hasta dónde llega un texto limitado pegado a un lado (un nombre largo se corta ahí), siempre con
-- puntos de la barra (nunca de otro texto, que puede ser secreto): si en su fila hay un texto en el
-- centro, hasta su hueco (CENTER_HALF_WIDTH); si no, hasta el centro de la barra cuando al otro lado
-- de la fila hay otro texto, o hasta el otro borde. Devuelve el punto de la barra y el hueco que se
-- deja además del margen. Los textos de fuera de la barra no cuentan.
local function SideLimit(key, settings)
  local spec = settings[key]
  local column, row = ColumnOf(spec.position), RowOf(spec.position)
  local opposite = column == "LEFT" and "RIGHT" or "LEFT"
  local otherSide, centerSize = false, nil
  for _, otherKey in ipairs(ns.Database.PLATE_TEXTS) do
    local other = settings[otherKey]
    if otherKey ~= key and other.show and not OUTSIDE[other.position] and RowOf(other.position) == row then
      local otherColumn = ColumnOf(other.position)
      if otherColumn == "CENTER" then
        centerSize = math.max(centerSize or 0, other.size)
      end
      otherSide = otherSide or otherColumn == opposite
    end
  end
  if centerSize then
    return PointAt(row, "CENTER"), math.floor(centerSize * NamePlateThreat.CENTER_HALF_WIDTH + 0.5)
  end
  if otherSide then
    return PointAt(row, "CENTER"), 0
  end
  return PointAt(row, opposite), 0
end

-- Un texto dentro de la barra, en uno de sus nueve puntos. Solo los de LIMITED pegados a un lado llevan
-- un segundo anclaje que les pone un ancho máximo.
local function PlaceInside(key, settings, texts, bar)
  local spec, text = settings[key], texts[key]
  local column, row = ColumnOf(spec.position), RowOf(spec.position)
  local inset = 0
  if column == "LEFT" then
    inset = NamePlateThreat.GAP
  elseif column == "RIGHT" then
    inset = -NamePlateThreat.GAP
  end
  text:SetPoint(spec.position, bar, spec.position, inset + spec.x, spec.y)
  text:SetJustifyH(column)
  if column ~= "CENTER" and NamePlateThreat.LIMITED[key] then
    local barPoint, reserve = SideLimit(key, settings)
    local farSide = column == "LEFT" and "RIGHT" or "LEFT"
    local towardsCenter = column == "LEFT" and -1 or 1
    text:SetPoint(PointAt(row, farSide), bar, barPoint, -inset + towardsCenter * reserve, spec.y)
  end
end

-- Fondo de un texto: ajustado al texto (nombre) o del ancho de "100%" con su tamaño de letra, pegado al
-- mismo punto por el que se ancla el texto (así no depende de cuánto mide un texto secreto).
local function PlaceBackground(background, key, text, spec, textPoint)
  local padding = NamePlateThreat.BACKGROUND_PADDING
  background:ClearAllPoints()
  if NamePlateThreat.FITTED_BACKGROUNDS[key] then
    background:SetPoint("TOPLEFT", text, "TOPLEFT", -padding, padding)
    background:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", padding, -padding)
    return
  end
  local column, row = ColumnOf(textPoint), RowOf(textPoint)
  local offsetX, offsetY = 0, 0
  if column == "LEFT" then
    offsetX = -padding
  elseif column == "RIGHT" then
    offsetX = padding
  end
  if row == "TOP" then
    offsetY = padding
  elseif row == "BOTTOM" then
    offsetY = -padding
  end
  local width = math.floor(spec.size * NamePlateThreat.PERCENT_WIDTH + 0.5) + 2 * padding
  background:SetSize(width, spec.size + 2 * padding)
  background:SetPoint(textPoint, text, textPoint, offsetX, offsetY)
end

-- Coloca los textos (texts: health, threat y target → FontString) según settings (perfil → plates):
-- tamaño, posición dentro o fuera de la barra, desplazamiento y, para el nombre dentro a un lado, hasta
-- dónde llega. Se anclan a la barra, salvo "encima del nivel", que va al recuadro del nivel. extras
-- (opcional): level, ese recuadro (sin él, una posición aproximada); backgrounds, el fondo de cada
-- texto. La usa también el ejemplo de la pestaña Aggro.
function NamePlateThreat.LayoutTexts(texts, bar, settings, extras)
  local level = extras and extras.level
  local backgrounds = extras and extras.backgrounds
  for _, key in ipairs(ns.Database.PLATE_TEXTS) do
    local spec, text = settings[key], texts[key]
    text:SetFont(ns.Media.DEFAULT_FONT, spec.size, "OUTLINE")
    text:ClearAllPoints()
    text:SetWordWrap(false)
    local outside = OUTSIDE[spec.position]
    local textPoint = spec.position
    if outside then
      local relative, relativePoint, offsetX = bar, outside[2], outside[3]
      if outside.onLevel then
        if level then
          relative = level
        else
          relativePoint, offsetX = "TOPRIGHT", NamePlateThreat.LEVEL_FALLBACK_X
        end
      end
      text:SetPoint(outside[1], relative, relativePoint, offsetX + spec.x, outside[4] + spec.y)
      text:SetJustifyH(outside[5])
      textPoint = outside[1]
    else
      PlaceInside(key, settings, texts, bar)
    end
    if backgrounds and backgrounds[key] then
      PlaceBackground(backgrounds[key], key, text, spec, textPoint)
    end
  end
end

-- ¿Algún texto visible va encima del recuadro del nivel?
local function UsesLevel(settings)
  if not settings then
    return false
  end
  for _, key in ipairs(ns.Database.PLATE_TEXTS) do
    if settings[key].show and settings[key].position == "ABOVE_LEVEL" then
      return true
    end
  end
  return false
end

-- Busca, dentro de frame y sus hijos hasta depth niveles, el texto que dice levelText. Los textos
-- secretos no se comparan.
local FindLevelText

-- Las regiones y los hijos se recorren tal como los da el cliente (varios valores), sin meterlos en una tabla.
local function FindInRegions(levelText, region, ...)
  if region == nil then
    return nil
  end
  if region.GetObjectType and region:GetObjectType() == "FontString" then
    local text = region:GetText()
    if not ns.IsSecret(text) and text == levelText then
      return region
    end
  end
  return FindInRegions(levelText, ...)
end

local function FindInChildren(levelText, depth, child, ...)
  if child == nil then
    return nil
  end
  return FindLevelText(child, levelText, depth) or FindInChildren(levelText, depth, ...)
end

FindLevelText = function(frame, levelText, depth)
  if not frame.GetRegions then
    return nil
  end
  local found = FindInRegions(levelText, frame:GetRegions())
  if found or depth <= 0 or not frame.GetChildren then
    return found
  end
  return FindInChildren(levelText, depth - 1, frame:GetChildren())
end

-- ¿Es frame un recuadro pequeño (menos de la mitad de ancho que la barra)? Así no se toma por recuadro
-- del nivel la barra o la placa entera. pcall deliberado: si el cliente no da los anchos, solo quiere decir que no
-- es un recuadro pequeño (se usa el texto del nivel), no un fallo del addon que anotar.
local function IsSmallBox(frame, bar)
  local ok, width, barWidth = pcall(function()
    return frame:GetWidth(), bar:GetWidth()
  end)
  return ok and type(width) == "number" and type(barWidth) == "number" and width > 0 and width < barWidth / 2
end

-- Recuadro del nivel de la placa de Blizzard. No tiene un nombre conocido en Forever, así que se busca el
-- texto de la placa que dice el nivel de la unidad y se usa su marco (o el propio texto si su marco es
-- grande). nil si no se encuentra (nivel secreto, "??" o la placa cambia). Si el cliente rechaza la búsqueda, el
-- texto va donde suele estar el recuadro y el fallo se anota una vez (ProtectOnce: se busca en cada colocación de
-- una placa sin recuadro, también cada 0,3 s en combate): sin anotarlo, un % fuera de su sitio no tiene explicación.
function NamePlateThreat.LevelRegionOf(plate, unit, bar)
  local level = UnitLevel and UnitLevel(unit)
  if ns.IsSecret(level) or type(level) ~= "number" or level <= 0 then
    return nil
  end
  local unitFrame = plate.UnitFrame
  if not unitFrame then
    return nil
  end
  local ok, text = ns.ProtectOnce("NamePlateThreat:LevelText", FindLevelText, unitFrame, tostring(level),
    NamePlateThreat.LEVEL_SEARCH_DEPTH)
  if not ok or not text then
    return nil
  end
  local box = text.GetParent and text:GetParent()
  if box and box ~= unitFrame and box ~= bar and IsSmallBox(box, bar) then
    return box
  end
  return text
end

-- Avisos de cada placa: los recibe el marco de su indicador solo para su unidad (RegisterUnitEvent), así el
-- cliente no llama al addon con la vida o el objetivo de cada miembro de la banda.
NamePlateThreat.PLATE_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_THREAT_LIST_UPDATE", "UNIT_TARGET" }
local HEALTH_EVENTS = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true }

-- Un aviso de la unidad de una placa. Con el tanque apagado (Settings) no hace nada: sus textos ya están escondidos
-- (ApplyEnabled). La vida solo rehace el % de vida; la amenaza y el objetivo, la placa entera salvo la vida.
local function OnIndicatorEvent(frame, event, unit)
  local indicator = frame.healsilusIndicator
  if indicator.unit ~= unit or NamePlateThreat.indicators[unit] ~= indicator then
    return
  end
  local settings = Settings()
  if not settings then
    return
  end
  if HEALTH_EVENTS[event] then
    ns.ProtectOnce("NamePlateThreat:HealthEvent", NamePlateThreat.UpdateUnitHealth, NamePlateThreat, indicator, settings)
  else
    NamePlateThreat:SafeUpdate(indicator, settings, false)
  end
end

-- Un indicador por marco de placa: el cliente recicla las placas entre unidades, así que se guarda en
-- la placa y se reutiliza. Los textos se colocan en Layout.
function NamePlateThreat:Build(plate)
  local frame = CreateFrame("Frame", nil, plate)
  frame:SetAllPoints(plate)
  local base = plate.UnitFrame or plate
  if base.GetFrameLevel and base:GetFrameLevel() then
    frame:SetFrameLevel(base:GetFrameLevel() + 10)
  end
  local indicator = {
    frame = frame, plate = plate, unitFrame = plate.UnitFrame, bar = HealthBarOf(plate), backgrounds = {}, texts = {},
  }
  local defaults = ns.Database.DefaultPlates()
  local color = NamePlateThreat.BACKGROUND_COLOR
  for _, key in ipairs(ns.Database.PLATE_TEXTS) do
    -- Con fuente desde el principio: el cliente no deja escribir en un texto sin ella.
    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetFont(ns.Media.DEFAULT_FONT, defaults[key].size, "OUTLINE")
    text:Hide()
    indicator[NamePlateThreat.TEXT_FIELDS[key]] = text
    indicator.texts[key] = text
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetColorTexture(color[1], color[2], color[3], color[4])
    background:Hide()
    background.healsilusShown = false
    indicator.backgrounds[key] = background
  end
  indicator.healthText:SetTextColor(1, 1, 1, 1)
  frame.healsilusIndicator = indicator
  frame:SetScript("OnEvent", OnIndicatorEvent)
  plate.healsilusThreat = indicator
  return indicator
end

-- Coloca los textos de una placa con los ajustes del perfil activo. Sin perfil aún no hace nada (se
-- coloca al cargarse, con PROFILE_CHANGED). Si algún texto va encima del nivel y aún no se ha
-- encontrado el recuadro del nivel, lo busca. Devuelve false si el cliente lo rechaza (anotado).
function NamePlateThreat:Layout(indicator)
  local settings = Settings()
  if not settings then
    return true
  end
  if UsesLevel(settings) and not indicator.levelRegion and not indicator.levelUnplaced and indicator.unit then
    indicator.levelSearched = true
    indicator.levelRegion = NamePlateThreat.LevelRegionOf(indicator.plate, indicator.unit, indicator.bar)
  end
  local extras = { level = indicator.levelRegion, backgrounds = indicator.backgrounds }
  if not ns.Protect("NamePlateThreat:Layout", NamePlateThreat.LayoutTexts, indicator.texts, indicator.bar, settings,
    extras) then
    return false
  end
  indicator.layoutVersion = self.layoutVersion
  return true
end

-- Blizzard no deja fijo el marco interior de cada placa (plate.UnitFrame, con la barra de vida y el
-- recuadro del nivel): con cada mob que aparece se lo da sacándolo de un conjunto compartido y al quitarse
-- lo devuelve (Blizzard_NamePlates, NamePlateBaseMixin:AcquireUnitFrame). Si la placa tiene otro marco,
-- la barra y el recuadro del nivel guardados son de ese otro, escondido o en otra placa: se cogen los del
-- nuevo. Antes se guardaban una sola vez, y con mobs que se suman a una pelea (placas recicladas) tu %
-- quedaba anclado a otro marco y no se veía (en el juego, 2026-12-01). Devuelve true si cambió.
function NamePlateThreat.FollowUnitFrame(indicator)
  local unitFrame = indicator.plate.UnitFrame
  if indicator.unitFrame == unitFrame then
    return false
  end
  indicator.unitFrame = unitFrame
  indicator.bar = HealthBarOf(indicator.plate)
  indicator.levelRegion = nil
  indicator.levelSearched = nil
  indicator.levelUnplaced = nil
  return true
end

-- Recoloca los textos si Blizzard le dio a la placa otro marco interior desde la última vez. Se mira en
-- cada repaso: el aviso de placa nueva puede llegar antes de que Blizzard le dé su marco.
function NamePlateThreat:Reanchor(indicator)
  if NamePlateThreat.FollowUnitFrame(indicator) then
    self:Layout(indicator)
  end
end

-- Tras cambiar posiciones o tamaños: se recolocan las placas visibles y las recicladas lo harán al volver.
function NamePlateThreat:LayoutAll()
  self.layoutVersion = self.layoutVersion + 1
  for _, indicator in pairs(self.indicators) do
    self:Layout(indicator)
  end
end

-- Con el tanque apagado (Settings) no se monta ni se vigila ninguna placa: al encenderlo, ApplyEnabled recoge las
-- que haya a la vista.
function NamePlateThreat:OnPlateAdded(unit)
  if not Settings() then
    return
  end
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then
    return
  end
  local indicator = plate.healsilusThreat
  if not indicator then
    local ok, result = ns.Protect("NamePlateThreat:Build", self.Build, self, plate)
    if not ok then
      return
    end
    indicator = result
  end
  -- Con varios mobs el cliente recicla placas: si esta placa aún figuraba con otra unidad (su REMOVED no
  -- ha llegado), esa unidad deja de apuntar a ella. Si no, al llegar ese REMOVED se borraba la unidad de
  -- esta placa y su repaso fallaba.
  local previous = indicator.unit
  if previous ~= unit then
    if previous and self.indicators[previous] == indicator then
      self.indicators[previous] = nil
    end
    -- Otro mob en esta placa: cuenta aparte en /ars diag. Sus avisos, solo los de la unidad nueva.
    self.serial = self.serial + 1
    indicator.serial = self.serial
    indicator.lastRead = nil
    indicator.lastAttacked = nil
    for _, event in ipairs(NamePlateThreat.PLATE_EVENTS) do
      indicator.frame:RegisterUnitEvent(event, unit)
    end
  end
  indicator.unit = unit
  -- Recolocar si Blizzard le dio otro marco interior, si cambiaron los ajustes o si hay que buscar el
  -- recuadro del nivel (en otra placa de la misma unidad, o con otro nivel, puede encontrarse).
  local relayout = NamePlateThreat.FollowUnitFrame(indicator)
    or indicator.layoutVersion ~= self.layoutVersion
    or (not indicator.levelRegion and not indicator.levelUnplaced and UsesLevel(Settings()))
  if relayout and not self:Layout(indicator) then
    return
  end
  self.indicators[unit] = indicator
  self:MarkSeen(indicator, previous ~= unit)
  self:SafeUpdate(indicator, Settings(), true)
end

function NamePlateThreat:OnPlateRemoved(unit)
  local indicator = self.indicators[unit]
  if not indicator then
    return
  end
  self.indicators[unit] = nil
  -- La placa ya la usa otra unidad (llegó antes su ADDED): sus textos son de esa otra unidad.
  if indicator.unit ~= unit then
    return
  end
  indicator.frame:UnregisterAllEvents()
  indicator.percentText:Hide()
  indicator.targetText:Hide()
  indicator.healthText:Hide()
  for _, background in pairs(indicator.backgrounds) do
    background:Hide()
    background.healsilusShown = false
  end
  indicator.unit = nil
end

-- Repasa qué placas hay ahora mismo por si se perdió algún aviso de placa nueva o quitada (tras /reload
-- con placas a la vista, o una placa reciclada sin aviso): quita las que ya no son de su unidad y añade
-- las que faltan. Se hace al entrar al mundo, al empezar cada combate y en cada repaso en combate.
-- Devuelve cuántas placas tuvo que quitar o añadir.
function NamePlateThreat:Resync()
  if not (C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlateForUnit) then
    return 0
  end
  local fixed = 0
  for unit, indicator in pairs(self.indicators) do
    if C_NamePlate.GetNamePlateForUnit(unit) ~= indicator.plate then
      self:OnPlateRemoved(unit)
      fixed = fixed + 1
    end
  end
  for _, plate in pairs(C_NamePlate.GetNamePlates() or {}) do
    local unit = plate.GetUnit and plate:GetUnit()
    if type(unit) == "string" then
      local indicator = self.indicators[unit]
      if not (indicator and indicator.plate == plate) then
        self:OnPlateAdded(unit)
        fixed = fixed + 1
      end
    end
  end
  return fixed
end

-- ¿Se le puede atacar? Si llega secreto se trata como enemigo: el % ya sale solo si estás en su lista.
local function IsEnemy(unit)
  local canAttack = UnitCanAttack("player", unit)
  if ns.IsSecret(canAttack) then
    return true
  end
  return canAttack == true
end

-- ¿Estás en combate? El bloqueo de combate (InCombatLockdown) empieza justo después del aviso de entrada
-- en combate, y el primer aviso de amenaza de cada mob puede llegar antes: entonces también cuenta que
-- el cliente ya te dé en combate (UnitAffectingCombat). Si no, ese primer aviso ocultaba el %.
local function InCombat()
  if InCombatLockdown() then
    return true
  end
  local fighting = UnitAffectingCombat and UnitAffectingCombat("player")
  return not ns.IsSecret(fighting) and fighting == true
end

-- Una placa de enemigo a la vista en combate entra en la cuenta de /ars diag aunque nunca llegue a
-- repasarse (se queda como "sin repasar"). Fuera de combate no hace nada; con el tanque apagado no se llega
-- aquí (OnPlateAdded y OnCombatStarted no hacen nada), porque /ars diag daría por "sin repasar" placas que
-- no se repasan a propósito. Si el cliente falla al decir si es enemiga, también cuenta: su repaso fallará
-- igual y así se ve en /ars diag. appeared: la placa acaba de pasar a esta unidad con el combate ya
-- empezado (un mob que se suma a la pelea o vuelve a verse); en /ars diag cuenta además aparte.
function NamePlateThreat:MarkSeen(indicator, appeared)
  if self.combatReads[indicator.serial] or not indicator.unit or not InCombat() then
    return
  end
  local ok, enemy = pcall(IsEnemy, indicator.unit)
  if not ok or enemy then
    self.combatReads[indicator.serial] = "unread"
    if appeared then
      self.joined[indicator.serial] = true
    end
  end
end

-- Nombres de unidad de la banda y del grupo, montados una vez (no en cada repaso).
local RAID_UNITS, PARTY_UNITS = {}, {}
for position = 1, 40 do
  RAID_UNITS[position] = "raid" .. position
end
for position = 1, 4 do
  PARTY_UNITS[position] = "party" .. position
end

-- "nameplate3" → "nameplate3target", montado una vez por placa y no en cada repaso.
local TARGET_UNITS = setmetatable({}, {
  __index = function(targets, unit)
    local target = unit .. "target"
    targets[unit] = target
    return target
  end,
})

-- ¿Va el mob de la placa (unit) a por member? Lo dice el estado de amenaza de member con ese mob: 2 y 3 =
-- lo tiene. Si llega secreto o sin estado (no está en su lista), no.
local function IsAttacking(member, unit)
  local status = UnitThreatSituation(member, unit)
  return not ns.IsSecret(status) and type(status) == "number" and status >= 2
end

-- A quién del grupo va el mob de la placa: "player" si eres tú, su unidad ("party2", "raid7") si es otro o
-- nil si no es nadie del grupo o no se sabe. Se pregunta a la amenaza de cada uno con el mob y no al
-- objetivo del mob ("nameplate3target"): en mazmorras y bandas comparar ese objetivo contigo da siempre un
-- secreto, y su nombre también (C_Secrets, SecretWhenUnitComparisonRestricted y
-- SecretWhenUnitIdentityRestricted). En cambio la amenaza de alguien del grupo con una placa no lo es. Antes
-- se comparaba el objetivo y en mazmorra el nombre no salía nunca (en el juego, 2026-12-03).
-- last (opcional): a quién iba la vez anterior. Se mira primero: un mob cambia poco de objetivo y en una banda
-- así no se pregunta a los cuarenta en cada repaso. Solo un miembro puede tenerlo (estado 2 o 3), así que el orden no
-- cambia la respuesta, y la respuesta siempre sale de la amenaza de ahora (aunque el token sea otra persona tras un
-- cambio de banda).
function NamePlateThreat.AttackedMember(unit, last)
  if not UnitThreatSituation then
    return nil
  end
  if last and IsAttacking(last, unit) then
    return last
  end
  if last ~= "player" and IsAttacking("player", unit) then
    return "player"
  end
  local count = GetNumGroupMembers and GetNumGroupMembers() or 0
  if IsInRaid and IsInRaid() then
    -- Tú también estás entre las unidades de la banda: ya se miró arriba.
    for position = 1, math.min(count, #RAID_UNITS) do
      local member = RAID_UNITS[position]
      if member ~= last and IsAttacking(member, unit) then
        return member
      end
    end
    return nil
  end
  for position = 1, math.min(count - 1, #PARTY_UNITS) do
    local member = PARTY_UNITS[position]
    if member ~= last and IsAttacking(member, unit) then
      return member
    end
  end
  return nil
end

-- ¿Se nombra a quién pega el mob? Con el texto a la vista y al menos uno de los tres a los que se nombra.
-- target: perfil → plates.target.
function NamePlateThreat.ShowsTarget(target)
  return target.show and (target.onTank or target.onOthers or target.onMe)
end

-- ¿Se nombra a member (la unidad del grupo a la que va el mob)? Tú (aunque lleves el rol de tanque) con onMe,
-- quien tiene el rol de tanque o de tanque principal con onTank y cualquier otro con onOthers. Sin nadie con rol
-- de tanque en el grupo, todos los demás son "otros". target: perfil → plates.target.
function NamePlateThreat.NamesMember(member, target)
  if member == "player" then
    return target.onMe
  end
  if ns.IsTank(member) then
    return target.onTank
  end
  return target.onOthers
end

-- A quién del grupo va el mob de la placa (AttackedMember), sin preguntar al grupo cuando ya se sabe que no es
-- nadie: si el objetivo del mob se puede leer y no es un jugador (no tiene objetivo o va a por una mascota) o si la
-- placa es de un jugador (en un campo de batalla): un jugador no tiene lista de amenaza y nadie del grupo saldría.
-- last: el de la vez anterior. Lo usan el nombre (LooseTarget) y tu % cuando el cliente no lo da (UpdatePercent).
function NamePlateThreat.PlateAttacks(unit, last)
  local plateIsPlayer = UnitIsPlayer(unit)
  if not ns.IsSecret(plateIsPlayer) and plateIsPlayer then
    return nil
  end
  local targetUnit = TARGET_UNITS[unit]
  local exists = UnitExists(targetUnit)
  if not ns.IsSecret(exists) and not exists then
    return nil
  end
  local isPlayer = UnitIsPlayer(targetUnit)
  if not ns.IsSecret(isPlayer) and not isPlayer then
    return nil
  end
  return NamePlateThreat.AttackedMember(unit, last)
end

-- Texto y color (rojo, verde, azul) del aviso de a quién pega el mob, o nil si no hay que avisar (no se nombra a
-- esa persona, NamesMember, o no se puede saber). target: perfil → plates.target. last: el de PlateAttacks. Quinto
-- valor: a quién va el mob (aunque no se le nombre), para el last de la vez siguiente y para tu %.
function NamePlateThreat.LooseTarget(unit, target, last)
  local member = NamePlateThreat.PlateAttacks(unit, last)
  if member == nil or not NamePlateThreat.NamesMember(member, target) then
    return nil, nil, nil, nil, member
  end
  local name = UnitName(member)
  if ns.IsSecret(name) or not name then
    return nil, nil, nil, nil, member
  end
  local _, classToken = UnitClass(member)
  if ns.IsSecret(classToken) then
    classToken = nil
  end
  local red, green, blue = ns.Media.ClassColor(classToken)
  return NamePlateThreat.TARGET_PREFIX .. name, red, green, blue, member
end

-- Escribe un % secreto sin leerlo. Primero string.format, como el % de vida (el cliente devuelve un
-- texto secreto que SetText acepta); si lo rechaza, FontString:SetFormattedText, que formatea dentro del
-- cliente. Cada forma que el cliente rechace se anota una vez en /ars diag y no se vuelve a intentar (se
-- repasan las placas cada 0,3 s). Devuelve false si no se pudo escribir de ninguna.
local function FormatPercent(text, percent)
  text:SetText(string.format("%.0f%%", percent))
end

function NamePlateThreat:WriteSecretPercent(text, percent)
  if not self.percentFailed then
    if ns.Protect("NamePlateThreat:Percent", FormatPercent, text, percent) then
      return true
    end
    self.percentFailed = true
  end
  if text.SetFormattedText and not self.formattedFailed then
    if ns.Protect("NamePlateThreat:PercentFormatted", text.SetFormattedText, text, "%.0f%%", percent) then
      return true
    end
    self.formattedFailed = true
  end
  return false
end

-- ¿Se sabe sin leer el % que el mob te tiene a ti? Sí con el estado legible (2 o 3) o con "lo tienes tú"
-- legible. Entonces tu % es 100.
local function HoldsAggro(isTanking, status)
  if not ns.IsSecret(status) and (status == 2 or status == 3) then
    return true
  end
  return not ns.IsSecret(isTanking) and isTanking == true
end

-- Tu % con un % secreto: el número lo escribe el cliente (WriteSecretPercent) y el color sale del estado
-- (SecretPercentColor). Si el cliente no deja escribirlo, aún se pone "100%" cuando se sabe que el mob te
-- tiene a ti; si tampoco eso se sabe, no sale nada.
function NamePlateThreat:ShowSecretPercent(text, percent, isTanking, status)
  if not self:WriteSecretPercent(text, percent) then
    if not HoldsAggro(isTanking, status) then
      text:Hide()
      return
    end
    text:SetText("100%")
  end
  local color = self:SecretPercentColor(isTanking, status)
  text:SetTextColor(color[1], color[2], color[3], color[4])
  text:Show()
end

-- Apunta cómo llegó tu % en la placa: lo último (lastRead) y, para /ars diag, lo mejor del combate.
function NamePlateThreat:RecordRead(indicator, kind)
  indicator.lastRead = kind
  local best = self.combatReads[indicator.serial]
  if not best or NamePlateThreat.READ_RANK[kind] > NamePlateThreat.READ_RANK[best] then
    self.combatReads[indicator.serial] = kind
  end
end

-- Tu % con un mob que no te tiene en su lista de amenaza (el cliente no da nada). Si va a por ti, te tiene
-- a ti: 100 % (el cliente puede tardar en listarte). Si pelea sin tenerte en su lista, tu amenaza con él
-- es 0. Antes no salía nada, y en el juego (2026-12-02) de nueve mobs iguales peleando con el grupo solo
-- llevaban % los que te tenían en su lista. nil si el mob no pelea o no se puede saber (secreto).
-- attacked: a quién del grupo va el mob (PlateAttacks), o nil. En mazmorras y bandas es lo único que se sabe: el
-- objetivo del mob comparado contigo llega secreto y UnitAffectingCombat de la placa da falso aunque pelee (en el
-- juego, 2026-12-09: 35 de 36 placas sin % en una mazmorra y "nameplate6: secreto · 0 · no" en una banda).
function NamePlateThreat.OffListPercent(unit, attacked)
  if attacked == "player" then
    return 100
  end
  local targetsYou = UnitIsUnit(TARGET_UNITS[unit], "player")
  if not ns.IsSecret(targetsYou) and targetsYou == true then
    return 100
  end
  if attacked ~= nil then
    return 0
  end
  local fighting = UnitAffectingCombat and UnitAffectingCombat(unit)
  if not ns.IsSecret(fighting) and fighting == true then
    return 0
  end
  return nil
end

-- Un % legible: si es el mismo que ya se ve (percentValue), no se escribe otra vez (en combate se repasa cada 0,3 s
-- y casi siempre sigue igual en los mobs que no golpeas). El texto y el color salen solo del número.
local function ShowReadablePercent(indicator, percent)
  local text = indicator.percentText
  if indicator.percentValue == percent and text:IsShown() then
    return
  end
  indicator.percentValue = percent
  local color = NamePlateThreat.StepColor(percent)
  text:SetText(string.format("%.0f%%", percent))
  text:SetTextColor(color[1], color[2], color[3], color[4])
  text:Show()
end

-- attackedKnown: este repaso ya buscó a quién va el mob (UpdateTarget, en indicator.lastAttacked); si no, se busca
-- aquí solo cuando el cliente no da tu %.
function NamePlateThreat:UpdatePercent(indicator, attackedKnown)
  local text = indicator.percentText
  if not UnitDetailedThreatSituation then
    self:RecordRead(indicator, "none")
    text:Hide()
    return
  end
  local isTanking, status, percent = UnitDetailedThreatSituation("player", indicator.unit)
  if ns.IsSecret(percent) then
    self:RecordRead(indicator, "secret")
    -- Lo que escriba ya no es un número legible que se pueda comparar.
    indicator.percentValue = nil
    self:ShowSecretPercent(text, percent, isTanking, status)
    return
  end
  if percent == nil then
    -- /ars diag la sigue contando como fuera de su lista, aunque se enseñe 0 % o 100 %.
    self:RecordRead(indicator, "none")
    if not attackedKnown then
      indicator.lastAttacked = NamePlateThreat.PlateAttacks(indicator.unit, indicator.lastAttacked)
    end
    percent = NamePlateThreat.OffListPercent(indicator.unit, indicator.lastAttacked)
    if percent == nil then
      text:Hide()
      return
    end
  else
    self:RecordRead(indicator, "readable")
  end
  ShowReadablePercent(indicator, percent)
end

-- target: perfil → plates.target. El texto solo se escribe si cambia (targetMessage, con su color).
function NamePlateThreat:UpdateTarget(indicator, target)
  local text = indicator.targetText
  local message, red, green, blue, member = NamePlateThreat.LooseTarget(indicator.unit, target, indicator.lastAttacked)
  indicator.lastAttacked = member
  if not message then
    text:Hide()
    return
  end
  if indicator.targetMessage ~= message or indicator.targetRed ~= red or indicator.targetGreen ~= green
    or indicator.targetBlue ~= blue or not text:IsShown() then
    indicator.targetMessage, indicator.targetRed, indicator.targetGreen, indicator.targetBlue = message, red, green, blue
    text:SetText(message)
    text:SetTextColor(red, green, blue, 1)
    text:Show()
  end
end

local function WriteHealthPercent(text, unit)
  text:SetText(string.format("%.0f%%", UnitHealthPercent(unit, true, ns.Curves:Percent())))
end

-- % de vida de la unidad de la placa. Con curvas, el cliente lo escribe aunque la vida sea secreta;
-- sin ellas, solo si la vida es legible. Si el cliente rechaza el secreto, se anota una vez y se oculta.
-- settings: los de Settings() (nil: se oculta).
function NamePlateThreat:UpdateHealth(indicator, settings)
  local text = indicator.healthText
  if not settings or not settings.health.show then
    text:Hide()
    return
  end
  local unit = indicator.unit
  if ns.Curves.IsSupported() and not self.healthFailed then
    if ns.Protect("NamePlateThreat:Health", WriteHealthPercent, text, unit) then
      text:Show()
      return
    end
    -- No se vuelve a intentar: desde ahora, solo con la vida legible.
    self.healthFailed = true
  end
  local health, maximum = UnitHealth(unit), UnitHealthMax(unit)
  if ns.IsSecret(health) or ns.IsSecret(maximum) or not health or not maximum or maximum <= 0 then
    text:Hide()
    return
  end
  text:SetText(string.format("%.0f%%", health / maximum * 100))
  text:Show()
end

-- ¿Se ve en pantalla un texto que se acaba de mostrar? GetBottom da nil si no tiene sitio: anclado a un
-- marco que no está colocado (como el marco interior de otra placa ya devuelto a Blizzard). Si el cliente
-- no lo dice (secreto o falla), se da por colocado.
local function HasNoSpot(text)
  if not text.GetBottom then
    return false
  end
  local ok, bottom = pcall(text.GetBottom, text)
  return ok and not ns.IsSecret(bottom) and bottom == nil
end

-- Placas en las que tu % se escribió pero no tenía sitio en pantalla (cuentan para /ars diag). Si iba encima del
-- recuadro del nivel, ese recuadro no sirve en esta placa (levelUnplaced, hasta que Blizzard le dé otro marco
-- interior): se recoloca respecto a la barra, en el sitio aproximado, que sí se ve. En el juego (2026-12-08, banda
-- de 10): tu % llegaba, se escribía encima del recuadro del nivel y no se veía en ninguna placa ("tu % sin sitio en
-- pantalla en 2" de 2). Una placa ya contada y sin recuadro no se vuelve a mirar.
function NamePlateThreat:CheckSpot(indicator)
  local text = indicator.percentText
  if self.unplaced[indicator.serial] and not indicator.levelRegion then
    return
  end
  if not text:IsShown() or not HasNoSpot(text) then
    return
  end
  self.unplaced[indicator.serial] = true
  if indicator.levelRegion then
    indicator.levelRegion = nil
    indicator.levelUnplaced = true
    self:Layout(indicator)
  end
end

-- settings: los de Settings() (nil: todo se esconde). withHealth: rehacer también el % de vida; el repaso de 0,3 s y
-- los avisos de amenaza y de objetivo no lo hacen, porque la vida tiene sus propios avisos (UNIT_HEALTH).
function NamePlateThreat:Update(indicator, settings, withHealth)
  self:Reanchor(indicator)
  if withHealth then
    self:UpdateHealth(indicator, settings)
  end
  local active = settings ~= nil and InCombat() and IsEnemy(indicator.unit)
  -- El nombre va antes que tu %: lo que averigua de a quién va el mob le sirve a tu % sin preguntar otra vez al grupo.
  local named = active and NamePlateThreat.ShowsTarget(settings.target) and IsInGroup and IsInGroup()
  if named then
    self:UpdateTarget(indicator, settings.target)
  else
    indicator.targetText:Hide()
  end
  if active and settings.threat.show then
    self:UpdatePercent(indicator, named)
    self:CheckSpot(indicator)
  else
    indicator.percentText:Hide()
  end
  self:SyncBackgrounds(indicator, settings)
end

-- Muestra u oculta un fondo solo si cambia (healsilusShown: cómo se dejó la última vez). Se repasa en
-- cada cambio de vida de cada placa y casi siempre sigue igual.
local function SetBackgroundShown(background, shown)
  if background.healsilusShown ~= shown then
    background.healsilusShown = shown
    background:SetShown(shown)
  end
end

-- Update protegido: un fallo en una placa no deja sin repasar las demás. Antes un error cortaba el bucle
-- de UpdateAll en la misma placa cada 0,3 s, y las que venían detrás no se repasaban nunca; el cliente no
-- enseña los errores de Lua de serie y /ars diag no los veía. Cada fallo distinto se anota una vez (ProtectOnce).
function NamePlateThreat:SafeUpdate(indicator, settings, withHealth)
  return (ns.ProtectOnce("NamePlateThreat:Update", self.Update, self, indicator, settings, withHealth))
end

-- El fondo de un texto (key: health, threat o target) se ve si su texto se ve y tiene el fondo activado.
local function SyncBackground(indicator, settings, key)
  local wanted = settings ~= nil and settings[key].background == true and indicator.texts[key]:IsShown() == true
  SetBackgroundShown(indicator.backgrounds[key], wanted)
end

function NamePlateThreat:SyncBackgrounds(indicator, settings)
  for key in pairs(NamePlateThreat.TEXT_FIELDS) do
    SyncBackground(indicator, settings, key)
  end
end

-- La vida cambia también fuera de combate: solo se rehace el % de vida de esa placa y su fondo.
function NamePlateThreat:UpdateUnitHealth(indicator, settings)
  self:Reanchor(indicator)
  self:UpdateHealth(indicator, settings)
  SyncBackground(indicator, settings, "health")
end

-- Para /ars diag: en cuántas de las placas visibles se buscó el recuadro del nivel y en cuántas se encontró.
function NamePlateThreat:LevelSummary()
  local found, searched = 0, 0
  for _, indicator in pairs(self.indicators) do
    if indicator.levelSearched then
      searched = searched + 1
      if indicator.levelRegion then
        found = found + 1
      end
    end
  end
  return found, searched
end

-- withHealth: como en Update (el repaso de 0,3 s no rehace la vida; otro perfil u otros ajustes, sí).
function NamePlateThreat:UpdateAll(withHealth)
  local settings = Settings()
  for _, indicator in pairs(self.indicators) do
    self:SafeUpdate(indicator, settings, withHealth)
  end
end

-- Placas vigiladas ahora (de cualquier unidad).
function NamePlateThreat:Count()
  local count = 0
  for _ in pairs(self.indicators) do
    count = count + 1
  end
  return count
end

-- Para /ars diag: placas de enemigo a la vista ahora.
-- Para /ars diag: qué responde ahora el cliente sobre tu amenaza con cada placa de enemigo a la vista (como mucho
-- NOW_LIMIT, por orden de token) y con tu objetivo si es enemigo: tu % (3.er valor de UnitDetailedThreatSituation),
-- tu estado (UnitThreatSituation) y si el mob pelea (UnitAffectingCombat). Los valores van tal cual, también
-- secretos o nil: TankDiagnostics los describe sin compararlos. En el juego (2026-12-08, mazmorra) casi todas las
-- placas salían "fuera de su lista" aunque el tooltip del mob diera tu amenaza: esta línea dice cuál de las
-- preguntas falla, y si falla igual con tu objetivo que con su placa.
NamePlateThreat.NOW_LIMIT = 5

local function ThreatNowOf(unit)
  local _, _, percent = UnitDetailedThreatSituation("player", unit)
  local fighting = nil
  if UnitAffectingCombat then
    fighting = UnitAffectingCombat(unit)
  end
  return { unit = unit, percent = percent, status = UnitThreatSituation("player", unit), fighting = fighting }
end

function NamePlateThreat:ThreatNow()
  local entries = {}
  if not UnitDetailedThreatSituation or not UnitThreatSituation then
    return entries
  end
  local units = {}
  for unit, indicator in pairs(self.indicators) do
    if indicator.unit == unit and IsEnemy(unit) then
      units[#units + 1] = unit
    end
  end
  table.sort(units)
  for position = 1, math.min(#units, NamePlateThreat.NOW_LIMIT) do
    entries[#entries + 1] = ThreatNowOf(units[position])
  end
  local targetExists = UnitExists("target")
  if not ns.IsSecret(targetExists) and targetExists and IsEnemy("target") then
    entries[#entries + 1] = ThreatNowOf("target")
  end
  return entries
end

function NamePlateThreat:EnemyCount()
  local count = 0
  for _, indicator in pairs(self.indicators) do
    if indicator.unit and IsEnemy(indicator.unit) then
      count = count + 1
    end
  end
  return count
end

-- Para /ars diag: en cuántas placas de enemigo del combate en curso o del último tu % llegó alguna vez
-- legible, alguna vez secreto (y nunca legible), siempre vacío (no estabas en su lista) o nunca se
-- llegó a leer (unread: la placa no se repasó en combate). Cuenta también las placas que ya se quitaron
-- (mobs muertos): antes solo contaba las que seguían a la vista y, al mirarlo tras matar a todos, salía 0.
function NamePlateThreat:ReadSummary()
  local summary = { readable = 0, secret = 0, none = 0, unread = 0 }
  for _, kind in pairs(self.combatReads) do
    summary[kind] = summary[kind] + 1
  end
  return summary
end

-- Para /ars diag, del combate en curso o del último: cómo llegó tu % en las placas que aparecieron con el
-- combate ya empezado (mismas claves que ReadSummary), cuántas placas recogió o soltó el repaso porque
-- no llegó su aviso y en cuántas placas tu % se escribió sin sitio en pantalla.
function NamePlateThreat:JoinedSummary()
  local summary = { readable = 0, secret = 0, none = 0, unread = 0 }
  for serial in pairs(self.joined) do
    local kind = self.combatReads[serial]
    if kind then
      summary[kind] = summary[kind] + 1
    end
  end
  local unplaced = 0
  for _ in pairs(self.unplaced) do
    unplaced = unplaced + 1
  end
  return summary, self.recovered, unplaced
end

-- Resync que, si falla, lo anota (una vez cada fallo distinto: en combate se repite cada 0,3 s) y no corta
-- los demás receptores del mismo evento. Devuelve cuántas placas quitó o añadió.
function NamePlateThreat:ProtectedResync()
  local ok, result = ns.ProtectOnce("NamePlateThreat:Resync", self.Resync, self)
  if ok then
    return result
  end
  return 0
end

-- Empieza un combate: se olvida lo del anterior, se repasan las placas que hay, todas las de enemigo
-- entran en la cuenta de /ars diag y el primer repaso se hace en el siguiente fotograma. Las placas que
-- recoge este repaso ya estaban a la vista: no cuentan como aparecidas a mitad del combate. Con el tanque
-- apagado solo se olvida lo del anterior: ni reloj, ni repaso, ni cuenta. Al encenderlo a mitad de la pelea
-- se llama otra vez (ApplyEnabled).
function NamePlateThreat:OnCombatStarted()
  self.combatReads = {}
  self.unplaced = {}
  self.recovered = 0
  if Settings() then
    self:SetTicking(true)
    self:ProtectedResync()
    for _, indicator in pairs(self.indicators) do
      self:MarkSeen(indicator)
    end
    self.elapsed = NamePlateThreat.UPDATE_SECONDS
  end
  self.joined = {}
end

-- En combate se repasan las placas cada UPDATE_SECONDS: el % cambia con cada golpe y cura. Es lo que
-- mantiene al día las placas de los mobs que te pegan pero a los que no pegas tú: su lista de amenaza
-- casi no cambia y UNIT_THREAT_LIST_UPDATE apenas llega para ellos. Antes de cada repaso se miran las
-- placas a la vista (Resync): un mob que se suma a la pelea solo se vigilaba si llegaba el aviso de su
-- placa, y si ese aviso se perdía o llegaba desordenado se quedaba sin % hasta el siguiente combate. Por
-- eso el reloj corre también sin placas vigiladas. Con el tanque apagado el reloj está parado
-- (ApplyEnabled); por si acaso, tampoco se repasa nada, y se mira solo cada UPDATE_SECONDS, no en cada fotograma.
-- En cada fotograma solo se suma el tiempo: si está en combate se mira al tocar repaso.
function NamePlateThreat:Tick(elapsed)
  self.elapsed = self.elapsed + elapsed
  if self.elapsed < NamePlateThreat.UPDATE_SECONDS then
    return
  end
  self.elapsed = 0
  if not InCombat() or not Settings() then
    return
  end
  self.recovered = self.recovered + self:ProtectedResync()
  self:UpdateAll(false)
end

local ticker = CreateFrame("Frame")
NamePlateThreat.ticker = ticker

local function OnTick(_, elapsed)
  NamePlateThreat:Tick(elapsed)
end

-- El reloj solo corre en combate (fuera no hay nada que repasar): así no se llama en cada fotograma de
-- toda la sesión.
function NamePlateThreat:SetTicking(ticking)
  ticking = ticking == true
  if self.ticking == ticking then
    return
  end
  self.ticking = ticking
  self.elapsed = 0
  ticker:SetScript("OnUpdate", ticking and OnTick or nil)
end

-- El reloj corre en combate y con el tanque encendido.
local function ShouldTick()
  return InCombatLockdown() and Settings() ~= nil
end

-- Al recargar la interfaz en combate no llega el aviso de que empieza: se mira al cargar y al entrar al mundo.
NamePlateThreat:SetTicking(ShouldTick())
ns.Events:Register("COMBAT_STARTED", function()
  NamePlateThreat:SetTicking(Settings() ~= nil)
end)
ns.Events:RegisterGameEvent("PLAYER_ENTERING_WORLD", function()
  NamePlateThreat:SetTicking(ShouldTick())
  -- Tras /reload con placas a la vista, por si el cliente no vuelve a avisar de ellas.
  NamePlateThreat:ProtectedResync()
end)

-- La entrada en combate se escucha en este marco y no en el bus de eventos (COMBAT_STARTED): allí van
-- antes otros módulos sin protección y, si uno falla, los siguientes no se enteran. Un fallo aquí se anota.
ticker:RegisterEvent("PLAYER_REGEN_DISABLED")
ticker:SetScript("OnEvent", function()
  ns.Protect("NamePlateThreat:CombatStart", NamePlateThreat.OnCombatStarted, NamePlateThreat)
end)

-- La vida, la amenaza y el objetivo de cada placa llegan a su propio marco (PLATE_EVENTS, OnIndicatorEvent).
ns.Events:RegisterGameEvent("NAME_PLATE_UNIT_ADDED", function(_, unit)
  NamePlateThreat:OnPlateAdded(unit)
end)
ns.Events:RegisterGameEvent("NAME_PLATE_UNIT_REMOVED", function(_, unit)
  NamePlateThreat:OnPlateRemoved(unit)
end)

-- Otro perfil, otros ajustes de las placas o el tanque encendido o apagado: se recolocan los textos y se rehacen,
-- también la vida (sin ajustes, todos se esconden).
function NamePlateThreat:Refresh()
  self:LayoutAll()
  self:UpdateAll(true)
end

-- Interruptor del tanque (Modules.Register en Core/Bootstrap.lua), al momento también en combate: las placas no
-- son marcos protegidos. Apagado: se para el reloj y se esconden los textos. Encendido: en combate, como si
-- empezara (reloj, repaso de las placas a la vista sin contarlas como aparecidas a mitad de la pelea y primer
-- repaso en el siguiente fotograma); fuera, se recogen las placas a la vista. Modules ya guardó la elección, así
-- que Settings la ve.
function NamePlateThreat:ApplyEnabled(enabled)
  if not enabled then
    self:SetTicking(false)
  elseif ns.CombatQueue:InCombat() then
    self:OnCombatStarted()
  else
    self:ProtectedResync()
  end
  self:Refresh()
end

ns.Events:Register("COMBAT_ENDED", function()
  NamePlateThreat:SetTicking(false)
  NamePlateThreat:UpdateAll(false)
end)
ns.Events:Register("PROFILE_CHANGED", function()
  NamePlateThreat:Refresh()
end)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "plates" then
    NamePlateThreat:Refresh()
  end
end)
