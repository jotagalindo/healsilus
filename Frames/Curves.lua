-- Curvas de C_CurveUtil: el cliente las evalúa con la vida secreta, el addon nunca ve el número.
local _, ns = ...

local Curves = { healthColors = {} }
ns.Curves = Curves

function Curves.IsSupported()
  return C_CurveUtil ~= nil and C_CurveUtil.CreateColorCurve ~= nil and C_CurveUtil.CreateCurve ~= nil
    and UnitHealthPercent ~= nil and Enum.LuaCurveType ~= nil and CreateColor ~= nil
end

local function ColorKey(color)
  return string.format("%.3f,%.3f,%.3f", color.r, color.g, color.b)
end

-- ¿Pide bar los mismos colores y umbrales que la última vez (guardados en last)? Se comparan los números
-- uno a uno: no crea nada, y se pregunta en cada cambio de vida de cada barra.
local function SameHealthBar(last, bar)
  local critical, injured, healthy = bar.critical, bar.injured, bar.healthy
  return last.criticalAt == bar.criticalAt and last.injuredAt == bar.injuredAt
    and last.criticalRed == critical.r and last.criticalGreen == critical.g and last.criticalBlue == critical.b
    and last.injuredRed == injured.r and last.injuredGreen == injured.g and last.injuredBlue == injured.b
    and last.healthyRed == healthy.r and last.healthyGreen == healthy.g and last.healthyBlue == healthy.b
end

local function RememberHealthBar(last, bar)
  local critical, injured, healthy = bar.critical, bar.injured, bar.healthy
  last.criticalAt, last.injuredAt = bar.criticalAt, bar.injuredAt
  last.criticalRed, last.criticalGreen, last.criticalBlue = critical.r, critical.g, critical.b
  last.injuredRed, last.injuredGreen, last.injuredBlue = injured.r, injured.g, injured.b
  last.healthyRed, last.healthyGreen, last.healthyBlue = healthy.r, healthy.g, healthy.b
end

-- Curva de color de la vida según el estilo: crítico hasta criticalAt, herido en injuredAt y sano al 100 %.
-- Se guarda por combinación de colores y umbrales para no crear curvas nuevas en cada actualización; si
-- se pide la misma que la última vez, se devuelve sin montar su clave.
function Curves:HealthColor(bar)
  local last = self.lastHealthBar
  if last and SameHealthBar(last, bar) then
    return self.lastHealthCurve
  end
  local curve = self:BuildHealthColor(bar)
  if not last then
    last = {}
    self.lastHealthBar = last
  end
  RememberHealthBar(last, bar)
  self.lastHealthCurve = curve
  return curve
end

function Curves:BuildHealthColor(bar)
  local key = table.concat({
    ColorKey(bar.critical), ColorKey(bar.injured), ColorKey(bar.healthy),
    string.format("%.3f", bar.criticalAt), string.format("%.3f", bar.injuredAt),
  }, "|")
  local cached = self.healthColors[key]
  if cached then
    return cached
  end
  local curve = C_CurveUtil.CreateColorCurve()
  curve:SetType(Enum.LuaCurveType.Linear)
  local points = {
    { 0, bar.critical },
    { bar.criticalAt, bar.critical },
    { bar.injuredAt, bar.injured },
    { 1, bar.healthy },
  }
  for _, point in ipairs(points) do
    local color = point[2]
    curve:AddPoint(point[1], CreateColor(color.r, color.g, color.b, 1))
  end
  self.healthColors[key] = curve
  return curve
end

-- Visibilidad del texto de déficit: blanco opaco por debajo del 100 % de vida y transparente al 100 %.
-- La vida en Forever suele ser secreta (también fuera de combate) y no se puede comparar con "llena":
-- con esta curva es el propio cliente quien oculta el "-0" de una unidad a tope.
local FULL_HEALTH_START = 0.999

function Curves:DeficitVisibility()
  if not self.deficitVisibility then
    local curve = C_CurveUtil.CreateColorCurve()
    curve:SetType(Enum.LuaCurveType.Linear)
    curve:AddPoint(0, CreateColor(1, 1, 1, 1))
    curve:AddPoint(FULL_HEALTH_START, CreateColor(1, 1, 1, 1))
    curve:AddPoint(1, CreateColor(1, 1, 1, 0))
    self.deficitVisibility = curve
  end
  return self.deficitVisibility
end

-- Opacidad con la vida llena: blanco opaco por debajo del 100 % y alpha = fullAlpha al 100 %. La barra
-- toma el alfa de este color, así el cliente decide si la unidad está a tope aunque la vida sea secreta.
Curves.fullHealthFades = {}

function Curves:FullHealthFade(fullAlpha)
  -- La misma opacidad que la última vez: sin montar la clave de texto (se pide en cada cambio de vida).
  if fullAlpha == self.lastFadeAlpha then
    return self.lastFadeCurve
  end
  local curve = self:BuildFullHealthFade(fullAlpha)
  self.lastFadeAlpha, self.lastFadeCurve = fullAlpha, curve
  return curve
end

function Curves:BuildFullHealthFade(fullAlpha)
  local key = string.format("%.3f", fullAlpha)
  local cached = self.fullHealthFades[key]
  if cached then
    return cached
  end
  local curve = C_CurveUtil.CreateColorCurve()
  curve:SetType(Enum.LuaCurveType.Linear)
  curve:AddPoint(0, CreateColor(1, 1, 1, 1))
  curve:AddPoint(FULL_HEALTH_START, CreateColor(1, 1, 1, 1))
  curve:AddPoint(1, CreateColor(1, 1, 1, fullAlpha))
  self.fullHealthFades[key] = curve
  return curve
end

function Curves:Percent()
  if not self.percent then
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(Enum.LuaCurveType.Linear)
    curve:AddPoint(0, 0)
    curve:AddPoint(1, 100)
    self.percent = curve
  end
  return self.percent
end
