local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

local function LoadPreview()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, {
    "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Frames/Preview.lua",
  }).healing
  return ns, environment
end

describe("Preview", function()
  it("places fake members in columns when growing down", function()
    local ns = LoadPreview()
    local frames = ns.StyleData.DefaultStyle().layout
    assertEquals({ ns.Preview.Offset(1, frames) }, { 0, 0 })
    assertEquals({ ns.Preview.Offset(2, frames) }, { 0, -36 })
    assertEquals({ ns.Preview.Offset(6, frames) }, { 112, 0 })
  end)

  it("places fake members in rows when growing right", function()
    local ns = LoadPreview()
    local frames = ns.StyleData.DefaultStyle().layout
    frames.growth = "RIGHT"
    assertEquals({ ns.Preview.Offset(2, frames) }, { 112, 0 })
    assertEquals({ ns.Preview.Offset(6, frames) }, { 0, -36 })
  end)

  it("colors fake health from red through yellow to green", function()
    local ns = LoadPreview()
    assertEquals({ ns.Preview.HealthColor(0) }, { 1, 0, 0 })
    assertEquals({ ns.Preview.HealthColor(0.5) }, { 1, 1, 0 })
    assertEquals({ ns.Preview.HealthColor(1) }, { 0, 1, 0 })
  end)

  it("writes the fake health text in every mode", function()
    local ns, environment = LoadPreview()
    environment.AbbreviateLargeNumbers = function(value)
      return tostring(value)
    end
    assertEquals(ns.Preview.HealthText("NONE", 0.5), "")
    assertEquals(ns.Preview.HealthText("PERCENT", 0.5), "50%")
    assertEquals(ns.Preview.HealthText("DEFICIT", 0.5), "-4000")
    assertEquals(ns.Preview.HealthText("DEFICIT", 1), "")
    assertEquals(ns.Preview.HealthText("CURRENT", 0.5), "4000")
    assertEquals(ns.Preview.HealthText("CURRENT_MAX", 0.5), "4000 / 8000")
    assertEquals(ns.Preview.HealthText("CURRENT_PERCENT", 0.5), "4000 · 50%")
  end)

  -- Compañeros rusos (2026-12-10): la vista previa de un grupo y la de la pestaña Aspecto llevan un nombre ruso,
  -- para ver en el juego que la fuente del estilo lo enseña.
  it("shows a member with a Russian name in a party and in the Appearance tab sample", function()
    local ns = LoadPreview()
    local frames = ns.Database.DefaultProfile().frames
    local party = ns.Preview.Blocks(frames, 5)[1].members
    local russian = party[4].name
    assertEquals(russian, "Всеслав")
    assertEquals(ns.Preview.SAMPLE_MEMBERS[4].name, russian)
  end)

  it("refuses to open in combat", function()
    local ns, environment = LoadPreview()
    environment.__state.inCombat = true
    ns.Preview:Show(5)
    assertEquals(ns.Preview.count, 0)
    assertEquals(environment.__state.printed[1], "|cff33ff99Arsilus:|r Preview is not available in combat.")
  end)

  -- /ars preview, los botones de la pestaña Marcos y el modo mover abren la vista previa con Preview:Show.
  it("refuses to open while healing is off for this character, and says how to turn it on", function()
    local ns, environment = LoadPreview()
    local asked = {}
    ns.Modules = { IsEnabled = function(key)
      asked[#asked + 1] = key
      return false
    end }
    ns.Headers = { anchors = {}, previewActive = false }
    ns.Preview:Show(5)
    assertEquals(asked, { "healing" })
    assertEquals(ns.Preview.count, 0)
    assertEquals(ns.Preview.frames, {})
    assertEquals(ns.Headers.previewActive, false)
    assertEquals(environment.__state.printed,
      { "|cff33ff99Arsilus:|r Healing is off for this character: turn it on first in the Modules tab to see the preview." })
  end)
end)
