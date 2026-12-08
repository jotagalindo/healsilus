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
    ns.Profiles:ReplaceEditing(replacement)
    assertTrue(db.classProfiles.DRUID == replacement)
    ns.Profiles:SetUseClassProfile(false)
    local own = HealingProfile(healing, { auras = { hotsMax = 5 } })
    ns.Profiles:ReplaceEditing(own)
    assertTrue(db.characters["Arsilus-Bah"].own == own)
    assertEquals(db.classProfiles.DRUID.healing.auras.hotsMax, 6)
  end)

  it("resets the active profile to the class defaults", function()
    local ns, _, db = LoadProfiles()
    ns.Profiles:Initialize()
    ns.Profiles.active.healing.frames.showTanks = false
    ns.Profiles.active.healing.bindings = {}
    ns.Profiles:ResetEditing()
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

describe("Profiles spec names", function()
  it("names each spec group by the talent branch with the most points, also the group not in use", function()
    local ns, environment, db = LoadProfiles()
    local state = environment.__state
    state.specGroupCount = 2
    state.talents[1] = { { name = "Balance", spent = 0 }, { name = "Feral", spent = 1 }, { name = "Restoration", spent = 31 } }
    state.talents[2] = { { name = "Balance", spent = 14 }, { name = "Feral", spent = 31 }, { name = "Restoration", spent = 6 } }
    ns.Profiles:Initialize()
    assertEquals(db.characters["Arsilus-Bah"].specNames, { [1] = "Restoration", [2] = "Feral" })
    assertEquals(ns.Profiles.SpecName("Arsilus-Bah", 2), "Feral")
    assertEquals(ns.Profiles.SpecName("Otro-Bah", 1), nil)
  end)

  it("forgets the name of a group without points and keeps the last known one when the client does not say", function()
    local ns, environment, db = LoadProfiles()
    local state = environment.__state
    state.specGroupCount = 2
    state.talents[1] = { { name = "Balance", spent = 0 }, { name = "Restoration", spent = 0 } }
    ns.Profiles:Initialize()
    local names = db.characters["Arsilus-Bah"].specNames
    names[1], names[2] = "Feral", "Balance"
    ns.Profiles:UpdateSpecNames()
    -- El grupo 1 no tiene puntos: se olvida. El 2 no tiene configuración (el cliente no lo dice): se queda.
    assertEquals(names, { [2] = "Balance" })
    assertEquals(ns.Profiles.ReadSpecName(2), nil)
    assertEquals(ns.Profiles.ReadSpecName(1), false)
  end)

  it("ignores secret points and answers nil without the talent APIs", function()
    local ns, environment = LoadProfiles()
    local state = environment.__state
    state.talents[1] = { { name = "Balance", spent = 10 }, { name = "Feral", spent = 31 } }
    local GetGroupCurrencyInfo = environment.C_Traits.GetGroupCurrencyInfo
    environment.C_Traits.GetGroupCurrencyInfo = function(configID, groupIDs)
      local infos = GetGroupCurrencyInfo(configID, groupIDs)
      infos[2].currencyInfos[1].spent = Stubs.MakeSecret()
      return infos
    end
    assertEquals(ns.Profiles.ReadSpecName(1), "Balance")
    environment.C_Traits = nil
    assertEquals(ns.Profiles.ReadSpecName(1), nil)
    environment.GetNumSpecGroups = nil
    assertEquals(ns.Profiles.SpecGroupCount(), 1)
  end)
end)

describe("Profiles editing another profile", function()
  -- Druida con perfil por especialización: la 1 (en uso) y la 2 guardadas; vistas de la curación.
  local function StartWithTwoSpecs()
    local ns, environment, db, healing = LoadProfiles()
    environment.__state.specGroupCount = 2
    ns.Profiles:Initialize()
    ns.Profiles:SetUseSpecProfiles(true)
    local character = db.characters["Arsilus-Bah"]
    character.specs[2] = HealingProfile(healing, { auras = { hotsMax = 2 } })
    return ns, db, character, ns.Profiles:View("healing"), environment
  end

  it("shows another profile of your class to the tabs without changing the one in use", function()
    local ns, _, character, view = StartWithTwoSpecs()
    local active = ns.Profiles.active
    local announced, changed = {}, 0
    ns.Events:Register("EDITING_CHANGED", function(profile)
      announced[#announced + 1] = profile
    end)
    ns.Events:Register("PROFILE_CHANGED", function()
      changed = changed + 1
    end)
    ns.Profiles:Edit(character.specs[2])
    assertTrue(ns.Profiles.active == active)
    assertFalse(ns.Profiles:IsEditingActive())
    assertTrue(view.active == active.healing)
    assertTrue(view.editing == character.specs[2].healing)
    assertEquals(#announced, 1)
    assertTrue(announced[1] == character.specs[2])
    assertEquals(changed, 0)
    -- Editar el activo es volver a él.
    ns.Profiles:Edit(active)
    assertTrue(ns.Profiles:IsEditingActive())
    assertTrue(view.editing == active.healing)
    assertEquals(#announced, 2)
  end)

  it("refuses a profile of another class or one that is not stored", function()
    local ns, db = StartWithTwoSpecs()
    db.classProfiles.PRIEST = { healing = {} }
    local ok = pcall(ns.Profiles.Edit, ns.Profiles, db.classProfiles.PRIEST)
    assertFalse(ok)
    ok = pcall(ns.Profiles.Edit, ns.Profiles, {})
    assertFalse(ok)
    assertTrue(ns.Profiles:IsEditingActive())
  end)

  it("copies, resets and imports into the edited profile and keeps editing it", function()
    local ns, _, character, view = StartWithTwoSpecs()
    local active = ns.Profiles.active
    ns.Profiles:Edit(character.specs[2])
    ns.Profiles:ResetEditing()
    assertTrue(ns.Profiles.active == active)
    assertEquals(character.specs[2].healing.auras.hotsMax, active.healing.auras.hotsMax)
    assertTrue(ns.Profiles:Editing() == character.specs[2])
    assertTrue(view.editing == character.specs[2].healing)
    active.healing.auras.hotsMax = 5
    ns.Profiles:CopyFrom(active)
    assertEquals(character.specs[2].healing.auras.hotsMax, 5)
    assertFalse(character.specs[2] == active)
    assertTrue(ns.Profiles.active == character.specs[1])
  end)

  it("stops editing it when it becomes the one in use, and when spec profiles are switched off", function()
    local ns, _, character, _, environment = StartWithTwoSpecs()
    ns.Profiles:Edit(character.specs[2])
    environment.__state.specGroup = 2
    ns.Profiles:Refresh()
    assertTrue(ns.Profiles.active == character.specs[2])
    assertTrue(ns.Profiles:IsEditingActive())
    environment.__state.specGroup = 1
    ns.Profiles:Refresh()
    ns.Profiles:Edit(character.specs[2])
    ns.Profiles:SetUseSpecProfiles(false)
    assertTrue(ns.Profiles:IsEditingActive())
    assertTrue(ns.Profiles.active == ns.Database.db.classProfiles.DRUID)
  end)

  it("lists your specs without a profile, and editing one gives it a copy like switching to it", function()
    local ns, _, character = StartWithTwoSpecs()
    character.specs[2] = nil
    local entries = ns.Profiles:ListSaved("DRUID")
    local missing
    for _, entry in ipairs(entries) do
      if entry.missing then
        missing = entry
      end
      assertTrue(entry.editable)
      assertEquals(entry.active == true, entry.profile == ns.Profiles.active)
    end
    assertEquals(missing.specIndex, 2)
    ns.Profiles:EditSpec(2)
    assertTrue(character.specs[2] ~= nil)
    assertFalse(character.specs[2] == character.specs[1])
    assertTrue(ns.Profiles:Editing() == character.specs[2])
    for _, entry in ipairs(ns.Profiles:ListSaved("DRUID")) do
      assertFalse(entry.missing == true)
      assertEquals(entry.editing, entry.profile == character.specs[2])
    end
  end)
end)
