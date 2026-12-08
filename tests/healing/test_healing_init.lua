local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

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
