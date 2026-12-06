local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadInit()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_Healing/Core/Init.lua" })
end

describe("Healing Init", function()
  it("shares the core services and sees only its own section of the profiles", function()
    local addons = LoadInit()
    local ns = addons.healing
    assertEquals(ns.name, "Arsilus_Healing")
    assertEquals(ns.MEDIA_PATH, "Interface\\AddOns\\Arsilus_Healing\\Media\\")
    assertTrue(ns.Core == addons.core)
    assertTrue(ns.Events == addons.core.Events)
    assertEquals(ns.Profiles.section, "healing")
    assertEquals(ns.L.MODULE_NAME, "Healing")
  end)

  it("lists every modifier prefix and mouse button", function()
    local ns = LoadInit().healing
    assertEquals(#ns.BINDING_PREFIXES, 8)
    assertEquals(ns.BINDING_PREFIXES[1], "")
    assertEquals(ns.BINDING_PREFIXES[8], "alt-ctrl-shift-")
    assertEquals(ns.MOUSE_BUTTONS, { "1", "2", "3", "4", "5" })
  end)
end)

-- La curación con su apartado preparado o, con failed, con un Healsilus que no se puede traer (versión 0).
local function LoadSection(failed)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, { "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua" })
  SavedData.Start(environment, addons, failed and { healsilus = { version = 0, classProfiles = { DRUID = {} } } } or nil)
  return addons.healing, environment, addons.core
end

describe("Healing section check", function()
  it("lets the healing actions go on silently when its section is ready", function()
    local ns, environment = LoadSection(false)
    assertTrue(ns.SectionReady())
    assertTrue(ns.RequireSection())
    assertEquals(environment.__state.printed, {})
  end)

  it("says once why an action does nothing when its section could not be prepared", function()
    local ns, environment = LoadSection(true)
    local printed = environment.__state.printed
    local before = #printed
    assertFalse(ns.SectionReady())
    assertFalse(ns.RequireSection())
    assertEquals(#printed, before + 1)
    assertEquals(printed[#printed],
      "|cff33ff99Arsilus:|r Healing is not running this session: its settings could not be prepared (see /ars diag).")
  end)

  it("builds and refreshes its tabs only with its section, and otherwise shows why", function()
    for _, failed in ipairs({ false, true }) do
      local ns, environment, core = LoadSection(failed)
      environment.CreateFrame = function()
        return Stubs.NewMock()
      end
      local calls = {}
      ns.RegisterTab("probe", "Probe", function()
        calls[#calls + 1] = "build"
      end, function()
        calls[#calls + 1] = "refresh"
      end)
      local tab = core.Config.tabs.probe
      assertEquals(tab.group, "healing")
      local texts = {}
      local panel = Stubs.NewMock()
      function panel:CreateFontString()
        local label = Stubs.NewMock()
        function label:SetText(text)
          texts[#texts + 1] = text
        end
        return label
      end
      tab.build(panel)
      tab.refresh(panel)
      if failed then
        assertEquals(calls, {})
        assertEquals(texts, { "Healing is not running this session: its settings could not be prepared (see /ars diag)." })
      else
        assertEquals(calls, { "build", "refresh" })
        assertEquals(texts, {})
      end
    end
  end)
end)
