-- Pestaña Recursos (Arsilus_Power/UI/TabPower.lua): un recuadro por barra con si se ve y cuándo, y el de aspecto con
-- el texto y las barras suaves. Edita el perfil elegido y avisa "playerBars".
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Power/Core/Database.lua", "Arsilus_Power/UI/TabPower.lua" }

-- La pestaña con el perfil de serie como activo y editado, marcos falsos que aceptan todo y los controles que crea
-- apuntados por su texto: controls[texto] = lista de { getValue, setValue, extra }.
local function LoadTab()
  local environment = Stubs.NewEnvironment()
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  local ns = Loader.LoadAddons(environment, FILES).power
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  ns.Profiles = { active = profile, editing = profile }
  local announced = {}
  ns.Events:Register("SETTINGS_CHANGED", function(section)
    announced[#announced + 1] = section
  end)
  local controls = {}
  local function Record(text, entry)
    controls[text] = controls[text] or {}
    table.insert(controls[text], entry)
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
  ns.Widgets.Slider = function(_, text, minimum, maximum, step, getValue, setValue)
    return Record(text, { getValue = getValue, setValue = setValue, range = { minimum, maximum, step } })
  end
  return ns, controls, announced
end

describe("TabPower", function()
  it("has a section per bar in the order they stack, and offers every value of when", function()
    local ns = LoadTab()
    local keys = {}
    for _, entry in ipairs(ns.TabPower.BARS) do
      keys[#keys + 1] = entry.key
    end
    assertEquals(keys, ns.Database.BAR_KEYS)
    local offered = {}
    for _, option in ipairs(ns.TabPower.WHEN_OPTIONS) do
      offered[option.value] = true
    end
    assertEquals(offered, ns.Database.WHEN)
  end)

  it("builds a show box and a when menu per bar, the text and the smooth bars, all editing the profile and announcing it", function()
    local ns, controls, announced = LoadTab()
    ns.TabPower.Build(Stubs.NewMock())
    assertEquals(#controls["Show the bar"], 3)
    assertEquals(#controls["When"], 3)
    assertEquals(controls["When"][1].options, ns.TabPower.WHEN_OPTIONS)
    local bars = ns.Profiles.editing.playerBars
    -- Energía: el segundo recuadro.
    assertFalse(controls["Show the bar"][2].getValue())
    controls["Show the bar"][2].setValue(true)
    controls["When"][2].setValue("ALWAYS")
    assertEquals(bars.energy, { show = true, when = "ALWAYS" })
    assertEquals(controls["When"][2].getValue(), "ALWAYS")
    controls["Text with the % and the value"][1].setValue(false)
    assertFalse(bars.text)
    assertEquals(announced, { "playerBars", "playerBars", "playerBars" })
    local smooth = controls["Smooth bars (they slide to the new value)"][1]
    assertTrue(smooth.getValue())
    smooth.setValue(false)
    assertFalse(bars.smooth)
    assertEquals(#announced, 4)
    -- Sin alto ni posición: la barra va en el hueco de Blizzard.
    assertEquals(controls["Bar height"], nil)
    assertEquals(controls["Horizontal (X)"], nil)
    ns.TabPower.Refresh()
    for _, list in pairs(controls) do
      for _, entry in ipairs(list) do
        assertEquals(entry.refreshed, 1)
      end
    end
  end)

  it("edits the profile chosen in the Profiles tab, not the one in use", function()
    local ns, controls = LoadTab()
    local active = ns.Profiles.active
    local edited = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
    ns.Profiles.editing = edited
    ns.TabPower.Build(Stubs.NewMock())
    controls["Show the bar"][3].setValue(true)
    assertTrue(edited.playerBars.rage.show)
    assertFalse(active.playerBars.rage.show)
  end)
end)
