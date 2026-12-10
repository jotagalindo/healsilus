local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/UI/Theme.lua", "Arsilus/UI/Themes/Flat.lua", "Arsilus/UI/Themes/Vanilla.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua",
  "Arsilus/UI/TabModules.lua",
}

-- Núcleo tras el login, con marcos falsos (tests/lib/fake_frames.lua) y cada casilla creada guardada en boxes;
-- al refrescarse, una casilla guarda en checked lo que lee.
local function Start()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  SavedData.Start(environment, addons)
  ns.Profiles:Initialize()
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  local boxes = {}
  ns.Widgets.Checkbox = function(parent, text, getValue, setValue)
    local box = FakeFrames.New(state, "CheckButton", nil, parent)
    box.text, box.getValue, box.setValue = text, getValue, setValue
    box.Refresh = function(self)
      self.checked = getValue()
    end
    boxes[#boxes + 1] = box
    return box
  end
  local hidden = false
  ns.MinimapButton = {
    IsHidden = function()
      return hidden
    end,
    SetHidden = function(_, value)
      hidden = value
    end,
  }
  return ns, boxes
end

-- Ventana construida y abierta en la pestaña Módulos.
local function OpenModulesTab(ns)
  ns.Config:Build()
  ns.Config.frame:Show()
  ns.Config:SelectTab("modules")
end

-- Textos de las casillas desde la posición first.
local function Texts(boxes, first)
  local texts = {}
  for position = first, #boxes do
    texts[#texts + 1] = boxes[position].text
  end
  return texts
end

local function NoOp() end

describe("Modules tab", function()
  it("is a tab of the General group", function()
    local ns = Start()
    assertEquals(ns.Config.tabs.modules.group, "core")
    -- Solo lee los módulos y el minimapa: se refresca también sin perfil activo.
    assertFalse(ns.Config.tabs.modules.needsProfile)
    assertEquals(ns.Config.tabs.modules.icon, "Interface\\AddOns\\Arsilus\\Media\\Icons\\modules")
  end)

  it("shows one switch per module in their order and the minimap switch", function()
    local ns, boxes = Start()
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.TabModules.Build(Stubs.NewMock())
    assertEquals({ boxes[1].text, boxes[2].text, boxes[3].text }, { "Healing", "Tank", "Minimap button" })
    assertTrue(ns.TabModules.noneLabel == nil, "no 'no module' note when there are modules")
    assertTrue(boxes[2].getValue())
    boxes[2].setValue(false)
    assertFalse(ns.Modules.IsEnabled("tank"))
    assertFalse(boxes[2].getValue())
    assertTrue(boxes[3].getValue())
    boxes[3].setValue(false)
    assertTrue(ns.MinimapButton:IsHidden())
  end)

  it("says that no module is loaded when there is none, in two lines as wide as the section", function()
    local ns, boxes = Start()
    ns.TabModules.Build(Stubs.NewMock())
    assertEquals(#boxes, 1)
    assertTrue(ns.TabModules.noneLabel ~= nil)
    assertEquals(ns.TabModules.noneLabel.width, 2 * ns.Widgets.SECTION_WIDTH - 2 * ns.Widgets.SECTION_PADDING)
    -- Título (30), aviso de que no hay módulos (40), nota (40) y el margen de abajo (4).
    assertEquals(ns.TabModules.column.sections[1].frame.height, 114)
  end)

  it("refreshes the switches when a module is switched while the tab is showing", function()
    local ns, boxes = Start()
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = NoOp })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = NoOp })
    OpenModulesTab(ns)
    assertEquals(boxes[2].checked, true)
    ns.Modules.SetEnabled("tank", false)
    assertEquals(boxes[2].checked, false)
  end)

  it("adds the switch of a module registered after the window is built", function()
    local ns, boxes = Start()
    OpenModulesTab(ns)
    local firstSections = ns.TabModules.column.sections
    assertEquals(Texts(boxes, 1), { "Minimap button" })
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = NoOp })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = NoOp })
    ns.Config:SelectTab("modules")
    assertEquals(Texts(boxes, 2), { "Healing", "Tank", "Minimap button" })
    assertTrue(ns.TabModules.noneLabel == nil, "the 'no module' note goes away")
    for _, section in ipairs(firstSections) do
      assertFalse(section.frame.shown, "the old switches are hidden")
    end
    assertEquals(boxes[3].checked, true)
    -- Sin módulos nuevos no se rehace nada.
    ns.Config:Refresh()
    assertEquals(#boxes, 4)
  end)
end)
