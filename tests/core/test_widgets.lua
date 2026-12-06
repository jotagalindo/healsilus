local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus/UI/Widgets.lua",
}

-- Marcos permisivos que guardan sus scripts para poder lanzarlos a mano.
local function LoadWidgets()
  local environment = Stubs.NewEnvironment()
  environment.StaticPopupDialogs = {}
  local ns = Loader.Load(environment, FILES)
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
