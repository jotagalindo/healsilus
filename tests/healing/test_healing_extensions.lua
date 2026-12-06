-- Casos que salen del núcleo (tarea 10) con lo que la curación añade a Widgets, Media y Curves. Copiados sin
-- cambios de tests/core; la tarea 11 los adapta a Arsilus_Healing/Core/Extensions.lua y los pone en tests/run.lua.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local CONFIG_FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua",
}

local function LoadConfig()
  local environment = Stubs.NewEnvironment()
  environment.StaticPopupDialogs = {}
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid" }
  local ns = Loader.Load(environment, CONFIG_FILES)
  ns.Profiles = {
    source = "class", characterKey = "Arsilus-Bah", classToken = "DRUID", active = ns.Database.DefaultProfile(),
    ActiveSpecGroup = function()
      return 2
    end,
  }
  return ns, environment
end

local WIDGETS_FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus/UI/Widgets.lua",
}

-- Marcos permisivos que guardan sus scripts para poder lanzarlos a mano.
local function LoadWidgets()
  local environment = Stubs.NewEnvironment()
  environment.StaticPopupDialogs = {}
  local ns = Loader.Load(environment, WIDGETS_FILES)
  environment.CreateFrame = function()
    local frame = Stubs.NewMock()
    frame.scripts = {}
    frame.SetScript = function(self, kind, handler)
      self.scripts[kind] = handler
    end
    return frame
  end
  return ns, environment
end

local function LoadMedia()
  local environment = Stubs.NewEnvironment()
  environment.CreateColor = function(red, green, blue, alpha)
    return { r = red, g = green, b = blue, a = alpha }
  end
  local ns = Loader.Load(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus/Frames/Media.lua", "Arsilus/Frames/Curves.lua" })
  return ns, environment
end

local function InstallCurveApi(environment)
  local created = {}
  local function Factory()
    local curve = { points = {} }
    function curve:SetType(kind)
      self.kind = kind
    end
    function curve:AddPoint(position, value)
      self.points[#self.points + 1] = { position, value }
    end
    created[#created + 1] = curve
    return curve
  end
  environment.C_CurveUtil = { CreateCurve = Factory, CreateColorCurve = Factory }
  environment.Enum.LuaCurveType = { Linear = 0, Step = 1 }
  environment.UnitHealthPercent = function()
    return 1
  end
  return created
end

describe("Config", function()
  it("writes section settings into the active profile and announces the section", function()
    local ns = LoadConfig()
    local announced = {}
    ns.Events:Register("SETTINGS_CHANGED", function(section)
      announced[#announced + 1] = section
    end)
    ns.Widgets.SectionSetter("frames", "width")(90)
    assertEquals(ns.Profiles.active.frames.width, 90)
    assertEquals(ns.Widgets.SectionGetter("frames", "width")(), 90)
    assertEquals(announced, { "frames" })
  end)
end)

describe("Widgets style setter", function()
  it("writes the value and names the part of the style that changed", function()
    local ns = LoadWidgets()
    ns.Styles = { active = ns.StyleData.DefaultStyle() }
    local changes = {}
    ns.Config = {
      Changed = function(_, section, part)
        changes[#changes + 1] = { section, part }
      end,
    }
    ns.Widgets.StyleSetter("power", "thickness")(6)
    assertEquals(ns.Styles.active.power.thickness, 6)
    assertEquals(changes, { { "style", "power" } })
    assertTrue(ns.Widgets.StyleGetter("power", "thickness")() == 6)
  end)
end)

describe("Media", function()
  it("builds the dispel color map from the profile colors, with defaults for missing types", function()
    local ns = LoadMedia()
    local map = ns.Media.DispelColorMap({ Magic = { r = 0.1, g = 0.2, b = 0.3 } })
    assertEquals(map.Magic, { r = 0.1, g = 0.2, b = 0.3, a = 1 })
    assertEquals(map.Poison, { r = 0, g = 0.6, b = 0, a = 1 })
    assertEquals(map.Curse, { r = 0.6, g = 0, b = 1, a = 1 })
  end)
end)

describe("Curves", function()
  it("builds the health color curve from the style's colors and thresholds and reuses it", function()
    local ns, environment = LoadMedia()
    local created = InstallCurveApi(environment)
    local bar = ns.StyleData.DefaultStyle().bar
    local curve = ns.Curves:HealthColor(bar)
    assertTrue(ns.Curves:HealthColor(ns.DeepCopy(bar)) == curve)
    assertEquals(#created, 1)
    assertEquals(curve.points, {
      { 0, { r = 1, g = 0, b = 0, a = 1 } },
      { 0.3, { r = 1, g = 0, b = 0, a = 1 } },
      { 0.65, { r = 1, g = 1, b = 0, a = 1 } },
      { 1, { r = 0, g = 1, b = 0, a = 1 } },
    })
    bar.critical = { r = 0.5, g = 0, b = 0.5 }
    assertTrue(ns.Curves:HealthColor(bar) ~= curve)
    assertEquals(#created, 2)
  end)
end)
