local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Tank/Core/Database.lua", "Arsilus_Tank/Frames/NamePlateThreat.lua", "Arsilus_Tank/UI/TabPlates.lua" }

local function LoadTabPlates()
  local environment = Stubs.NewEnvironment()
  environment.StaticPopupDialogs = {}
  local ns = Loader.LoadAddons(environment, FILES).tank
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  local announced = {}
  ns.Events:Register("SETTINGS_CHANGED", function(section)
    announced[#announced + 1] = section
  end)
  return ns, environment, announced
end

-- Texto falso que recuerda dónde se ancla, su tamaño y si se ve.
local function FakeText()
  local text = { points = {} }
  function text:SetFont(_, size)
    self.size = size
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
  function text:SetWordWrap() end
  function text:SetShown(shown)
    self.shown = shown
  end
  return text
end

-- Fondo falso: dónde se ancla y si se ve.
local function FakeBackground()
  local background = { points = {} }
  function background:ClearAllPoints()
    self.points = {}
  end
  function background:SetPoint(point, relativeTo, relativePoint, x, y)
    self.points[point] = { relativeTo, relativePoint, x, y }
  end
  function background:SetSize(width, height)
    self.size = { width, height }
  end
  function background:SetShown(shown)
    self.shown = shown
  end
  return background
end

describe("TabPlates controls", function()
  it("has one section per nameplate text, positions inside and outside the bar and sliders with stored ranges", function()
    local ns = LoadTabPlates()
    local keys = {}
    for _, entry in ipairs(ns.TabPlates.TEXTS) do
      keys[#keys + 1] = entry.key
    end
    assertEquals(keys, ns.Database.PLATE_TEXTS)
    local defaults = ns.Database.DefaultPlates()
    for _, spec in ipairs(ns.TabPlates.SLIDERS) do
      assertTrue(ns.Database.RANGES[spec.key] ~= nil, spec.key)
      for _, key in ipairs(ns.Database.PLATE_TEXTS) do
        assertEquals(type(defaults[key][spec.key]), "number", key .. "." .. spec.key)
      end
    end
    local offered = {}
    for _, option in ipairs(ns.TabPlates.POSITION_OPTIONS) do
      offered[option.value] = true
    end
    assertEquals(offered, ns.Database.PLATE_POSITIONS)
    for _, value in pairs({ "ABOVE", "BELOW", "OUTSIDE_LEFT", "OUTSIDE_RIGHT", "ABOVE_LEVEL" }) do
      assertTrue(ns.NamePlateThreat.OUTSIDE[value] ~= nil, value)
    end
  end)

  it("edits the active profile and announces the plates section", function()
    local ns, _, announced = LoadTabPlates()
    local plates = ns.Profiles.active.plates
    ns.TabPlates.Setter("plates", { "threat", "size" })(14)
    ns.TabPlates.Setter("plates", { "target", "show" })(false)
    ns.TabPlates.Setter("plates", { "target", "x" })(5)
    assertEquals(plates.threat.size, 14)
    assertFalse(plates.target.show)
    assertEquals(ns.TabPlates.Getter("plates", { "target", "x" })(), 5)
    -- Otra posición empieza sin desplazamiento.
    ns.TabPlates.PositionSetter("target")("ABOVE")
    assertEquals(plates.target, {
      show = false, position = "ABOVE", x = 0, y = 0, size = 10, background = true,
      onTank = false, onOthers = true, onMe = false,
    })
    ns.TabPlates.Setter("plates", { "threat", "background" })(false)
    assertFalse(plates.threat.background)
    assertEquals(announced, { "plates", "plates", "plates", "plates", "plates" })
  end)

  it("edits the profile chosen in the Profiles tab, not the one in use", function()
    local ns = LoadTabPlates()
    local active = ns.Profiles.active
    local edited = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
    ns.Profiles.editing = edited
    ns.TabPlates.Setter("plates", { "threat", "size" })(17)
    ns.TabPlates.PositionSetter("target")("ABOVE")
    assertEquals(edited.plates.threat.size, 17)
    assertEquals(edited.plates.target.position, "ABOVE")
    assertEquals(active.plates, ns.Database.DefaultPlates())
  end)

  it("resets positions and sizes but keeps which texts are shown", function()
    local ns, _, announced = LoadTabPlates()
    local plates = ns.Profiles.active.plates
    plates.health = { show = false, position = "TOP", x = 9, y = -3, size = 20, background = true }
    plates.threat.position = "BOTTOMLEFT"
    plates.target.position = "OUTSIDE_RIGHT"
    ns.TabPlates.ResetPositions()
    local expected = ns.Database.DefaultPlates()
    expected.health.show, expected.health.background = false, true
    assertEquals(plates, expected)
    assertEquals(announced, { "plates" })
  end)

  it("builds the tab and lays out the sample like the real nameplates", function()
    local ns, environment = LoadTabPlates()
    environment.CreateFrame = function()
      return Stubs.NewMock()
    end
    ns.TabPlates.Build(Stubs.NewMock())
    ns.TabPlates.Refresh()
    assertEquals(#ns.TabPlates.stacks, 3)
    local bar = { name = "sample bar" }
    local texts = { health = FakeText(), threat = FakeText(), target = FakeText() }
    local backgrounds = { health = FakeBackground(), threat = FakeBackground(), target = FakeBackground() }
    local level = { name = "sample level box" }
    ns.TabPlates.sample = { bar = bar, texts = texts, level = level, backgrounds = backgrounds }
    local plates = ns.Profiles.active.plates
    plates.threat.show = false
    plates.health.background, plates.threat.background, plates.target.background = true, true, false
    plates.target.position, plates.target.y, plates.target.size = "TOPLEFT", 0, 12
    ns.TabPlates.PaintSample()
    assertEquals(texts.health.points.CENTER, { bar, "CENTER", 0, 0 })
    assertEquals(texts.target.points.TOPLEFT, { bar, "TOPLEFT", 4, 0 })
    assertEquals(texts.target.points.TOPRIGHT, { bar, "TOPRIGHT", -4, 0 })
    assertEquals(texts.target.size, 12)
    assertTrue(texts.health.shown)
    assertFalse(texts.threat.shown)
    assertTrue(texts.target.shown)
    assertTrue(backgrounds.health.shown)
    assertEquals(backgrounds.health.points.CENTER, { texts.health, "CENTER", 0, 0 })
    assertFalse(backgrounds.threat.shown)
    assertFalse(backgrounds.target.shown)
    -- Encima del recuadro del nivel del ejemplo.
    plates.target.position = "ABOVE_LEVEL"
    ns.TabPlates.PaintSample()
    assertEquals(texts.target.points.BOTTOM, { level, "TOP", 0, 6 })
    -- Por defecto, el nombre va debajo de la barra.
    plates.target.position, plates.target.size = "BELOW", 10
    ns.TabPlates.PaintSample()
    assertEquals(texts.target.points.TOP, { bar, "BOTTOM", 0, -2 })
    assertEquals(texts.target.justify, "CENTER")
    -- Sin nadie a quien nombrar, el nombre tampoco sale en el ejemplo.
    plates.target.background = true
    plates.target.onOthers = false
    ns.TabPlates.PaintSample()
    assertFalse(texts.target.shown)
    assertFalse(backgrounds.target.shown)
    plates.target.onMe = true
    ns.TabPlates.PaintSample()
    assertTrue(texts.target.shown)
    assertTrue(backgrounds.target.shown)
  end)

  it("adds to the target section a row with whom to name: the tank, the others and you", function()
    local ns, environment, announced = LoadTabPlates()
    environment.CreateFrame = function()
      return Stubs.NewMock()
    end
    ns.TabPlates.Build(Stubs.NewMock())
    local keys = {}
    for _, choice in ipairs(ns.TabPlates.TARGET_CHOICES) do
      keys[#keys + 1] = choice.key
      assertEquals(type(ns.Database.DefaultPlates().target[choice.key]), "boolean", choice.key)
    end
    assertEquals(keys, { "onTank", "onOthers", "onMe" })
    -- Recuadro de la vida: casilla, fondo, posición y tres deslizadores; el de a quién pega, tres casillas más.
    assertEquals(#ns.TabPlates.stacks[1].sections[1].controls, 6)
    assertEquals(#ns.TabPlates.stacks[3].sections[1].controls, 9)
    ns.TabPlates.Setter("plates", { "target", "onMe" })(true)
    assertTrue(ns.Profiles.active.plates.target.onMe)
    assertEquals(announced, { "plates" })
  end)

  it("offers the shared positions plus the spot above the level", function()
    local ns = LoadTabPlates()
    local options = ns.TabPlates.POSITION_OPTIONS
    assertEquals(#options, #ns.Widgets.POSITION_OPTIONS + 1)
    for position, option in ipairs(ns.Widgets.POSITION_OPTIONS) do
      assertTrue(options[position] == option)
    end
    assertEquals(options[#options], { value = "ABOVE_LEVEL", label = "Just above the level" })
  end)

  it("gives the position pickers the cell above the level box, the only one the core picker lacks", function()
    local ns, environment = LoadTabPlates()
    environment.CreateFrame = function()
      return Stubs.NewMock()
    end
    local given = {}
    ns.Widgets.PointPicker = function(_, _, options, _, _, extraCells)
      given[#given + 1] = { options = options, extraCells = extraCells }
      return Stubs.NewMock()
    end
    ns.TabPlates.Build(Stubs.NewMock())
    assertEquals(#given, #ns.Database.PLATE_TEXTS)
    for _, picker in ipairs(given) do
      assertTrue(picker.options == ns.TabPlates.POSITION_OPTIONS)
      assertTrue(picker.extraCells == ns.TabPlates.PICKER_CELLS)
    end
    local gap = ns.Widgets.PICKER_OUTSIDE_GAP
    assertEquals(ns.TabPlates.PICKER_CELLS, { ABOVE_LEVEL = { 7, 7, "BOTTOMLEFT", "TOPRIGHT", gap, gap } })
  end)

  it("keeps the sample to the right of the note and the reset button and clips the texts moved out of it", function()
    local ns, environment = LoadTabPlates()
    environment.CreateFrame = function(_, _, parent)
      local frame = Stubs.NewMock()
      frame.parentFrame = parent
      function frame:SetClipsChildren(clips)
        self.clips = clips
      end
      function frame:SetPoint(point, relativeTo, relativePoint, x, y)
        self.anchor = { point, relativeTo, relativePoint, x, y }
      end
      function frame:SetSize(width, height)
        self.size = { width, height }
      end
      return frame
    end
    ns.TabPlates.Build(Stubs.NewMock())
    local holder = ns.TabPlates.sample.bar.parentFrame
    local section = holder.parentFrame
    assertTrue(holder.clips)
    -- Columna de 230 px (nota y botón) entre dos márgenes de 10; de arriba abajo del recuadro de 146, a 6 px.
    assertEquals(holder.anchor, { "TOPLEFT", section, "TOPLEFT", 250, -6 })
    assertEquals(holder.size, { 520, 134 })
  end)

  it("puts its tab in the tank group with its own icon", function()
    local ns = LoadTabPlates()
    local tab = ns.Config.tabs.plates
    assertEquals(tab.group, "tank")
    -- Edita su apartado del perfil activo: sin perfil no se refresca.
    assertTrue(tab.needsProfile)
    assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_Tank\\Media\\Icons\\plates")
  end)

  it("registers its refresh, which repaints the sample from the active profile", function()
    local environment = Stubs.NewEnvironment()
    environment.StaticPopupDialogs = {}
    local addons = Loader.LoadAddons(environment, FILES)
    SavedData.Start(environment, addons)
    addons.core.Profiles:Initialize()
    local ns = addons.tank
    local tab = addons.core.Config.tabs.plates
    assertTrue(tab.refresh ~= nil)
    local texts = { health = FakeText(), threat = FakeText(), target = FakeText() }
    ns.TabPlates.sample = { bar = { name = "sample bar" }, texts = texts, level = { name = "level" } }
    tab.refresh(Stubs.NewMock())
    assertTrue(texts.threat.shown)
    ns.Profiles.active.plates.threat.show = false
    tab.refresh(Stubs.NewMock())
    assertFalse(texts.threat.shown)
  end)
end)
