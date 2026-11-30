local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Core/Init.lua", "Locales/enUS.lua", "Core/Events.lua", "Core/CombatQueue.lua", "Core/Database.lua",
  "Core/StyleData.lua", "Frames/Media.lua", "Frames/NamePlateThreat.lua",
}

local function FakeText()
  local text = { shown = true, points = {} }
  function text:SetFont()
    return true
  end
  function text:SetPoint(point, relativeTo, relativePoint, x, y)
    self.points[point] = { relativeTo, relativePoint, x, y }
  end
  function text:SetJustifyH(justify)
    self.justify = justify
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
  return text
end

local function Plate()
  return { UnitFrame = { healthBar = { name = "bar" }, GetFrameLevel = function()
    return 5
  end } }
end

-- world.targets: a quién apunta cada placa ("party2", "player"...); names, classes, roles y players
-- describen a esas unidades. "nameplate1target" se resuelve con targets.nameplate1.
local function LoadThreat()
  local environment = Stubs.NewEnvironment()
  local world = {
    plates = {}, threat = {}, targets = {}, canAttack = true, inGroup = true, inRaid = false, members = 3,
    names = { player = "Arsilus", party1 = "Gromash", party2 = "Velenna" },
    classes = { player = "DRUID", party1 = "WARRIOR", party2 = "PRIEST" },
    roles = { party1 = "TANK" }, players = {},
  }
  local createFrame = environment.CreateFrame
  environment.CreateFrame = function(...)
    local frame = createFrame(...)
    function frame:CreateFontString()
      return FakeText()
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
    return false, 1, percent, 0, 0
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
  environment.UnitIsPlayer = function(unit)
    local resolved = Resolve(unit)
    return resolved ~= nil and world.players[resolved] ~= false
  end
  environment.UnitIsUnit = function(unit, other)
    if world.secretIdentity then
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
    return world.names[Resolve(unit)]
  end
  environment.UnitClass = function(unit)
    local token = world.classes[Resolve(unit)]
    return token, token
  end
  environment.RAID_CLASS_COLORS = { PRIEST = { r = 1, g = 1, b = 1 }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
  local ns = Loader.Load(environment, FILES)
  ns.Profiles = { active = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {}) }
  environment.__state.inCombat = true
  return ns, environment, world
end

local function AddPlate(environment, world, unit, plate)
  world.plates[unit] = plate or Plate()
  environment.__fireEvent("NAME_PLATE_UNIT_ADDED", unit)
  return world.plates[unit].healsilusThreat
end

describe("NamePlateThreat percent", function()
  it("shows your threat % inside the health bar on the right, colored by how close you are to pulling", function()
    local ns, environment, world = LoadThreat()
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
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 1, secret = 0, none = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("hides the % off its threat list, out of combat, on friendly plates and with the option off", function()
    local ns, environment, world = LoadThreat()
    local indicator = AddPlate(environment, world, "nameplate1")
    local text = indicator.percentText
    assertFalse(text.shown)
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 0, none = 1 })
    world.threat.nameplate1 = 70
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    world.canAttack = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    world.canAttack = Stubs.MakeSecret()
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    ns.Profiles.active.frames.threatOnPlates = false
    ns.Events:Fire("SETTINGS_CHANGED", "frames")
    assertFalse(text.shown)
    ns.Profiles.active.frames.threatOnPlates = true
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    environment.__state.inCombat = false
    ns.Events:Fire("COMBAT_ENDED")
    assertFalse(text.shown)
  end)

  it("lets the client write and color a secret %", function()
    local ns, environment, world = LoadThreat()
    local curve = { points = {} }
    local evaluated
    function curve:SetType(curveType)
      self.curveType = curveType
    end
    function curve:AddPoint(x, color)
      self.points[#self.points + 1] = { x, color }
    end
    function curve:Evaluate(x)
      evaluated = x
      return { GetRGBA = function()
        return 0.1, 0.2, 0.3, 0.4
      end }
    end
    environment.C_CurveUtil = {
      CreateColorCurve = function()
        return curve
      end,
    }
    environment.Enum.LuaCurveType = { Linear = 0, Step = 1 }
    environment.CreateColor = function(red, green, blue, alpha)
      return { red, green, blue, alpha }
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
    world.threat.nameplate1 = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").percentText
    assertTrue(text.shown)
    assertTrue(Stubs.IsSecret(text.text))
    assertTrue(evaluated == world.threat.nameplate1)
    assertEquals(text.color, { 0.1, 0.2, 0.3, 0.4 })
    assertEquals(curve.curveType, 1)
    assertEquals(#curve.points, 4)
    assertEquals(curve.points[2][1], 50)
    assertEquals(curve.points[4][2], { 1, 0.45, 0.45, 1 })
    assertEquals(ns.NamePlateThreat:ReadSummary(), { readable = 0, secret = 1, none = 0 })
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("notes the failure once and hides the % when the client refuses the secret", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = Stubs.MakeSecret()
    local text = AddPlate(environment, world, "nameplate1").percentText
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(ns.Diagnostics.errors[1].context, "NamePlateThreat:Percent")
    assertEquals(#environment.__state.printed, 1)
  end)
end)

describe("NamePlateThreat loose mob", function()
  it("names the teammate a loose mob is hitting, inside the bar on the left, and nothing on the tank", function()
    local _, environment, world = LoadThreat()
    world.targets.nameplate1 = "party2"
    local indicator = AddPlate(environment, world, "nameplate1")
    local text = indicator.targetText
    assertTrue(text.shown)
    assertEquals(text.text, "» Velenna")
    assertEquals(text.color, { 1, 1, 1, 1 })
    assertEquals(text.points.LEFT, { world.plates.nameplate1.UnitFrame.healthBar, "LEFT", 4, 0 })
    assertEquals(text.justify, "LEFT")
    world.targets.nameplate1 = "party1"
    environment.__fireEvent("UNIT_TARGET", "nameplate1")
    assertFalse(text.shown)
  end)

  it("says On you! when the mob is on you and always says who it hits when nobody has the tank role", function()
    local ns, environment, world = LoadThreat()
    world.targets.nameplate1 = "player"
    local text = AddPlate(environment, world, "nameplate1").targetText
    assertEquals(text.text, "On you!")
    assertEquals(text.color, { 1, 0.82, 0.1, 1 })
    world.roles = {}
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    world.targets.nameplate1 = "party1"
    ns.NamePlateThreat:UpdateAll()
    assertTrue(text.shown)
    assertEquals(text.text, "» Gromash")
    assertEquals(text.color, { 0.78, 0.61, 0.43, 1 })
    world.roles = { player = "TANK" }
    world.targets.nameplate1 = "player"
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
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
    ns.Profiles.active.frames.plateLooseWarning = false
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    ns.Profiles.active.frames.plateLooseWarning = true
    world.secretIdentity = true
    ns.NamePlateThreat:UpdateAll()
    assertFalse(text.shown)
    assertEquals(#ns.Diagnostics.errors, 0)
  end)

  it("finds the tank in a raid by role", function()
    local ns, _, world = LoadThreat()
    world.inRaid, world.members = true, 2
    world.roles = { raid2 = "TANK" }
    assertTrue(ns.NamePlateThreat.GroupHasTank())
    world.roles = {}
    assertFalse(ns.NamePlateThreat.GroupHasTank())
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

  it("refreshes every 0.3 s in combat", function()
    local ns, environment, world = LoadThreat()
    world.threat.nameplate1 = 20
    local text = AddPlate(environment, world, "nameplate1").percentText
    world.threat.nameplate1 = 55
    local tick = ns.NamePlateThreat.ticker.scripts.OnUpdate
    tick(ns.NamePlateThreat.ticker, 0.2)
    assertEquals(text.text, "20%")
    tick(ns.NamePlateThreat.ticker, 0.15)
    assertEquals(text.text, "55%")
  end)
end)
