local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus/Frames/Media.lua", "Arsilus/Frames/Curves.lua", "Arsilus_Healing/Frames/UnitButton.lua",
}

local function LoadUnitButton()
  local environment = Stubs.NewEnvironment()
  local world = { inRange = true, checked = true, threat = nil, missing = 0, connected = true, dead = false }
  environment.UnitIsUnit = function(unit, other)
    return unit == other
  end
  environment.UnitInRange = function()
    return world.inRange, world.checked
  end
  environment.UnitThreatSituation = function()
    return world.threat
  end
  environment.UnitHealthMissing = function()
    return world.missing
  end
  environment.UnitIsConnected = function()
    return world.connected
  end
  environment.UnitIsDeadOrGhost = function()
    return world.dead
  end
  environment.AbbreviateLargeNumbers = function(value)
    if Stubs.IsSecret(value) then
      error("AbbreviateLargeNumbers does not accept secrets")
    end
    return tostring(value)
  end
  local ns = Loader.LoadAddons(environment, FILES).healing
  ns.Profiles = { active = ns.Database.DefaultProfile() }
  ns.Styles = { active = ns.StyleData.DefaultStyle() }
  -- Override de clics (Auras/DispelOverride.lua, no cargado aquí): se anota qué barras se marcan.
  ns.DispelOverride = {
    marked = {},
    MarkDirty = function(self, button)
      self.marked[#self.marked + 1] = button
    end,
  }
  -- Contenedores de auras (Auras/Containers.lua, no cargado aquí): no hacen nada.
  ns.Containers = { UpdateVisibility = function() end }
  -- Clics (Frames/ClickCast.lua, no cargado aquí): se anota qué barras piden su rango por nivel.
  ns.ClickCast = {
    ranked = {},
    UpdateRanks = function(self, button)
      self.ranked[#self.ranked + 1] = button
    end,
  }
  return ns, environment, world
end

-- Con la opción del juego "lanzar al pulsar", SecureActionButtonTemplate solo actúa al pulsar:
-- hay que registrar pulsar y soltar y decidir con useOnKeyDown cuál de los dos lanza.
describe("UnitButton click registration", function()
  local function FakeSecureButton()
    local button = { attributes = {} }
    function button:RegisterForClicks(...)
      self.clicks = { ... }
    end
    function button:SetAttribute(name, value)
      self.attributes[name] = value
    end
    return button
  end

  it("listens to press and release and casts on release by default", function()
    local ns = LoadUnitButton()
    local button = FakeSecureButton()
    ns.UnitButton:ApplyClickRegistration(button)
    assertEquals(button.clicks, { "AnyUp", "AnyDown" })
    assertEquals(button.attributes.useOnKeyDown, false)
  end)

  it("casts on press when the profile asks for it", function()
    local ns = LoadUnitButton()
    ns.Profiles.active.frames.castOnDown = true
    local button = FakeSecureButton()
    ns.UnitButton:ApplyClickRegistration(button)
    assertEquals(button.attributes.useOnKeyDown, true)
  end)
end)

local function FakeRegion()
  local region = { shown = true }
  function region:SetText(text)
    self.text = text
  end
  function region:SetShown(shown)
    self.shown = shown and true or false
  end
  function region:Hide()
    self.shown = false
  end
  function region:Show()
    self.shown = true
  end
  function region:SetAtlas(atlas)
    self.atlas = atlas
  end
  function region:SetTextColor(red, green, blue, alpha)
    self.textColor = { red, green, blue, alpha }
  end
  return region
end

local function ShownDots(button)
  local shown = 0
  for _, dot in ipairs(button.healsilus.aggroDots) do
    if dot.shown then
      shown = shown + 1
    end
  end
  return shown
end

local function FakeButton(unit)
  local button = {
    unit = unit,
    healsilus = {
      healthText = FakeRegion(), statusText = FakeRegion(), aggroFrame = FakeRegion(), roleIcon = FakeRegion(),
      nameText = FakeRegion(),
      aggroDots = { FakeRegion(), FakeRegion(), FakeRegion() },
    },
  }
  function button:SetAlpha(alpha)
    self.alpha = alpha
  end
  function button:SetAlphaFromBoolean(value, whenTrue, whenFalse)
    self.fromBoolean = { value, whenTrue, whenFalse }
  end
  return button
end

describe("UnitButton range", function()
  it("keeps the player and units without range data fully visible", function()
    local ns, _, world = LoadUnitButton()
    local player = FakeButton("player")
    ns.UnitButton:UpdateRange(player)
    assertEquals(player.alpha, 1)
    world.checked = false
    world.inRange = false
    local party = FakeButton("party1")
    ns.UnitButton:UpdateRange(party)
    assertEquals(party.alpha, 1)
  end)

  it("fades readable out-of-range units", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    ns.UnitButton:UpdateRange(party)
    assertEquals(party.alpha, 1)
    world.inRange = false
    ns.UnitButton:UpdateRange(party)
    assertEquals(party.alpha, 0.4)
  end)

  -- Lejos (fuera de la vista) el cliente no tiene sus auras: al acercarse se vuelven a mirar los buffs.
  it("reads the buffs again when a unit comes into range", function()
    local ns = LoadUnitButton()
    local marked = {}
    ns.MissingBuffs = {
      MarkDirty = function(_, button)
        marked[#marked + 1] = button
      end,
    }
    local party = FakeButton("party1")
    ns.UnitButton:OnUnitEvent(party, "UNIT_IN_RANGE_UPDATE")
    assertEquals(#marked, 1)
    assertTrue(marked[1] == party)
    assertEquals(party.alpha, 1)
  end)

  it("hands a secret range flag to SetAlphaFromBoolean only when the probe confirmed it works", function()
    local ns, _, world = LoadUnitButton()
    local secret = Stubs.MakeSecret()
    world.inRange = secret
    local party = FakeButton("party1")
    ns.UnitButton.alphaFromBooleanWorks = true
    ns.UnitButton:UpdateRange(party)
    assertTrue(rawequal(party.fromBoolean[1], secret))
    assertEquals(party.fromBoolean[2], 1)
    assertEquals(party.fromBoolean[3], 0.4)
    ns.UnitButton.alphaFromBooleanWorks = false
    party.fromBoolean = nil
    ns.UnitButton:UpdateRange(party)
    assertNil(party.fromBoolean)
    assertEquals(party.alpha, 1)
  end)

  it("probes SetAlphaFromBoolean on a scratch frame", function()
    local ns, environment = LoadUnitButton()
    -- Los marcos de prueba la tienen, como los de Forever.
    assertTrue(ns.UnitButton:ProbeAlphaFromBoolean())
    -- Un cliente sin ella: el método no hace nada y la transparencia no cambia.
    local baseCreateFrame = environment.CreateFrame
    environment.CreateFrame = function(...)
      local frame = baseCreateFrame(...)
      frame.SetAlphaFromBoolean = function() end
      return frame
    end
    assertFalse(ns.UnitButton:ProbeAlphaFromBoolean())
  end)
end)

describe("UnitButton threat", function()
  it("shows the aggro border for readable high threat and hides it otherwise", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    world.threat = 3
    ns.UnitButton:UpdateThreat(party)
    assertTrue(party.healsilus.aggroFrame.shown)
    world.threat = 1
    ns.UnitButton:UpdateThreat(party)
    assertFalse(party.healsilus.aggroFrame.shown)
    world.threat = nil
    ns.UnitButton:UpdateThreat(party)
    assertFalse(party.healsilus.aggroFrame.shown)
    world.threat = Stubs.MakeSecret()
    party.healsilus.aggroFrame:Show()
    ns.UnitButton:UpdateThreat(party)
    assertFalse(party.healsilus.aggroFrame.shown)
  end)

  it("shows one red dot per threat level, like HealBot", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    for level = 0, 3 do
      world.threat = level
      ns.UnitButton:UpdateThreat(party)
      assertEquals(ShownDots(party), level)
    end
    world.threat = Stubs.MakeSecret()
    ns.UnitButton:UpdateThreat(party)
    assertEquals(ShownDots(party), 0)
  end)

  it("lets the style turn the border and the dots off separately", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    world.threat = 3
    ns.Styles.active.aggro.dots = false
    ns.UnitButton:UpdateThreat(party)
    assertTrue(party.healsilus.aggroFrame.shown)
    assertEquals(ShownDots(party), 0)
    ns.Styles.active.aggro.dots = true
    ns.Styles.active.aggro.border = false
    ns.UnitButton:UpdateThreat(party)
    assertFalse(party.healsilus.aggroFrame.shown)
    assertEquals(ShownDots(party), 3)
  end)
end)

describe("UnitButton role icon", function()
  it("shows the role the player picked only when the style asks for it", function()
    local ns, environment = LoadUnitButton()
    local role = "TANK"
    environment.UnitGroupRolesAssigned = function()
      return role
    end
    local party = FakeButton("party1")
    ns.UnitButton:UpdateRole(party)
    assertFalse(party.healsilus.roleIcon.shown)
    ns.Styles.active.role.show = true
    ns.UnitButton:UpdateRole(party)
    assertTrue(party.healsilus.roleIcon.shown)
    assertEquals(party.healsilus.roleIcon.atlas, "UI-LFG-RoleIcon-Tank-Micro-GroupFinder")
    role = "HEALER"
    ns.UnitButton:UpdateRole(party)
    assertEquals(party.healsilus.roleIcon.atlas, "UI-LFG-RoleIcon-Healer-Micro-GroupFinder")
    role = "DAMAGER"
    ns.UnitButton:UpdateRole(party)
    assertTrue(party.healsilus.roleIcon.shown)
    ns.Styles.active.role.showDamager = false
    ns.UnitButton:UpdateRole(party)
    assertFalse(party.healsilus.roleIcon.shown)
    role = "NONE"
    ns.Styles.active.role.showDamager = true
    ns.UnitButton:UpdateRole(party)
    assertFalse(party.healsilus.roleIcon.shown)
    role = Stubs.MakeSecret()
    ns.UnitButton:UpdateRole(party)
    assertFalse(party.healsilus.roleIcon.shown)
  end)
end)

describe("UnitButton health text", function()
  it("shows nothing, a deficit or nothing at full health", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "")
    world.missing = 2500
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "-2500")
    ns.Styles.active.text.health.mode = "NONE"
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "")
  end)

  it("switches a button to percent when the deficit cannot be abbreviated", function()
    local ns, environment, world = LoadUnitButton()
    Stubs.InstallCurveApi(environment, { healthPercent = 75, withColor = true })
    world.missing = Stubs.MakeSecret()
    local party = FakeButton("party1")
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "75%")
    assertEquals(party.healsilusTextMode, "PERCENT")
    assertEquals(ns.Diagnostics.errors[1].context, "UnitButton:DeficitText")
  end)

  it("shows current health, current over maximum and current with percent", function()
    local ns, environment = LoadUnitButton()
    Stubs.InstallCurveApi(environment, { healthPercent = 75, withColor = true })
    environment.UnitHealth = function()
      return 7500
    end
    environment.UnitHealthMax = function()
      return 10000
    end
    local party = FakeButton("party1")
    ns.Styles.active.text.health.mode = "CURRENT"
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "7500")
    ns.Styles.active.text.health.mode = "CURRENT_MAX"
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "7500 / 10000")
    ns.Styles.active.text.health.mode = "CURRENT_PERCENT"
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "7500 · 75%")
  end)

  it("drops the percent part when curves are unavailable", function()
    local ns, environment = LoadUnitButton()
    environment.UnitHealth = function()
      return 7500
    end
    ns.Styles.active.text.health.mode = "CURRENT_PERCENT"
    local party = FakeButton("party1")
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "7500")
  end)

  it("switches a button to percent when the health number cannot be abbreviated", function()
    local ns, environment = LoadUnitButton()
    Stubs.InstallCurveApi(environment, { healthPercent = 75, withColor = true })
    environment.UnitHealth = function()
      return Stubs.MakeSecret()
    end
    ns.Styles.active.text.health.mode = "CURRENT_MAX"
    local party = FakeButton("party1")
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "75%")
    assertEquals(party.healsilusTextMode, "PERCENT")
    assertEquals(ns.Diagnostics.errors[1].context, "UnitButton:HealthNumberText")
  end)

  it("lets the client hide a secret deficit at full health with a color curve", function()
    local ns, environment, world = LoadUnitButton()
    Stubs.InstallCurveApi(environment, { healthPercent = 75, withColor = true })
    -- La curva de visibilidad devuelve un color con el alfa que tocaría a esa vida (aquí, llena).
    environment.UnitHealthPercent = function(_, usePredicted, curve)
      if curve == ns.Curves.deficitVisibility then
        assertEquals(usePredicted, true)
        return { GetRGBA = function()
          return 1, 1, 1, 0
        end }
      end
      return 100
    end
    environment.AbbreviateLargeNumbers = function()
      return "0"
    end
    world.missing = Stubs.MakeSecret()
    local party = FakeButton("party1")
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "-0")
    assertEquals(party.healsilus.healthText.textColor, { 1, 1, 1, 0 })
    ns.Styles.active.text.health.mode = "PERCENT"
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.textColor, { 1, 1, 1, 1 })
  end)

  it("records once and keeps the text visible if the client refuses the fade", function()
    local ns, environment, world = LoadUnitButton()
    Stubs.InstallCurveApi(environment, { healthPercent = 75, withColor = true })
    environment.AbbreviateLargeNumbers = function()
      return "0"
    end
    world.missing = Stubs.MakeSecret()
    local party = FakeButton("party1")
    -- Como en UpdateAll: la opacidad de la barra (PaintFade) pinta el texto antes que el texto de vida.
    party.healsilus.healthText:SetTextColor(1, 1, 1, 1)
    ns.UnitButton:UpdateHealthText(party)
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.textColor, { 1, 1, 1, 1 })
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "UnitButton:DeficitFade")
  end)

  it("hides percent text when curves are unavailable", function()
    local ns = LoadUnitButton()
    ns.Styles.active.text.health.mode = "PERCENT"
    local party = FakeButton("party1")
    ns.UnitButton:UpdateHealthText(party)
    assertEquals(party.healsilus.healthText.text, "")
  end)
end)

describe("UnitButton color", function()
  local function ColoredButton(unit)
    local texture = {}
    function texture:SetVertexColor(red, green, blue)
      self.color = { red, green, blue }
    end
    local button = { unit = unit, healsilus = { healthBar = {} } }
    function button.healsilus.healthBar:GetStatusBarTexture()
      return texture
    end
    return button, texture
  end

  it("paints the bar with the missing-buff color only out of combat", function()
    local ns, environment = LoadUnitButton()
    environment.UnitClass = function()
      return "Warrior", "WARRIOR"
    end
    local button, texture = ColoredButton("party1")
    button.healsilusMissing = { "Espinas" }
    ns.UnitButton:UpdateColor(button)
    assertEquals(texture.color, { 0.94, 0.62, 0.15 })
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    ns.UnitButton:UpdateColor(button)
    assertEquals(texture.color, { 0.3, 0.7, 0.3 })
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    ns.Profiles.active.buffs.colorBar = false
    ns.UnitButton:UpdateColor(button)
    assertEquals(texture.color, { 0.3, 0.7, 0.3 })
  end)
end)

describe("UnitButton status", function()
  it("labels offline and dead units and stays quiet with secret flags", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    world.connected = false
    ns.UnitButton:UpdateStatus(party)
    assertEquals(party.healsilus.statusText.text, "Offline")
    assertEquals(party.healsilusState, "OFFLINE")
    world.connected = true
    world.dead = true
    ns.UnitButton:UpdateStatus(party)
    assertEquals(party.healsilus.statusText.text, "Dead")
    world.dead = Stubs.MakeSecret()
    ns.UnitButton:UpdateStatus(party)
    assertEquals(party.healsilus.statusText.text, "")
    assertNil(party.healsilusState)
  end)

  it("checks the click override again only when the unit dies or comes back", function()
    local ns, _, world = LoadUnitButton()
    local party = FakeButton("party1")
    ns.UnitButton:UpdateStatus(party)
    assertEquals(#ns.DispelOverride.marked, 0)
    world.dead = true
    ns.UnitButton:UpdateStatus(party)
    ns.UnitButton:UpdateStatus(party)
    assertEquals(#ns.DispelOverride.marked, 1)
    world.dead = false
    ns.UnitButton:UpdateStatus(party)
    assertEquals(#ns.DispelOverride.marked, 2)
    assertTrue(ns.DispelOverride.marked[2] == party)
  end)
end)

describe("UnitButton incoming resurrection", function()
  local function LoadWithResurrection()
    local ns, environment, world = LoadUnitButton()
    world.resurrecting = false
    environment.UnitHasIncomingResurrection = function()
      return world.resurrecting
    end
    return ns, environment, world
  end

  it("turns the name green while someone resurrects the unit and white again afterwards", function()
    local ns, _, world = LoadWithResurrection()
    local party = FakeButton("party1")
    party.healsilus.fadeAlpha = 0.5
    world.resurrecting = true
    ns.UnitButton:UpdateResurrect(party)
    local green = ns.UnitButton.RESURRECT_COLOR
    assertEquals(party.healsilus.nameText.textColor, { green.r, green.g, green.b, 0.5 })
    world.resurrecting = false
    ns.UnitButton:OnUnitEvent(party, "INCOMING_RESURRECT_CHANGED")
    assertEquals(party.healsilus.nameText.textColor, { 1, 1, 1, 0.5 })
  end)

  it("keeps the green name when the bar fades", function()
    local ns, _, world = LoadWithResurrection()
    local party = FakeButton("party1")
    party.healsilus.background = { SetVertexColor = function() end }
    world.resurrecting = true
    ns.UnitButton:UpdateResurrect(party)
    ns.UnitButton.PaintFade(party.healsilus, 0.4)
    assertEquals(party.healsilus.nameText.textColor[2], ns.UnitButton.RESURRECT_COLOR.g)
    assertEquals(party.healsilus.nameText.textColor[4], 0.4)
  end)

  it("lets the client pick the colour when the answer is secret", function()
    local ns, environment, world = LoadWithResurrection()
    local asked
    environment.CreateColor = function(red, green, blue, alpha)
      local color = { red, green, blue, alpha }
      function color:GetRGB()
        return self[1], self[2], self[3]
      end
      return color
    end
    environment.C_CurveUtil = {
      EvaluateColorFromBoolean = function(value, whenTrue, whenFalse)
        asked = { value, whenTrue, whenFalse }
        return whenTrue
      end,
    }
    local party = FakeButton("party1")
    world.resurrecting = Stubs.MakeSecret()
    ns.UnitButton:UpdateResurrect(party)
    assertTrue(asked[1] == world.resurrecting)
    assertEquals({ asked[3][1], asked[3][2], asked[3][3] }, { 1, 1, 1 })
    assertEquals(party.healsilus.nameText.textColor, { 0.25, 1, 0.25, 1 })
  end)

  it("leaves the name white and notes the failure once when the client refuses the secret", function()
    local ns, environment, world = LoadWithResurrection()
    environment.CreateColor = function()
      return {}
    end
    environment.C_CurveUtil = {
      EvaluateColorFromBoolean = function()
        error("secret refused")
      end,
    }
    local party = FakeButton("party1")
    world.resurrecting = Stubs.MakeSecret()
    ns.UnitButton:UpdateResurrect(party)
    ns.UnitButton:UpdateResurrect(party)
    assertEquals(party.healsilus.nameText.textColor, { 1, 1, 1, 1 })
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "UnitButton:ResurrectColor")
  end)

  it("stays white on clients without the API", function()
    local ns = LoadUnitButton()
    local party = FakeButton("party1")
    ns.UnitButton:UpdateResurrect(party)
    assertEquals(party.healsilus.nameText.textColor, { 1, 1, 1, 1 })
  end)
end)

describe("UnitButton power bar", function()
  local function FakeBar()
    local bar = FakeRegion()
    bar.texture = {}
    function bar.texture:SetVertexColor(red, green, blue)
      self.color = { red, green, blue }
    end
    function bar:GetStatusBarTexture()
      return self.texture
    end
    function bar:SetMinMaxValues(minimum, maximum)
      self.range = { minimum, maximum }
    end
    function bar:SetValue(value)
      self.value = value
    end
    function bar:SetHeight(height)
      self.height = height
    end
    function bar:ClearAllPoints()
      self.points = {}
    end
    function bar:SetPoint(point, relativeTo, relativePoint, x, y)
      self.points[point] = { x, y }
    end
    return bar
  end

  local function PowerButton(unit)
    local button = FakeButton(unit)
    local visual = button.healsilus
    visual.owner = button
    visual.healthBar, visual.powerBar = FakeBar(), FakeBar()
    visual.powerBackground = {}
    function visual.powerBackground:SetColorTexture(red, green, blue, alpha)
      self.color = { red, green, blue, alpha }
    end
    function visual.powerBackground:SetVertexColor(red, green, blue, alpha)
      self.vertex = { red, green, blue, alpha }
    end
    return button
  end

  local function LoadPower()
    local ns, environment, world = LoadUnitButton()
    world.powerToken, world.power, world.powerMax, world.role = "RAGE", 40, 100, "DAMAGER"
    environment.UnitPowerType = function()
      return 1, world.powerToken
    end
    environment.UnitPower = function()
      return world.power
    end
    environment.UnitPowerMax = function()
      return world.powerMax
    end
    environment.UnitGroupRolesAssigned = function()
      return world.role
    end
    return ns, environment, world
  end

  it("shows the unit's resource in its color below a shorter health bar", function()
    local ns = LoadPower()
    local party = PowerButton("party1")
    ns.UnitButton:UpdatePower(party)
    local visual = party.healsilus
    assertTrue(visual.powerBar.shown)
    assertEquals(visual.powerBar.range, { 0, 100 })
    assertEquals(visual.powerBar.value, 40)
    assertEquals(visual.powerBar.height, 4)
    assertEquals(visual.powerBar.texture.color, { 1, 0, 0 })
    assertEquals(visual.powerBackground.color, { 1, 0, 0, 0.25 })
    -- La barra de vida acaba 2 + 4 + 1 px por encima del borde de abajo.
    assertEquals(visual.healthBar.points.BOTTOMRIGHT, { -2, 7 })
    assertEquals(visual.healthBar.points.TOPLEFT, { 2, -2 })
  end)

  it("hands secret values straight to the bar and uses the mana color for a secret type", function()
    local ns, _, world = LoadPower()
    local party = PowerButton("party1")
    world.power, world.powerMax, world.powerToken = Stubs.MakeSecret(), Stubs.MakeSecret(), Stubs.MakeSecret()
    ns.UnitButton:UpdatePower(party)
    local visual = party.healsilus
    assertTrue(Stubs.IsSecret(visual.powerBar.value))
    assertTrue(Stubs.IsSecret(visual.powerBar.range[2]))
    local mana = ns.Media.MANA_COLOR
    assertEquals(visual.powerBar.texture.color, { mana.r, mana.g, mana.b })
  end)

  it("paints mana lighter than Blizzard's pure blue, also when the client brings its own colors", function()
    local ns, environment, world = LoadPower()
    environment.PowerBarColor = { MANA = { r = 0, g = 0, b = 1 }, RAGE = { r = 0.9, g = 0, b = 0 } }
    local party = PowerButton("party1")
    world.powerToken = "MANA"
    ns.UnitButton:UpdatePower(party)
    assertEquals(party.healsilus.powerBar.texture.color, { 0.3, 0.55, 1 })
    world.powerToken = "RAGE"
    ns.UnitButton:OnUnitEvent(party, "UNIT_DISPLAYPOWER")
    assertEquals(party.healsilus.powerBar.texture.color, { 0.9, 0, 0 })
  end)

  it("keeps the bar to healers when the style asks and gives the room back otherwise", function()
    local ns, _, world = LoadPower()
    local party = PowerButton("party1")
    ns.Styles.active.power.healersOnly = true
    ns.UnitButton:UpdatePower(party)
    local visual = party.healsilus
    assertFalse(visual.powerBar.shown)
    assertEquals(visual.healthBar.points.BOTTOMRIGHT, { -2, 2 })
    world.role = "HEALER"
    ns.UnitButton:UpdatePower(party)
    assertTrue(visual.powerBar.shown)
    world.role = Stubs.MakeSecret()
    ns.UnitButton:UpdatePower(party)
    assertFalse(visual.powerBar.shown)
    ns.Styles.active.power.healersOnly = false
    ns.Styles.active.power.show = false
    world.role = "HEALER"
    ns.UnitButton:UpdatePower(party)
    assertFalse(visual.powerBar.shown)
    visual.powerBar.value = nil
    ns.UnitButton:OnUnitEvent(party, "UNIT_POWER_UPDATE")
    assertNil(visual.powerBar.value)
  end)

  it("follows power changes and a druid changing form", function()
    local ns, _, world = LoadPower()
    local party = PowerButton("party1")
    world.powerToken = "MANA"
    ns.UnitButton:UpdatePower(party)
    world.power = 75
    ns.UnitButton:OnUnitEvent(party, "UNIT_POWER_UPDATE")
    assertEquals(party.healsilus.powerBar.value, 75)
    -- El máximo solo se relee cuando cambia (UNIT_MAXPOWER), no en cada tic.
    world.powerMax = 120
    ns.UnitButton:OnUnitEvent(party, "UNIT_POWER_UPDATE")
    assertEquals(party.healsilus.powerBar.range, { 0, 100 })
    ns.UnitButton:OnUnitEvent(party, "UNIT_MAXPOWER")
    assertEquals(party.healsilus.powerBar.range, { 0, 120 })
    world.powerToken, world.power = "ENERGY", 100
    ns.UnitButton:OnUnitEvent(party, "UNIT_DISPLAYPOWER")
    assertEquals(party.healsilus.powerBar.texture.color, { 1, 1, 0 })
    assertEquals(party.healsilus.powerBar.value, 100)
  end)

  it("hides the bar for the resource types the style turns off, also when a druid changes form", function()
    local ns, _, world = LoadPower()
    local party = PowerButton("party1")
    local types = ns.Styles.active.power.types
    types.RAGE = false
    ns.UnitButton:UpdatePower(party)
    assertFalse(party.healsilus.powerBar.shown)
    assertEquals(party.healsilus.healthBar.points.BOTTOMRIGHT, { -2, 2 })
    world.powerToken = "MANA"
    ns.UnitButton:OnUnitEvent(party, "UNIT_DISPLAYPOWER")
    assertTrue(party.healsilus.powerBar.shown)
    -- Tipos sin casilla propia siguen a "Otros"; un tipo secreto cuenta como maná.
    world.powerToken = "LUNAR_POWER"
    types.OTHER = false
    ns.UnitButton:OnUnitEvent(party, "UNIT_DISPLAYPOWER")
    assertFalse(party.healsilus.powerBar.shown)
    assertTrue(ns.UnitButton.WantsPowerType(ns.Styles.active, nil))
    types.MANA = false
    assertFalse(ns.UnitButton.WantsPowerType(ns.Styles.active, nil))
  end)

  it("lets a thicker bar push the health bar further up", function()
    local ns = LoadPower()
    local party = PowerButton("party1")
    ns.Styles.active.power.thickness = 8
    ns.UnitButton:UpdatePower(party)
    assertEquals(party.healsilus.powerBar.height, 8)
    assertEquals(party.healsilus.healthBar.points.BOTTOMRIGHT, { -2, 11 })
  end)

  it("listens to mana and energy only on the bars that show their power bar", function()
    local ns, _, world = LoadPower()
    local party = PowerButton("party1")
    local events = {}
    party.healsilusEventsUnit = "party1"
    party.healsilusEvents = {
      RegisterUnitEvent = function(_, event, unit)
        events[event] = unit
      end,
      UnregisterEvent = function(_, event)
        events[event] = nil
      end,
    }
    ns.Styles.active.power.healersOnly = true
    ns.UnitButton:UpdatePower(party)
    assertEquals(events, {})
    world.role = "HEALER"
    ns.UnitButton:UpdatePower(party)
    assertEquals(events, { UNIT_POWER_UPDATE = "party1", UNIT_MAXPOWER = "party1" })
    world.role = "DAMAGER"
    ns.UnitButton:UpdatePower(party)
    assertEquals(events, {})
  end)
end)

describe("UnitButton opacity at full health", function()
  local function Colored()
    local region = {}
    function region:SetVertexColor(red, green, blue, alpha)
      self.vertex = { red, green, blue, alpha }
    end
    function region:SetTextColor(red, green, blue, alpha)
      self.text = { red, green, blue, alpha }
    end
    function region:SetColorTexture(red, green, blue, alpha)
      self.color = { red, green, blue, alpha }
    end
    return region
  end

  local function Bar()
    local fill = Colored()
    return { fill = fill, GetStatusBarTexture = function()
      return fill
    end }
  end

  local function FadeButton(unit)
    local button = { unit = unit, healsilus = {
      background = Colored(), nameText = Colored(), healthText = Colored(), healthBar = Bar(), powerBar = Bar(),
      powerBackground = Colored(),
    } }
    return button
  end

  local function LoadFade(health, maximum)
    local ns, environment = LoadUnitButton()
    environment.UnitHealth = function()
      return health()
    end
    environment.UnitHealthMax = function()
      return maximum()
    end
    return ns, environment
  end

  it("fades the bar, background, power and texts of a unit at full health only", function()
    local current = 100
    local ns = LoadFade(function()
      return current
    end, function()
      return 100
    end)
    ns.Styles.active.bar.fullHealthAlpha = 0.3
    local button = FadeButton("party1")
    ns.UnitButton.PaintFill(button.healsilus, 1, 0.5, 0)
    ns.UnitButton.PaintPower(button.healsilus, "MANA")
    ns.UnitButton:UpdateFade(button)
    local visual = button.healsilus
    assertEquals(visual.healthBar.fill.vertex, { 1, 0.5, 0, 0.3 })
    assertEquals(visual.background.vertex, { 1, 1, 1, 0.3 })
    assertEquals(visual.nameText.text, { 1, 1, 1, 0.3 })
    assertEquals(visual.powerBar.fill.vertex[4], 0.3)
    current = 99
    ns.UnitButton:UpdateFade(button)
    assertEquals(visual.healthBar.fill.vertex, { 1, 0.5, 0, 1 })
    assertEquals(visual.background.vertex, { 1, 1, 1, 1 })
  end)

  it("keeps dead and offline units and the default style fully opaque", function()
    local ns = LoadFade(function()
      return 100
    end, function()
      return 100
    end)
    local button = FadeButton("party1")
    ns.UnitButton:UpdateFade(button)
    assertEquals(button.healsilus.background.vertex, { 1, 1, 1, 1 })
    ns.Styles.active.bar.fullHealthAlpha = 0.3
    button.healsilusState = "DEAD"
    ns.UnitButton:UpdateFade(button)
    assertEquals(button.healsilus.background.vertex, { 1, 1, 1, 1 })
  end)

  it("does not paint the same readable opacity again on every health change", function()
    local current = 100
    local ns = LoadFade(function()
      return current
    end, function()
      return 100
    end)
    ns.Styles.active.bar.fullHealthAlpha = 0.3
    local button = FadeButton("party1")
    local background = button.healsilus.background
    local paints = 0
    local setVertexColor = background.SetVertexColor
    background.SetVertexColor = function(self, ...)
      paints = paints + 1
      setVertexColor(self, ...)
    end
    ns.UnitButton:UpdateFade(button)
    ns.UnitButton:UpdateFade(button)
    assertEquals(paints, 1)
    current = 50
    ns.UnitButton:UpdateFade(button)
    ns.UnitButton:UpdateFade(button)
    assertEquals(paints, 2)
    assertEquals(background.vertex, { 1, 1, 1, 1 })
    -- Otro aspecto puede cambiar las texturas: se vuelve a pintar entero.
    button.healsilus.fadeKnown = nil
    ns.UnitButton:UpdateFade(button)
    assertEquals(paints, 3)
  end)

  it("lets the client decide with a curve when health is secret, and gives up cleanly if it refuses", function()
    local ns, environment = LoadFade(Stubs.MakeSecret, Stubs.MakeSecret)
    ns.Styles.active.bar.fullHealthAlpha = 0.3
    local secretAlpha = Stubs.MakeSecret()
    environment.C_CurveUtil = { CreateColorCurve = function()
      return { SetType = function() end, AddPoint = function() end }
    end, CreateCurve = function() end }
    environment.Enum = { LuaCurveType = { Linear = 0 } }
    environment.CreateColor = function()
      return {}
    end
    environment.UnitHealthPercent = function(_, predicted, curve)
      assertTrue(predicted)
      assertTrue(curve ~= nil)
      return { GetRGBA = function()
        return 1, 1, 1, secretAlpha
      end }
    end
    local button = FadeButton("party1")
    ns.UnitButton:UpdateFade(button)
    assertTrue(button.healsilus.background.vertex[4] == secretAlpha)
    -- Un cliente que no acepta el alfa secreto: se anota y las barras quedan opacas.
    button.healsilus.background.SetVertexColor = function(self, red, green, blue, alpha)
      if Stubs.IsSecret(alpha) then
        error("secret alpha refused")
      end
      self.vertex = { red, green, blue, alpha }
    end
    ns.UnitButton:UpdateFade(button)
    assertTrue(ns.UnitButton.fadeFailed)
    assertEquals(button.healsilus.background.vertex, { 1, 1, 1, 1 })
  end)

  it("fades a secret health with the predicted health the bar shows, not the actual one that lags behind", function()
    local ns, environment = LoadFade(Stubs.MakeSecret, Stubs.MakeSecret)
    ns.Styles.active.bar.fullHealthAlpha = 0.3
    Stubs.InstallCurveApi(environment, { withColor = true })
    -- UNIT_HEALTH avisa del cambio predicho; la vida real se pone al día después, sin aviso.
    local predictedFull, actualFull = false, true
    environment.UnitHealthPercent = function(_, usePredicted)
      local full
      if usePredicted == false then
        full = actualFull
      else
        full = predictedFull
      end
      return { GetRGBA = function()
        return 1, 1, 1, full and 0.3 or 1
      end }
    end
    local button = FadeButton("party1")
    ns.UnitButton:UpdateFade(button)
    assertEquals(button.healsilus.background.vertex, { 1, 1, 1, 1 })
    predictedFull, actualFull = true, false
    ns.UnitButton:UpdateFade(button)
    assertEquals(button.healsilus.background.vertex, { 1, 1, 1, 0.3 })
  end)
end)

describe("UnitButton native missing-buff mark", function()
  local function Region()
    local region = { shown = false }
    function region:SetShown(shown)
      self.shown = shown
    end
    function region:SetTexture(texture)
      self.texture = texture
      self.textureCalls = (self.textureCalls or 0) + 1
    end
    function region:SetTexCoord() end
    function region:SetColorTexture() end
    return region
  end

  local function Visual()
    return {
      missingMark = Region(), missingBorder = Region(), nativeFrame = Region(), nativeMark = Region(),
      nativeBorder = Region(),
    }
  end

  -- La marca nativa va en su propio marco: la máscara del contenedor de buffs solo la agujerea a ella.
  it("shows the native mark apart from the normal one and sets its icon only when it changes", function()
    local ns = LoadUnitButton()
    local visual = Visual()
    ns.UnitButton.ShowMissing(visual, true, 136041, true)
    assertTrue(visual.nativeFrame.shown)
    assertFalse(visual.missingMark.shown)
    assertFalse(visual.missingBorder.shown)
    assertEquals(visual.nativeMark.texture, 136041)
    ns.UnitButton.ShowMissing(visual, true, 136041, true)
    assertEquals(visual.nativeMark.textureCalls, 1)
    ns.UnitButton.ShowMissing(visual, true, 136042)
    assertFalse(visual.nativeFrame.shown)
    assertTrue(visual.missingMark.shown)
    assertEquals(visual.missingMark.texture, 136042)
    ns.UnitButton.ShowMissing(visual, false, nil, true)
    assertFalse(visual.nativeFrame.shown)
    assertFalse(visual.missingMark.shown)
  end)

  -- Cada tapa del contenedor de buffs agujerea un aviso propio (una textura admite 3 máscaras como mucho): el
  -- nuevo se ve igual que el que sustituye, en su sitio y con su icono, y el viejo no vuelve a verse.
  it("swaps in a fresh native mark that looks like the one it replaces", function()
    local ns, environment = LoadUnitButton()
    -- Texturas que guardan su icono y su tamaño (las del mundo falso aceptan cualquier método sin guardar nada).
    local baseCreateFrame = environment.CreateFrame
    environment.CreateFrame = function(...)
      local frame = baseCreateFrame(...)
      function frame:CreateTexture()
        local texture = Region()
        function texture:SetPoint() end
        function texture:ClearAllPoints() end
        function texture:SetSize(width, height)
          self.size = { width, height }
        end
        return texture
      end
      return frame
    end
    local textFrame = environment.CreateFrame("Frame")
    local visual = {
      textFrame = textFrame, healthBar = environment.CreateFrame("Frame"), owner = environment.CreateFrame("Frame"),
      missingMark = Region(), missingBorder = Region(),
    }
    ns.UnitButton.NewNativeMark(visual)
    local first = visual.nativeFrame
    assertFalse(first:IsShown())
    ns.UnitButton.ShowMissing(visual, true, 136041, true)
    assertTrue(first:IsShown())
    local mark, border = ns.UnitButton.NewNativeMark(visual)
    assertTrue(visual.nativeMark == mark and visual.nativeBorder == border)
    assertTrue(visual.nativeFrame ~= first)
    assertFalse(first:IsShown())
    assertTrue(visual.nativeFrame:IsShown())
    assertEquals(mark.texture, 136041)
    local size = ns.Styles.active.auras.buffs.iconSize
    assertEquals(border.size, { size, size })
    -- Lo que pinta ShowMissing va al aviso nuevo.
    ns.UnitButton.ShowMissing(visual, false, nil, true)
    assertFalse(visual.nativeFrame:IsShown())
    assertFalse(first:IsShown())
  end)
end)

describe("UnitButton aggro border blink", function()
  it("blinks the aggro border only when the style asks and the unit has aggro", function()
    local ns = LoadUnitButton()
    local button = FakeButton("party1")
    local pulse = { playing = false }
    function pulse:IsPlaying()
      return self.playing
    end
    function pulse:Play()
      self.playing = true
    end
    function pulse:Stop()
      self.playing = false
    end
    local frame = button.healsilus.aggroFrame
    frame.pulse = pulse
    function frame:SetAlpha(alpha)
      self.alpha = alpha
    end
    local style = ns.Styles.active
    ns.UnitButton.ShowThreat(button.healsilus, 3, style)
    assertFalse(pulse.playing)
    style.aggro.blink = true
    ns.UnitButton.ShowThreat(button.healsilus, 3, style)
    assertTrue(pulse.playing)
    ns.UnitButton.ShowThreat(button.healsilus, 1, style)
    assertFalse(pulse.playing)
    assertEquals(frame.alpha, 1)
  end)
end)

-- Objetivo o foco que no está en tu grupo: UnitInRange no sabe de él, se mide con el hechizo del clic.
describe("UnitButton range outside the group", function()
  local function LoadOutside()
    local ns, environment, world = LoadUnitButton()
    world.inParty, world.inRaid, world.spellRange = false, false, true
    environment.UnitPlayerOrPetInParty = function()
      return world.inParty
    end
    environment.UnitPlayerOrPetInRaid = function()
      return world.inRaid
    end
    environment.UnitExists = function()
      return true
    end
    environment.C_Spell = {
      IsSpellInRange = function(spell, unit)
        world.askedSpell, world.askedUnit = spell, unit
        return world.spellRange
      end,
    }
    ns.Spells = {
      GetName = function(_, spellID)
        return spellID == 5185 and "Healing Touch" or nil
      end,
    }
    ns.Profiles.active.bindings = { ["1"] = { kind = "spell", spellID = 5185 }, ["2"] = { kind = "target" } }
    -- UnitInRange diría "fuera" para cualquiera de fuera del grupo.
    world.inRange, world.checked = false, true
    return ns, environment, world
  end

  it("keeps a target outside the group fully visible while the spell reaches it", function()
    local ns, _, world = LoadOutside()
    local target = FakeButton("target")
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 1)
    assertEquals(world.askedSpell, "Healing Touch")
    assertEquals(world.askedUnit, "target")
  end)

  it("fades a target outside the group when the spell does not reach it", function()
    local ns, _, world = LoadOutside()
    local target = FakeButton("target")
    world.spellRange = false
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 0.4)
    world.spellRange = 0
    target.alpha = nil
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 0.4)
  end)

  it("keeps it visible when the distance cannot be known", function()
    local ns, _, world = LoadOutside()
    local target = FakeButton("focus")
    world.spellRange = nil
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 1)
    ns.Profiles.active.bindings = {}
    world.spellRange = false
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 1)
  end)

  it("hands a secret spell range to SetAlphaFromBoolean when it works", function()
    local ns, _, world = LoadOutside()
    local secret = Stubs.MakeSecret()
    world.spellRange = secret
    local target = FakeButton("target")
    ns.UnitButton.alphaFromBooleanWorks = true
    ns.UnitButton:UpdateRange(target)
    assertTrue(rawequal(target.fromBoolean[1], secret))
    ns.UnitButton.alphaFromBooleanWorks = false
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 1)
  end)

  it("uses the group range for a target that is in your group", function()
    local ns, _, world = LoadOutside()
    world.inParty = true
    local target = FakeButton("target")
    ns.UnitButton:UpdateRange(target)
    assertEquals(target.alpha, 0.4)
    assertNil(world.askedSpell)
  end)

  it("checks outsiders again on a clock that only runs while there is one", function()
    local ns, _, world = LoadOutside()
    local target = FakeButton("target")
    ns.UnitButton:UpdateRange(target)
    local clock = ns.UnitButton.rangeFrame
    assertTrue(clock.scripts.OnUpdate ~= nil)
    world.spellRange = false
    clock.scripts.OnUpdate(clock, 0.2)
    assertEquals(target.alpha, 1)
    clock.scripts.OnUpdate(clock, 0.4)
    assertEquals(target.alpha, 0.4)
    world.inParty = true
    ns.UnitButton:UpdateRange(target)
    assertNil(clock.scripts.OnUpdate)
    assertNil(ns.UnitButton.outsiders[target])
  end)

  it("treats party and raid tokens as group units without asking the game", function()
    local ns = LoadOutside()
    assertTrue(ns.UnitButton.IsGroupUnit("party2"))
    assertTrue(ns.UnitButton.IsGroupUnit("raid17"))
    assertTrue(ns.UnitButton.IsGroupUnit("raidpet3"))
    assertFalse(ns.UnitButton.IsGroupUnit("target"))
  end)
end)

-- Cambiar el estilo desde la ventana no relee auras ni toca clics: solo repinta.
describe("UnitButton style changes", function()
  local function SpyButtons(ns)
    local log = {}
    local unitButton = ns.UnitButton
    unitButton.ApplyStyle = function(_, button)
      log[#log + 1] = "style:" .. tostring(button.unit)
    end
    unitButton.RefreshLook = function(_, button)
      log[#log + 1] = "look:" .. tostring(button.unit)
    end
    unitButton.ApplyClickRegistration = function(_, button)
      log[#log + 1] = "clicks:" .. tostring(button.unit)
    end
    unitButton.UpdateAll = function(_, button)
      log[#log + 1] = "all:" .. tostring(button.unit)
    end
    return log
  end

  it("repaints the bars with a unit and leaves the spare ones for later", function()
    local ns = LoadUnitButton()
    local log = SpyButtons(ns)
    local withUnit, spare = { unit = "party1" }, { unit = nil }
    ns.UnitButton.buttons = { [withUnit] = true, [spare] = true }
    ns.Events:Fire("SETTINGS_CHANGED", "style", "bar")
    table.sort(log)
    assertEquals(log, { "look:party1", "style:party1" })
    assertTrue(spare.healsilusStyleStale)
    assertNil(withUnit.healsilusStyleStale)
  end)

  it("paints a spare bar with the current style when it gets a unit", function()
    local ns = LoadUnitButton()
    local log = SpyButtons(ns)
    ns.Containers = { SetUnit = function() end }
    ns.DispelOverride = { MarkDirty = function() end }
    local spare = {
      healsilusStyleStale = true,
      healsilusEvents = { UnregisterAllEvents = function() end, RegisterUnitEvent = function() end },
    }
    ns.UnitButton:SetUnit(spare, "raid3")
    assertEquals(log, { "style:raid3", "all:raid3" })
    assertNil(spare.healsilusStyleStale)
  end)

  it("only registers clicks again for frame settings", function()
    local ns = LoadUnitButton()
    local log = SpyButtons(ns)
    ns.UnitButton.buttons = { [{ unit = "party1" }] = true }
    ns.Events:Fire("SETTINGS_CHANGED", "frames")
    assertEquals(log, { "clicks:party1" })
  end)
end)

describe("UnitButton work saved", function()
  -- Marco de avisos falso: lo que tiene apuntado (evento → unidad) y cuántas veces se vació.
  local function EventFrame()
    local frame = { events = {}, clears = 0 }
    function frame:RegisterUnitEvent(event, unit)
      self.events[event] = unit
    end
    function frame:UnregisterEvent(event)
      self.events[event] = nil
    end
    function frame:UnregisterAllEvents()
      self.events = {}
      self.clears = self.clears + 1
    end
    return frame
  end

  local function CountCalls(owner, name, replacement)
    local counter = { calls = 0 }
    local original = owner[name]
    owner[name] = function(...)
      counter.calls = counter.calls + 1
      if replacement then
        return replacement(...)
      end
      return original(...)
    end
    return counter
  end

  it("does nothing when the header hands a bar the same unit, and the roster change refreshes who is behind it", function()
    local ns, environment = LoadUnitButton()
    local containers = { calls = 0 }
    ns.Containers = {
      SetUnit = function()
        containers.calls = containers.calls + 1
      end,
    }
    local updates = CountCalls(ns.UnitButton, "UpdateAll", function() end)
    local button = { healsilusEvents = EventFrame() }
    ns.UnitButton.buttons = { [button] = true }
    ns.UnitButton:SetUnit(button, "raid3")
    assertEquals(button.healsilusEvents.events.UNIT_HEALTH, "raid3")
    -- Maná y energía, solo si la barra enseña su barra de recurso (UpdatePower).
    assertNil(button.healsilusEvents.events.UNIT_POWER_UPDATE)
    assertEquals({ updates.calls, containers.calls, button.healsilusEvents.clears }, { 1, 1, 1 })
    ns.UnitButton:SetUnit(button, "raid3")
    assertEquals({ updates.calls, containers.calls, button.healsilusEvents.clears }, { 1, 1, 1 })
    ns.UnitButton:Initialize()
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals({ updates.calls, containers.calls, button.healsilusEvents.clears }, { 2, 2, 1 })
    assertEquals(#ns.DispelOverride.marked, 2)
    ns.UnitButton:SetUnit(button, "raid4")
    assertEquals(button.healsilusEvents.events.UNIT_HEALTH, "raid4")
    assertEquals({ updates.calls, button.healsilusEvents.clears }, { 3, 2 })
  end)

  -- El rango por nivel de los clics es el de la persona de la barra: otra unidad, otra persona tras un cambio de
  -- grupo u otro objetivo o foco lo cambian.
  it("asks for the click ranks of the person behind a bar when it changes", function()
    local ns, environment = LoadUnitButton()
    ns.Containers.SetUnit = function() end
    CountCalls(ns.UnitButton, "UpdateAll", function() end)
    local party = { healsilusEvents = EventFrame() }
    local target = { unit = "target", healsilusEvents = EventFrame() }
    ns.UnitButton.buttons = { [party] = true, [target] = true }
    ns.UnitButton:SetUnit(party, "raid3")
    assertEquals(ns.ClickCast.ranked, { party })
    ns.UnitButton:SetUnit(party, "raid3")
    assertEquals(#ns.ClickCast.ranked, 1)
    ns.UnitButton:Initialize()
    ns.ClickCast.ranked = {}
    environment.__fireEvent("PLAYER_TARGET_CHANGED")
    assertEquals(ns.ClickCast.ranked, { target })
    ns.ClickCast.ranked = {}
    ns.UnitButton.buttons = { [party] = true }
    environment.__fireEvent("GROUP_ROSTER_UPDATE")
    assertEquals(ns.ClickCast.ranked, { party })
  end)

  it("repaints the bar color on a health change only when it follows the health or the state changed", function()
    local ns, _, world = LoadUnitButton()
    ns.Prediction = { Update = function() end }
    CountCalls(ns.UnitButton, "UpdateHealth", function() end)
    local fades = CountCalls(ns.UnitButton, "UpdateFade", function() end)
    local colors = CountCalls(ns.UnitButton, "UpdateColor", function() end)
    local party = FakeButton("party1")
    ns.UnitButton:OnUnitEvent(party, "UNIT_HEALTH")
    ns.UnitButton:OnUnitEvent(party, "UNIT_HEALTH")
    assertEquals(colors.calls, 0)
    world.dead = true
    ns.UnitButton:OnUnitEvent(party, "UNIT_HEALTH")
    assertEquals(colors.calls, 1)
    ns.Styles.active.bar.colorMode = "HEALTH"
    ns.UnitButton:OnUnitEvent(party, "UNIT_MAXHEALTH")
    assertEquals(colors.calls, 2)
    -- Banderas sin cambio de estado: nada; al revivir, opacidad, texto y color.
    fades.calls = 0
    ns.UnitButton:OnUnitEvent(party, "UNIT_FLAGS")
    assertEquals({ fades.calls, colors.calls }, { 0, 2 })
    world.dead = false
    ns.UnitButton:OnUnitEvent(party, "UNIT_FLAGS")
    assertEquals({ fades.calls, colors.calls }, { 1, 3 })
    -- El nombre y la clase de quien acaba de entrar pueden llegar tarde: con el nombre, también el color.
    ns.UnitButton:OnUnitEvent(party, "UNIT_NAME_UPDATE")
    assertEquals(colors.calls, 4)
  end)

  -- Ser fantasma es una bandera de jugador: al liberar el espíritu la vida llega antes que ella, así que la barra se
  -- lee viva un momento y solo PLAYER_FLAGS_CHANGED dice que ya es un fantasma (los marcos de banda de Blizzard
  -- releen su estado con ese aviso, CompactUnitFrame.lua de la rama forever). Sin él, la barra de un fantasma no
  -- volvía a estar muerta y el clic de resucitar no se ponía.
  it("reads a member who released the spirit as dead again when the ghost flag arrives", function()
    local ns, _, world = LoadUnitButton()
    ns.Prediction = { Update = function() end }
    ns.Containers.SetUnit = function() end
    CountCalls(ns.UnitButton, "UpdateAll", function() end)
    CountCalls(ns.UnitButton, "UpdateHealth", function() end)
    local fades = CountCalls(ns.UnitButton, "UpdateFade", function() end)
    local colors = CountCalls(ns.UnitButton, "UpdateColor", function() end)
    local party = FakeButton("party1")
    party.healsilusEvents = EventFrame()
    ns.UnitButton:SetUnit(party, "party1")
    assertEquals(party.healsilusEvents.events.PLAYER_FLAGS_CHANGED, "party1")
    world.dead = true
    ns.UnitButton:OnUnitEvent(party, "UNIT_HEALTH")
    assertEquals(party.healsilusState, "DEAD")
    -- Libera: vuelve a tener vida antes de que se sepa que es un fantasma.
    world.dead = false
    ns.UnitButton:OnUnitEvent(party, "UNIT_HEALTH")
    assertNil(party.healsilusState)
    local marked = #ns.DispelOverride.marked
    fades.calls, colors.calls = 0, 0
    world.dead = true
    ns.UnitButton:OnUnitEvent(party, "PLAYER_FLAGS_CHANGED")
    assertEquals(party.healsilusState, "DEAD")
    assertEquals(party.healsilus.statusText.text, "Dead")
    assertEquals({ #ns.DispelOverride.marked, fades.calls, colors.calls }, { marked + 1, 1, 1 })
    assertTrue(ns.DispelOverride.marked[marked + 1] == party)
    -- Ausente, no molestar...: cambian las banderas sin cambiar el estado y no se hace nada.
    ns.UnitButton:OnUnitEvent(party, "PLAYER_FLAGS_CHANGED")
    assertEquals({ #ns.DispelOverride.marked, fades.calls, colors.calls }, { marked + 1, 1, 1 })
  end)

  it("leaves aura changes alone in combat", function()
    local ns = LoadUnitButton()
    local marked = 0
    ns.MissingBuffs = {
      MarkDirty = function()
        marked = marked + 1
      end,
    }
    local party = FakeButton("party1")
    ns.CombatQueue.inCombat = true
    ns.UnitButton:OnUnitEvent(party, "UNIT_AURA")
    assertEquals({ marked, #ns.DispelOverride.marked }, { 0, 0 })
    ns.CombatQueue.inCombat = false
    ns.UnitButton:OnUnitEvent(party, "UNIT_AURA")
    assertEquals({ marked, #ns.DispelOverride.marked }, { 1, 1 })
  end)

  it("asks nothing about full health while bars are never faded", function()
    local ns, environment = LoadUnitButton()
    local health = CountCalls(environment, "UnitHealth", function()
      return 50
    end)
    local protected = CountCalls(ns, "Protect")
    local party = FakeButton("party1")
    party.healsilus.fadeKnown = 1
    ns.UnitButton:UpdateFade(party)
    assertEquals({ health.calls, protected.calls }, { 0, 0 })
  end)
end)

-- Compañeros rusos (2026-12-10): su nombre no se veía en las barras. El texto del nombre nace con una fuente de
-- Blizzard que sí trae cirílico, pero el estilo le ponía Fonts\FRIZQT__.TTF, que en un cliente que no es ruso no
-- lo trae. Con cada fuente propia del estilo, el nombre tiene que verse entero.
describe("UnitButton names in other alphabets", function()
  -- Barra entera con los marcos falsos de las pruebas de punta a punta (niveles, texturas y textos que guardan su
  -- fuente y su texto), del estilo activo.
  local function BuildButton(ns, environment, unit)
    environment.CreateFrame = function(kind, name, parent, template)
      return FakeFrames.New(environment.__state, kind, name, parent, template)
    end
    local frame = environment.CreateFrame("Button")
    frame.unit = unit
    ns.UnitButton:BuildVisuals(frame)
    return frame
  end

  it("shows a Cyrillic name with every font a style can choose", function()
    local ns, environment = LoadUnitButton()
    environment.UnitName = function(unit)
      return unit == "party1" and "Владимир" or nil
    end
    for _, key in ipairs(ns.Media.FONT_ORDER) do
      ns.Styles.active.text.font = key
      local frame = BuildButton(ns, environment, "party1")
      ns.UnitButton:UpdateName(frame)
      local nameText = frame.healsilus.nameText
      assertEquals(nameText.text, "Владимир")
      assertTrue(Stubs.FontShows(nameText.font[1], nameText.text), key .. ": " .. tostring(nameText.font[1]))
    end
  end)

  -- Una fuente que no existe (de LibSharedMedia y el addon que la traía ya no está) cae en la de serie.
  it("falls back to the default font, which shows Cyrillic, when the chosen one does not load", function()
    local ns, environment = LoadUnitButton()
    environment.UnitName = function()
      return "Владимир"
    end
    ns.Styles.active.text.font = "Gone"
    environment.LibStub = function()
      return { Fetch = function()
        return "Interface\\AddOns\\Gone\\Gone.ttf"
      end }
    end
    local frame = BuildButton(ns, environment, "party1")
    ns.UnitButton:UpdateName(frame)
    local nameText = frame.healsilus.nameText
    assertEquals(nameText.font[1], ns.Media.DEFAULT_FONT)
    assertTrue(Stubs.FontShows(nameText.font[1], nameText.text))
  end)
end)
