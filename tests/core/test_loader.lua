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

  it("core-only call, then a module call, loads the rest of the core first", function()
    local environment = Stubs.NewEnvironment()
    local first = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua" })
    local translations = first.core.L
    local second = Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" })
    assertTrue(second.core == first.core)
    assertTrue(second.core.L == translations, "the core files already run are not run again")
    for _, service in ipairs({ "Database", "Modules", "Profiles", "Config" }) do
      assertTrue(second.core[service] ~= nil, service)
    end
    assertEquals(second.tank.name, "Arsilus_Tank")
  end)

  it("does not run a file twice", function()
    local environment = Stubs.NewEnvironment()
    local first = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" })
    local translations = first.core.L
    local second = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Core/Events.lua" })
    assertTrue(second.core.L == translations)
    assertTrue(second.core.Events ~= nil)
  end)

  it("names the missing file and registers nothing when a load fails", function()
    local environment = Stubs.NewEnvironment()
    local ok, failure = pcall(Loader.LoadAddons, environment, { "Arsilus/Core/NoSuchFile.lua" })
    assertEquals(ok, false)
    assertTrue(string.find(tostring(failure), "Arsilus/Core/NoSuchFile.lua", 1, true) ~= nil, tostring(failure))
    assertEquals(rawget(environment, "__addons").Arsilus, nil)
  end)

  it("reads the ## fields of a TOC apart from its files", function()
    local fields = Loader.TocFields("Arsilus_Bags/Arsilus_Bags.toc")
    assertEquals(fields.Dependencies, "Arsilus")
    assertEquals(fields.SavedVariables, "ArsilusBagsDB")
    assertEquals(fields["Notes-esES"], "Todas las bolsas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.")
    assertEquals(fields.OptionalDeps, nil)
    assertEquals(Loader.TocFiles("Arsilus_Bags/Arsilus_Bags.toc")[1], "Arsilus_Bags/Core/Init.lua")
  end)

  it("keeps every module prelude in the order of its TOC", function()
    for folder, prelude in pairs(Loader.PRELUDES) do
      local files = Loader.TocFiles(folder .. "/" .. folder .. ".toc")
      local position = 0
      for _, path in ipairs(prelude) do
        local found
        for index = position + 1, #files do
          if files[index] == path then
            found = index
            break
          end
        end
        assertTrue(found ~= nil, folder .. " prelude is not in TOC order at " .. path)
        position = found
      end
    end
  end)
end)
