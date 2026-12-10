-- Barras de recurso del jugador debajo de su marco (Arsilus_Power/Frames/PowerBars.lua): qué barras se ven en cada
-- forma del druida, dónde se anclan y cuánto se mueven, sus valores (también secretos) y cómo se deslizan, su texto,
-- sus avisos y el interruptor.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Power/Core/Database.lua", "Arsilus_Power/Frames/PowerBars.lua" }

-- Enum.PowerType de Forever y Enum.StatusBarInterpolation.ExponentialEaseOut.
local MANA, RAGE, ENERGY = 0, 1, 3
local SMOOTH = 1

-- Un druida en forma normal con marcos falsos. options.noPlayerFrame: sin PlayerFrame; options.noContainer: sin
-- PlayerBottomManagedFrameContainer; options.curves: con la API de curvas (para el %); options.noInterpolation: un
-- cliente sin Enum.StatusBarInterpolation; options.noAtlases: un cliente sin las barras del marco de jugador
-- (C_Texture.GetAtlasInfo no las conoce). world.power: currentType y, por
-- tipo, { valor, máximo }; world.reads cuenta las llamadas a UnitPower por tipo. El módulo, encendido (world.enabled)
-- y con su apartado listo y el perfil de serie, ya ha entrado al mundo (PLAYER_ENTERING_WORLD: primer repaso).
local function LoadBars(options)
  options = options or {}
  local environment = Stubs.NewEnvironment()
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  if not options.noInterpolation then
    environment.Enum = { StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = SMOOTH } }
  end
  -- Las barras del marco de jugador de Forever (Mainline/PlayerFrame.xml y UnitFrame.lua las usan).
  environment.C_Texture = {
    GetAtlasInfo = function(atlas)
      if options.noAtlases or not string.find(atlas, "^UI%-HUD%-UnitFrame%-Player%-PortraitOn%-Bar%-") then
        return nil
      end
      return { width = 124, height = 10 }
    end,
  }
  if not options.noPlayerFrame then
    environment.PlayerFrame = FakeFrames.New(state, "Frame", "PlayerFrame", environment.UIParent)
    if not options.noContainer then
      environment.PlayerBottomManagedFrameContainer = FakeFrames.New(state, "Frame",
        "PlayerBottomManagedFrameContainer", environment.UIParent)
    end
  end
  local world = {
    power = { currentType = MANA, [MANA] = { 1884, 5000 }, [RAGE] = { 0, 100 }, [ENERGY] = { 100, 100 } },
    reads = {}, enabled = true,
  }
  environment.UnitPowerType = function()
    return world.power.currentType
  end
  environment.UnitPower = function(_, powerType)
    world.reads[powerType] = (world.reads[powerType] or 0) + 1
    return world.power[powerType][1]
  end
  environment.UnitPowerMax = function(_, powerType)
    return world.power[powerType][2]
  end
  if options.curves then
    Stubs.InstallCurveApi(environment, { withColor = true })
    environment.UnitPowerPercent = function(_, powerType, unmodified, curve)
      world.percentArguments = { powerType, unmodified, curve ~= nil }
      local entry = world.power[powerType]
      if Stubs.IsSecret(entry[1]) then
        return Stubs.MakeSecret()
      end
      return entry[1] / entry[2] * 100
    end
  end
  local ns = Loader.LoadAddons(environment, FILES).power
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  ns.SectionReady = function()
    return true
  end
  ns.IsEnabled = function()
    return world.enabled
  end
  environment.__fireEvent("PLAYER_ENTERING_WORLD", true, false)
  return ns, environment, world
end

local function Shown(ns)
  local shown = {}
  for _, key in ipairs(ns.Database.BAR_KEYS) do
    local bar = ns.PowerBars.bars[key]
    if bar and bar:IsShown() then
      shown[#shown + 1] = key
    end
  end
  return shown
end

-- Primer punto de anclaje de un marco: (punto, marco, punto del marco, x, y), con el marco comparado por identidad.
local function AssertPoint(frame, point, relativeTo, relativePoint, x, y)
  local actualPoint, actualRelative, actualRelativePoint, actualX, actualY = frame:GetPoint()
  assertTrue(actualRelative == relativeTo, "anchored to another frame")
  assertEquals({ actualPoint, actualRelativePoint, actualX, actualY }, { point, relativePoint, x, y })
end

local function Shift(environment, world, powerType, event)
  world.power.currentType = powerType
  if event == "UPDATE_SHAPESHIFT_FORM" then
    environment.__fireEvent(event)
  else
    environment.__fireEvent("UNIT_DISPLAYPOWER", "player")
  end
end

describe("PowerBars in each druid form", function()
  it("shows nothing in caster form and the mana in cat and bear form, with its value and maximum", function()
    local ns, environment, world = LoadBars()
    local bars = ns.PowerBars
    bars:Refresh()
    assertEquals(Shown(ns), {})
    assertFalse(bars.holder:IsShown())
    Shift(environment, world, ENERGY)
    assertEquals(Shown(ns), { "mana" })
    assertTrue(bars.holder:IsShown())
    local mana = bars.bars.mana
    assertEquals(mana:GetValue(), 1884)
    assertEquals(mana.range, { 0, 5000 })
    assertEquals(mana.height, 10)
    assertEquals(mana.width, 124)
    assertEquals(bars.holder.height, 10)
    Shift(environment, world, RAGE, "UPDATE_SHAPESHIFT_FORM")
    assertEquals(Shown(ns), { "mana" })
    Shift(environment, world, MANA, "UPDATE_SHAPESHIFT_FORM")
    assertEquals(Shown(ns), {})
    assertFalse(bars.holder:IsShown())
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
  end)

  it("paints each bar with the player frame's own bar of its power, with nothing dark around it", function()
    local ns = LoadBars()
    ns.PowerBars:Refresh()
    local bars = ns.PowerBars.bars
    for key, element in pairs({ mana = "Mana", energy = "Energy", rage = "Rage" }) do
      local fill = bars[key]:GetStatusBarTexture()
      assertEquals(fill.texture, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-" .. element, key)
      assertEquals(fill.vertexColor, nil, key .. " untinted")
      assertFalse(bars[key].background:IsShown(), key .. " without the tinted background")
      -- El hueco oscuro va dentro de la barra, nunca por fuera.
      assertEquals(bars[key].shade.colorTexture, { 0, 0, 0, 0.7 }, key)
      local shadePoints = bars[key].shade.points
      assertEquals(#shadePoints, 1, key)
      assertTrue(shadePoints[1].point == "ALL" and shadePoints[1].relativeTo == bars[key], key .. " shade on the bar")
      assertEquals(bars[key].edge, nil, key .. " without the black edge")
    end
  end)

  it("puts the player frame's gold frame around the bars, with a gold line between two of them", function()
    local ns, environment, world = LoadBars()
    local settings = ns.Profiles.active.playerBars
    settings.energy.show, settings.energy.when = true, "ALWAYS"
    Shift(environment, world, ENERGY)
    local holder = ns.PowerBars.holder
    -- De fuera adentro: 1 px oscuro, 3 px dorados y 1 px marrón pegado a las barras.
    local expected = {
      { 5, { 0.05, 0.03, 0.01, 1 } }, { 4, { 0.71, 0.59, 0.42, 1 } }, { 1, { 0.29, 0.21, 0.12, 1 } },
    }
    for position, layer in ipairs(expected) do
      local texture = holder.frameLayers[position]
      local inset, color = layer[1], layer[2]
      assertEquals(texture.colorTexture, color, "layer " .. position)
      assertEquals(texture.drawLayer, { "BACKGROUND", position - 4 }, "layer " .. position)
      assertTrue(texture.points[1].relativeTo == holder and texture.points[2].relativeTo == holder)
      assertEquals({ texture.points[1].point, texture.points[1].x, texture.points[1].y }, { "TOPLEFT", -inset, inset })
      assertEquals({ texture.points[2].point, texture.points[2].x, texture.points[2].y },
        { "BOTTOMRIGHT", inset, -inset })
    end
    -- La raya de 2 px en medio del hueco de 4 entre el maná y la energía, del ancho del dorado de los lados; la barra
    -- de arriba no la lleva.
    local bars = ns.PowerBars.bars
    assertFalse(bars.mana.separator:IsShown())
    local separator = bars.energy.separator
    assertTrue(separator:IsShown())
    assertEquals(separator.colorTexture, { 0.71, 0.59, 0.42, 1 })
    assertEquals({ separator.points[1].point, separator.points[1].relativePoint, separator.points[1].x,
      separator.points[1].y }, { "TOPLEFT", "TOPLEFT", -4, 3 })
    assertEquals({ separator.points[2].point, separator.points[2].relativePoint, separator.points[2].x,
      separator.points[2].y }, { "BOTTOMRIGHT", "TOPRIGHT", 4, 1 })
    AssertPoint(bars.energy, "TOPLEFT", holder, "TOPLEFT", 0, -14)
  end)

  it("falls back to a flat bar in its power's color when the client lacks the player frame's bars", function()
    local ns = LoadBars({ noAtlases = true })
    ns.PowerBars:Refresh()
    local bars = ns.PowerBars.bars
    assertEquals(bars.mana:GetStatusBarTexture().vertexColor, { 0.3, 0.55, 1, 1 })
    assertEquals(bars.energy:GetStatusBarTexture().vertexColor, { 1, 1, 0, 1 })
    assertEquals(bars.rage:GetStatusBarTexture().vertexColor, { 1, 0, 0, 1 })
    assertTrue(bars.rage.background:IsShown())
    assertEquals(bars.rage.background.colorTexture, { 1, 0, 0, 0.25 })
  end)

  it("stacks the bars set to always in mana, energy, rage order with the chosen height, the current one included", function()
    local ns, environment, world = LoadBars()
    local settings = ns.Profiles.active.playerBars
    settings.energy.show, settings.energy.when = true, "ALWAYS"
    settings.rage.show, settings.rage.when = true, "ALWAYS"
    settings.height = 14
    Shift(environment, world, ENERGY)
    assertEquals(Shown(ns), { "mana", "energy", "rage" })
    local bars = ns.PowerBars.bars
    AssertPoint(bars.mana, "TOPLEFT", ns.PowerBars.holder, "TOPLEFT", 0, 0)
    AssertPoint(bars.energy, "TOPLEFT", ns.PowerBars.holder, "TOPLEFT", 0, -18)
    AssertPoint(bars.rage, "TOPLEFT", ns.PowerBars.holder, "TOPLEFT", 0, -36)
    assertEquals(bars.rage.height, 14)
    assertEquals(ns.PowerBars.holder.height, 50)
    -- En forma normal el maná es el de ahora y no está en "siempre": las otras dos suben.
    Shift(environment, world, MANA)
    assertEquals(Shown(ns), { "energy", "rage" })
    AssertPoint(bars.energy, "TOPLEFT", ns.PowerBars.holder, "TOPLEFT", 0, 0)
  end)

  it("never shows a power the character does not have, not even set to always", function()
    local ns, environment, world = LoadBars()
    ns.Profiles.active.playerBars.mana.when = "ALWAYS"
    world.power[MANA] = { 0, 0 }
    Shift(environment, world, RAGE)
    assertEquals(Shown(ns), {})
    assertFalse(ns.PowerBars.holder:IsShown())
  end)
end)

describe("PowerBars with secret values", function()
  it("hands secret values and maximums to the bar untouched and shows the bars when the current power is secret", function()
    local ns, environment, world = LoadBars()
    world.power[MANA] = { Stubs.MakeSecret(), Stubs.MakeSecret() }
    world.power.currentType = Stubs.MakeSecret()
    ns.Profiles.active.playerBars.text = false
    environment.__fireEvent("UNIT_DISPLAYPOWER", "player")
    assertEquals(Shown(ns), { "mana" })
    local mana = ns.PowerBars.bars.mana
    assertTrue(Stubs.IsSecret(mana:GetValue()))
    assertTrue(Stubs.IsSecret(mana.range[2]))
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
  end)

  it("writes a secret text with SetFormattedText when string.format refuses it, notes it once and stops trying", function()
    local ns, environment, world = LoadBars({ curves = true })
    world.power[MANA] = { Stubs.MakeSecret(), 5000 }
    local formatted = {}
    Shift(environment, world, ENERGY)
    local mana = ns.PowerBars.bars.mana
    for side, text in pairs({ left = mana.leftText, right = mana.rightText }) do
      text.SetFormattedText = function(_, pattern, value)
        formatted[#formatted + 1] = { side, pattern, Stubs.IsSecret(value) }
      end
    end
    ns.PowerBars:Refresh()
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    local errors = environment.__addons.Arsilus.Diagnostics.errors
    assertEquals(#errors, 1)
    assertEquals(errors[1].context, "PowerBars:Text")
    assertTrue(ns.PowerBars.formatFailed)
    assertEquals(formatted, {
      { "right", "%.0f", true }, { "left", "%.0f%%", true }, { "right", "%.0f", true }, { "left", "%.0f%%", true },
    })
  end)

  it("leaves the bar without text when the client refuses both ways of writing it", function()
    local ns, environment, world = LoadBars({ curves = true })
    world.power[MANA] = { Stubs.MakeSecret(), 5000 }
    Shift(environment, world, ENERGY)
    local mana = ns.PowerBars.bars.mana
    for _, text in ipairs({ mana.leftText, mana.rightText }) do
      text.SetFormattedText = function()
        error("refused")
      end
    end
    ns.PowerBars:Refresh()
    ns.PowerBars:Refresh()
    local contexts = {}
    for _, entry in ipairs(environment.__addons.Arsilus.Diagnostics.errors) do
      contexts[#contexts + 1] = entry.context
    end
    assertEquals(contexts, { "PowerBars:Text", "PowerBars:TextFormatted" })
    assertEquals(mana.leftText:GetText(), "")
    assertEquals(mana.rightText:GetText(), "")
  end)
end)

-- Como el marco de jugador con "Texto de estado: ambos" (TextStatusBar.lua de Forever): el % a la izquierda y el valor
-- a la derecha, con la fuente TextStatusBarText; el % solo en el maná.
describe("PowerBars text", function()
  it("writes the % at the left end and the value at the right end of the mana bar, in the status bar font", function()
    local ns, environment, world = LoadBars({ curves = true })
    Shift(environment, world, ENERGY)
    local mana = ns.PowerBars.bars.mana
    assertEquals(mana.leftText:GetText(), "38%")
    assertEquals(mana.rightText:GetText(), "1884")
    assertEquals(world.percentArguments, { MANA, false, true })
    AssertPoint(mana.leftText, "LEFT", mana, "LEFT", 2, 0)
    AssertPoint(mana.rightText, "RIGHT", mana, "RIGHT", -2, 0)
    assertEquals(mana.leftText.fontTemplate, "TextStatusBarText")
    assertEquals(mana.rightText.fontTemplate, "TextStatusBarText")
  end)

  it("writes only the value, at the right end, on the energy and rage bars", function()
    local ns, environment, world = LoadBars({ curves = true })
    local settings = ns.Profiles.active.playerBars
    settings.energy.show, settings.energy.when = true, "ALWAYS"
    Shift(environment, world, ENERGY)
    local energy = ns.PowerBars.bars.energy
    assertTrue(energy:IsShown())
    assertFalse(energy.leftText:IsShown())
    assertEquals(energy.leftText:GetText(), nil)
    assertEquals(energy.rightText:GetText(), "100")
  end)

  it("writes only the value when the client has no curves", function()
    local ns, environment, world = LoadBars()
    Shift(environment, world, ENERGY)
    local mana = ns.PowerBars.bars.mana
    assertFalse(mana.leftText:IsShown())
    assertEquals(mana.rightText:GetText(), "1884")
  end)

  it("hides the text and does not write it when the text is off", function()
    local ns, environment, world = LoadBars({ curves = true })
    ns.Profiles.active.playerBars.text = false
    Shift(environment, world, ENERGY)
    local mana = ns.PowerBars.bars.mana
    for _, text in ipairs({ mana.leftText, mana.rightText }) do
      assertFalse(text:IsShown())
      assertEquals(text:GetText(), nil)
    end
  end)
end)

describe("PowerBars anchor", function()
  it("hangs from the player frame, under the area Blizzard keeps below it for the combo points", function()
    local ns, environment = LoadBars()
    ns.PowerBars:Refresh()
    local holder = ns.PowerBars.holder
    assertTrue(holder:GetParent() == environment.PlayerFrame)
    -- 5 px más abajo: lo que mide el marco dorado, que va por fuera de las barras.
    AssertPoint(holder, "TOP", environment.PlayerBottomManagedFrameContainer, "BOTTOM", 0, -5)
    assertEquals(ns.PowerBars.anchor, "container")
  end)

  it("goes where Blizzard puts that area when the client has no such container", function()
    local ns, environment = LoadBars({ noContainer = true })
    ns.PowerBars:Refresh()
    AssertPoint(ns.PowerBars.holder, "TOP", environment.PlayerFrame, "BOTTOM", 30, 20)
    assertEquals(ns.PowerBars.anchor, "player")
  end)

  it("moves the bars by the profile's X and Y from their spot, and only re-anchors when they change", function()
    local ns, environment, world = LoadBars()
    local settings = ns.Profiles.active.playerBars
    settings.offsetX, settings.offsetY = 12, -8
    Shift(environment, world, ENERGY)
    local holder = ns.PowerBars.holder
    AssertPoint(holder, "TOP", environment.PlayerBottomManagedFrameContainer, "BOTTOM", 12, -13)
    local cleared = 0
    local clearAllPoints = holder.ClearAllPoints
    holder.ClearAllPoints = function(frame)
      cleared = cleared + 1
      return clearAllPoints(frame)
    end
    environment.__fireEvent("UNIT_MAXPOWER", "player", "MANA")
    assertEquals(cleared, 0)
    settings.offsetY = 40
    ns.Events:Fire("SETTINGS_CHANGED", "playerBars")
    assertEquals(cleared, 1)
    AssertPoint(holder, "TOP", environment.PlayerBottomManagedFrameContainer, "BOTTOM", 12, 35)
  end)

  it("adds X and Y to Blizzard's spot when the client has no such container", function()
    local ns, environment, world = LoadBars({ noContainer = true })
    local settings = ns.Profiles.active.playerBars
    settings.offsetX, settings.offsetY = -50, 10
    Shift(environment, world, ENERGY)
    AssertPoint(ns.PowerBars.holder, "TOP", environment.PlayerFrame, "BOTTOM", -20, 30)
  end)

  it("shows nothing and says so without a player frame", function()
    local ns, environment, world = LoadBars({ noPlayerFrame = true })
    Shift(environment, world, ENERGY)
    assertEquals(ns.PowerBars.holder, nil)
    assertEquals(ns.PowerBars.anchor, "none")
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
  end)
end)

describe("PowerBars smooth bars", function()
  it("slides a bar that was already shown to its new value and puts a bar that appears at once", function()
    local ns, environment, world = LoadBars()
    Shift(environment, world, ENERGY)
    local mana = ns.PowerBars.bars.mana
    assertEquals(mana.interpolation, nil)
    world.power[MANA][1] = 2000
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    assertEquals(mana:GetValue(), 2000)
    assertEquals(mana.interpolation, SMOOTH)
    -- Rehacer las barras (otro máximo, otra forma con el maná a la vista) no la pone de golpe.
    mana.interpolation = nil
    Shift(environment, world, RAGE, "UPDATE_SHAPESHIFT_FORM")
    assertEquals(mana.interpolation, SMOOTH)
    -- Escondida en forma normal: al volver a salir, su valor de ahora al momento.
    Shift(environment, world, MANA)
    world.power[MANA][1] = 4000
    Shift(environment, world, ENERGY)
    assertEquals(mana:GetValue(), 4000)
    assertEquals(mana.interpolation, nil)
  end)

  it("slides every shown bar when the power update comes without a readable power", function()
    local ns, environment, world = LoadBars()
    ns.Profiles.active.playerBars.rage.show = true
    Shift(environment, world, ENERGY)
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", Stubs.MakeSecret())
    assertEquals(ns.PowerBars.bars.mana.interpolation, SMOOTH)
    assertEquals(ns.PowerBars.bars.rage.interpolation, SMOOTH)
  end)

  it("puts the value at once with smooth bars off or a client without interpolation", function()
    local ns, environment, world = LoadBars()
    ns.Profiles.active.playerBars.smooth = false
    Shift(environment, world, ENERGY)
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    assertEquals(ns.PowerBars.bars.mana.interpolation, nil)
    local other, otherEnvironment, otherWorld = LoadBars({ noInterpolation = true })
    Shift(otherEnvironment, otherWorld, ENERGY)
    otherEnvironment.__fireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    assertEquals(other.PowerBars.bars.mana.interpolation, nil)
    assertEquals(otherEnvironment.__addons.Arsilus.Diagnostics.errors, {})
  end)
end)

describe("PowerBars events", function()
  it("listens to the player's power only, and an update repaints only the bar of that power", function()
    local ns, environment, world = LoadBars()
    local settings = ns.Profiles.active.playerBars
    settings.rage.show = true
    Shift(environment, world, ENERGY)
    local frame = ns.PowerBars.eventFrame
    assertEquals(frame.events.UNIT_POWER_FREQUENT, { "player" })
    assertEquals(frame.events.UNIT_MAXPOWER, { "player" })
    assertEquals(frame.events.UNIT_DISPLAYPOWER, { "player" })
    assertTrue(frame.events.UPDATE_SHAPESHIFT_FORM)
    world.reads = {}
    world.power[MANA][1] = 1500
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", "MANA")
    assertEquals(ns.PowerBars.bars.mana:GetValue(), 1500)
    assertEquals(world.reads, { [MANA] = 1 })
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
    environment.__fireEvent("UNIT_POWER_FREQUENT", "target", "MANA")
    assertEquals(world.reads, { [MANA] = 1 })
    world.reads = {}
    environment.__fireEvent("UNIT_POWER_FREQUENT", "player", Stubs.MakeSecret())
    assertEquals(world.reads, { [MANA] = 1, [RAGE] = 1 })
  end)

  it("redoes the bars when a maximum changes, as a talent can give or take mana", function()
    local ns, environment, world = LoadBars()
    Shift(environment, world, ENERGY)
    world.power[MANA] = { 1884, 6000 }
    environment.__fireEvent("UNIT_MAXPOWER", "player", "MANA")
    assertEquals(ns.PowerBars.bars.mana.range, { 0, 6000 })
    world.power[MANA] = { 0, 0 }
    environment.__fireEvent("UNIT_MAXPOWER", "player", "MANA")
    assertEquals(Shown(ns), {})
  end)

  it("redoes the bars on entering the world, a profile change and its own settings, not on other settings", function()
    local ns, environment, world = LoadBars()
    world.power.currentType = ENERGY
    environment.__fireEvent("PLAYER_ENTERING_WORLD", true, false)
    assertEquals(Shown(ns), { "mana" })
    local other = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
    other.playerBars.mana.show = false
    ns.Profiles.active = other
    ns.Events:Fire("SETTINGS_CHANGED", "plates")
    assertEquals(Shown(ns), { "mana" })
    ns.Events:Fire("SETTINGS_CHANGED", "playerBars")
    assertEquals(Shown(ns), {})
    other.playerBars.mana.show = true
    ns.Events:Fire("PROFILE_CHANGED")
    assertEquals(Shown(ns), { "mana" })
    ns.Profiles.active = false
    ns.Events:Fire("READY")
    assertFalse(ns.PowerBars.holder:IsShown())
  end)
end)

describe("PowerBars switch", function()
  it("hides the bars and stops listening when switched off, and brings both back when switched on", function()
    local ns, environment, world = LoadBars()
    Shift(environment, world, ENERGY)
    local frame = ns.PowerBars.eventFrame
    world.enabled = false
    ns.PowerBars:ApplyEnabled(false)
    assertFalse(ns.PowerBars.holder:IsShown())
    assertEquals(frame.events.UNIT_POWER_FREQUENT, nil)
    assertEquals(frame.events.UPDATE_SHAPESHIFT_FORM, nil)
    assertTrue(frame.events.PLAYER_ENTERING_WORLD)
    world.enabled = true
    ns.PowerBars:ApplyEnabled(true)
    assertTrue(ns.PowerBars.holder:IsShown())
    assertEquals(frame.events.UNIT_POWER_FREQUENT, { "player" })
  end)

  it("tells /ars diag where it anchored, the current power and each ticked bar as the client gives it", function()
    local ns, environment, world = LoadBars()
    ns.Profiles.active.playerBars.rage.show = true
    world.power[RAGE] = { Stubs.MakeSecret(), 100 }
    Shift(environment, world, ENERGY)
    local summary = ns.PowerBars:Summary()
    assertEquals(summary.enabled, true)
    assertEquals(summary.anchor, "container")
    assertEquals(summary.currentType, ENERGY)
    assertEquals(#summary.bars, 2)
    assertEquals(summary.bars[1], { key = "mana", shown = true, value = 1884, maximum = 5000 })
    assertEquals(summary.bars[2].key, "rage")
    assertTrue(summary.bars[2].shown)
    assertTrue(Stubs.IsSecret(summary.bars[2].value))
    world.enabled = false
    assertEquals(ns.PowerBars:Summary(), { enabled = false, anchor = "container", currentType = ENERGY, bars = {} })
  end)
end)
