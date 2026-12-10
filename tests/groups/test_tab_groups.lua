-- Pestaña Grupos (Arsilus_Groups/UI/TabGroups.lua): si filtra, la clase y qué hacer con lo que la lleva. Edita el
-- perfil elegido y avisa "finder".
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Groups/Core/Database.lua", "Arsilus_Groups/Frames/GroupFinder.lua",
  "Arsilus_Groups/UI/FinderBar.lua", "Arsilus_Groups/UI/TabGroups.lua" }

-- La pestaña con el perfil de serie como activo y editado, marcos falsos que aceptan todo y los controles que crea
-- apuntados por su texto: controls[texto] = { getValue, setValue, options }.
local function LoadTab()
  local environment = Stubs.NewEnvironment()
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid", MAGE = "Mage" }
  local ns = Loader.LoadAddons(environment, FILES).groups
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  local announced = {}
  ns.Events:Register("SETTINGS_CHANGED", function(section)
    announced[#announced + 1] = section
  end)
  local controls = {}
  local function Record(text, entry)
    controls[text] = entry
    local control = Stubs.NewMock()
    control.Refresh = function()
      entry.refreshed = (entry.refreshed or 0) + 1
    end
    return control
  end
  ns.Widgets.Checkbox = function(_, text, getValue, setValue)
    return Record(text, { getValue = getValue, setValue = setValue })
  end
  ns.Widgets.Dropdown = function(_, text, _, getOptions, getValue, setValue)
    return Record(text, { getValue = getValue, setValue = setValue, options = getOptions() })
  end
  return ns, controls, announced
end

describe("TabGroups", function()
  it("offers every mode of the database", function()
    local ns = LoadTab()
    local offered = {}
    for _, option in ipairs(ns.TabGroups.MODE_OPTIONS) do
      offered[option.value] = true
    end
    assertEquals(offered, ns.Database.MODES)
  end)

  it("builds the filter box, the class menu and the mode menu, editing the profile and announcing it", function()
    local ns, controls, announced = LoadTab()
    ns.TabGroups.Build(Stubs.NewMock())
    local finder = ns.Profiles.editing.finder
    local filter = controls["Filter the group finder by class"]
    assertFalse(filter.getValue())
    filter.setValue(true)
    assertTrue(finder.filter)
    local class = controls["Class"]
    assertEquals(class.options[1], { value = "PLAYER", label = "My class (Druid)" })
    assertEquals(#class.options, 10)
    class.setValue("MAGE")
    assertEquals(finder.class, "MAGE")
    local mode = controls["Groups and players with that class"]
    assertEquals(mode.options, ns.TabGroups.MODE_OPTIONS)
    mode.setValue("MARK")
    assertEquals(finder.mode, "MARK")
    assertEquals(announced, { "finder", "finder", "finder" })
    ns.TabGroups.Refresh()
    for _, entry in pairs(controls) do
      assertEquals(entry.refreshed, 1)
    end
  end)

  it("edits the profile chosen in the Profiles tab, not the one in use", function()
    local ns, controls = LoadTab()
    local active = ns.Profiles.active
    local edited = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
    ns.Profiles.editing = edited
    ns.TabGroups.Build(Stubs.NewMock())
    controls["Filter the group finder by class"].setValue(true)
    assertTrue(edited.finder.filter)
    assertFalse(active.finder.filter)
  end)
end)
