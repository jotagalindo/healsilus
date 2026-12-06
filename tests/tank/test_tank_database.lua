-- Casos de las placas que salen de las pruebas de la base de datos de curación (tarea 11). Copiados sin cambios;
-- la tarea 12 los adapta al apartado del tanque (Arsilus_Tank/Core/Database.lua) y los pone en tests/run.lua.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.Load(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua" })
  return ns, environment
end

describe("Database.NormalizeProfile", function()
  it("shows the three nameplate texts by default, the name below the bar, and repairs them", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile().plates, {
      health = { show = true, position = "CENTER", x = 0, y = 0, size = 10, background = false },
      threat = { show = true, position = "RIGHT", x = 0, y = 0, size = 10, background = false },
      target = { show = true, position = "BELOW", x = 0, y = 0, size = 10, background = false },
    })
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      plates = {
        health = { position = "MIDDLE", x = 200, size = 2, color = "red", background = "yes" },
        threat = { show = false, y = -9, position = "ABOVE_LEVEL", background = true },
        target = "left", mana = {},
      },
    }, fixes)
    assertEquals(profile.plates.health, { show = true, position = "CENTER", x = 60, y = 0, size = 6, background = false })
    assertEquals(profile.plates.threat,
      { show = false, position = "ABOVE_LEVEL", x = 0, y = -9, size = 10, background = true })
    assertEquals(profile.plates.target, { show = true, position = "BELOW", x = 0, y = 0, size = 10, background = false })
    assertEquals(profile.plates.mana, nil)
    table.sort(fixes)
    assertEquals(fixes, {
      "plates.health.background", "plates.health.color", "plates.health.position", "plates.health.size",
      "plates.health.x", "plates.mana", "plates.target",
    })
    -- "Justo encima del nivel" es solo de las placas: los iconos de auras no lo admiten.
    assertEquals(ns.Database.ENUMS.position.ABOVE_LEVEL, nil)
  end)

  it("keeps the points saved by the development version 8, except the name, which goes below the bar", function()
    local ns = LoadDatabase()
    local fixes = {}
    local profile = ns.Database.NormalizeProfile({
      plates = {
        health = { show = true, point = "TOP", x = 0, y = 2, size = 10 },
        threat = { show = false, point = "LEFT", x = 0, y = 0, size = 12 },
        target = { show = true, point = "LEFT", x = 0, y = 0, size = 11 },
      },
    }, fixes)
    assertEquals(profile.plates.health, { show = true, position = "TOP", x = 0, y = 2, size = 10, background = false })
    assertEquals(profile.plates.threat, { show = false, position = "LEFT", x = 0, y = 0, size = 12, background = false })
    assertEquals(profile.plates.target, { show = true, position = "BELOW", x = 0, y = 0, size = 11, background = false })
    assertEquals(fixes, {})
    assertTrue(ns.Database.ValidateProfile(profile))
  end)
end)

describe("Database.ValidateProfile", function()
  it("accepts the default profile and partial profiles", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile({ plates = { threat = { position = "TOPLEFT", x = -3, size = 12 } } }))
    assertTrue(ns.Database.ValidateProfile({ plates = { target = { position = "OUTSIDE_LEFT", show = false } } }))
    assertTrue(ns.Database.ValidateProfile({ plates = { threat = { position = "ABOVE_LEVEL", background = true } } }))
  end)

  it("rejects wrong types, bad enums, bad bindings and bad buffs", function()
    local ns = LoadDatabase()
    local cases = {
      { { plates = { mana = {} } }, "plates.mana" },
      { { plates = { health = true } }, "plates.health" },
      { { plates = { health = { color = "red" } } }, "plates.health.color" },
      { { plates = { threat = { point = "ABOVE" } } }, "plates.threat.point" },
      { { plates = { threat = { position = "MIDDLE" } } }, "plates.threat.position" },
      { { plates = { health = { background = "dark" } } }, "plates.health.background" },
      { { plates = { target = { size = "big" } } }, "plates.target.size" },
    }
    for _, case in ipairs(cases) do
      local valid, field = ns.Database.ValidateProfile(case[1])
      assertFalse(valid, "case " .. case[2])
      assertEquals(field, case[2])
    end
  end)
end)
