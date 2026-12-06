local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

local FILES = { "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua", "Arsilus/UI/Widgets.lua" }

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
