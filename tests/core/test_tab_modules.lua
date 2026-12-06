local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua",
  "Arsilus/UI/TabModules.lua",
}

-- Núcleo tras el login, con marcos de mentira y cada casilla creada guardada en boxes.
local function Start()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  SavedData.Start(environment, addons)
  ns.Profiles:Initialize()
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  local boxes = {}
  ns.Widgets.Checkbox = function(_, text, getValue, setValue)
    local box = Stubs.NewMock()
    box.text, box.getValue, box.setValue = text, getValue, setValue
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

describe("Modules tab", function()
  it("is a tab of the General group", function()
    local ns = Start()
    assertEquals(ns.Config.tabs.modules.group, "core")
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

  it("says that no module is loaded when there is none", function()
    local ns, boxes = Start()
    ns.TabModules.Build(Stubs.NewMock())
    assertEquals(#boxes, 1)
    assertTrue(ns.TabModules.noneLabel ~= nil)
  end)
end)
