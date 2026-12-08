local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertNil, assertTrue = Harness.assertEquals, Harness.assertNil, Harness.assertTrue

-- Perfiles con el Serializer del núcleo (envueltos en su apartado) y estilos con el de la curación. Devuelve la
-- tabla de la curación y la del núcleo, con ArsilusDB arrancado (exportar lee las versiones guardadas).
local function LoadSerializer()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, {
    "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
    "Arsilus_Healing/Core/BarLayouts.lua",
  })
  SavedData.StartHealing(environment, addons)
  return addons.healing, addons.core
end

describe("Serializer profiles", function()
  it("round-trips the druid profile exactly", function()
    local ns, core = LoadSerializer()
    local profile = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {})
    local text = core.Serializer.Export({ healing = profile })
    assertEquals(string.sub(text, 1, 4), "AR1:")
    local imported = core.Serializer.Import(text)
    assertEquals(imported, { healing = profile })
  end)

  it("exports deterministically", function()
    local ns, core = LoadSerializer()
    local profile = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {})
    assertEquals(core.Serializer.Export({ healing = profile }), core.Serializer.Export({ healing = ns.DeepCopy(profile) }))
  end)

  it("round-trips a style, decimals included, and keeps styles and profiles apart", function()
    local ns, core = LoadSerializer()
    local style = ns.StyleData.DefaultStyle()
    style.bar.outOfRangeAlpha = 0.35
    local text = ns.Serializer.ExportStyle(style)
    assertEquals(string.sub(text, 1, 5), "HSS1:")
    assertEquals(ns.Serializer.ImportStyle(text), style)
    local imported, failure = core.Serializer.Import(text)
    assertNil(imported)
    assertEquals(failure, "not an Arsilus profile")
    imported, failure = ns.Serializer.ImportStyle(core.Serializer.Export({ healing = ns.Database.DefaultProfile() }))
    assertNil(imported)
    assertEquals(failure, "not an Arsilus style")
    imported, failure = ns.Serializer.ImportStyle(ns.Serializer.Encode("HSS1:", 5))
    assertNil(imported)
    assertEquals(failure, "invalid field: style")
    imported, failure = ns.Serializer.ImportStyle("HSS1:!!")
    assertNil(imported)
    assertEquals(failure, "corrupted text")
  end)

  it("imports a style shared before the aura groups in the current format", function()
    local ns = LoadSerializer()
    local style = ns.StyleData.DefaultStyle()
    style.auras.hots, style.auras.debuffs = nil, nil
    style.auras.hotsPoint, style.auras.iconSize = "TOPRIGHT", 12
    local imported = ns.Serializer.ImportStyle(ns.Serializer.ExportStyle(style))
    assertEquals({ imported.auras.hots.position, imported.auras.hots.iconSize }, { "TOPRIGHT", 12 })
    assertNil(imported.auras.hotsPoint)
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
    local ns, core = LoadSerializer()
    local bad = ns.Database.DefaultProfile()
    bad.bindings["1"] = { kind = "spell", spellID = 774, script = "/run" }
    local profile, failure = core.Serializer.Import(core.Serializer.Export({ healing = bad }))
    assertNil(profile)
    assertEquals(failure, "invalid field: bindings.1")
  end)

  it("imports the healing part of a Healsilus profile without its old nameplate checkboxes", function()
    local _, core = LoadSerializer()
    local flat = {
      bindings = { ["1"] = { kind = "spell", spellID = 774 } },
      frames = { showPets = true, healthOnPlates = false, threatOnPlates = true, plateLooseWarning = true },
    }
    local sections = core.Serializer.Import(core.Serializer.Encode("HS2:", flat))
    local healing = sections.healing
    assertEquals(healing.bindings, { ["1"] = { kind = "spell", spellID = 774 } })
    assertTrue(healing.frames.showPets)
    assertNil(healing.frames.healthOnPlates)
    assertNil(healing.frames.threatOnPlates)
    assertNil(healing.frames.plateLooseWarning)
  end)
end)
