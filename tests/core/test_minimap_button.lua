local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Diagnostics.lua: el tooltip saca la línea de cada módulo de Diagnostics.ModuleLine.
local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/MinimapButton.lua",
  "Arsilus/Core/Diagnostics.lua",
}

-- Núcleo tras el login. menus recoge cada menú abierto (dueño y casillas); calls, las veces que se abre la ventana.
local function LoadMinimapButton()
  local environment = Stubs.NewEnvironment()
  environment.Minimap = {
    GetWidth = function()
      return 140
    end,
  }
  local menus = {}
  environment.MenuUtil = {
    CreateContextMenu = function(owner, generator)
      local root = { items = {} }
      function root:CreateCheckbox(text, isSelected, setSelected)
        self.items[#self.items + 1] = { text = text, isSelected = isSelected, setSelected = setSelected }
      end
      generator(owner, root)
      menus[#menus + 1] = { owner = owner, root = root }
    end,
  }
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  local calls = {}
  ns.Config = {
    RegisterGroup = function() end,
    Toggle = function()
      calls[#calls + 1] = "toggle"
    end,
  }
  SavedData.Start(environment, addons)
  ns.Profiles:Initialize()
  return ns, environment, calls, menus
end

local function RegisterModules(ns)
  ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
  ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
end

-- Tooltip de mentira: texts recoge cada línea en orden y colors, el color { r, g, b } de las que lo llevan.
local function FakeTooltip(environment)
  local texts, colors = {}, {}
  environment.GameTooltip = {
    SetOwner = function() end,
    SetText = function(_, text)
      texts[#texts + 1] = text
    end,
    AddLine = function(_, text, red, green, blue)
      texts[#texts + 1] = text
      colors[#texts] = { red, green, blue }
    end,
    Show = function() end,
  }
  return texts, colors
end

local ON_COLOR, OFF_COLOR = { 0.2, 1, 0.2 }, { 1, 0.3, 0.3 }

local function Near(actual, expected)
  return math.abs(actual - expected) < 0.001
end

local function FakeButton()
  local button = { shown = true }
  function button:SetShown(shown)
    self.shown = shown
  end
  function button:ClearAllPoints()
    self.point = nil
  end
  function button:SetPoint(...)
    self.point = { ... }
  end
  return button
end

local function FakeIcon()
  local icon = { desaturated = false }
  function icon:SetDesaturated(desaturated)
    self.desaturated = desaturated
  end
  return icon
end

describe("MinimapButton position", function()
  it("places the button on a circle around a round minimap", function()
    local ns = LoadMinimapButton()
    local x, y = ns.MinimapButton.Offset(0, 80, false)
    assertTrue(Near(x, 80) and Near(y, 0))
    x, y = ns.MinimapButton.Offset(90, 80, false)
    assertTrue(Near(x, 0) and Near(y, 80))
  end)

  it("pushes the button into the corners of a square minimap", function()
    local ns = LoadMinimapButton()
    local x, y = ns.MinimapButton.Offset(225, 80, true)
    assertTrue(Near(x, -80) and Near(y, -80))
  end)

  it("turns a drag offset into an angle between 0 and 360", function()
    local ns = LoadMinimapButton()
    assertTrue(Near(ns.MinimapButton.AngleFromOffset(10, 0), 0))
    assertTrue(Near(ns.MinimapButton.AngleFromOffset(0, 10), 90))
    assertTrue(Near(ns.MinimapButton.AngleFromOffset(-10, 0), 180))
    assertTrue(Near(ns.MinimapButton.AngleFromOffset(0, -10), 270))
  end)
end)

describe("MinimapButton behaviour", function()
  it("opens the settings on left click and a switch per module on right click", function()
    local ns, _, calls, menus = LoadMinimapButton()
    RegisterModules(ns)
    local owner = {}
    ns.MinimapButton.OnClick("LeftButton", owner)
    ns.MinimapButton.OnClick("RightButton", owner)
    assertEquals(calls, { "toggle" })
    assertTrue(menus[1].owner == owner)
    local items = menus[1].root.items
    assertEquals({ items[1].text, items[2].text }, { "Healing", "Tank" })
    assertTrue(items[2].isSelected())
    items[2].setSelected()
    assertFalse(ns.Modules.IsEnabled("tank"))
    assertFalse(items[2].isSelected())
  end)

  it("greys the icon out only when every module is off", function()
    local ns = LoadMinimapButton()
    RegisterModules(ns)
    ns.MinimapButton.button, ns.MinimapButton.icon = FakeButton(), FakeIcon()
    ns.Modules.SetEnabled("tank", false)
    assertFalse(ns.MinimapButton.icon.desaturated)
    ns.Modules.SetEnabled("healing", false)
    assertTrue(ns.MinimapButton.icon.desaturated)
    ns.Modules.SetEnabled("tank", true)
    assertFalse(ns.MinimapButton.icon.desaturated)
  end)

  it("says there is nothing to switch when no module is loaded", function()
    local ns, environment, _, menus = LoadMinimapButton()
    ns.MinimapButton.OnClick("RightButton", {})
    assertEquals(#menus, 0)
    local last = environment.__state.printed[#environment.__state.printed]
    assertTrue(string.find(last, "No module is loaded", 1, true) ~= nil, last)
  end)

  it("hides and shows the button and remembers the choice for the whole account", function()
    local ns, environment = LoadMinimapButton()
    local button = FakeButton()
    ns.MinimapButton.button, ns.MinimapButton.icon = button, FakeIcon()
    ns.MinimapButton:SetHidden(true)
    assertTrue(ns.MinimapButton:IsHidden())
    assertTrue(environment.ArsilusDB.global.core.minimap.hide)
    assertFalse(button.shown)
    ns.MinimapButton:SetHidden(false)
    assertFalse(ns.MinimapButton:IsHidden())
    assertTrue(button.shown)
    assertEquals(button.point[1], "CENTER")
    assertTrue(button.point[2] == environment.Minimap)
  end)

  it("answers the minimap addon menu, opening the switches on its button", function()
    local ns, environment, calls, menus = LoadMinimapButton()
    RegisterModules(ns)
    local menuButton = {}
    environment.Arsilus_OnAddonCompartmentClick("Arsilus", "LeftButton", menuButton)
    environment.Arsilus_OnAddonCompartmentClick("Arsilus", "RightButton", menuButton)
    assertEquals(calls, { "toggle" })
    assertTrue(menus[1].owner == menuButton)
  end)

  it("shows the state of each module in the tooltip, in green when on and in red when off", function()
    local ns, environment = LoadMinimapButton()
    RegisterModules(ns)
    ns.Modules.SetEnabled("tank", false)
    local texts, colors = FakeTooltip(environment)
    ns.MinimapButton.ShowTooltip({})
    assertEquals(texts[1], "Arsilus")
    assertEquals(texts[2], "Module Healing: on")
    assertEquals(texts[3], "Module Tank: off")
    assertEquals(colors[2], ON_COLOR)
    assertEquals(colors[3], OFF_COLOR)
  end)

  it("shows in red, with the reason, a module whose settings could not be prepared", function()
    local ns, environment = LoadMinimapButton()
    RegisterModules(ns)
    assertFalse(ns.Database.RegisterSection("healing", {
      version = 1,
      profile = {
        defaults = function()
          return {}
        end,
        normalize = function()
          error("broken")
        end,
      },
    }))
    local texts, colors = FakeTooltip(environment)
    ns.MinimapButton.ShowTooltip({})
    assertEquals(texts[2], ns.Diagnostics.ModuleLine("healing"))
    assertTrue(string.find(texts[2], "not running this session", 1, true) ~= nil, texts[2])
    assertEquals(colors[2], OFF_COLOR)
    assertEquals(colors[3], ON_COLOR)
  end)

  it("shows in red, with the reason, a module whose last switch could not be applied", function()
    local ns, environment = LoadMinimapButton()
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function()
      error("broken")
    end })
    ns.Modules.SetEnabled("tank", true)
    local texts, colors = FakeTooltip(environment)
    ns.MinimapButton.ShowTooltip({})
    assertTrue(string.find(texts[2], "Module Tank: on · the last switch is saved", 1, true) ~= nil, texts[2])
    assertEquals(colors[2], OFF_COLOR)
  end)
end)
