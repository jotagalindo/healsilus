local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus_Tank/Core/Database.lua", "Arsilus_Tank/Frames/NamePlateThreat.lua", "Arsilus_Tank/Core/TankDiagnostics.lua",
}

local function FakeText()
  local text = { shown = true, points = {} }
  function text:SetFont(font, size, flags)
    self.font = { font, size, flags }
    return true
  end
  function text:ClearAllPoints()
    self.points = {}
  end
  function text:SetPoint(point, relativeTo, relativePoint, x, y)
    self.points[point] = { relativeTo, relativePoint, x, y }
  end
  function text:SetJustifyH(justify)
    self.justify = justify
  end
  function text:SetWordWrap(wrap)
    self.wordWrap = wrap
  end
  function text:SetText(value)
    self.text = value
  end
  function text:SetTextColor(red, green, blue, alpha)
    self.color = { red, green, blue, alpha }
  end
  function text:Show()
    self.shown = true
  end
  function text:Hide()
    self.shown = false
  end
  function text:IsShown()
    return self.shown
  end
  -- Como el cliente: sin anclas, o anclado a algo sin sitio en pantalla (noSpot), no tiene posición.
  function text:GetBottom()
    for _, point in pairs(self.points) do
      if type(point[1]) == "table" and point[1].noSpot then
        return nil
      end
      return 10
    end
    return nil
  end
  return text
end

-- Textura falsa (fondos de los textos): dónde se ancla, su tamaño, su color y si se ve.
local function FakeTexture()
  local texture = { shown = true, points = {} }
  function texture:SetColorTexture(red, green, blue, alpha)
    self.color = { red, green, blue, alpha }
  end
  function texture:ClearAllPoints()
    self.points = {}
  end
  function texture:SetPoint(point, relativeTo, relativePoint, x, y)
    self.points[point] = { relativeTo, relativePoint, x, y }
  end
  function texture:SetSize(width, height)
    self.size = { width, height }
  end
  function texture:SetShown(shown)
    self.shown = shown
  end
  function texture:Show()
    self.shown = true
  end
  function texture:Hide()
    self.shown = false
  end
  return texture
end

local function Plate()
  return { UnitFrame = { healthBar = { name = "bar" }, GetFrameLevel = function()
    return 5
  end } }
end

-- world.threat, tanking y status: lo que devuelve UnitDetailedThreatSituation para cada placa.
-- world.targets: a quién apunta cada placa ("party2", "player"...); names, classes, roles y players
-- describen a esas unidades. "nameplate1target" se resuelve con targets.nameplate1.
local function LoadThreat()
  local environment = Stubs.NewEnvironment()
  local world = {
    plates = {}, threat = {}, tanking = {}, status = {}, targets = {}, canAttack = true, inGroup = true, inRaid = false, members = 3,
    names = { player = "Arsilus", party1 = "Gromash", party2 = "Velenna" },
    classes = { player = "DRUID", party1 = "WARRIOR", party2 = "PRIEST" },
    roles = { party1 = "TANK" }, players = {}, health = 56, maxHealth = 100,
  }
  local createFrame = environment.CreateFrame
  environment.CreateFrame = function(...)
    local frame = createFrame(...)
    function frame:CreateFontString()
      return FakeText()
    end
    function frame:CreateTexture()
      return FakeTexture()
    end
    function frame:SetAllPoints(relativeTo)
      self.allPoints = relativeTo
    end
    function frame:SetFrameLevel(level)
      self.level = level
    end
    return frame
  end
  local function Resolve(unit)
    local base = string.match(unit, "^(.-)target$")
    if base and base ~= "" then
      return world.targets[base]
    end
    return unit
  end
  environment.C_NamePlate = {
    GetNamePlateForUnit = function(unit)
      return world.plates[unit]
    end,
  }
  environment.UnitDetailedThreatSituation = function(_, mob)
    local percent = world.threat[mob]
    if percent == nil then
      return
    end
    local tanking, status = world.tanking[mob], world.status[mob]
    if tanking == nil then
      tanking = false
    end
    return tanking, status or 1, percent, 0, 0
  end
  environment.UnitCanAttack = function()
    return world.canAttack
  end
  environment.IsInGroup = function()
    return world.inGroup
  end
  environment.IsInRaid = function()
    return world.inRaid
  end
  environment.GetNumGroupMembers = function()
    return world.members
  end
  environment.UnitGroupRolesAssigned = function(unit)
    return world.roles[Resolve(unit)] or "NONE"
  end
  environment.UnitExists = function(unit)
    return Resolve(unit) ~= nil
  end
  -- Las unidades del grupo son jugadores salvo players[unidad] = false; las placas (mobs), solo con
  -- players[placa] = true (un jugador enemigo en un campo de batalla).
  environment.UnitIsPlayer = function(unit)
    local resolved = Resolve(unit)
    if resolved ~= nil and string.match(resolved, "^nameplate%d+$") then
      return world.players[resolved] == true
    end
    return resolved ~= nil and world.players[resolved] ~= false
  end
  -- Como en mazmorras y bandas (secretIdentity): comparar el objetivo de un mob ("nameplate1target") da
  -- un secreto, y también su nombre.
  local function SecretTarget(unit)
    return world.secretIdentity and string.match(unit, "^nameplate%d+target$") ~= nil
  end
  environment.UnitIsUnit = function(unit, other)
    if SecretTarget(unit) or SecretTarget(other) then
      return Stubs.MakeSecret()
    end
    return Resolve(unit) == Resolve(other)
  end
  environment.UnitInParty = function(unit)
    local resolved = Resolve(unit)
    return resolved == "player" or (resolved ~= nil and string.find(resolved, "^party") ~= nil)
  end
  environment.UnitInRaid = function()
    return nil
  end
  environment.UnitName = function(unit)
    if SecretTarget(unit) then
      return Stubs.MakeSecret()
    end
    return world.names[Resolve(unit)]
  end
  -- Estado de amenaza de un miembro del grupo con el mob de una placa: 3 si el mob va a por él, 0 si el
  -- mob pelea con otro y nil si no pelea. secretThreat: llega secreto.
  environment.UnitThreatSituation = function(member, mob)
    if world.secretThreat then
      return Stubs.MakeSecret()
    end
    local target = world.targets[mob]
    if target == nil then
      return nil
    end
    return target == member and 3 or 0
  end
  environment.UnitClass = function(unit)
    local token = world.classes[Resolve(unit)]
    return token, token
  end
  environment.UnitHealth = function()
    return world.health
  end
  environment.UnitHealthMax = function()
    return world.maxHealth
  end
  environment.RAID_CLASS_COLORS = { PRIEST = { r = 1, g = 1, b = 1 }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
  local ns = Loader.LoadAddons(environment, FILES).tank
  ns.Profiles = { active = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {}) }
  environment.__state.inCombat = true
  return ns, environment, world
end

local function AddPlate(environment, world, unit, plate)
  world.plates[unit] = plate or Plate()
  environment.__fireEvent("NAME_PLATE_UNIT_ADDED", unit)
  return world.plates[unit].healsilusThreat
end

-- Cuenta las llamadas a owner[name] (una función del mundo falso o del módulo) sin cambiar lo que hace.
local function CountCalls(owner, name)
  local counter = { calls = 0 }
  local original = owner[name]
  owner[name] = function(...)
    counter.calls = counter.calls + 1
    return original(...)
  end
  return counter
end

-- string.format falso que, como el cliente, devuelve un secreto si le pasan uno.
local function SecretFormat(environment)
  environment.string = setmetatable({
    format = function(pattern, ...)
      for position = 1, select("#", ...) do
        if Stubs.IsSecret((select(position, ...))) then
          return Stubs.MakeSecret()
        end
      end
      return string.format(pattern, ...)
    end,
  }, { __index = string })
end

describe("NamePlateThreat percent", function()
  it("shows your threat % inside the health bar on the right, colored by how close you are to pulling", function()
    local ns, environment, world = LoadThreat()
    -- De serie va encima del nivel; aquí, dentro de la barra a la derecha y sin desplazamiento.
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "RIGHT", 0
    world.threat.nameplate1 = 34
    local indicator = AddPlate(environment, world, "nameplate1")
    local text = indicator.percentText
    assertTrue(text.shown)
    assertEquals(text.text, "34%")
    assertEquals(text.color, { 0.85, 0.85, 0.85, 0.85 })
    assertEquals(text.points.RIGHT, { world.plates.nameplate1.UnitFrame.healthBar, "RIGHT", -4, 0 })
    assertEquals(text.justify, "RIGHT")
    assertEquals(indicator.frame.level, 15)
    world.threat.nameplate1 = 61.4
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertEquals(text.text, "61%")
    assertEquals(text.color, { 1, 0.88, 0.2, 1 })
    world.threat.nameplate1 = 92
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertEquals(text.color, { 1, 0.55, 0.1, 1 })
    world.threat.nameplate1 = 100
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertEquals(text.text, "100%")
    assertEquals(text.color, { 1, 0.45, 0.45, 1 })
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 1, secret = 0, none = 0, unread = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("hides the % off its threat list, out of combat, on friendly plates and with the option off", function()
    local ns, environment, world = LoadThreat()
    local indicator = AddPlate(environment, world, "nameplate1")
    local text = indicator.percentText
    assertFalse(text.shown)
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 1, unread = 0 })
    world.threat.nameplate1 = 70
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    world.canAttack = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    world.canAttack = Stubs.MakeSecret()
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    ns.Profiles.active.plates.threat.show = false
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertFalse(text.shown)
    ns.Profiles.active.plates.threat.show = true
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    environment.__state.inCombat = false
    ns.Events:Fire("COMBAT_ENDED")
    assertFalse(text.shown)
  end)

  -- En el juego (2026-12-02, captura con nueve mobs iguales peleando con el grupo): solo salía el % en los
  -- mobs que te tenían en su lista; en los demás, nada. Un mob que pelea sin tenerte en su lista: 0 %.
  -- Uno que va a por ti: es tuyo (100 %), aunque el cliente aún no te liste.
  it("shows 0% on a fighting mob that has you off its list and 100% on one that goes for you", function()
    local ns, environment, world = LoadThreat()
    local fighting = { nameplate1 = true, nameplate2 = true }
    environment.UnitAffectingCombat = function(unit)
      return unit == "player" or fighting[unit] == true
    end
    world.targets.nameplate1 = "party1"
    world.targets.nameplate2 = "player"
    local first = AddPlate(environment, world, "nameplate1").percentText
    local second = AddPlate(environment, world, "nameplate2").percentText
    local idle = AddPlate(environment, world, "nameplate3").percentText
    assertTrue(first.shown)
    assertEquals(first.text, "0%")
    assertEquals(first.color, { 0.85, 0.85, 0.85, 0.85 })
    assertTrue(second.shown)
    assertEquals(second.text, "100%")
    assertEquals(second.color, { 1, 0.45, 0.45, 1 })
    -- Un mob que no pelea no lleva nada.
    assertFalse(idle.shown)
    -- En cuanto el cliente te pone en su lista, manda su número.
    world.threat.nameplate1 = 12
    ns.NamePlateThreat:UpdateAll()
    assertEquals(first.text, "12%")
    -- Lo que llega secreto no se da por hecho: un mob que no va a nadie del grupo y del que no se sabe si
    -- pelea, nada; uno que pelea sin saber a quién va, 0 %.
    world.threat.nameplate1 = nil
    world.targets.nameplate1 = "pet"
    fighting.nameplate1 = Stubs.MakeSecret()
    world.secretIdentity = true
    world.targets.nameplate2 = "nobody"
    ns.NamePlateThreat:UpdateAll()
    assertFalse(first.shown)
    assertTrue(second.shown)
    assertEquals(second.text, "0%")
    -- /ars diag sigue contando esas placas como fuera de su lista.
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 1, secret = 0, none = 2, unread = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  -- En el juego (2026-12-09): en una mazmorra, 35 de 36 placas sin tu %; en una banda, "nameplate6: secreto · 0 · no".
  -- El objetivo del mob comparado contigo es secreto y UnitAffectingCombat de la placa da falso aunque pelee: lo único
  -- que se sabe es a quién del grupo va (la amenaza de cada uno con el mob), lo mismo que pone el "» Nombre".
  it("shows 0% in a dungeon on a mob that hits someone else of the group, and 100% on one that hits you", function()
    local ns, environment, world = LoadThreat()
    environment.UnitAffectingCombat = function(unit)
      return unit == "player"
    end
    world.secretIdentity = true
    world.targets.nameplate1 = "party2"
    world.targets.nameplate2 = "player"
    local first = AddPlate(environment, world, "nameplate1")
    local second = AddPlate(environment, world, "nameplate2").percentText
    assertEquals(first.percentText.text, "0%")
    assertTrue(first.percentText.shown)
    assertEquals(first.targetText.text, "» Velenna")
    assertEquals(second.text, "100%")
    assertTrue(second.shown)
    -- El nombre ya buscó a quién va el mob en este repaso: tu % no vuelve a preguntar al grupo.
    local asked = CountCalls(environment, "UnitThreatSituation")
    ns.NamePlateThreat:UpdateAll()
    assertEquals(asked.calls, 2)
    -- Sin el nombre a la vista, tu % pregunta él solo, primero a quien tenía el mob.
    ns.Profiles.active.plates.target.show = false
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    asked.calls = 0
    ns.NamePlateThreat:UpdateAll()
    assertEquals(asked.calls, 2)
    assertEquals(first.percentText.text, "0%")
    assertFalse(first.targetText.shown)
    -- El mob deja de ir a por nadie del grupo: tu % se va.
    world.targets.nameplate1 = nil
    ns.NamePlateThreat:UpdateAll()
    assertFalse(first.percentText.shown)
    -- Sigue contando como fuera de su lista en /ars diag.
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 2, unread = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("writes a secret % and colors it by the readable threat status, never through a curve", function()
    local ns, environment, world = LoadThreat()
    SecretFormat(environment)
    -- Como en el juego: evaluar una curva con un secreto lo rechaza el cliente.
    environment.C_CurveUtil = {
      CreateColorCurve = function()
        error("Secret values are only allowed during untainted execution for this argument.")
      end,
    }
    world.threat.nameplate1 = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").percentText
    assertTrue(text.shown)
    assertTrue(Stubs.IsSecret(text.text))
    assertEquals(text.color, { 1, 0.55, 0.1, 1 })
    world.status.nameplate1 = 0
    ns.NamePlateThreat:UpdateAll()
    assertEquals(text.color, { 0.85, 0.85, 0.85, 0.85 })
    world.status.nameplate1 = 3
    ns.NamePlateThreat:UpdateAll()
    assertEquals(text.color, { 1, 0.45, 0.45, 1 })
    -- Estado secreto: manda "lo tienes tú", si se puede leer.
    world.status.nameplate1 = Stubs.MakeSecret()
    world.tanking.nameplate1 = true
    ns.NamePlateThreat:UpdateAll()
    assertEquals(text.color, { 1, 0.45, 0.45, 1 })
    world.tanking.nameplate1 = false
    ns.NamePlateThreat:UpdateAll()
    assertEquals(text.color, { 0.85, 0.85, 0.85, 0.85 })
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 1, none = 0, unread = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("lets the client pick the color when even who holds aggro is secret", function()
    local ns, environment, world = LoadThreat()
    SecretFormat(environment)
    local asked
    environment.CreateColor = function(red, green, blue, alpha)
      return { red, green, blue, alpha, GetRGBA = function(self)
        return self[1], self[2], self[3], self[4]
      end }
    end
    environment.C_CurveUtil = {
      EvaluateColorFromBoolean = function(value, yes, no)
        asked = value
        return yes
      end,
    }
    world.threat.nameplate1 = Stubs.MakeSecret()
    world.status.nameplate1 = Stubs.MakeSecret()
    world.tanking.nameplate1 = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").percentText
    assertTrue(text.shown)
    assertTrue(asked == world.tanking.nameplate1)
    assertEquals(text.color, { 1, 0.45, 0.45, 1 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("keeps the secret % in white and notes it once when the client refuses the color too", function()
    local ns, environment, world = LoadThreat()
    SecretFormat(environment)
    environment.CreateColor = function(red, green, blue, alpha)
      return { red, green, blue, alpha }
    end
    local calls = 0
    environment.C_CurveUtil = {
      EvaluateColorFromBoolean = function()
        calls = calls + 1
        error("Secret values are only allowed during untainted execution for this argument.")
      end,
    }
    world.threat.nameplate1 = Stubs.MakeSecret()
    world.status.nameplate1 = Stubs.MakeSecret()
    world.tanking.nameplate1 = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").percentText
    ns.NamePlateThreat:UpdateAll()
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertTrue(Stubs.IsSecret(text.text))
    assertEquals(text.color, { 1, 1, 1, 1 })
    assertEquals(calls, 1)
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Color")
  end)

  it("notes the failure once and hides the % when the client refuses the secret", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").percentText
    ns.NamePlateThreat:UpdateAll()
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Percent")
    assertEquals(#environment.__state.printed, 1)
  end)

  it("lets the text format the secret % itself when string.format refuses it", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = Stubs.MakeSecret()
    world.status.nameplate1 = 0
    local text = AddPlate(environment, world, "nameplate1").percentText
    -- Placa ya creada: su texto aprende a formatear dentro del cliente, como FontString:SetFormattedText.
    local formatted = {}
    function text:SetFormattedText(pattern, value)
      formatted[#formatted + 1] = { pattern, value }
      self.text = Stubs.MakeSecret()
    end
    ns.NamePlateThreat:UpdateAll()
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertTrue(Stubs.IsSecret(text.text))
    assertEquals(text.color, { 0.85, 0.85, 0.85, 0.85 })
    assertEquals(#formatted, 2)
    assertEquals(formatted[1][1], "%.0f%%")
    assertTrue(formatted[1][2] == world.threat.nameplate1)
    -- string.format solo se intentó (y se anotó) la primera vez.
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Percent")
  end)

  it("still says 100% when the client refuses to write the secret but you clearly hold aggro", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = Stubs.MakeSecret()
    world.status.nameplate1 = 3
    local text = AddPlate(environment, world, "nameplate1").percentText
    function text:SetFormattedText()
      error("Secret values are only allowed during untainted execution for this argument.")
    end
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertEquals(text.text, "100%")
    assertEquals(text.color, { 1, 0.45, 0.45, 1 })
    -- Estado secreto pero "lo tienes tú" legible.
    world.status.nameplate1 = Stubs.MakeSecret()
    world.tanking.nameplate1 = true
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertEquals(text.text, "100%")
    -- Sin aggro no se sabe cuánto llevas: no sale nada.
    world.tanking.nameplate1 = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    world.status.nameplate1 = 1
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(#ns.Diagnostics.errors, 2)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Percent")
    assertEquals(ns.Diagnostics.errors[2].context, "NamePlateThreat:PercentFormatted")
  end)
end)

-- Curvas de C_CurveUtil falsas: con ellas Curves.IsSupported() es cierto. percentOf decide qué
-- devuelve UnitHealthPercent.
local function WithCurves(environment, percentOf)
  local function NewCurve()
    local curve = {}
    function curve:SetType() end
    function curve:AddPoint() end
    return curve
  end
  environment.C_CurveUtil = { CreateColorCurve = NewCurve, CreateCurve = NewCurve }
  environment.Enum.LuaCurveType = { Linear = 0, Step = 1 }
  environment.CreateColor = function(red, green, blue, alpha)
    return { red, green, blue, alpha }
  end
  environment.UnitHealthPercent = function(unit, usePredicted, curve)
    return percentOf(unit, usePredicted, curve)
  end
  environment.string = setmetatable({
    format = function(pattern, ...)
      for position = 1, select("#", ...) do
        if Stubs.IsSecret((select(position, ...))) then
          return Stubs.MakeSecret()
        end
      end
      return string.format(pattern, ...)
    end,
  }, { __index = string })
end

describe("NamePlateThreat health", function()
  it("shows the health % in the middle of every plate, also out of combat and on friendly units", function()
    local ns, environment, world = LoadThreat()
    environment.__state.inCombat = false
    world.canAttack = false
    local indicator = AddPlate(environment, world, "nameplate1")
    local text = indicator.healthText
    assertTrue(text.shown)
    assertEquals(text.text, "56%")
    assertEquals(text.points.CENTER, { world.plates.nameplate1.UnitFrame.healthBar, "CENTER", 0, 0 })
    assertEquals(text.color, { 1, 1, 1, 1 })
    -- Tu % va solo anclado a la barra, sin ancho máximo (puede ser secreto y el cliente no lo mide);
    -- el nombre de a quién pega va debajo de la barra (de serie, 4 px más abajo que el margen de 2).
    assertEquals(indicator.percentText.points.LEFT, nil)
    assertFalse(indicator.percentText.wordWrap)
    assertEquals(indicator.targetText.points.TOP, { world.plates.nameplate1.UnitFrame.healthBar, "BOTTOM", 0, -6 })
    world.health = 12.6
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertEquals(text.text, "13%")
    assertEquals(text.font[2], 10)
    ns.Profiles.active.plates.health.show = false
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertFalse(text.shown)
  end)

  it("lets the client write a secret health % and hides it without curves", function()
    local ns, environment, world = LoadThreat()
    world.health = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").healthText
    assertFalse(text.shown)
    local asked
    WithCurves(environment, function(unit, usePredicted, curve)
      asked = { unit, usePredicted, curve == ns.Curves:Percent() }
      return Stubs.MakeSecret()
    end)
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertTrue(text.shown)
    assertTrue(Stubs.IsSecret(text.text))
    assertEquals(asked, { "nameplate1", true, true })
  end)

  it("notes once when the client refuses the secret and then only shows readable health", function()
    local ns, environment, world = LoadThreat()
    WithCurves(environment, function()
      error("secret refused")
    end)
    local text = AddPlate(environment, world, "nameplate1").healthText
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertEquals(text.text, "56%")
    assertTrue(text.shown)
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Health")
  end)
end)

describe("NamePlateThreat loose mob", function()
  it("names the teammate a loose mob is hitting, below the bar, and nothing on the tank", function()
    local _, environment, world = LoadThreat()
    world.targets.nameplate1 = "party2"
    local indicator = AddPlate(environment, world, "nameplate1")
    local text = indicator.targetText
    assertTrue(text.shown)
    assertEquals(text.text, "» Velenna")
    assertEquals(text.color, { 1, 1, 1, 1 })
    assertEquals(text.points.TOP, { world.plates.nameplate1.UnitFrame.healthBar, "BOTTOM", 0, -6 })
    assertEquals(text.justify, "CENTER")
    world.targets.nameplate1 = "party1"
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertFalse(text.shown)
  end)

  it("says nothing when the mob is on you and always says who it hits when nobody has the tank role", function()
    local ns, environment, world = LoadThreat()
    world.targets.nameplate1 = "player"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertFalse(text.shown)
    world.roles = {}
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    world.targets.nameplate1 = "party1"
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertEquals(text.text, "» Gromash")
    assertEquals(text.color, { 0.78, 0.61, 0.43, 1 })
  end)

  it("stays quiet solo, on pets, with the option off and when who it hits is secret", function()
    local ns, environment, world = LoadThreat()
    world.targets.nameplate1 = "party2"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertTrue(text.shown)
    world.inGroup = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    world.inGroup = true
    world.players.party2 = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    world.players.party2 = nil
    ns.Profiles.active.plates.target.show = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    ns.Profiles.active.plates.target.show = true
    world.secretThreat = true
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  -- En el juego (2026-12-03, mazmorra): los mobs pegaban a otros del grupo que no eran el tanque y no salía
  -- ningún nombre. En mazmorras comparar el objetivo del mob contigo da un secreto, y su nombre también.
  it("names who a mob hits in a dungeon, where the mob's target and its name come secret", function()
    local _, environment, world = LoadThreat()
    world.secretIdentity = true
    world.targets.nameplate1 = "party2"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertTrue(text.shown)
    assertEquals(text.text, "» Velenna")
    assertEquals(text.color, { 1, 1, 1, 1 })
    world.targets.nameplate1 = "party1"
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertFalse(text.shown)
    world.targets.nameplate1 = "player"
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertFalse(text.shown)
  end)

  it("names who a mob hits in a raid, among the raid units", function()
    local _, environment, world = LoadThreat()
    world.secretIdentity = true
    world.inRaid, world.members = true, 5
    world.roles = { raid1 = "TANK" }
    world.names.raid4, world.classes.raid4 = "Tirande", "PRIEST"
    world.targets.nameplate1 = "raid4"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertTrue(text.shown)
    assertEquals(text.text, "» Tirande")
    world.targets.nameplate1 = "raid1"
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertFalse(text.shown)
  end)

  -- Compañeros rusos (2026-12-10): el texto lleva la fuente de serie, que tiene que traer el cirílico.
  it("names a teammate with a Cyrillic name in a font that shows it", function()
    local _, environment, world = LoadThreat()
    world.names.party2 = "Владимир"
    world.targets.nameplate1 = "party2"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertTrue(text.shown)
    assertEquals(text.text, "» Владимир")
    assertTrue(Stubs.FontShows(text.font[1], "Владимир"), tostring(text.font[1]))
  end)

  it("names the tank, the others and you as each of the three options says", function()
    local ns, environment, world = LoadThreat()
    local target = ns.Profiles.active.plates.target
    local text = AddPlate(environment, world, "nameplate1").targetText
    -- Para cada caso: a quién va el mob y qué se ve con { al tanque, a los demás, a ti }.
    local cases = {
      { "party1", { false, true, false }, nil }, { "party1", { true, false, false }, "» Gromash" },
      { "party2", { true, false, true }, nil }, { "party2", { false, true, false }, "» Velenna" },
      { "player", { true, true, false }, nil }, { "player", { false, false, true }, "» Arsilus" },
    }
    for _, case in ipairs(cases) do
      world.targets.nameplate1 = case[1]
      target.onTank, target.onOthers, target.onMe = case[2][1], case[2][2], case[2][3]
      ns.NamePlateThreat:UpdateAll()
      local label = case[1] .. " " .. tostring(case[3])
      assertEquals(text.shown, case[3] ~= nil, label)
      if case[3] then
        assertEquals(text.text, case[3], label)
      end
    end
    -- Tu nombre, en el color de tu clase.
    local red, green, blue = ns.Media.ClassColor("DRUID")
    assertEquals(text.color, { red, green, blue, 1 })
    -- Con el rol de tanque sigues siendo tú: cuenta la opción de ti.
    world.roles = { player = "TANK" }
    target.onTank, target.onMe = true, false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("names the tank of a raid by role, and anyone with no tank in the group as one of the others", function()
    local ns, environment, world = LoadThreat()
    local target = ns.Profiles.active.plates.target
    target.onTank, target.onOthers = true, false
    world.inRaid, world.members = true, 2
    world.roles = { raid2 = "TANK" }
    world.names.raid2, world.classes.raid2 = "Tirande", "PRIEST"
    world.targets.nameplate1 = "raid2"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertTrue(text.shown)
    assertEquals(text.text, "» Tirande")
    world.roles = {}
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    target.onOthers = true
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
  end)

  it("does not even look at who the mob hits when none of the three is chosen", function()
    local ns, environment, world = LoadThreat()
    local target = ns.Profiles.active.plates.target
    target.onTank, target.onOthers, target.onMe = false, false, false
    local lookups = 0
    local attacked = ns.NamePlateThreat.AttackedMember
    ns.NamePlateThreat.AttackedMember = function(...)
      lookups = lookups + 1
      return attacked(...)
    end
    -- Con tu % legible: sin él, tu % sí busca a quién va el mob (OffListPercent).
    world.threat.nameplate1 = 40
    world.targets.nameplate1 = "party2"
    local text = AddPlate(environment, world, "nameplate1").targetText
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertFalse(text.shown)
    assertEquals(lookups, 0)
  end)
end)

describe("NamePlateThreat layout", function()
  it("moves, nudges and resizes each text as the profile says", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = 70
    local indicator = AddPlate(environment, world, "nameplate1")
    local bar = world.plates.nameplate1.UnitFrame.healthBar
    local plates = ns.Profiles.active.plates
    plates.threat.position, plates.threat.x, plates.threat.y, plates.threat.size = "TOPLEFT", 3, -2, 14
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    local text = indicator.percentText
    assertEquals(text.points.TOPLEFT, { bar, "TOPLEFT", 7, -2 })
    assertEquals(text.font, { ns.Media.DEFAULT_FONT, 14, "OUTLINE" })
    assertEquals(text.justify, "LEFT")
    -- Un % nunca lleva segundo anclaje.
    assertEquals(text.points.TOPRIGHT, nil)
    assertEquals(text.points.RIGHT, nil)
    assertTrue(text.shown)
    assertEquals(text.text, "70%")
    plates.threat.position, plates.threat.x, plates.threat.y = "RIGHT", 0, 0
    plates.health.position, plates.health.y = "BOTTOM", 3
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.healthText.points.BOTTOM, { bar, "BOTTOM", 0, 3 })
    assertEquals(indicator.healthText.points.CENTER, nil)
    assertEquals(indicator.healthText.justify, "CENTER")
    assertEquals(text.points.RIGHT, { bar, "RIGHT", -4, 0 })
    assertEquals(text.points.LEFT, nil)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("stops a name inside the bar before the middle text, using only points of the bar", function()
    local ns, environment, world = LoadThreat()
    local indicator = AddPlate(environment, world, "nameplate1")
    local bar = world.plates.nameplate1.UnitFrame.healthBar
    local plates = ns.Profiles.active.plates
    plates.threat.position, plates.threat.y = "RIGHT", 0
    plates.target.position, plates.target.y = "LEFT", 1
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    local name = indicator.targetText
    assertEquals(name.points.LEFT, { bar, "LEFT", 4, 1 })
    -- Hueco para el % de vida del centro (tamaño 10 → 13 px) además del margen.
    assertEquals(name.points.RIGHT, { bar, "CENTER", -17, 1 })
    plates.health.size = 20
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(name.points.RIGHT, { bar, "CENTER", -30, 1 })
    -- Sin texto en el centro pero con tu % al otro lado: hasta el centro de la barra.
    plates.health.show = false
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(name.points.RIGHT, { bar, "CENTER", -4, 1 })
    -- Solo en su fila: hasta el otro borde.
    plates.threat.position = "BOTTOMRIGHT"
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(name.points.RIGHT, { bar, "RIGHT", -4, 1 })
    -- Los % nunca se limitan ni se anclan a otro texto.
    plates.health.show, plates.health.position = true, "LEFT"
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.healthText.points.LEFT, { bar, "LEFT", 4, 0 })
    assertEquals(indicator.healthText.points.RIGHT, nil)
    assertEquals(indicator.percentText.points.BOTTOMRIGHT, { bar, "BOTTOMRIGHT", -4, 0 })
    assertEquals(indicator.percentText.points.BOTTOMLEFT, nil)
  end)

  it("puts a text above, below or beside the bar without limiting the ones inside", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = 70
    local indicator = AddPlate(environment, world, "nameplate1")
    local bar = world.plates.nameplate1.UnitFrame.healthBar
    local plates = ns.Profiles.active.plates
    plates.health.position, plates.health.x = "ABOVE", 3
    plates.threat.position, plates.threat.y = "OUTSIDE_RIGHT", 1
    plates.target.position, plates.target.y = "OUTSIDE_LEFT", 0
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.healthText.points.BOTTOM, { bar, "TOP", 3, 2 })
    assertEquals(indicator.healthText.justify, "CENTER")
    assertEquals(indicator.percentText.points.LEFT, { bar, "RIGHT", 4, 1 })
    assertEquals(indicator.percentText.points.RIGHT, nil)
    assertEquals(indicator.percentText.justify, "LEFT")
    assertEquals(indicator.targetText.points.RIGHT, { bar, "LEFT", -4, 0 })
    assertEquals(indicator.targetText.justify, "RIGHT")
    -- Con el % de vida fuera y el nombre a la izquierda dentro, el nombre llega al centro de la barra.
    plates.threat.position, plates.threat.y = "RIGHT", 0
    plates.target.position = "LEFT"
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.percentText.points.RIGHT, { bar, "RIGHT", -4, 0 })
    assertEquals(indicator.targetText.points.RIGHT, { bar, "CENTER", -4, 0 })
    assertEquals(indicator.percentText.text, "70%")
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("re-places recycled plates after a change and follows the active profile", function()
    local ns, environment, world = LoadThreat()
    local plate = Plate()
    local bar = plate.UnitFrame.healthBar
    local indicator = AddPlate(environment, world, "nameplate1", plate)
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    ns.Profiles.active.plates.health.size = 18
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.healthText.font[2], 10)
    AddPlate(environment, world, "nameplate2", plate)
    assertEquals(indicator.healthText.font[2], 18)
    ns.Profiles.active = ns.Database.NormalizeProfile({ plates = { health = { size = 7, position = "LEFT" } } }, {})
    ns.Events:Fire("PROFILE_CHANGED")
    assertEquals(indicator.healthText.font[2], 7)
    assertEquals(indicator.healthText.points.LEFT, { bar, "LEFT", 4, 0 })
    assertEquals(indicator.healthText.justify, "LEFT")
  end)

  it("notes it when the client refuses to place the texts and leaves that plate alone", function()
    local ns, environment, world = LoadThreat()
    ns.NamePlateThreat.LayoutTexts = function()
      error("anchor refused")
    end
    AddPlate(environment, world, "nameplate1")
    assertEquals(ns.NamePlateThreat:Count(), 0)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Layout")
  end)
end)

describe("NamePlateThreat backgrounds and level box", function()
  it("puts an optional dark background behind each text, sized without measuring secret text", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = 70
    world.targets.nameplate1 = "party2"
    local indicator = AddPlate(environment, world, "nameplate1")
    local backgrounds = indicator.backgrounds
    -- De serie, detrás de tu % y del nombre, no del % de vida.
    assertTrue(backgrounds.threat.shown)
    assertTrue(backgrounds.target.shown)
    assertFalse(backgrounds.health.shown)
    assertEquals(backgrounds.threat.color, { 0, 0, 0, 0.6 })
    local plates = ns.Profiles.active.plates
    plates.threat.background, plates.target.background = false, false
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertFalse(backgrounds.threat.shown)
    assertFalse(backgrounds.target.shown)
    plates.threat.position = "RIGHT"
    plates.health.background, plates.threat.background, plates.target.background = true, true, true
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertTrue(backgrounds.health.shown)
    assertTrue(backgrounds.threat.shown)
    assertTrue(backgrounds.target.shown)
    -- Detrás de un %: ancho de "100%" con su tamaño (10 → 28 px) más el margen, pegado a su punto.
    assertEquals(backgrounds.threat.size, { 32, 14 })
    assertEquals(backgrounds.threat.points.RIGHT, { indicator.percentText, "RIGHT", 2, 0 })
    assertEquals(backgrounds.health.points.CENTER, { indicator.healthText, "CENTER", 0, 0 })
    -- Detrás del nombre (legible): ajustado al texto.
    assertEquals(backgrounds.target.points.TOPLEFT, { indicator.targetText, "TOPLEFT", -2, 2 })
    assertEquals(backgrounds.target.points.BOTTOMRIGHT, { indicator.targetText, "BOTTOMRIGHT", 2, -2 })
    -- Arriba a la izquierda, el fondo sobresale hacia arriba y hacia la izquierda.
    plates.threat.position, plates.threat.size = "TOPLEFT", 14
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(backgrounds.threat.points.TOPLEFT, { indicator.percentText, "TOPLEFT", -2, 2 })
    assertEquals(backgrounds.threat.size, { 43, 18 })
    -- Sin texto no hay fondo (sin dato del cliente y sin pegar a nadie del grupo, tu % no sale).
    world.threat.nameplate1 = nil
    world.targets.nameplate1 = nil
    ns.NamePlateThreat:UpdateAll()
    assertFalse(indicator.percentText.shown)
    assertFalse(backgrounds.threat.shown)
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assertFalse(backgrounds.health.shown)
    assertFalse(backgrounds.target.shown)
    -- Una placa que vuelve tras quitarse recupera su fondo (no se queda con el estado de antes).
    world.threat.nameplate1 = 70
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assertTrue(backgrounds.threat.shown)
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assertFalse(backgrounds.threat.shown)
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assertTrue(backgrounds.threat.shown)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("puts a text just above the level box, found by the level it shows, or where it usually is", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1, world.threat.nameplate2 = 100, 100
    local level = 50
    environment.UnitLevel = function()
      return level
    end
    local plate = Plate()
    plate.UnitFrame.healthBar.GetWidth = function()
      return 130
    end
    local levelBox = { GetWidth = function()
      return 20
    end }
    local levelText = {
      GetObjectType = function()
        return "FontString"
      end,
      GetText = function()
        return "50"
      end,
      GetParent = function()
        return levelBox
      end,
    }
    local secretText = {
      GetObjectType = function()
        return "FontString"
      end,
      GetText = function()
        return Stubs.MakeSecret()
      end,
    }
    plate.UnitFrame.GetRegions = function()
      return secretText
    end
    plate.UnitFrame.GetChildren = function()
      return { GetRegions = function()
        return levelText
      end }
    end
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "ABOVE_LEVEL", 0
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    local indicator = AddPlate(environment, world, "nameplate1", plate)
    assertEquals(indicator.percentText.points.BOTTOM, { levelBox, "TOP", 0, 6 })
    assertEquals(indicator.percentText.justify, "CENTER")
    assertEquals(indicator.percentText.text, "100%")
    assertEquals({ ns.NamePlateThreat:LevelSummary() }, { 1, 1 })
    -- Sin recuadro que encontrar (nivel "??"): encima de donde suele estar, a la derecha de la barra.
    level = -1
    local otherPlate = Plate()
    local other = AddPlate(environment, world, "nameplate2", otherPlate)
    assertEquals(other.percentText.points.BOTTOM, { otherPlate.UnitFrame.healthBar, "TOPRIGHT", 14, 6 })
    assertEquals({ ns.NamePlateThreat:LevelSummary() }, { 1, 2 })
    -- Se puede afinar con el desplazamiento.
    ns.Profiles.active.plates.threat.x, ns.Profiles.active.plates.threat.y = -3, 4
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.percentText.points.BOTTOM, { levelBox, "TOP", -3, 10 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("records once a level search the client refuses and finds no level box", function()
    local ns, environment = LoadThreat()
    environment.UnitLevel = function()
      return 50
    end
    local plate = Plate()
    plate.UnitFrame.GetRegions = function()
      error("forbidden frame", 0)
    end
    for _ = 1, 3 do
      assertEquals(ns.NamePlateThreat.LevelRegionOf(plate, "nameplate1", plate.UnitFrame.healthBar), nil)
    end
    assertEquals(ns.Diagnostics.errors, { { context = "NamePlateThreat:LevelText", message = "forbidden frame" } })
  end)
end)

describe("NamePlateThreat plates", function()
  it("reuses the indicator of a recycled plate and forgets removed plates", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = 40
    local plate = Plate()
    local first = AddPlate(environment, world, "nameplate1", plate)
    assertEquals(ns.NamePlateThreat:Count(), 1)
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assertEquals(ns.NamePlateThreat:Count(), 0)
    assertFalse(first.percentText.shown)
    assertFalse(first.healthText.shown)
    world.plates.nameplate1 = nil
    world.threat.nameplate2 = 85
    local second = AddPlate(environment, world, "nameplate2", plate)
    assertTrue(first == second)
    assertEquals(second.unit, "nameplate2")
    assertEquals(second.percentText.text, "85%")
  end)

  it("skips plates the client keeps to itself", function()
    local ns, environment = LoadThreat()
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate3")
    assertEquals(ns.NamePlateThreat:Count(), 0)
  end)

  it("notes it when the client refuses a frame on a plate and leaves that plate alone", function()
    local ns, environment, world = LoadThreat()
    environment.CreateFrame = function()
      error("plate is protected")
    end
    AddPlate(environment, world, "nameplate1")
    assertEquals(ns.NamePlateThreat:Count(), 0)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Build")
  end)

  -- En el juego (2026-12-08, mazmorra): casi todas las placas "fuera de su lista" aunque el tooltip del mob diera tu
  -- amenaza. La línea dice qué responde cada pregunta ahora, por placa y con tu objetivo, sin comparar secretos.
  it("tells /ars diag what each threat question answers right now for the plates in sight and your target", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate2 = 34.6
    world.targets.nameplate1 = "party1"
    AddPlate(environment, world, "nameplate2")
    AddPlate(environment, world, "nameplate1")
    -- Sin objetivo (en este mundo falso "target" existe siempre).
    local hasTarget = false
    local baseExists = environment.UnitExists
    environment.UnitExists = function(unit)
      if unit == "target" then
        return hasTarget
      end
      return baseExists(unit)
    end
    environment.UnitAffectingCombat = function(unit)
      if unit == "target" then
        return Stubs.MakeSecret()
      end
      return unit == "nameplate1"
    end
    assertEquals(ns.TankDiagnostics.ThreatNowLine(), "Threat now (your % · your status · the mob fights):"
      .. " nameplate1: nothing · 0 · yes; nameplate2: 35 · nothing · no")
    -- Con un enemigo de objetivo también sale, después de las placas; los secretos se dicen sin leerlos.
    hasTarget = true
    world.threat.target = Stubs.MakeSecret()
    assertEquals(ns.TankDiagnostics.ThreatNowLine(), "Threat now (your % · your status · the mob fights):"
      .. " nameplate1: nothing · 0 · yes; nameplate2: 35 · nothing · no; target: secret · nothing · secret")
    assertEquals(ns.TankDiagnostics.Lines()[4], ns.TankDiagnostics.ThreatNowLine())
    -- Sin placas ni objetivo, no hay línea.
    hasTarget = false
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate2")
    assertEquals(ns.TankDiagnostics.ThreatNowLine(), nil)
  end)

  it("shows your % on every enemy plate of a pull and still counts them in /ars diag after they die", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1, world.threat.nameplate2, world.threat.nameplate3 = 100, 35, 60
    local first = AddPlate(environment, world, "nameplate1")
    local second = AddPlate(environment, world, "nameplate2")
    local third = AddPlate(environment, world, "nameplate3")
    assertEquals(first.percentText.text, "100%")
    assertEquals(second.percentText.text, "35%")
    assertEquals(third.percentText.text, "60%")
    assertTrue(first.percentText.shown and second.percentText.shown and third.percentText.shown)
    assertEquals(ns.NamePlateThreat:EnemyCount(), 3)
    -- Al morir, el cliente quita las placas: lo que se vio en el combate no se pierde.
    for _, unit in ipairs({ "nameplate1", "nameplate2", "nameplate3" }) do
      world.threat[unit] = nil
      ns.NamePlateThreat:UpdateAll()
      environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", unit)
    end
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertEquals(ns.NamePlateThreat:EnemyCount(), 0)
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 3, secret = 0, none = 0, unread = 0 })
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: yes · enemy plates in sight: 0"
      .. " · last combat: 3 enemy plates, your % readable on 3, secret on 0, not on its list on 0,"
      .. " never refreshed on 0")
    -- El siguiente combate empieza de cero.
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 0, unread = 0 })
  end)

  -- Como el cliente: cada marco recibe el evento por separado y el fallo de uno no corta a los demás.
  local function FireEachFrame(environment, event)
    for _, frame in ipairs(environment.__state.frames) do
      if frame.events[event] and frame.scripts.OnEvent then
        pcall(frame.scripts.OnEvent, frame, event)
      end
    end
  end

  it("starts its clock from its own combat-start event, without the event bus", function()
    local ns = LoadThreat()
    local ticker = ns.NamePlateThreat.ticker
    assertEquals(ticker.scripts.OnUpdate, nil)
    ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_DISABLED")
    assertTrue(ticker.scripts.OnUpdate ~= nil)
  end)

  it("shows 100% on three mobs hitting you whose plates were up before the pull", function()
    local ns, environment, world = LoadThreat()
    world.inGroup = false
    environment.__state.inCombat = false
    local texts = {}
    for _, unit in ipairs({ "nameplate1", "nameplate2", "nameplate3" }) do
      texts[unit] = AddPlate(environment, world, unit).percentText
      assertFalse(texts[unit].shown)
      world.threat[unit], world.tanking[unit], world.status[unit] = 100, true, 3
    end
    -- Otro módulo falla al empezar el combate: el bus de eventos no llega a avisar a los siguientes.
    ns.Events:Register("COMBAT_STARTED", function()
      error("another module failed")
    end)
    -- Como en el juego: al llegar PLAYER_REGEN_DISABLED ya estás en combate, pero aún sin bloqueo.
    environment.UnitAffectingCombat = function(unit)
      return unit == "player"
    end
    FireEachFrame(environment, "PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    -- Solo cambia la lista de amenaza del mob al que pegas.
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 1, secret = 0, none = 0, unread = 2 })
    -- El repaso llega en el siguiente fotograma y pone al día los otros dos.
    local tick = ns.NamePlateThreat.ticker.scripts.OnUpdate
    tick(ns.NamePlateThreat.ticker, 0.01)
    for _, unit in ipairs({ "nameplate1", "nameplate2", "nameplate3" }) do
      assertTrue(texts[unit].shown)
      assertEquals(texts[unit].text, "100%")
    end
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 3, secret = 0, none = 0, unread = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("counts in /ars diag the enemy plates that were never refreshed in combat", function()
    local ns, environment, world = LoadThreat()
    environment.__state.inCombat = false
    environment.UnitCanAttack = function(_, unit)
      return unit ~= "nameplate3"
    end
    AddPlate(environment, world, "nameplate1")
    AddPlate(environment, world, "nameplate2")
    AddPlate(environment, world, "nameplate3")
    environment.__state.inCombat = true
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    -- Dos de enemigo, ninguna repasada aún; la amiga no cuenta.
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 0, unread = 2 })
  end)

  it("shows the % when a threat update arrives just before the combat lockdown starts", function()
    local _, environment, world = LoadThreat()
    environment.__state.inCombat = false
    local inCombat = false
    environment.UnitAffectingCombat = function(unit)
      return unit == "player" and inCombat
    end
    world.threat.nameplate1 = 100
    local text = AddPlate(environment, world, "nameplate1").percentText
    assertFalse(text.shown)
    inCombat = true
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertTrue(text.shown)
    assertEquals(text.text, "100%")
    -- Si llega secreto, no se da por hecho.
    inCombat = Stubs.MakeSecret()
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertFalse(text.shown)
  end)

  it("keeps refreshing the other plates when one of them fails, and notes the failure once", function()
    local ns, environment, world = LoadThreat()
    environment.UnitCanAttack = function(_, unit)
      if unit == "nameplate2" then
        error("plate refused")
      end
      return true
    end
    world.threat.nameplate1, world.threat.nameplate3 = 20, 30
    local first = AddPlate(environment, world, "nameplate1").percentText
    AddPlate(environment, world, "nameplate2")
    local third = AddPlate(environment, world, "nameplate3").percentText
    world.threat.nameplate1, world.threat.nameplate3 = 45, 70
    ns.NamePlateThreat:UpdateAll()
    ns.NamePlateThreat:UpdateAll()
    assertEquals(first.text, "45%")
    assertEquals(third.text, "70%")
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Update")
  end)

  it("keeps a plate recycled for another mob when the old mob's removal arrives late", function()
    local ns, environment, world = LoadThreat()
    local plate = Plate()
    world.threat.nameplate1, world.threat.nameplate2 = 40, 75
    local indicator = AddPlate(environment, world, "nameplate1", plate)
    -- Otras tres placas a la vista: no se tocan.
    for position = 3, 5 do
      world.threat["nameplate" .. position] = 100
      AddPlate(environment, world, "nameplate" .. position)
    end
    -- El cliente da la placa a otro mob antes de avisar de que la quita del primero.
    AddPlate(environment, world, "nameplate2", plate)
    assertEquals(ns.NamePlateThreat.indicators.nameplate1, nil)
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assertEquals(indicator.unit, "nameplate2")
    assertEquals(ns.NamePlateThreat:Count(), 4)
    world.threat.nameplate2 = 90
    ns.NamePlateThreat:UpdateAll()
    assertTrue(indicator.percentText.shown)
    assertEquals(indicator.percentText.text, "90%")
    for position = 3, 5 do
      assertEquals(world.plates["nameplate" .. position].healsilusThreat.percentText.text, "100%")
    end
    -- Dos mobs distintos en la misma placa cuentan como dos en /ars diag.
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 5, secret = 0, none = 0, unread = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("picks up plates it was never told about and drops stale ones when combat starts", function()
    local ns, environment, world = LoadThreat()
    local seen, stale = Plate(), Plate()
    function seen:GetUnit()
      return "nameplate4"
    end
    world.threat.nameplate4 = 55
    AddPlate(environment, world, "nameplate5", stale)
    -- nameplate4 ya estaba a la vista (por ejemplo tras /reload) y no llegó su ADDED; nameplate5 se fue
    -- sin REMOVED.
    world.plates.nameplate4 = seen
    world.plates.nameplate5 = nil
    environment.C_NamePlate.GetNamePlates = function()
      return { seen }
    end
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertEquals(ns.NamePlateThreat:Count(), 1)
    assertTrue(ns.NamePlateThreat.indicators.nameplate4 == seen.healsilusThreat)
    ns.NamePlateThreat:UpdateAll()
    assertEquals(seen.healsilusThreat.percentText.text, "55%")
    assertFalse(stale.healsilusThreat.healthText.shown)
    -- Y al entrar al mundo, igual.
    ns.NamePlateThreat.indicators = {}
    environment.__fireEvent("PLAYER_ENTERING_WORLD")
    assertEquals(ns.NamePlateThreat:Count(), 1)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  -- Placa que sabe decir de qué unidad es, como las de Blizzard.
  local function PlateOf(unit)
    local plate = Plate()
    function plate:GetUnit()
      return unit
    end
    return plate
  end

  it("picks up in the middle of a fight the plate of a mob whose plate notice never arrived", function()
    local ns, environment, world = LoadThreat()
    world.inGroup = false
    local first = PlateOf("nameplate1")
    local onScreen = { first }
    environment.C_NamePlate.GetNamePlates = function()
      return onScreen
    end
    world.threat.nameplate1 = 100
    AddPlate(environment, world, "nameplate1", first)
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    -- Se suma otro mob y te pega, pero el aviso de su placa no llega (o llega desordenado).
    local joiner = PlateOf("nameplate2")
    world.plates.nameplate2 = joiner
    onScreen[2] = joiner
    world.threat.nameplate2 = 100
    local tick = ns.NamePlateThreat.ticker.scripts.OnUpdate
    tick(ns.NamePlateThreat.ticker, 0.3)
    local indicator = joiner.healsilusThreat
    assertTrue(indicator ~= nil)
    assertTrue(indicator.percentText.shown)
    assertEquals(indicator.percentText.text, "100%")
    local summary, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
    assertEquals(summary, { readable = 1, secret = 0, none = 0, unread = 0 })
    assertEquals(recovered, 1)
    assertEquals(unplaced, 0)
    assertEquals(ns.TankDiagnostics.PlateJoinLine(), "Nameplates that showed up mid-fight in the last combat: 1,"
      .. " your % readable on 1, secret on 0, not on its list on 0, never refreshed on 0"
      .. " · plates picked up without notice: 1 · your % with no spot on screen on 0")
    -- Los siguientes repasos ya no tienen nada que recoger.
    tick(ns.NamePlateThreat.ticker, 0.3)
    assertEquals(select(2, ns.NamePlateThreat:JoinedSummary()), 1)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("counts apart in /ars diag the plates of mobs that join a fight already under way", function()
    local ns, environment, world = LoadThreat()
    world.inGroup = false
    world.threat.nameplate1 = 100
    AddPlate(environment, world, "nameplate1")
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    -- Se suman tres: uno te pega, otro aún no te tiene en su lista y el tercero tiene la barra sin sitio en
    -- pantalla (tu % se escribe, pero no se vería).
    world.threat.nameplate2, world.threat.nameplate4 = 60, 100
    AddPlate(environment, world, "nameplate2")
    AddPlate(environment, world, "nameplate3")
    local hidden = Plate()
    hidden.UnitFrame.healthBar.noSpot = true
    AddPlate(environment, world, "nameplate4", hidden)
    local summary, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
    assertEquals(summary, { readable = 2, secret = 0, none = 1, unread = 0 })
    assertEquals(recovered, 0)
    assertEquals(unplaced, 1)
    -- La de antes del combate aún no se ha repasado (el primer repaso llega en el siguiente fotograma).
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 2, secret = 0, none = 1, unread = 1 })
    -- Un combate nuevo empieza la cuenta de cero.
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    summary, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
    assertEquals(summary, { readable = 0, secret = 0, none = 0, unread = 0 })
    assertEquals(unplaced, 0)
  end)

  -- Marco interior de una placa, como los que Blizzard reparte: su barra de vida y un recuadro del nivel
  -- que dice "50".
  local function UnitFrameWithLevel()
    local bar = { GetWidth = function()
      return 130
    end }
    local levelBox = { GetWidth = function()
      return 20
    end }
    local levelText = {
      GetObjectType = function()
        return "FontString"
      end,
      GetText = function()
        return "50"
      end,
      GetParent = function()
        return levelBox
      end,
    }
    local unitFrame = { healthBar = bar }
    unitFrame.GetRegions = function()
      return levelText
    end
    return unitFrame, bar, levelBox
  end

  it("follows the inner frame Blizzard hands a plate each time a mob joins the fight", function()
    local ns, environment, world = LoadThreat()
    environment.UnitLevel = function()
      return 50
    end
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "ABOVE_LEVEL", 0
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    world.threat.nameplate1, world.threat.nameplate2, world.threat.nameplate3 = 100, 100, 100
    local plate = {}
    local firstFrame, firstBar, firstBox = UnitFrameWithLevel()
    plate.UnitFrame = firstFrame
    local indicator = AddPlate(environment, world, "nameplate1", plate)
    assertEquals(indicator.percentText.points.BOTTOM, { firstBox, "TOP", 0, 6 })
    assertEquals(indicator.healthText.points.CENTER, { firstBar, "CENTER", 0, 0 })
    -- Muere el mob y Blizzard devuelve el marco interior. Se suma otro mob a la pelea y la misma placa
    -- recibe otro marco: los textos se anclan al nuevo (antes seguían en el viejo, escondido o en otra placa).
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    world.plates.nameplate1 = nil
    local secondFrame, secondBar, secondBox = UnitFrameWithLevel()
    plate.UnitFrame = secondFrame
    AddPlate(environment, world, "nameplate2", plate)
    assertEquals(indicator.percentText.points.BOTTOM, { secondBox, "TOP", 0, 6 })
    assertEquals(indicator.healthText.points.CENTER, { secondBar, "CENTER", 0, 0 })
    assertTrue(indicator.percentText.shown)
    -- Si el aviso de placa nueva llega antes de que Blizzard le dé su marco, se coloca en el siguiente repaso.
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate2")
    world.plates.nameplate2 = nil
    plate.UnitFrame = nil
    AddPlate(environment, world, "nameplate3", plate)
    local thirdFrame, thirdBar, thirdBox = UnitFrameWithLevel()
    plate.UnitFrame = thirdFrame
    ns.NamePlateThreat:UpdateAll()
    assertEquals(indicator.percentText.points.BOTTOM, { thirdBox, "TOP", 0, 6 })
    assertEquals(indicator.healthText.points.CENTER, { thirdBar, "CENTER", 0, 0 })
    assertTrue(indicator.percentText.shown)
    -- Fuera de combate, el cambio de vida también lo recoloca.
    local fourthFrame, fourthBar = UnitFrameWithLevel()
    plate.UnitFrame = fourthFrame
    environment.__fireEvent("UNIT_HEALTH", "nameplate3")
    assertEquals(indicator.healthText.points.CENTER, { fourthBar, "CENTER", 0, 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("moves the texts before rewriting them when the plates settings change, so /ars diag counts no % left behind", function()
    local ns, environment, world = LoadThreat()
    environment.UnitLevel = function()
      return 50
    end
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "ABOVE_LEVEL", 0
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    world.threat.nameplate1 = 40
    -- El recuadro del nivel de esta placa no tiene sitio en pantalla: tu % encima de él no se vería.
    local unitFrame, bar, levelBox = UnitFrameWithLevel()
    levelBox.noSpot = true
    local indicator = AddPlate(environment, world, "nameplate1", { UnitFrame = unitFrame })
    assertEquals(select(3, ns.NamePlateThreat:JoinedSummary()), 1)
    -- Combate nuevo y el usuario pasa tu % a la barra: se coloca y luego se escribe, ya con sitio.
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "RIGHT", 0
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(indicator.percentText.points.RIGHT, { bar, "RIGHT", -4, 0 })
    assertTrue(indicator.percentText.shown)
    assertEquals(select(3, ns.NamePlateThreat:JoinedSummary()), 0)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  -- En el juego (2026-12-08, banda de 10): tu % se escribía encima del recuadro del nivel y no tenía sitio en ninguna
  -- placa. Sin sitio, se deja ese recuadro en esa placa y el % va al sitio aproximado de la barra, que sí se ve.
  it("moves your % next to the bar when the level box it sits on has no spot on screen", function()
    local ns, environment, world = LoadThreat()
    environment.UnitLevel = function()
      return 50
    end
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "ABOVE_LEVEL", 0
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    world.threat.nameplate1 = 40
    local unitFrame, bar, levelBox = UnitFrameWithLevel()
    levelBox.noSpot = true
    local indicator = AddPlate(environment, world, "nameplate1", { UnitFrame = unitFrame })
    local text = indicator.percentText
    assertEquals(text.points.BOTTOM, { bar, "TOPRIGHT", ns.NamePlateThreat.LEVEL_FALLBACK_X, 6 })
    assertTrue(text.shown)
    assertEquals(text.text, "40%")
    assertTrue(text:GetBottom() ~= nil)
    assertEquals(select(3, ns.NamePlateThreat:JoinedSummary()), 1)
    -- El repaso no vuelve a buscar el recuadro en esa placa: el % sigue en la barra.
    world.threat.nameplate1 = 45
    ns.NamePlateThreat:UpdateAll(false)
    assertEquals(text.points.BOTTOM, { bar, "TOPRIGHT", ns.NamePlateThreat.LEVEL_FALLBACK_X, 6 })
    assertEquals(text.text, "45%")
    -- Otro marco interior (otro mob) vuelve a probar su recuadro del nivel.
    local otherFrame, _, otherBox = UnitFrameWithLevel()
    world.plates.nameplate1.UnitFrame = otherFrame
    ns.NamePlateThreat:UpdateAll(false)
    assertEquals(text.points.BOTTOM, { otherBox, "TOP", 0, 6 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("refreshes every 0.3 s in combat", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = 20
    local text = AddPlate(environment, world, "nameplate1").percentText
    world.threat.nameplate1 = 55
    -- Se enciende el reloj sin pasar por el aviso de entrada en combate, que repasa las placas al momento.
    ns.NamePlateThreat:SetTicking(true)
    local tick = ns.NamePlateThreat.ticker.scripts.OnUpdate
    tick(ns.NamePlateThreat.ticker, 0.2)
    assertEquals(text.text, "20%")
    tick(ns.NamePlateThreat.ticker, 0.15)
    assertEquals(text.text, "55%")
  end)

  it("runs its clock only in combat", function()
    local ns, environment = LoadThreat()
    local ticker = ns.NamePlateThreat.ticker
    assertEquals(ticker.scripts.OnUpdate, nil)
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertTrue(ticker.scripts.OnUpdate ~= nil)
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertEquals(ticker.scripts.OnUpdate, nil)
    -- Interfaz recargada en combate: no llega el inicio del combate, pero sí la entrada al mundo.
    environment.__state.inCombat = true
    environment.__fireEvent("PLAYER_ENTERING_WORLD")
    assertTrue(ticker.scripts.OnUpdate ~= nil)
  end)

  it("hides every text while tank is off and brings them back when it is on again", function()
    local ns, environment, world = LoadThreat()
    local enabled = true
    ns.Modules = {
      IsEnabled = function(key)
        assertEquals(key, "tank")
        return enabled
      end,
    }
    world.health = 50
    ns.Profiles.active.plates.health.background = true
    local indicator = AddPlate(environment, world, "nameplate1")
    assertTrue(indicator.healthText.shown)
    assertTrue(indicator.backgrounds.health.shown)
    enabled = false
    ns.NamePlateThreat:Refresh()
    assertFalse(indicator.healthText.shown)
    assertFalse(indicator.percentText.shown)
    assertFalse(indicator.targetText.shown)
    assertFalse(indicator.backgrounds.health.shown)
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertFalse(indicator.healthText.shown)
    enabled = true
    ns.NamePlateThreat:Refresh()
    assertTrue(indicator.healthText.shown)
    assertTrue(indicator.backgrounds.health.shown)
  end)

  -- Tanque encendido o apagado según enabled (ns.Modules es la tabla compartida del núcleo: se sustituye solo en
  -- el ns del módulo) y una placa que sabe decir de qué unidad es, a la vista.
  local function WithSwitch(ns, environment, world, enabled)
    local switch = { enabled = enabled }
    ns.Modules = {
      IsEnabled = function(key)
        assertEquals(key, "tank")
        return switch.enabled
      end,
    }
    local plate = PlateOf("nameplate1")
    world.plates.nameplate1 = plate
    environment.C_NamePlate.GetNamePlates = function()
      return { plate }
    end
    return switch, plate
  end

  it("neither builds nor walks plates and keeps its clock stopped while tank is off", function()
    local ns, environment, world = LoadThreat()
    local _, plate = WithSwitch(ns, environment, world, false)
    world.threat.nameplate1 = 40
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    environment.__fireEvent("PLAYER_ENTERING_WORLD")
    assertEquals(plate.healsilusThreat, nil)
    assertEquals(ns.NamePlateThreat:Count(), 0)
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 0, unread = 0 })
    assertEquals(ns.NamePlateThreat.ticker.scripts.OnUpdate, nil)
    assertEquals(ns.TankDiagnostics.PlatesLine(), "Nameplates: no · enemy plates in sight: 0 · last combat: 0 enemy"
      .. " plates, your % readable on 0, secret on 0, not on its list on 0, never refreshed on 0")
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("starts its clock when turned on mid-fight and shows your % at once on the plates in sight", function()
    local ns, environment, world = LoadThreat()
    local switch, plate = WithSwitch(ns, environment, world, false)
    ns.Profiles.active.plates.threat.position, ns.Profiles.active.plates.threat.y = "RIGHT", 0
    world.threat.nameplate1 = 40
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    switch.enabled = true
    ns.NamePlateThreat:ApplyEnabled(true)
    local tick = ns.NamePlateThreat.ticker.scripts.OnUpdate
    assertTrue(tick ~= nil)
    local indicator = plate.healsilusThreat
    assertTrue(indicator ~= nil and ns.NamePlateThreat.indicators.nameplate1 == indicator)
    assertEquals(indicator.percentText.points.RIGHT, { plate.UnitFrame.healthBar, "RIGHT", -4, 0 })
    assertEquals(indicator.percentText.text, "40%")
    assertTrue(indicator.percentText.shown)
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 1, secret = 0, none = 0, unread = 0 })
    -- Ya estaba a la vista: no cuenta como aparecida a mitad de la pelea.
    local joined, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
    assertEquals({ joined, recovered, unplaced }, { { readable = 0, secret = 0, none = 0, unread = 0 }, 0, 0 })
    -- El primer repaso, en el siguiente fotograma.
    world.threat.nameplate1 = 70
    tick(ns.NamePlateThreat.ticker, 0)
    assertEquals(indicator.percentText.text, "70%")
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("picks up the plates in sight when turned on out of combat, without starting its clock", function()
    local ns, environment, world = LoadThreat()
    environment.__state.inCombat = false
    local switch, plate = WithSwitch(ns, environment, world, false)
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assertEquals(plate.healsilusThreat, nil)
    switch.enabled = true
    ns.NamePlateThreat:ApplyEnabled(true)
    assertTrue(plate.healsilusThreat.healthText.shown)
    assertEquals(plate.healsilusThreat.healthText.text, "56%")
    assertEquals(ns.NamePlateThreat.ticker.scripts.OnUpdate, nil)
  end)

  it("stops its clock and hides every text when turned off mid-fight, and still lets plates go", function()
    local ns, environment, world = LoadThreat()
    local switch, plate = WithSwitch(ns, environment, world, true)
    world.threat.nameplate1 = 40
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertTrue(ns.NamePlateThreat.ticker.scripts.OnUpdate ~= nil)
    local indicator = plate.healsilusThreat
    assertTrue(indicator.percentText.shown)
    switch.enabled = false
    ns.NamePlateThreat:ApplyEnabled(false)
    assertEquals(ns.NamePlateThreat.ticker.scripts.OnUpdate, nil)
    assertFalse(indicator.healthText.shown)
    assertFalse(indicator.percentText.shown)
    assertFalse(indicator.targetText.shown)
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertFalse(indicator.percentText.shown)
    assertFalse(indicator.healthText.shown)
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assertEquals(ns.NamePlateThreat:Count(), 0)
  end)

  it("does no work on the plates it already had when tank is off and a fight starts", function()
    local ns, environment, world = LoadThreat()
    environment.__state.inCombat = false
    local switch, plate = WithSwitch(ns, environment, world, true)
    world.threat.nameplate1 = 40
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local indicator = plate.healsilusThreat
    switch.enabled = false
    ns.NamePlateThreat:ApplyEnabled(false)
    -- Cuenta lo que se hace con la placa a partir de aquí.
    local work = 0
    for _, method in ipairs({ "Update", "UpdateHealth", "Reanchor", "MarkSeen" }) do
      local original = ns.NamePlateThreat[method]
      ns.NamePlateThreat[method] = function(...)
        work = work + 1
        return original(...)
      end
    end
    environment.__state.inCombat = true
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    assertEquals(ns.NamePlateThreat.ticker.scripts.OnUpdate, nil)
    for _, event in ipairs({ "UNIT_THREAT_LIST_UPDATE", "UNIT_TARGET", "UNIT_HEALTH", "UNIT_MAXHEALTH" }) do
      environment.__fireEvent(event, "nameplate1")
    end
    assertEquals(work, 0)
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 0, unread = 0 })
    assertFalse(indicator.percentText.shown)
    assertFalse(indicator.healthText.shown)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("looks at the switch only when a walk is due, not on every frame", function()
    local ns = LoadThreat()
    local looks = 0
    ns.Modules = {
      IsEnabled = function()
        looks = looks + 1
        return true
      end,
    }
    ns.NamePlateThreat.elapsed = 0
    ns.NamePlateThreat:Tick(0.1)
    ns.NamePlateThreat:Tick(0.1)
    assertEquals(looks, 0)
    ns.NamePlateThreat:Tick(0.1)
    assertTrue(looks > 0)
  end)

  it("draws and walks nothing, without errors, when its section could not be prepared", function()
    local ns, environment, world = LoadThreat()
    local _, plate = WithSwitch(ns, environment, world, true)
    ns.Profiles.active = false
    world.threat.nameplate1 = 40
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    ns.Events:Fire("PROFILE_CHANGED")
    environment.__fireEvent("PLAYER_ENTERING_WORLD")
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    ns.NamePlateThreat:Refresh()
    ns.NamePlateThreat:Tick(1)
    assertEquals(plate.healsilusThreat, nil)
    assertEquals(ns.NamePlateThreat.ticker.scripts.OnUpdate, nil)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("does not walk the plates in combat while tank is off", function()
    local ns = LoadThreat()
    local walks = 0
    ns.Modules = {
      IsEnabled = function()
        return false
      end,
    }
    ns.NamePlateThreat.Resync = function()
      walks = walks + 1
      return 0
    end
    ns.NamePlateThreat:Tick(1)
    assertEquals(walks, 0)
    assertEquals(ns.NamePlateThreat.elapsed, 0)
  end)

  it("records a failing walk of the plates once and counts no plate changed, every time it fails", function()
    local ns = LoadThreat()
    ns.NamePlateThreat.Resync = function()
      error("walk refused", 0)
    end
    for _ = 1, 3 do
      assertEquals(ns.NamePlateThreat:ProtectedResync(), 0)
    end
    assertEquals(ns.Diagnostics.errors, { { context = "NamePlateThreat:Resync", message = "walk refused" } })
  end)
end)

describe("NamePlateThreat tank role", function()
  it("reads the role of the one the mob hits on each notice, so a role change counts at once", function()
    local _, environment, world = LoadThreat()
    world.targets.nameplate1 = "party1"
    local first = AddPlate(environment, world, "nameplate1").targetText
    -- party1 tiene el rol de tanque: no se avisa.
    assertFalse(first.shown)
    world.roles = {}
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertTrue(first.shown)
    assertEquals(first.text, "» Gromash")
    world.roles = { party1 = "TANK" }
    environment.__fireEvent("UNIT_THREAT_LIST_UPDATE", "nameplate1")
    assertFalse(first.shown)
  end)

  it("looks for the tank again on every pass over the plates", function()
    local ns, environment, world = LoadThreat()
    world.roles = {}
    world.targets.nameplate1 = "party1"
    local first = AddPlate(environment, world, "nameplate1").targetText
    -- Sin nadie con rol de tanque se dice siempre a quién pega.
    assertTrue(first.shown)
    -- Aparece un tanque sin que llegue ningún aviso: el repaso de todas las placas lo ve.
    world.roles = { party1 = "TANK" }
    ns.NamePlateThreat:UpdateAll()
    assertFalse(first.shown)
  end)
end)

describe("NamePlateThreat work saved", function()
  -- Cuenta las llamadas a un método de un objeto (texto falso o entorno).
  it("hears each plate's notices only for its own unit, and none once the plate is gone", function()
    local ns, environment, world = LoadThreat()
    local indicator = AddPlate(environment, world, "nameplate1")
    for _, event in ipairs(ns.NamePlateThreat.PLATE_EVENTS) do
      assertEquals(indicator.frame.events[event], { "nameplate1" }, event)
    end
    local health = CountCalls(ns.NamePlateThreat, "UpdateHealth")
    environment.__fireEvent("UNIT_HEALTH", "raid3")
    environment.__fireEvent("UNIT_HEALTH", "party1")
    assertEquals(health.calls, 0)
    world.health = 20
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertEquals(health.calls, 1)
    assertEquals(indicator.healthText.text, "20%")
    environment.__fireEvent("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assertEquals(indicator.frame.events, {})
    -- La misma placa, reciclada para otro mob: solo los de ese.
    world.plates.nameplate2 = world.plates.nameplate1
    environment.__fireEvent("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assertEquals(indicator.frame.events.UNIT_TARGET, { "nameplate2" })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("rewrites nothing on a pass where nothing changed, and leaves the health to its own notices", function()
    local ns, environment, world = LoadThreat()
    SecretFormat(environment)
    world.threat.nameplate1 = 40
    world.targets.nameplate1 = "party2"
    local indicator = AddPlate(environment, world, "nameplate1")
    assertEquals(indicator.percentText.text, "40%")
    assertEquals(indicator.targetText.text, "» Velenna")
    local writes = {
      health = CountCalls(indicator.healthText, "SetText"),
      threat = CountCalls(indicator.percentText, "SetText"),
      target = CountCalls(indicator.targetText, "SetText"),
    }
    ns.NamePlateThreat:UpdateAll()
    ns.NamePlateThreat:UpdateAll()
    assertEquals({ writes.health.calls, writes.threat.calls, writes.target.calls }, { 0, 0, 0 })
    world.threat.nameplate1 = 55
    world.targets.nameplate1 = "player"
    ns.Profiles.active.plates.target.onMe = true
    ns.NamePlateThreat:UpdateAll()
    assertEquals(indicator.percentText.text, "55%")
    assertEquals(indicator.targetText.text, "» Arsilus")
    assertEquals({ writes.health.calls, writes.threat.calls, writes.target.calls }, { 0, 1, 1 })
    -- Un % secreto no se compara: el siguiente legible, aunque sea el mismo número, se vuelve a escribir.
    world.threat.nameplate1 = Stubs.MakeSecret()
    ns.NamePlateThreat:UpdateAll()
    world.threat.nameplate1 = 55
    ns.NamePlateThreat:UpdateAll()
    assertEquals(indicator.percentText.text, "55%")
    -- Otro perfil u otros ajustes sí rehacen la vida.
    ns.Events:Fire("PROFILE_CHANGED")
    assertEquals(writes.health.calls, 1)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("asks first whoever the mob went for last time, so a raid is not asked again on every pass", function()
    local ns, environment, world = LoadThreat()
    ns.Profiles.active.plates.target.onTank = true
    world.inRaid, world.members = true, 40
    world.names.raid30, world.classes.raid30 = "Tirande", "PRIEST"
    world.names.raid5, world.classes.raid5 = "Melkor", "WARRIOR"
    world.targets.nameplate1 = "raid30"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertEquals(text.text, "» Tirande")
    local asked = CountCalls(environment, "UnitThreatSituation")
    ns.NamePlateThreat:UpdateAll()
    assertEquals(asked.calls, 1)
    world.targets.nameplate1 = "raid5"
    ns.NamePlateThreat:UpdateAll()
    assertEquals(text.text, "» Melkor")
    -- El mob ya no va a nadie del grupo: se pregunta a todos y no se nombra a nadie.
    world.targets.nameplate1 = "pet"
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("does not ask the group who an enemy player hits: a player has no threat list", function()
    local ns, environment, world = LoadThreat()
    world.players.nameplate1 = true
    world.targets.nameplate1 = "party2"
    local asked = CountCalls(environment, "UnitThreatSituation")
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertFalse(text.shown)
    assertEquals(asked.calls, 0)
    -- Si el cliente no deja saber si es un jugador, se pregunta como a un mob.
    world.players.nameplate1 = nil
    environment.UnitIsPlayer = function(unit)
      if unit == "nameplate1" then
        return Stubs.MakeSecret()
      end
      return true
    end
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertEquals(text.text, "» Velenna")
  end)

  it("only asks whether you are in combat when a pass is due, not on every frame", function()
    local ns, environment = LoadThreat()
    local looks = CountCalls(environment, "InCombatLockdown")
    ns.NamePlateThreat.elapsed = 0
    ns.NamePlateThreat:Tick(0.1)
    ns.NamePlateThreat:Tick(0.1)
    assertEquals(looks.calls, 0)
    ns.NamePlateThreat:Tick(0.1)
    assertTrue(looks.calls > 0)
    assertEquals(ns.NamePlateThreat.elapsed, 0)
  end)
end)
