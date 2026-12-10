-- Barra del filtro debajo de la ventana de Buscar grupo (Arsilus_Groups/UI/FinderBar.lua): sus controles editan el
-- perfil en uso y vuelven a filtrar al momento, y su recuento dice qué pasó con la última lista.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")
local GroupFinderWorld = require("group_finder_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Groups/Core/Database.lua", "Arsilus_Groups/Frames/GroupFinder.lua",
  "Arsilus_Groups/UI/FinderBar.lua" }

-- Un druida con la ventana de Buscar grupo abierta (un grupo con druida, uno sin y un pícaro suelto), el módulo
-- encendido con el perfil de serie (filtro apagado) y un MenuUtil falso que guarda cada menú abierto en world.menus
-- con sus opciones ({ label, isSelected, select }).
local function LoadBar()
  local environment = Stubs.NewEnvironment()
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  environment.hooksecurefunc = function(name, hook)
    local original = environment[name]
    environment[name] = function(...)
      original(...)
      hook(...)
    end
  end
  local world = GroupFinderWorld.Install(environment)
  world.results = { [1] = { members = { "WARRIOR", "DRUID" } }, [2] = { members = { "MAGE" } },
    [3] = { members = { "ROGUE" } } }
  world.order = { 1, 2, 3 }
  world.menus = {}
  environment.MenuUtil = {
    CreateContextMenu = function(owner, generator)
      local root = { owner = owner, options = {} }
      function root:CreateRadio(label, isSelected, select)
        self.options[#self.options + 1] = { label = label, isSelected = isSelected, select = select }
      end
      generator(owner, root)
      world.menus[#world.menus + 1] = root
    end,
  }
  local ns = Loader.LoadAddons(environment, FILES).groups
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  ns.SectionReady = function()
    return true
  end
  ns.IsEnabled = function()
    return true
  end
  ns.Events:Fire("READY")
  world:Load()
  return ns, world, profile.finder
end

local function Labels(menu)
  local labels = {}
  for position, option in ipairs(menu.options) do
    labels[position] = option.label
  end
  return labels
end

describe("FinderBar", function()
  it("reads \"Without Druid\" with your class, the mode buttons and no count while the filter is off", function()
    local ns, world = LoadBar()
    local bar = ns.FinderBar
    assertEquals(bar.checkbox.label.text, "Without")
    assertFalse(bar.checkbox.checked)
    assertEquals(bar.classButton.text, "Druid")
    assertEquals({ bar.mode.buttons[1].text, bar.mode.buttons[2].text }, { "Hide", "Mark" })
    assertTrue(bar.mode.buttons[1].selected)
    assertEquals(bar.count.text, "")
    assertEquals(world:Shown(), { 1, 2, 3 })
  end)

  it("turns the filter on in the profile in use and filters the open list at once", function()
    local ns, world, finder = LoadBar()
    local checkbox = ns.FinderBar.checkbox
    checkbox:SetChecked(true)
    checkbox:Click()
    assertTrue(finder.filter)
    assertEquals(world:Shown(), { 2, 3 })
    assertEquals(ns.FinderBar.count.text, "1 hidden")
    ns.FinderBar.mode.buttons[2]:Click()
    assertEquals(finder.mode, "MARK")
    assertEquals(world:Shown(), { 1, 2, 3 })
    assertEquals(ns.FinderBar.count.text, "1 marked")
    assertTrue(ns.FinderBar.mode.buttons[2].selected)
  end)

  it("picks the class from a menu with yours first, and shows the one chosen", function()
    local ns, world, finder = LoadBar()
    finder.filter = true
    ns.FinderBar.classButton:Click()
    local menu = world.menus[1]
    assertEquals(Labels(menu), { "My class (Druid)", "Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman",
      "Mage", "Warlock", "Druid" })
    assertTrue(menu.options[1].isSelected())
    menu.options[5].select()
    assertEquals(finder.class, "ROGUE")
    assertEquals(ns.FinderBar.classButton.text, "Rogue")
    assertEquals(world:Shown(), { 1, 2 })
  end)

  it("counts what it could not read and hides with the module off", function()
    local ns = LoadBar()
    local settings = { filter = true, mode = "HIDE" }
    assertEquals(ns.FinderBar.CountText(settings, { entries = 4, matched = 2, hidden = 2, unknown = 3 }),
      "2 hidden · 3 unreadable")
    settings.mode = "MARK"
    assertEquals(ns.FinderBar.CountText(settings, { entries = 4, matched = 2, hidden = 0, unknown = 0 }), "2 marked")
    assertEquals(ns.FinderBar.CountText(settings, nil), "")
    ns.IsEnabled = function()
      return false
    end
    ns.FinderBar:Refresh()
    assertFalse(ns.FinderBar.frame:IsShown())
  end)
end)
