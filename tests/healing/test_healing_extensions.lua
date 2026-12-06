-- Lo que la curación añade a piezas del núcleo (Arsilus_Healing/Core/Extensions.lua): controles de su apartado y
-- del estilo activo en Widgets, el mapa de colores de dispel en Media y los estilos en Serializer. Las curvas son
-- las del núcleo, compartidas.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua" }

-- La curación con el núcleo entero (sin arranque) y la tabla del núcleo.
local function LoadHealing(environment)
  local addons = Loader.LoadAddons(environment or Stubs.NewEnvironment(), FILES)
  return addons.healing, addons.core
end

local function LoadMedia()
  local environment = Stubs.NewEnvironment()
  environment.CreateColor = function(red, green, blue, alpha)
    return { r = red, g = green, b = blue, a = alpha }
  end
  return LoadHealing(environment), environment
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

describe("Healing extensions", function()
  it("adds to the core pieces without changing them", function()
    local ns, core = LoadHealing()
    assertEquals(rawget(core.Widgets, "SectionGetter"), nil)
    assertEquals(core.Media.DispelColorMap, nil)
    assertEquals(core.Serializer.ExportStyle, nil)
    assertTrue(ns.Widgets.THEME == core.Widgets.THEME)
    assertTrue(ns.Media.FALLBACK_COLOR == core.Media.FALLBACK_COLOR)
    assertTrue(ns.Serializer.Encode ~= nil)
    assertTrue(type(ns.Widgets.SectionGetter) == "function")
    assertTrue(type(ns.Widgets.OpenSpellMenu) == "function")
  end)

  it("writes section settings into the healing section of the profile and announces the section", function()
    local ns = LoadHealing()
    ns.Profiles = { active = ns.Database.DefaultProfile() }
    local announced, after = {}, {}
    ns.Events:Register("SETTINGS_CHANGED", function(section)
      announced[#announced + 1] = section
    end)
    ns.Widgets.SectionSetter("frames", "showPets")(true)
    ns.Widgets.SectionSetter("frames", "showTanks", function(value)
      after[#after + 1] = value
    end)(false)
    assertTrue(ns.Profiles.active.frames.showPets)
    assertTrue(ns.Widgets.SectionGetter("frames", "showPets")())
    assertEquals(after, { false })
    assertEquals(announced, { "frames", "frames" })
  end)

  it("lists the known spells in the spell menu and passes the picked one", function()
    local environment = Stubs.NewEnvironment()
    local ns = LoadHealing(environment)
    local entries = { { name = "Rejuvenation" }, { name = "Healing Touch" } }
    ns.Spells = {
      KnownList = function()
        return entries
      end,
    }
    local root = { buttons = {} }
    function root:SetScrollMode(height)
      self.scrollHeight = height
    end
    function root:CreateButton(label, onClick)
      self.buttons[#self.buttons + 1] = { label = label, onClick = onClick }
    end
    environment.MenuUtil = {
      CreateContextMenu = function(owner, generator)
        root.owner = owner
        generator(owner, root)
      end,
    }
    local picked = {}
    ns.Widgets.OpenSpellMenu("owner", function(entry)
      picked[#picked + 1] = entry
    end)
    assertEquals(root.owner, "owner")
    assertEquals(root.scrollHeight, 400)
    assertEquals(#root.buttons, 2)
    assertEquals(root.buttons[2].label, "Healing Touch")
    root.buttons[2].onClick()
    assertTrue(picked[1] == entries[2])
  end)
end)

describe("Widgets style setter", function()
  it("writes the value and names the part of the style that changed", function()
    local ns = LoadHealing()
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
