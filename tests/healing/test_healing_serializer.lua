local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertNil = Harness.assertEquals, Harness.assertNil

local function LoadSerializer()
  local environment = Stubs.NewEnvironment()
  return Loader.Load(environment, {
    "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus/Core/Serializer.lua",
  })
end

describe("Serializer profiles", function()
  it("round-trips the druid profile exactly", function()
    local ns = LoadSerializer()
    local profile = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {})
    local text = ns.Serializer.Export(profile)
    assertEquals(string.sub(text, 1, 4), "HS2:")
    local imported = ns.Serializer.Import(text)
    assertEquals(imported, profile)
  end)

  it("exports deterministically", function()
    local ns = LoadSerializer()
    local profile = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {})
    assertEquals(ns.Serializer.Export(profile), ns.Serializer.Export(ns.DeepCopy(profile)))
  end)

  it("round-trips a style, decimals included, and keeps styles and profiles apart", function()
    local ns = LoadSerializer()
    local style = ns.StyleData.DefaultStyle()
    style.bar.outOfRangeAlpha = 0.35
    local text = ns.Serializer.ExportStyle(style)
    assertEquals(string.sub(text, 1, 5), "HSS1:")
    assertEquals(ns.Serializer.ImportStyle(text), style)
    local imported, failure = ns.Serializer.Import(text)
    assertNil(imported)
    assertEquals(failure, "not a Healsilus profile")
    imported, failure = ns.Serializer.ImportStyle(ns.Serializer.Export(ns.Database.DefaultProfile()))
    assertNil(imported)
    assertEquals(failure, "not a Healsilus style")
  end)

  it("names the offending field of an invalid style", function()
    local ns = LoadSerializer()
    local style = ns.StyleData.DefaultStyle()
    style.text.name.outline = "GLOW"
    local imported, failure = ns.Serializer.ImportStyle(ns.Serializer.ExportStyle(style))
    assertNil(imported)
    assertEquals(failure, "invalid field: style.text.name.outline")
  end)

  it("names the offending field of an invalid profile", function()
    local ns = LoadSerializer()
    local bad = ns.Database.DefaultProfile()
    bad.bindings["1"] = { kind = "spell", spellID = 774, script = "/run" }
    local profile, failure = ns.Serializer.Import(ns.Serializer.Export(bad))
    assertNil(profile)
    assertEquals(failure, "invalid field: bindings.1")
  end)
end)
