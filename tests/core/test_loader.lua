local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

describe("Loader.LoadAddons", function()
  it("loads only the core prelude when only core files are listed", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua" })
    assertEquals(addons.core.name, "Arsilus")
    assertTrue(addons.core.Events ~= nil)
    assertTrue(addons.core.Database == nil)
    assertTrue(addons.healing == nil)
  end)

  it("loads the whole core except its bootstrap before a module, in a strict environment", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" })
    for _, service in ipairs({ "Events", "Database", "Modules", "Profiles", "Widgets", "Config", "Commands" }) do
      assertTrue(addons.core[service] ~= nil, service)
    end
    assertEquals(addons.tank.name, "Arsilus_Tank")
    assertTrue(addons.tank.Core == addons.core)
    assertTrue(environment.Arsilus == addons.core)
  end)

  it("keeps loading into the same tables when called again with the same environment", function()
    local environment = Stubs.NewEnvironment()
    local first = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua" })
    local second = Loader.LoadAddons(environment, { "Arsilus/Core/CombatQueue.lua" })
    assertTrue(first.core == second.core)
    assertTrue(second.core.CombatQueue ~= nil)
  end)

  it("refuses a file outside the addon folders", function()
    local ok, failure = pcall(Loader.LoadAddons, Stubs.NewEnvironment(), { "Core/Init.lua" })
    assertEquals(ok, false)
    assertTrue(string.find(tostring(failure), "not an addon file", 1, true) ~= nil, tostring(failure))
  end)
end)
