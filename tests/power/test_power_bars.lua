-- Barra de recurso del jugador dentro de su marco (Arsilus_Power/Frames/PowerBars.lua): qué barra se ve en cada forma
-- del druida, el marco de Blizzard con hueco para ella, sus valores (también secretos) y cómo se deslizan, su texto,
-- sus avisos y el interruptor.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")
local PlayerFrameFake = require("player_frame")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Power/Core/Database.lua", "Arsilus_Power/Frames/PowerBars.lua" }

-- Enum.PowerType de Forever y Enum.StatusBarInterpolation.ExponentialEaseOut.
local MANA, RAGE, ENERGY = 0, 1, 3
local SMOOTH = 1

-- Un druida en forma normal con marcos falsos y el marco de jugador de Blizzard (tests/lib/player_frame.lua).
-- options.noPlayerFrame: sin PlayerFrame; options.noPieces: un PlayerFrame sin las piezas que cambian con la tercera
-- barra; options.noContainer: sin PlayerBottomManagedFrameContainer; options.noAtlases: un cliente sin las barras del
-- marco de jugador; options.noFrameArt: un cliente sin el marco con tercera barra; options.curves: con la API de curvas
-- (para el %); options.noInterpolation: un cliente sin Enum.StatusBarInterpolation. world.power: currentType y, por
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
  -- Como el cliente, para un global: el gancho va después de la función.
  environment.hooksecurefunc = function(name, hook)
    local original = environment[name]
    environment[name] = function(...)
      original(...)
      hook(...)
    end
  end
  if not options.noPlayerFrame then
    local missing
    if options.noAtlases then
      missing = {}
      for _, atlas in ipairs(PlayerFrameFake.BAR_ATLASES) do
        missing[atlas] = true
      end
    elseif options.noFrameArt then
      missing = { [PlayerFrameFake.FRAME_ART] = true }
    end
    PlayerFrameFake.Install(environment, {
      noPieces = options.noPieces, noContainer = options.noContainer, missingAtlases = missing,
    })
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

-- Las piezas del marco de jugador que cambian con la tercera barra, como las deja ahora: si se ve la textura sin
-- tercera barra y la de con ella, el destello, la máscara de la barra de recurso y el Y de los puntos de combo.
local function FrameState(environment)
  local container = environment.PlayerFrame.PlayerFrameContainer
  local combo = environment.PlayerBottomManagedFrameContainer
  return {
    plain = container.FrameTexture:IsShown(), alternate = container.AlternatePowerFrameTexture:IsShown(),
    flash = { container.FrameFlash.atlas, container.FrameFlash.atlasSize },
    resourceMask = { environment.PlayerFrame_GetManaBar().ManaBarMask.atlas,
      environment.PlayerFrame_GetManaBar().ManaBarMask.atlasSize },
    combo = { combo.points[1].point, combo.points[1].relativePoint, combo.points[1].x, combo.points[1].y },
  }
end

local BLIZZARD_FRAME = {
  plain = true, alternate = false, flash = { "UI-HUD-UnitFrame-Player-PortraitOn-InCombat", true },
  resourceMask = { "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask", true }, combo = { "TOP", "BOTTOM", 30, 25 },
}
local THIRD_BAR_FRAME = {
  plain = false, alternate = true, flash = { "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource-InCombat", true },
  resourceMask = { "Unit_BarMask", true }, combo = { "TOP", "BOTTOM", 30, 15 },
}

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
    Shift(environment, world, RAGE, "UPDATE_SHAPESHIFT_FORM")
    assertEquals(Shown(ns), { "mana" })
    Shift(environment, world, MANA, "UPDATE_SHAPESHIFT_FORM")
    assertEquals(Shown(ns), {})
    assertFalse(bars.holder:IsShown())
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
  end)

  it("puts the bar in the player frame's third bar spot, 124 x 9 under its power bar", function()
    local ns, environment, world = LoadBars()
    Shift(environment, world, ENERGY)
    local holder = ns.PowerBars.holder
    assertTrue(holder:GetParent() == environment.PlayerFrame)
    -- Un nivel por encima de la textura del marco, para que la barra quede encima.
    assertEquals(holder:GetFrameLevel(), environment.PlayerFrame.PlayerFrameContainer:GetFrameLevel() + 1)
    for _, key in ipairs(ns.Database.BAR_KEYS) do
      local bar = ns.PowerBars.bars[key]
      AssertPoint(bar, "TOPLEFT", environment.PlayerFrame, "TOPLEFT", 87, -73)
      assertEquals({ bar.width, bar.height }, { 124, 9 }, key)
    end
    assertEquals(ns.PowerBars.place, "art")
  end)

  it("swaps Blizzard's player frame for the one with room for a third bar while the bar shows, as Blizzard does", function()
    local ns, environment, world = LoadBars()
    assertEquals(FrameState(environment), BLIZZARD_FRAME)
    Shift(environment, world, ENERGY)
    assertEquals(FrameState(environment), THIRD_BAR_FRAME)
    Shift(environment, world, RAGE, "UPDATE_SHAPESHIFT_FORM")
    assertEquals(FrameState(environment), THIRD_BAR_FRAME)
    Shift(environment, world, MANA)
    assertEquals(FrameState(environment), BLIZZARD_FRAME)
    assertTrue(ns.PowerBars.pieces ~= nil)
  end)

  it("swaps it again when Blizzard redoes its player frame, and never touches it while the bar is hidden", function()
    local _, environment, world = LoadBars()
    local touched = 0
    local alternate = environment.PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture
    local setShown = alternate.SetShown
    alternate.SetShown = function(texture, shown)
      touched = touched + 1
      return setShown(texture, shown)
    end
    Shift(environment, world, MANA)
    environment.__fireEvent("UNIT_MAXPOWER", "player", "MANA")
    assertEquals(touched, 0)
    Shift(environment, world, ENERGY)
    environment.PlayerFrame_ToPlayerArt()
    assertEquals(FrameState(environment), THIRD_BAR_FRAME)
    Shift(environment, world, MANA)
    environment.PlayerFrame_ToPlayerArt()
    assertEquals(FrameState(environment), BLIZZARD_FRAME)
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
  end)

  it("paints the bar with the player frame's own bar of its power, shaped by its mask, with no backing of its own", function()
    local ns = LoadBars()
    ns.PowerBars:Refresh()
    local bars = ns.PowerBars.bars
    for key, element in pairs({ mana = "Mana", energy = "Energy", rage = "Rage" }) do
      local bar = bars[key]
      local fill = bar:GetStatusBarTexture()
      assertEquals(fill.texture, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-" .. element, key)
      assertEquals(fill.vertexColor, nil, key .. " untinted")
      assertFalse(bar.background:IsShown(), key .. " without the tinted background")
      -- El marco de Blizzard trae el hueco oscuro: la barra no lleva el suyo.
      assertFalse(bar.shade:IsShown(), key .. " without its own shade")
      assertEquals({ bar.mask.kind, bar.mask.atlas, bar.mask.atlasSize },
        { "MaskTexture", "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask", true }, key)
      AssertPoint(bar.mask, "TOPLEFT", bar, "TOPLEFT", -2, 3)
      for _, texture in ipairs({ fill, bar.shade, bar.background }) do
        assertTrue(texture.masks[1] == bar.mask, key .. " masked")
      end
    end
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

  it("leaves Blizzard's frame alone and gives the bar a dark backing when the client lacks the frame with room for it", function()
    for _, options in ipairs({ { noFrameArt = true }, { noPieces = true } }) do
      local ns, environment, world = LoadBars(options)
      Shift(environment, world, ENERGY)
      assertEquals(Shown(ns), { "mana" })
      assertEquals(ns.PowerBars.place, "plain")
      local mana = ns.PowerBars.bars.mana
      assertTrue(mana.shade:IsShown())
      assertEquals(mana.shade.colorTexture, { 0, 0, 0, 0.7 })
      AssertPoint(mana, "TOPLEFT", environment.PlayerFrame, "TOPLEFT", 87, -73)
      if options.noFrameArt then
        assertEquals(FrameState(environment), BLIZZARD_FRAME)
      end
      assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
    end
  end)

  it("swaps the frame without moving any combo points when the client has no area for them", function()
    local ns, environment, world = LoadBars({ noContainer = true })
    Shift(environment, world, ENERGY)
    assertEquals(ns.PowerBars.place, "art")
    assertTrue(environment.PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture:IsShown())
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
  end)

  it("stacks the other bars under the player frame, below the third bar, and moves the combo points under them", function()
    local ns, environment, world = LoadBars()
    local settings = ns.Profiles.active.playerBars
    settings.mana.when = "ALWAYS"
    settings.energy.show, settings.energy.when = true, "ALWAYS"
    settings.rage.show, settings.rage.when = true, "ALWAYS"
    Shift(environment, world, MANA)
    assertEquals(Shown(ns), { "mana", "energy", "rage" })
    local bars = ns.PowerBars.bars
    AssertPoint(bars.mana, "TOPLEFT", environment.PlayerFrame, "TOPLEFT", 87, -73)
    -- Debajo del marco, en el X de la tercera barra: 1 px por debajo de donde acaba el marco (los puntos de combo de
    -- Blizzard, a +15) y cada una 1 px debajo de la anterior, con su hueco oscuro (ahí no hay marco que lo traiga).
    AssertPoint(bars.energy, "TOPLEFT", environment.PlayerFrame, "BOTTOMLEFT", 87, 14)
    AssertPoint(bars.rage, "TOPLEFT", environment.PlayerFrame, "BOTTOMLEFT", 87, 4)
    assertFalse(bars.mana.shade:IsShown())
    assertTrue(bars.energy.shade:IsShown())
    assertTrue(bars.rage.shade:IsShown())
    local frame = FrameState(environment)
    assertEquals(frame.combo, { "TOP", "BOTTOM", 30, -6 })
    frame.combo = THIRD_BAR_FRAME.combo
    assertEquals(frame, THIRD_BAR_FRAME)
    -- Blizzard rehace su marco: los puntos de combo vuelven debajo de las barras.
    environment.PlayerFrame_ToPlayerArt()
    assertEquals(FrameState(environment).combo, { "TOP", "BOTTOM", 30, -6 })
    -- Con una menos, la de abajo sube y los puntos de combo con ella.
    settings.mana.when = "NOT_CURRENT"
    ns.Events:Fire("SETTINGS_CHANGED", "playerBars")
    assertEquals(Shown(ns), { "energy", "rage" })
    AssertPoint(bars.energy, "TOPLEFT", environment.PlayerFrame, "TOPLEFT", 87, -73)
    assertFalse(bars.energy.shade:IsShown())
    AssertPoint(bars.rage, "TOPLEFT", environment.PlayerFrame, "BOTTOMLEFT", 87, 14)
    assertEquals(FrameState(environment).combo, { "TOP", "BOTTOM", 30, 4 })
    -- Una sola: los puntos de combo donde los pone Blizzard con tercera barra.
    settings.energy.show = false
    ns.Events:Fire("SETTINGS_CHANGED", "playerBars")
    assertEquals(Shown(ns), { "rage" })
    AssertPoint(bars.rage, "TOPLEFT", environment.PlayerFrame, "TOPLEFT", 87, -73)
    assertEquals(FrameState(environment), THIRD_BAR_FRAME)
    assertEquals(environment.__addons.Arsilus.Diagnostics.errors, {})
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
    settings.mana.show = false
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

describe("PowerBars place", function()
  it("shows nothing and says so without a player frame", function()
    local ns, environment, world = LoadBars({ noPlayerFrame = true })
    Shift(environment, world, ENERGY)
    assertEquals(ns.PowerBars.holder, nil)
    assertEquals(ns.PowerBars.place, "none")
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
  it("hides the bar, gives Blizzard its frame back and stops listening when switched off, and undoes it all when switched on", function()
    local ns, environment, world = LoadBars()
    Shift(environment, world, ENERGY)
    local frame = ns.PowerBars.eventFrame
    world.enabled = false
    ns.PowerBars:ApplyEnabled(false)
    assertFalse(ns.PowerBars.holder:IsShown())
    assertEquals(FrameState(environment), BLIZZARD_FRAME)
    assertEquals(frame.events.UNIT_POWER_FREQUENT, nil)
    assertEquals(frame.events.UPDATE_SHAPESHIFT_FORM, nil)
    assertTrue(frame.events.PLAYER_ENTERING_WORLD)
    world.enabled = true
    ns.PowerBars:ApplyEnabled(true)
    assertTrue(ns.PowerBars.holder:IsShown())
    assertEquals(FrameState(environment), THIRD_BAR_FRAME)
    assertEquals(frame.events.UNIT_POWER_FREQUENT, { "player" })
  end)

  it("tells /ars diag where the bars go, the current power and each ticked bar as the client gives it", function()
    local ns, environment, world = LoadBars()
    ns.Profiles.active.playerBars.rage.show = true
    world.power[RAGE] = { Stubs.MakeSecret(), 100 }
    Shift(environment, world, ENERGY)
    local summary = ns.PowerBars:Summary()
    assertEquals(summary.enabled, true)
    assertEquals(summary.place, "art")
    assertEquals(summary.currentType, ENERGY)
    assertEquals(#summary.bars, 2)
    assertEquals(summary.bars[1], { key = "mana", shown = true, value = 1884, maximum = 5000 })
    assertEquals(summary.bars[2].key, "rage")
    assertTrue(summary.bars[2].shown)
    assertTrue(Stubs.IsSecret(summary.bars[2].value))
    world.enabled = false
    assertEquals(ns.PowerBars:Summary(), { enabled = false, place = "art", currentType = ENERGY, bars = {} })
  end)
end)
