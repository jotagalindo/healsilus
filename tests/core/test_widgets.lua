local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua", "Arsilus/UI/Theme.lua", "Arsilus/UI/Themes/Flat.lua", "Arsilus/UI/Themes/Vanilla.lua", "Arsilus/UI/Widgets.lua" }

-- Marcos permisivos que guardan sus scripts para poder lanzarlos a mano.
local function LoadWidgets()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, FILES).core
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

local function NewSlider(ns, store, applied)
  local container = ns.Widgets.Slider(Stubs.NewMock(), "Width", 50, 200, 1, function()
    return store.value
  end, function(value)
    applied[#applied + 1] = value
    store.value = value
  end)
  container:Refresh()
  return container
end

describe("Widgets slider", function()
  it("shows every step at once but applies only the last value after a short wait", function()
    local ns, environment = LoadWidgets()
    local store, applied = { value = 100 }, {}
    local container = NewSlider(ns, store, applied)
    local changed = container.slider.scripts.OnValueChanged
    changed(container.slider, 101)
    changed(container.slider, 102)
    changed(container.slider, 103)
    assertEquals(applied, {})
    assertEquals(#environment.__state.timers, 1)
    assertEquals(environment.__state.timers[1].delay, ns.Widgets.SLIDER_APPLY_DELAY)
    environment.__runTimers()
    assertEquals(applied, { 103 })
  end)

  it("applies the value as soon as the mouse is released, and only once", function()
    local ns, environment = LoadWidgets()
    local store, applied = { value = 100 }, {}
    local container = NewSlider(ns, store, applied)
    container.slider.scripts.OnValueChanged(container.slider, 120)
    container.slider.scripts.OnMouseUp(container.slider)
    assertEquals(applied, { 120 })
    environment.__runTimers()
    assertEquals(applied, { 120 })
  end)

  it("skips a value that is already applied", function()
    local ns, environment = LoadWidgets()
    local store, applied = { value = 100 }, {}
    local container = NewSlider(ns, store, applied)
    container.slider.scripts.OnValueChanged(container.slider, 100.2)
    environment.__runTimers()
    assertEquals(applied, {})
  end)

  it("does not pull the thumb back to the stored value in the middle of a drag", function()
    local ns = LoadWidgets()
    local store, applied = { value = 100 }, {}
    local container = NewSlider(ns, store, applied)
    local moved = {}
    container.slider.SetValue = function(_, value)
      moved[#moved + 1] = value
    end
    container.slider.scripts.OnValueChanged(container.slider, 140)
    container:Refresh()
    assertEquals(moved, {})
    container.slider.scripts.OnMouseUp(container.slider)
    container:Refresh()
    assertEquals(moved, { 140 })
  end)
end)

describe("Widgets position options", function()
  it("offers every anchor point and the outside sides, the same values the saved data accepts", function()
    local ns = LoadWidgets()
    local points, positions = {}, {}
    for _, option in ipairs(ns.Widgets.POINT_OPTIONS) do
      points[option.value] = true
    end
    for _, option in ipairs(ns.Widgets.POSITION_OPTIONS) do
      positions[option.value] = true
    end
    assertEquals(points, ns.Database.ANCHOR_POINTS)
    assertEquals(positions, ns.Database.POSITIONS)
  end)

  it("names each point and each outside side, in the order the pickers show them", function()
    local ns = LoadWidgets()
    local labels = {}
    for _, option in ipairs(ns.Widgets.POSITION_OPTIONS) do
      labels[#labels + 1] = option.value .. "=" .. option.label
    end
    assertEquals(labels, {
      "TOPLEFT=Top left", "TOP=Top", "TOPRIGHT=Top right", "LEFT=Left", "CENTER=Center", "RIGHT=Right",
      "BOTTOMLEFT=Bottom left", "BOTTOM=Bottom", "BOTTOMRIGHT=Bottom right",
      "ABOVE=Above the bar", "BELOW=Below the bar", "OUTSIDE_LEFT=Left of the bar", "OUTSIDE_RIGHT=Right of the bar",
    })
    for position, option in ipairs(ns.Widgets.POINT_OPTIONS) do
      assertEquals(option, ns.Widgets.POSITION_OPTIONS[position])
    end
    assertEquals(#ns.Widgets.POINT_OPTIONS, 9)
  end)
end)

-- Selector de posición sobre marcos falsos que recuerdan su padre y sus puntos.
local function BuildPicker(options, extraCells)
  local FakeFrames = require("fake_frames")
  local ns, environment = LoadWidgets()
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(environment.__state, kind, name, parent, template)
  end
  local picker = ns.Widgets.PointPicker(FakeFrames.New(environment.__state, "Frame"), "Point", options,
    function() return options[1].value end, function() end, extraCells)
  local cells = {}
  for _, cell in ipairs(picker.cells) do
    cells[cell.value] = cell
  end
  return ns, picker, cells
end

describe("Widgets point picker", function()
  it("puts the outside sides around the board and the cells the caller adds where it says", function()
    local options = {
      { value = "TOPRIGHT", label = "Top right" }, { value = "ABOVE", label = "Above" },
      { value = "EXTRA", label = "Extra" },
    }
    local _, picker, cells = BuildPicker(options, { EXTRA = { 7, 7, "BOTTOMLEFT", "TOPRIGHT", 4, 4 } })
    local board = cells.TOPRIGHT.parent
    local function Anchor(cell)
      local point = cell.points[1]
      assertTrue(point.relativeTo == board)
      return { point.point, point.relativePoint, point.x, point.y }
    end
    assertTrue(board ~= picker)
    assertTrue(cells.ABOVE.parent == picker)
    assertEquals(Anchor(cells.ABOVE), { "BOTTOM", "TOP", 0, 4 })
    assertTrue(cells.EXTRA.parent == picker)
    assertEquals({ cells.EXTRA.width, cells.EXTRA.height }, { 7, 7 })
    assertEquals(Anchor(cells.EXTRA), { "BOTTOMLEFT", "TOPRIGHT", 4, 4 })
  end)

  it("has no cells of its own beyond the nine points and the four sides", function()
    local _, _, cells = BuildPicker({ { value = "TOP", label = "Top" }, { value = "ABOVE_LEVEL", label = "Level" } })
    -- Sin celda dada por quien lo usa, un valor desconocido cae en el tablero como cualquier punto.
    assertTrue(cells.ABOVE_LEVEL.parent == cells.TOP.parent)
  end)
end)

describe("Widgets section controls", function()
  it("read and write a field of the module's edited section and announce its part after afterChange", function()
    local ns = LoadWidgets()
    local calls = {}
    local moduleNs = {
      Profiles = { editing = { frames = { showPets = false }, plates = { threat = { size = 10 } } } },
      Config = {
        Changed = function(_, part)
          calls[#calls + 1] = "changed " .. part
        end,
      },
    }
    local Getter, Setter = ns.Widgets.SectionControls(moduleNs)
    assertEquals(Getter("frames", "showPets")(), false)
    Setter("frames", "showPets", function(value)
      calls[#calls + 1] = "after " .. tostring(value)
    end)(true)
    assertTrue(moduleNs.Profiles.editing.frames.showPets)
    Setter("plates", { "threat", "size" })(14)
    assertEquals(Getter("plates", { "threat", "size" })(), 14)
    assertEquals(moduleNs.Profiles.editing.plates, { threat = { size = 14 } })
    assertEquals(calls, { "after true", "changed frames", "changed plates" })
    -- Leen el perfil editado de ese momento (otro perfil, otra tabla).
    moduleNs.Profiles = { editing = { frames = { showPets = "other" } } }
    assertEquals(Getter("frames", "showPets")(), "other")
  end)
end)
