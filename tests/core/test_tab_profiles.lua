local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/Core/Serializer.lua", "Arsilus/UI/Widgets.lua",
  "Arsilus/UI/Config.lua", "Arsilus/UI/TabProfiles.lua",
}

-- Núcleo tras el login (druida "Arsilus-Bah"), con marcos falsos. Guarda el desplegable de clases (su setValue)
-- y confirma al momento lo que se pide confirmar (en confirmed, el mensaje).
local function Start()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  local db = SavedData.Start(environment, addons)
  ns.Profiles:Initialize()
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  ns.MinimapButton = {
    IsHidden = function()
      return false
    end,
    SetHidden = function() end,
  }
  local captured = { confirmed = {} }
  local Dropdown = ns.Widgets.Dropdown
  ns.Widgets.Dropdown = function(parent, text, width, getOptions, getValue, setValue)
    local container = Dropdown(parent, text, width, getOptions, getValue, setValue)
    captured.dropdown = { text = text, getOptions = getOptions, getValue = getValue, setValue = setValue }
    return container
  end
  ns.Widgets.Confirm = function(message, onAccept)
    captured.confirmed[#captured.confirmed + 1] = message
    onAccept()
  end
  return ns, db, captured
end

local function OpenProfilesTab(ns)
  ns.Config:Build()
  ns.Config.frame:Show()
  ns.Config:SelectTab("profiles")
end

-- Texto de cada fila visible de perfiles guardados y si lleva el botón de copiar.
local function SavedRows(ns)
  local rows = {}
  for _, row in ipairs(ns.TabProfiles.saved.rows.rows) do
    if row:IsShown() then
      rows[#rows + 1] = { row.text.text, row.copy:IsShown() }
    end
  end
  return rows
end

local function OtherProfiles(ns, db)
  db.classProfiles.PRIEST = ns.Database.NewProfile("PRIEST")
  db.characters["Otro-Bah"] = {
    class = "DRUID", useClassProfile = false, useSpecProfiles = true, disabledModules = {},
    own = ns.Database.NewProfile("DRUID"), specs = { [2] = ns.Database.NewProfile("DRUID") },
  }
  db.characters["Sacer-Bah"] = {
    class = "PRIEST", useClassProfile = true, useSpecProfiles = true, disabledModules = {},
    specs = { [1] = ns.Database.NewProfile("PRIEST") },
  }
end

describe("Profiles saved by class", function()
  it("lists the classes with a saved profile and, for one class, its class profile first and the one in use", function()
    local ns, db = Start()
    OtherProfiles(ns, db)
    assertEquals(ns.Profiles:SavedClasses(), { "DRUID", "PRIEST" })
    local kinds = {}
    for _, entry in ipairs(ns.Profiles:ListSaved("DRUID")) do
      kinds[#kinds + 1] = { entry.kind, entry.characterKey or entry.classToken, entry.specIndex, entry.active }
    end
    assertEquals(kinds, {
      { "class", "DRUID", nil, true },
      { "character", "Otro-Bah", nil, false },
      { "spec", "Otro-Bah", 2, false },
    })
    local priest = ns.Profiles:ListSaved("PRIEST")
    assertEquals(#priest, 2)
    assertEquals(priest[1].kind, "class")
    assertEquals(priest[2].characterKey, "Sacer-Bah")
    assertEquals(ns.Profiles:ListSaved("MAGE"), {})
  end)
end)

describe("TabProfiles saved profiles", function()
  it("shows the saved profiles of your class, says which one is in use and copies another into it", function()
    local ns, db, captured = Start()
    OtherProfiles(ns, db)
    OpenProfilesTab(ns)
    assertEquals(captured.dropdown.text, "Class")
    assertEquals(captured.dropdown.getValue(), "DRUID")
    assertEquals(captured.dropdown.getOptions(), { { value = "DRUID", label = "DRUID" }, { value = "PRIEST", label = "PRIEST" } })
    assertEquals(SavedRows(ns), {
      { "DRUID · class profile (in use)", false },
      { "Otro-Bah · own profile", true },
      { "Otro-Bah · specialization 2", true },
    })
    -- Copiar el propio de Otro-Bah en el activo (el de clase del druida), tras confirmar: el de clase pasa a ser una
    -- copia nueva, no la misma tabla.
    local before = db.classProfiles.DRUID
    ns.TabProfiles.saved.rows.rows[2].copy:Click()
    assertEquals(captured.confirmed, { "Replace the active profile with a copy of Otro-Bah · own profile?" })
    assertFalse(db.classProfiles.DRUID == before)
    assertFalse(db.classProfiles.DRUID == db.characters["Otro-Bah"].own)
    assertTrue(ns.Profiles.active == db.classProfiles.DRUID)
    assertEquals(SavedRows(ns)[1], { "DRUID · class profile (in use)", false })
  end)

  it("shows another class when you choose it, and follows the profile in use when it changes", function()
    local ns, db, captured = Start()
    OtherProfiles(ns, db)
    OpenProfilesTab(ns)
    captured.dropdown.setValue("PRIEST")
    assertEquals(SavedRows(ns), { { "PRIEST · class profile", true }, { "Sacer-Bah · specialization 1", true } })
    captured.dropdown.setValue("DRUID")
    -- Con el perfil propio, el de clase deja de estar en uso.
    ns.Profiles:SetUseClassProfile(false)
    assertEquals(SavedRows(ns), {
      { "DRUID · class profile", true },
      { "Arsilus-Bah · own profile (in use)", false },
      { "Otro-Bah · own profile", true },
      { "Otro-Bah · specialization 2", true },
    })
  end)

  it("shows at most 14 rows and counts the rest, which Copy from... still lists", function()
    local ns, db = Start()
    for number = 1, 15 do
      db.characters[string.format("Druida%02d-Bah", number)] = {
        class = "DRUID", useClassProfile = false, useSpecProfiles = false, disabledModules = {},
        own = ns.Database.NewProfile("DRUID"), specs = {},
      }
    end
    OpenProfilesTab(ns)
    local rows = SavedRows(ns)
    assertEquals(#rows, 14)
    assertEquals(rows[1][1], "DRUID · class profile (in use)")
    assertEquals(rows[14][1], "Druida13-Bah · own profile")
    local more = ns.TabProfiles.saved.more
    assertTrue(more:IsShown())
    assertEquals(more.text, "and 2 more (all of them are in Copy from...)")
    db.characters["Druida14-Bah"], db.characters["Druida15-Bah"] = nil, nil
    ns.TabProfiles.RefreshSaved()
    assertFalse(more:IsShown())
    assertEquals(#SavedRows(ns), 14)
  end)
end)
