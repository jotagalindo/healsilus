-- Textos de Healsilus dentro de la barra de vida de las placas de nombre (fuera, a la derecha está el
-- recuadro del nivel y a la izquierda la calavera o el icono de élite):
--   en el centro, el % de vida, en todas las placas y siempre;
-- y en las de los enemigos, solo en combate:
--   pegado a la derecha, tu % de amenaza con ese mob (100 % = lo tienes tú), con un color que avisa
--   de lo cerca que estás de quitárselo al tanque;
--   pegado a la izquierda, a quién pega el mob ("¡A ti!" si eres tú). Si alguien del grupo tiene rol
--   de tanque, solo cuando no va a por un tanque.
-- El % puede llegar secreto en combate: el texto y su color se los pasa al cliente (string.format y
-- una curva de color) sin leerlos. A quién pega y su rol hay que compararlos: si llegan secretos, el
-- aviso no sale.
local _, ns = ...
local L = ns.L

local NamePlateThreat = { indicators = {}, elapsed = 0 }
ns.NamePlateThreat = NamePlateThreat

-- Cada cuánto se repasan las placas en combate (además de los eventos de amenaza y de objetivo).
NamePlateThreat.UPDATE_SECONDS = 0.3
NamePlateThreat.FONT_SIZE = 10
-- Margen de cada texto respecto al borde de la barra de vida.
NamePlateThreat.GAP = 4
-- Color del % por tramos: desde "at" hasta el siguiente tramo. Van sobre la barra roja con contorno
-- negro: por debajo de 50 gris claro, y el rojo de "lo tienes tú" es claro para que se distinga.
NamePlateThreat.STEPS = {
  { at = 0, color = { 0.85, 0.85, 0.85, 0.85 } },
  { at = 50, color = { 1, 0.88, 0.2, 1 } },
  { at = 80, color = { 1, 0.55, 0.1, 1 } },
  { at = 100, color = { 1, 0.45, 0.45, 1 } },
}
-- "¡A ti!" en amarillo intenso: el rojo no se vería sobre la barra.
NamePlateThreat.YOU_COLOR = { 1, 0.82, 0.1 }
-- Delante del nombre de a quién pega el mob.
NamePlateThreat.TARGET_PREFIX = "» "

local function Settings()
  local profile = ns.Profiles and ns.Profiles.active
  return profile and profile.frames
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

-- Curva escalonada con los mismos tramos, para que el cliente coloree un % secreto. nil si el cliente
-- no tiene curvas o no la deja crear (anotado una vez en /hs diag).
function NamePlateThreat:Curve()
  if self.curve or self.curveFailed then
    return self.curve
  end
  if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and Enum.LuaCurveType and CreateColor) then
    self.curveFailed = true
    return nil
  end
  local ok, result = pcall(function()
    local curve = C_CurveUtil.CreateColorCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    for _, step in ipairs(NamePlateThreat.STEPS) do
      local color = step.color
      curve:AddPoint(step.at, CreateColor(color[1], color[2], color[3], color[4]))
    end
    return curve
  end)
  if not ok then
    self.curveFailed = true
    ns.RecordError("NamePlateThreat:Curve", result)
    return nil
  end
  self.curve = result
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

local function CreateText(frame)
  local text = frame:CreateFontString(nil, "OVERLAY")
  text:SetFont(ns.Media.DEFAULT_FONT, NamePlateThreat.FONT_SIZE, "OUTLINE")
  text:Hide()
  return text
end

-- Un indicador por marco de placa: el cliente recicla las placas entre unidades, así que se guarda en
-- la placa y se reutiliza.
function NamePlateThreat:Build(plate)
  local frame = CreateFrame("Frame", nil, plate)
  frame:SetAllPoints(plate)
  local base = plate.UnitFrame or plate
  if base.GetFrameLevel and base:GetFrameLevel() then
    frame:SetFrameLevel(base:GetFrameLevel() + 10)
  end
  local bar = HealthBarOf(plate)
  local gap = NamePlateThreat.GAP
  -- % de vida en el centro; los otros dos textos llegan como mucho hasta él (un nombre largo se corta).
  local healthText = CreateText(frame)
  healthText:SetPoint("CENTER", bar, "CENTER", 0, 0)
  healthText:SetJustifyH("CENTER")
  healthText:SetTextColor(1, 1, 1, 1)
  local percentText = CreateText(frame)
  percentText:SetPoint("RIGHT", bar, "RIGHT", -gap, 0)
  percentText:SetPoint("LEFT", healthText, "RIGHT", gap, 0)
  percentText:SetJustifyH("RIGHT")
  local targetText = CreateText(frame)
  targetText:SetPoint("LEFT", bar, "LEFT", gap, 0)
  targetText:SetPoint("RIGHT", healthText, "LEFT", -gap, 0)
  targetText:SetJustifyH("LEFT")
  targetText:SetWordWrap(false)
  local indicator = { frame = frame, percentText = percentText, targetText = targetText, healthText = healthText }
  plate.healsilusThreat = indicator
  return indicator
end

function NamePlateThreat:OnPlateAdded(unit)
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if not plate then
    return
  end
  local indicator = plate.healsilusThreat
  if not indicator then
    local ok, result = pcall(self.Build, self, plate)
    if not ok then
      ns.RecordError("NamePlateThreat:Build", result)
      return
    end
    indicator = result
  end
  indicator.unit = unit
  self.indicators[unit] = indicator
  self:Update(indicator, self.GroupHasTank())
end

function NamePlateThreat:OnPlateRemoved(unit)
  local indicator = self.indicators[unit]
  if not indicator then
    return
  end
  indicator.percentText:Hide()
  indicator.targetText:Hide()
  indicator.healthText:Hide()
  indicator.unit = nil
  self.indicators[unit] = nil
end

-- ¿Se le puede atacar? Si llega secreto se trata como enemigo: el % ya sale solo si estás en su lista.
local function IsEnemy(unit)
  local canAttack = UnitCanAttack("player", unit)
  if ns.IsSecret(canAttack) then
    return true
  end
  return canAttack == true
end

-- ¿Hay alguien en el grupo con rol de tanque o de tanque principal?
function NamePlateThreat.GroupHasTank()
  if not (IsInGroup and IsInGroup()) then
    return false
  end
  local count = GetNumGroupMembers and GetNumGroupMembers() or 0
  if IsInRaid and IsInRaid() then
    for position = 1, count do
      if ns.IsTank("raid" .. position) then
        return true
      end
    end
    return false
  end
  if ns.IsTank("player") then
    return true
  end
  for position = 1, count - 1 do
    if ns.IsTank("party" .. position) then
      return true
    end
  end
  return false
end

local function InYourGroup(unit)
  local inParty = UnitInParty and UnitInParty(unit)
  local inRaid = UnitInRaid and UnitInRaid(unit)
  if ns.IsSecret(inParty) or ns.IsSecret(inRaid) then
    return nil
  end
  return (inParty ~= nil and inParty ~= false) or (inRaid ~= nil and inRaid ~= false)
end

-- Texto y color del aviso de mob suelto, o nil si no hay que avisar (o no se puede saber).
function NamePlateThreat.LooseTarget(unit, groupHasTank)
  local target = unit .. "target"
  local exists = UnitExists(target)
  if ns.IsSecret(exists) or not exists then
    return nil
  end
  local isPlayer = UnitIsPlayer(target)
  if ns.IsSecret(isPlayer) or not isPlayer then
    return nil
  end
  local isYou = UnitIsUnit(target, "player")
  if ns.IsSecret(isYou) then
    return nil
  end
  if isYou then
    if ns.IsTank("player") then
      return nil
    end
    return L.PLATE_TARGET_YOU, NamePlateThreat.YOU_COLOR
  end
  -- Sin nadie con rol de tanque no se sabe quién debería tenerlo: se dice siempre a quién pega.
  if InYourGroup(target) ~= true or (groupHasTank and ns.IsTank(target)) then
    return nil
  end
  local name = UnitName(target)
  if ns.IsSecret(name) or not name then
    return nil
  end
  local _, classToken = UnitClass(target)
  if ns.IsSecret(classToken) then
    classToken = nil
  end
  local red, green, blue = ns.Media.ClassColor(classToken)
  return NamePlateThreat.TARGET_PREFIX .. name, { red, green, blue }
end

-- Tu % con un % secreto: texto y color los decide el cliente. Si lo rechaza una vez, se anota en
-- /hs diag y no se vuelve a intentar (se repasan las placas cada 0,3 s).
function NamePlateThreat:ShowSecretPercent(text, percent)
  if self.percentFailed then
    text:Hide()
    return
  end
  local ok, failure = pcall(function()
    text:SetText(string.format("%.0f%%", percent))
    local curve = self:Curve()
    local color = curve and curve:Evaluate(percent)
    if color then
      text:SetTextColor(color:GetRGBA())
    else
      text:SetTextColor(1, 1, 1, 1)
    end
  end)
  if not ok then
    self.percentFailed = true
    ns.RecordError("NamePlateThreat:Percent", failure)
    text:Hide()
    return
  end
  text:Show()
end

function NamePlateThreat:UpdatePercent(indicator)
  local text = indicator.percentText
  if not UnitDetailedThreatSituation then
    indicator.lastRead = "none"
    text:Hide()
    return
  end
  local _, _, percent = UnitDetailedThreatSituation("player", indicator.unit)
  if ns.IsSecret(percent) then
    indicator.lastRead = "secret"
    self:ShowSecretPercent(text, percent)
    return
  end
  if percent == nil then
    indicator.lastRead = "none"
    text:Hide()
    return
  end
  indicator.lastRead = "readable"
  local color = NamePlateThreat.StepColor(percent)
  text:SetText(string.format("%.0f%%", percent))
  text:SetTextColor(color[1], color[2], color[3], color[4])
  text:Show()
end

function NamePlateThreat:UpdateTarget(indicator, groupHasTank)
  local text = indicator.targetText
  local message, color = NamePlateThreat.LooseTarget(indicator.unit, groupHasTank)
  if not message then
    text:Hide()
    return
  end
  text:SetText(message)
  text:SetTextColor(color[1], color[2], color[3], 1)
  text:Show()
end

-- % de vida de la unidad de la placa. Con curvas, el cliente lo escribe aunque la vida sea secreta;
-- sin ellas, solo si la vida es legible. Si el cliente rechaza el secreto, se anota una vez y se oculta.
function NamePlateThreat:UpdateHealth(indicator)
  local text = indicator.healthText
  local settings = Settings()
  if not settings or not settings.healthOnPlates then
    text:Hide()
    return
  end
  local unit = indicator.unit
  if ns.Curves.IsSupported() and not self.healthFailed then
    local ok, failure = pcall(function()
      text:SetText(string.format("%.0f%%", UnitHealthPercent(unit, false, ns.Curves:Percent())))
    end)
    if ok then
      text:Show()
      return
    end
    -- No se vuelve a intentar: desde ahora, solo con la vida legible.
    self.healthFailed = true
    ns.RecordError("NamePlateThreat:Health", failure)
  end
  local health, maximum = UnitHealth(unit), UnitHealthMax(unit)
  if ns.IsSecret(health) or ns.IsSecret(maximum) or not health or not maximum or maximum <= 0 then
    text:Hide()
    return
  end
  text:SetText(string.format("%.0f%%", health / maximum * 100))
  text:Show()
end

function NamePlateThreat:Update(indicator, groupHasTank)
  self:UpdateHealth(indicator)
  local settings = Settings()
  local active = settings ~= nil and InCombatLockdown() and IsEnemy(indicator.unit)
  if active and settings.threatOnPlates then
    self:UpdatePercent(indicator)
  else
    indicator.percentText:Hide()
  end
  if active and settings.plateLooseWarning and IsInGroup and IsInGroup() then
    self:UpdateTarget(indicator, groupHasTank)
  else
    indicator.targetText:Hide()
  end
end

function NamePlateThreat:UpdateAll()
  local groupHasTank = self.GroupHasTank()
  for _, indicator in pairs(self.indicators) do
    self:Update(indicator, groupHasTank)
  end
end

function NamePlateThreat:Count()
  local count = 0
  for _ in pairs(self.indicators) do
    count = count + 1
  end
  return count
end

-- Para /hs diag: en cuántas placas tu % llegó legible, secreto o vacío (no estás en su lista) la última
-- vez que se miró. Fuera de combate no se mira, así que cuenta lo del último combate.
function NamePlateThreat:ReadSummary()
  local summary = { readable = 0, secret = 0, none = 0 }
  for _, indicator in pairs(self.indicators) do
    if indicator.lastRead then
      summary[indicator.lastRead] = summary[indicator.lastRead] + 1
    end
  end
  return summary
end

-- En combate se repasan las placas cada UPDATE_SECONDS: el % cambia con cada golpe y cura.
function NamePlateThreat:Tick(elapsed)
  if not InCombatLockdown() or next(self.indicators) == nil then
    self.elapsed = 0
    return
  end
  self.elapsed = self.elapsed + elapsed
  if self.elapsed < NamePlateThreat.UPDATE_SECONDS then
    return
  end
  self.elapsed = 0
  self:UpdateAll()
end

local ticker = CreateFrame("Frame")
NamePlateThreat.ticker = ticker
ticker:SetScript("OnUpdate", function(_, elapsed)
  NamePlateThreat:Tick(elapsed)
end)

local function UpdateUnit(_, unit)
  local indicator = unit and NamePlateThreat.indicators[unit]
  if indicator then
    NamePlateThreat:Update(indicator, NamePlateThreat.GroupHasTank())
  end
end

ns.Events:RegisterGameEvent("NAME_PLATE_UNIT_ADDED", function(_, unit)
  NamePlateThreat:OnPlateAdded(unit)
end)
ns.Events:RegisterGameEvent("NAME_PLATE_UNIT_REMOVED", function(_, unit)
  NamePlateThreat:OnPlateRemoved(unit)
end)
ns.Events:RegisterGameEvent("UNIT_THREAT_LIST_UPDATE", UpdateUnit)
ns.Events:RegisterGameEvent("UNIT_TARGET", UpdateUnit)

-- La vida cambia también fuera de combate: solo se rehace el % de vida de esa placa.
local function UpdateUnitHealth(_, unit)
  local indicator = unit and NamePlateThreat.indicators[unit]
  if indicator then
    NamePlateThreat:UpdateHealth(indicator)
  end
end

ns.Events:RegisterGameEvent("UNIT_HEALTH", UpdateUnitHealth)
ns.Events:RegisterGameEvent("UNIT_MAXHEALTH", UpdateUnitHealth)

local function UpdateAll()
  NamePlateThreat:UpdateAll()
end

ns.Events:Register("COMBAT_ENDED", UpdateAll)
ns.Events:Register("PROFILE_CHANGED", UpdateAll)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "frames" then
    UpdateAll()
  end
end)
