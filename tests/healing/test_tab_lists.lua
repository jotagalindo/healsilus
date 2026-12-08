local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertNil

local function LoadTabs()
  local environment = Stubs.NewEnvironment({
    spells = {
      [774] = { name = "Rejuvenecimiento", icon = 136081 },
      [8936] = { name = "Recrecimiento", icon = 136085 },
      [1126] = { name = "Marca de lo Salvaje", icon = 136078 },
      [21849] = { name = "Don de lo Salvaje", icon = 136038 },
    },
  })
  environment.StaticPopupDialogs = {}
  local ns = Loader.LoadAddons(environment, {
    "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
    "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Data/Druid.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua", "Arsilus_Healing/UI/TabAuras.lua", "Arsilus_Healing/UI/TabBuffs.lua",
    "Arsilus_Healing/UI/TabClicks.lua",
  }).healing
  local profile = ns.Database.NormalizeProfile(ns.ClassDefaults.DRUID(), {})
  ns.Profiles = { active = profile, editing = profile }
  return ns
end

describe("TabAuras", function()
  it("lists tracked HoTs sorted by name, naming unknown IDs by number", function()
    local ns = LoadTabs()
    ns.Profiles.active.auras.hotSpellIDs[99] = true
    local names = {}
    for _, item in ipairs(ns.TabAuras.HotItems()) do
      names[#names + 1] = item.name
    end
    assertEquals(names, { "#99", "Recrecimiento", "Rejuvenecimiento" })
  end)

  it("binds every control to a setting of the right type", function()
    local ns = LoadTabs()
    local defaults = ns.Database.DefaultProfile().auras
    for _, spec in ipairs(ns.TabAuras.CHECKBOXES) do
      assertEquals(type(defaults[spec.key]), "boolean", spec.key)
    end
    for _, spec in ipairs(ns.TabAuras.SLIDERS) do
      assertTrue(ns.Database.RANGES[spec.key] ~= nil, spec.key)
    end
  end)
end)

describe("TabBuffs", function()
  it("describes watched buffs with their group version and targets", function()
    local ns = LoadTabs()
    local items = ns.TabBuffs.Items()
    assertEquals(items[1].name, "Marca de lo Salvaje")
    assertEquals(items[1].groupName, "Don de lo Salvaje")
    assertEquals(items[1].position, 1)
    assertEquals(items[2].groupName, nil)
    assertEquals(ns.TabBuffs.TARGET_LABELS[items[2].entry.targets], "Tanks only")
  end)

  it("cycles targets through everyone, tanks, healers and only me", function()
    local ns = LoadTabs()
    assertEquals(ns.TabBuffs.NextTargets("ALL"), "TANKS")
    assertEquals(ns.TabBuffs.NextTargets("TANKS"), "HEALERS")
    assertEquals(ns.TabBuffs.NextTargets("HEALERS"), "SELF")
    assertEquals(ns.TabBuffs.NextTargets("SELF"), "ALL")
    for target in pairs(ns.Database.WATCH_TARGETS) do
      assertTrue(ns.TabBuffs.TARGET_LABELS[target] ~= nil, target)
    end
  end)

  it("picks one click for the missing buff and one for its group version", function()
    local ns = LoadTabs()
    local bindings = ns.Profiles.active.bindings
    local changed = {}
    ns.Events:Register("SETTINGS_CHANGED", function(section)
      changed[#changed + 1] = section
    end)
    assertNil(ns.TabBuffs.KeyFor("buffGroup"))
    bindings["alt-3"] = { kind = "buff" }
    ns.TabBuffs.SetKey("buffGroup", "shift-1")
    assertEquals(bindings["shift-1"], { kind = "buffGroup" })
    assertEquals(ns.TabBuffs.KeyFor("buffGroup"), "shift-1")
    assertEquals(ns.TabBuffs.KeyFor("buff"), "alt-3")
    -- Elegir otro clic lo mueve: solo queda uno de cada tipo y los demás clics no se tocan.
    ns.TabBuffs.SetKey("buffGroup", "shift-2")
    assertNil(bindings["shift-1"])
    assertEquals(bindings["shift-2"], { kind = "buffGroup" })
    assertEquals(bindings["alt-3"], { kind = "buff" })
    ns.TabBuffs.SetKey("buffGroup", nil)
    assertNil(ns.TabBuffs.KeyFor("buffGroup"))
    assertEquals(changed, { "bindings", "bindings", "bindings" })
  end)
end)
