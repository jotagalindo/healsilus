-- Pestaña GearScore (Arsilus_GearScore/UI/TabGearScore.lua): dónde se ve, el nivel de objeto y el inspeccionar solo.
-- Edita el perfil elegido y avisa "gear".
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_GearScore/Core/Database.lua", "Arsilus_GearScore/UI/TabGearScore.lua" }

-- La pestaña con el perfil de serie como activo y editado, marcos falsos que aceptan todo y las casillas que crea
-- apuntadas por su texto, en orden: controls[texto] = { getValue, setValue }, order = { texto... }.
local function LoadTab()
  local environment = Stubs.NewEnvironment()
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  local ns = Loader.LoadAddons(environment, FILES).gearscore
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  local announced = {}
  ns.Events:Register("SETTINGS_CHANGED", function(section)
    announced[#announced + 1] = section
  end)
  local controls, order = {}, {}
  ns.Widgets.Checkbox = function(_, text, getValue, setValue)
    local entry = { getValue = getValue, setValue = setValue }
    controls[text] = entry
    order[#order + 1] = text
    local control = Stubs.NewMock()
    control.Refresh = function()
      entry.refreshed = (entry.refreshed or 0) + 1
    end
    return control
  end
  return ns, controls, order, announced
end

describe("TabGearScore", function()
  it("has a box for each field of the section, and nothing else", function()
    local ns = LoadTab()
    local fields = {}
    for _, list in ipairs({ ns.TabGearScore.PLACES, ns.TabGearScore.MORE }) do
      for _, entry in ipairs(list) do
        fields[entry[2]] = true
      end
    end
    assertEquals(fields, ns.Database.DefaultGear())
  end)

  it("builds the four places and the two extras, editing the profile and announcing it", function()
    local ns, controls, order, announced = LoadTab()
    ns.TabGearScore.Build(Stubs.NewMock())
    assertEquals(order, {
      "Player tooltips (yours and the players you inspect)", "Item tooltips (gear you can equip)", "Character sheet",
      "Inspect window", "Show the average item level next to it", "Inspect the players you point at (out of combat)",
    })
    local gear = ns.Profiles.editing.gear
    local players = controls["Player tooltips (yours and the players you inspect)"]
    assertTrue(players.getValue())
    players.setValue(false)
    assertFalse(gear.players)
    controls["Inspect the players you point at (out of combat)"].setValue(false)
    assertFalse(gear.autoInspect)
    assertEquals(announced, { "gear", "gear" })
    ns.TabGearScore.Refresh()
    for _, entry in pairs(controls) do
      assertEquals(entry.refreshed, 1)
    end
  end)

  it("edits the profile chosen in the Profiles tab, not the one in use", function()
    local ns, controls = LoadTab()
    local active = ns.Profiles.active
    local edited = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
    ns.Profiles.editing = edited
    ns.TabGearScore.Build(Stubs.NewMock())
    controls["Character sheet"].setValue(false)
    assertFalse(edited.gear.character)
    assertTrue(active.gear.character)
  end)
end)
