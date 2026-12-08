local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Los perfiles del núcleo con la curación cargada: su apartado trae los valores de serie del druida.
local FILES = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Spells.lua",
  "Arsilus_Healing/Data/Druid.lua", "Arsilus_Healing/Core/BarLayouts.lua",
}

-- Devuelve el núcleo, el entorno, ArsilusDB y la curación (para crear apartados con NormalizeProfile).
local function LoadProfiles(classToken)
  local environment = Stubs.NewEnvironment({ classToken = classToken })
  local addons = Loader.LoadAddons(environment, FILES)
  local db = SavedData.Start(environment, addons)
  return addons.core, environment, db, addons.healing
end

-- Un perfil con solo el apartado de la curación, normalizado.
local function HealingProfile(healing, saved)
  return { healing = healing.Database.NormalizeProfile(saved, {}) }
end

describe("Profiles.Resolve", function()
  it("creates and stores the druid class profile the first time", function()
    local ns, _, db = LoadProfiles()
    local profile, source = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 1)
    assertEquals(source, "class")
    assertEquals(profile.healing.bindings["2"], { kind = "spell", spellID = 774 })
    assertTrue(db.classProfiles.DRUID == profile)
    local again = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 1)
    assertTrue(again == profile)
  end)

  it("gives classes without built-in defaults an empty click table", function()
    local ns, _, db = LoadProfiles("PRIEST")
    local profile = ns.Profiles.Resolve(db, "Sacer-Bah", "PRIEST", 1)
    assertEquals(profile.healing.bindings, {})
    assertEquals(profile.healing.frames.showTanks, true)
  end)

  it("uses the character profile only when the class profile is switched off", function()
    local ns, _, db, healing = LoadProfiles()
    local own = HealingProfile(healing, {})
    db.characters["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, useSpecProfiles = false, specs = {}, own = own }
    local _, source = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 1)
    assertEquals(source, "class")
    db.characters["Arsilus-Bah"].useClassProfile = false
    local profile
    profile, source = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 1)
    assertEquals(source, "character")
    assertTrue(profile == own)
  end)

  it("uses a spec profile only when enabled and present for that spec", function()
    local ns, _, db, healing = LoadProfiles()
    local second = HealingProfile(healing, {})
    db.characters["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, useSpecProfiles = true, specs = { [2] = second } }
    local _, source = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 1)
    assertEquals(source, "class")
    local profile
    profile, source = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 2)
    assertEquals(source, "spec")
    assertTrue(profile == second)
    db.characters["Arsilus-Bah"].useSpecProfiles = false
    _, source = ns.Profiles.Resolve(db, "Arsilus-Bah", "DRUID", 2)
    assertEquals(source, "class")
  end)
end)

describe("Profiles state", function()
  it("creates the character record on initialize and announces the profile", function()
    local ns, _, db = LoadProfiles()
    local announced = {}
    ns.Events:Register("PROFILE_CHANGED", function(profile, source)
      announced[#announced + 1] = source
    end)
    ns.Profiles:Initialize()
    assertEquals(db.characters["Arsilus-Bah"].class, "DRUID")
    assertTrue(db.characters["Arsilus-Bah"].useClassProfile)
    assertEquals(announced, { "class" })
    assertTrue(ns.Profiles.active == db.classProfiles.DRUID)
  end)

  it("records a receiver that fails on the new profile and still tells the next ones", function()
    local ns = LoadProfiles()
    ns.Profiles:Initialize()
    local told = 0
    ns.Events:Register("PROFILE_CHANGED", function()
      error("broken module")
    end)
    ns.Events:Register("PROFILE_CHANGED", function()
      told = told + 1
    end)
    ns.Profiles:Refresh(true)
    assertEquals(told, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "Event:PROFILE_CHANGED")
  end)

  it("only announces when the active profile changes", function()
    local ns, environment, db, healing = LoadProfiles()
    ns.Profiles:Initialize()
    local count = 0
    ns.Events:Register("PROFILE_CHANGED", function()
      count = count + 1
    end)
    ns.Profiles:Refresh()
    assertEquals(count, 0)
    ns.Profiles:SetUseSpecProfiles(true)
    assertEquals(count, 1)
    environment.__state.specGroup = 2
    ns.Profiles:Refresh()
    assertEquals(count, 2, "spec 2 gets its own profile")
    assertEquals(ns.Profiles.source, "spec")
    ns.Profiles:Refresh()
    assertEquals(count, 2)
    db.characters["Arsilus-Bah"].specs[2] = HealingProfile(healing, {})
    ns.Profiles:Refresh()
    assertEquals(count, 3)
  end)

  it("gives a spec without a profile a copy of the other spec's, never the shared class profile", function()
    local ns, environment, db = LoadProfiles()
    ns.Profiles:Initialize()
    ns.Profiles:SetUseSpecProfiles(true)
    local character = db.characters["Arsilus-Bah"]
    ns.Profiles.active.healing.auras.debuffsMax = 5
    db.classProfiles.DRUID.healing.auras.debuffsMax = 2
    environment.__state.specGroup = 2
    ns.Profiles:Refresh()
    assertEquals(ns.Profiles.source, "spec")
    assertTrue(ns.Profiles.active == character.specs[2])
    assertEquals(character.specs[2].healing.auras.debuffsMax, 5)
    assertFalse(character.specs[2] == character.specs[1])
    -- Lo que se cambia en la 2 no toca la 1 ni el de la clase.
    ns.Profiles.active.healing.auras.debuffsMax = 7
    assertEquals(character.specs[1].healing.auras.debuffsMax, 5)
    assertEquals(db.classProfiles.DRUID.healing.auras.debuffsMax, 2)
    environment.__state.specGroup = 1
    ns.Profiles:Refresh()
    assertTrue(ns.Profiles.active == character.specs[1])
  end)

  it("gives the spec profile already on login to a character that ticked the box in the other spec", function()
    local ns, environment, db, healing = LoadProfiles()
    local first = HealingProfile(healing, { auras = { hotsMax = 6 } })
    db.characters["Arsilus-Bah"] = {
      class = "DRUID", useClassProfile = true, useSpecProfiles = true, specs = { [1] = first }, disabledModules = {},
    }
    environment.__state.specGroup = 2
    ns.Profiles:Initialize()
    local second = db.characters["Arsilus-Bah"].specs[2]
    assertTrue(ns.Profiles.active == second)
    assertEquals(second.healing.auras.hotsMax, 6)
    -- Sin la casilla, una especialización sin perfil sigue usando el de la clase y no se crea nada.
    db.characters["Arsilus-Bah"].useSpecProfiles = false
    db.characters["Arsilus-Bah"].specs[2] = nil
    ns.Profiles:Refresh()
    assertEquals(ns.Profiles.source, "class")
    assertEquals(db.characters["Arsilus-Bah"].specs[2], nil)
  end)

  it("copies the class profile when switching to a character profile", function()
    local ns, _, db = LoadProfiles()
    ns.Profiles:Initialize()
    ns.Profiles.active.healing.auras.hotsMax = 7
    ns.Profiles:SetUseClassProfile(false)
    local character = db.characters["Arsilus-Bah"]
    assertEquals(ns.Profiles.source, "character")
    assertEquals(character.own.healing.auras.hotsMax, 7)
    assertFalse(character.own == db.classProfiles.DRUID)
  end)

  it("copies the active profile into the current spec when spec profiles are enabled", function()
    local ns, _, db = LoadProfiles()
    ns.Profiles:Initialize()
    ns.Profiles.active.healing.auras.debuffsMax = 5
    ns.Profiles:SetUseSpecProfiles(true)
    local character = db.characters["Arsilus-Bah"]
    assertEquals(ns.Profiles.source, "spec")
    assertEquals(character.specs[1].healing.auras.debuffsMax, 5)
    assertFalse(character.specs[1] == db.classProfiles.DRUID)
  end)

  it("replaces the profile stored in the active slot", function()
    local ns, _, db, healing = LoadProfiles()
    ns.Profiles:Initialize()
    local replacement = HealingProfile(healing, { auras = { hotsMax = 6 } })
    ns.Profiles:ReplaceActive(replacement)
    assertTrue(db.classProfiles.DRUID == replacement)
    ns.Profiles:SetUseClassProfile(false)
    local own = HealingProfile(healing, { auras = { hotsMax = 5 } })
    ns.Profiles:ReplaceActive(own)
    assertTrue(db.characters["Arsilus-Bah"].own == own)
    assertEquals(db.classProfiles.DRUID.healing.auras.hotsMax, 6)
  end)

  it("resets the active profile to the class defaults", function()
    local ns, _, db = LoadProfiles()
    ns.Profiles:Initialize()
    ns.Profiles.active.healing.frames.showTanks = false
    ns.Profiles.active.healing.bindings = {}
    ns.Profiles:ResetActive()
    assertEquals(db.classProfiles.DRUID.healing.frames.showTanks, true)
    assertEquals(db.classProfiles.DRUID.healing.bindings["1"], { kind = "spell", spellID = 5185 })
  end)

  it("deep-copies another profile into the active slot", function()
    local ns, _, db, healing = LoadProfiles()
    ns.Profiles:Initialize()
    local source = HealingProfile(healing, { auras = { hotsMax = 1 } })
    ns.Profiles:CopyFrom(source)
    assertEquals(db.classProfiles.DRUID.healing.auras.hotsMax, 1)
    assertFalse(db.classProfiles.DRUID == source)
  end)

  it("lists every other stored profile as a copy source, sorted", function()
    local ns, _, db, healing = LoadProfiles()
    ns.Profiles:Initialize()
    db.classProfiles.PRIEST = HealingProfile(healing, {})
    db.characters["Otro-Bah"] = {
      class = "DRUID", useClassProfile = false, useSpecProfiles = true,
      own = HealingProfile(healing, {}), specs = { [1] = HealingProfile(healing, {}) },
    }
    local kinds = {}
    for _, source in ipairs(ns.Profiles:ListCopySources()) do
      kinds[#kinds + 1] = source.kind .. ":" .. (source.classToken or source.characterKey)
    end
    assertEquals(kinds, { "character:Otro-Bah", "class:PRIEST", "spec:Otro-Bah" })
  end)

  it("reads the active spec group only from C_SpecializationInfo, the API Forever has, and uses 1 without it", function()
    local ns, environment = LoadProfiles()
    environment.__state.specGroup = 2
    assertEquals(ns.Profiles.ActiveSpecGroup(), 2)
    assertTrue(ns.Profiles.SpecGroupFunction() == environment.C_SpecializationInfo.GetActiveSpecGroup)
    -- Las globales de otros clientes no cuentan: Forever no las tiene.
    environment.C_SpecializationInfo = nil
    environment.GetActiveTalentGroup = function()
      return 2
    end
    environment.GetActiveSpecGroup = function()
      return 2
    end
    assertEquals(ns.Profiles.SpecGroupFunction(), nil)
    assertEquals(ns.Profiles.ActiveSpecGroup(), 1)
  end)
end)
