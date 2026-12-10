local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local SPELLS = {
  [774] = { name = "Rejuvenecimiento" },
  [1058] = { name = "Rejuvenecimiento" },
  [1430] = { name = "Rejuvenecimiento" },
  [5185] = { name = "Toque de sanación" },
  [8936] = { name = "Recrecimiento" },
}

local SPELLBOOK = {
  { spellID = 774, name = "Rejuvenecimiento", subName = "Rango 1" },
  { spellID = 1058, name = "Rejuvenecimiento", subName = "Rango 2" },
  { spellID = 5185, name = "Toque de sanación", subName = "Rango 1" },
  { spellID = 768, name = "Forma felina", subName = "" },
  { spellID = 99999, name = "Pasiva", subName = "", isPassive = true },
  { spellID = 88888, name = "Futuro", subName = "Rango 1", itemType = 2 },
}

local function LoadSpells()
  local environment = Stubs.NewEnvironment({ spells = SPELLS, spellbook = SPELLBOOK })
  local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Data/Spells.lua" }).healing
  ns.Spells:Scan()
  return ns, environment
end

describe("Spells", function()
  it("parses the rank number from the spellbook subtext", function()
    local ns = LoadSpells()
    assertEquals(ns.Spells.ParseRank("Rango 3"), 3)
    assertEquals(ns.Spells.ParseRank("Rank 10"), 10)
    assertNil(ns.Spells.ParseRank(""))
    assertNil(ns.Spells.ParseRank(nil))
  end)

  it("groups learned ranks by name and skips passive and future spells", function()
    local ns = LoadSpells()
    local entry = ns.Spells.byName["Rejuvenecimiento"]
    assertEquals(entry.maxRank, 2)
    assertEquals(entry.spellIDs, { [774] = true, [1058] = true })
    assertEquals(entry.ranks[2], { spellID = 1058, subName = "Rango 2" })
    assertEquals(ns.Spells.byName["Forma felina"].maxRank, 0)
    assertNil(ns.Spells.byName["Pasiva"])
    assertNil(ns.Spells.byName["Futuro"])
  end)

  it("knows a spell by name, whatever rank ID is asked", function()
    local ns = LoadSpells()
    assertTrue(ns.Spells:IsKnown(774))
    assertTrue(ns.Spells:IsKnown(1430))
    assertFalse(ns.Spells:IsKnown(8936))
    assertFalse(ns.Spells:IsKnown(424242))
  end)

  it("builds the cast text for the highest or a fixed rank", function()
    local ns = LoadSpells()
    assertEquals(ns.Spells:CastString(774), "Rejuvenecimiento")
    assertEquals(ns.Spells:CastString(774, 2), "Rejuvenecimiento(Rango 2)")
    local text, reason = ns.Spells:CastString(774, 3)
    assertNil(text)
    assertEquals(reason, "rank not learned")
    text, reason = ns.Spells:CastString(424242)
    assertNil(text)
    assertEquals(reason, "unknown spell")
  end)

  it("expands a set of spell IDs with every learned rank of the same spell", function()
    local ns = LoadSpells()
    assertEquals(ns.Spells:ExpandRanks({ [1430] = true, [8936] = true }), { [1430] = true, [774] = true, [1058] = true, [8936] = true })
  end)

  it("lists known spells sorted by name", function()
    local ns = LoadSpells()
    local names = {}
    for _, entry in ipairs(ns.Spells:KnownList()) do
      names[#names + 1] = entry.name
    end
    assertEquals(names, { "Forma felina", "Rejuvenecimiento", "Toque de sanación" })
  end)

  it("tells whether a rescan found a different spellbook", function()
    -- Un libro propio: esta prueba lo cambia.
    local book = {}
    for position, entry in ipairs(SPELLBOOK) do
      book[position] = entry
    end
    local environment = Stubs.NewEnvironment({ spells = SPELLS, spellbook = book })
    local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Data/Spells.lua" }).healing
    assertTrue(ns.Spells:Scan())
    assertFalse(ns.Spells:Scan())
    book[#book + 1] = { spellID = 1430, name = "Rejuvenecimiento", subName = "Rango 3" }
    assertTrue(ns.Spells:Scan())
    assertEquals(ns.Spells.byName["Rejuvenecimiento"].maxRank, 3)
    assertFalse(ns.Spells:Scan())
    book[#book] = nil
    assertTrue(ns.Spells:Scan())
  end)

  it("records an error when the spellbook API is missing", function()
    local environment = Stubs.NewEnvironment()
    environment.C_SpellBook = nil
    local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Data/Spells.lua" }).healing
    ns.Spells:Scan()
    assertEquals(ns.Diagnostics.errors[1].context, "Spells:Scan")
  end)
  it("prefers the highest learned rank ID", function()
    local ns = LoadSpells()
    assertEquals(ns.Spells.PreferredSpellID(ns.Spells.byName["Rejuvenecimiento"]), 1058)
    assertEquals(ns.Spells.PreferredSpellID(ns.Spells.byName["Forma felina"]), 768)
  end)
end)

-- Toque de sanación con los niveles de vanilla a los que se aprende cada rango (1, 8, 14 y 20).
local LEVELED_SPELLS = {
  [5185] = { name = "Toque de sanación", level = 1 },
  [5186] = { name = "Toque de sanación", level = 8 },
  [5187] = { name = "Toque de sanación", level = 14 },
  [5188] = { name = "Toque de sanación", level = 20 },
  [768] = { name = "Forma felina", level = 20 },
}

local LEVELED_BOOK = {
  { spellID = 5185, name = "Toque de sanación", subName = "Rango 1" },
  { spellID = 5186, name = "Toque de sanación", subName = "Rango 2" },
  { spellID = 5187, name = "Toque de sanación", subName = "Rango 3" },
  { spellID = 5188, name = "Toque de sanación", subName = "Rango 4" },
  { spellID = 768, name = "Forma felina", subName = "" },
}

local function LoadLeveledSpells(spells)
  local environment = Stubs.NewEnvironment({ spells = spells or LEVELED_SPELLS, spellbook = LEVELED_BOOK })
  local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus_Healing/Data/Spells.lua" }).healing
  ns.Spells:Scan()
  return ns
end

describe("Spells ranks by level", function()
  it("reads the level each rank is learned at", function()
    local ns = LoadLeveledSpells()
    local entry = ns.Spells.byName["Toque de sanación"]
    assertEquals(entry.ranks[1], { spellID = 5185, subName = "Rango 1", level = 1 })
    assertEquals(entry.ranks[3].level, 14)
  end)

  it("finds the rank of a spell ID and its spell", function()
    local ns = LoadLeveledSpells()
    local rank, entry = ns.Spells:RankOf(5187)
    assertEquals(rank, 3)
    assertEquals(entry.name, "Toque de sanación")
    assertNil(ns.Spells:RankOf(768))
    assertNil(ns.Spells:RankOf(424242))
  end)

  it("picks the highest rank a caster of the target's level would have", function()
    local ns = LoadLeveledSpells()
    assertEquals(ns.Spells:RankForLevel(5188, 13), 2)
    assertEquals(ns.Spells:RankForLevel(5185, 14), 3)
    -- Por debajo del nivel del rango 1, el más bajo.
    assertEquals(ns.Spells:RankForLevel(5185, 0.5), 1)
    -- El rango más alto se lanza por el nombre: nil, como sin rango fijo.
    assertNil(ns.Spells:RankForLevel(5185, 20))
    assertNil(ns.Spells:RankForLevel(5185, 60))
    -- Sin nivel del objetivo, o un hechizo sin rangos: el más alto.
    assertNil(ns.Spells:RankForLevel(5185, nil))
    assertNil(ns.Spells:RankForLevel(768, 5))
  end)

  it("casts the highest rank when the client does not say the level of some rank", function()
    local spells = {}
    for spellID, spell in pairs(LEVELED_SPELLS) do
      spells[spellID] = { name = spell.name, level = spell.level }
    end
    spells[5187].level = nil
    local ns = LoadLeveledSpells(spells)
    assertNil(ns.Spells.byName["Toque de sanación"].ranks[3].level)
    assertNil(ns.Spells:RankForLevel(5185, 10))
  end)
end)
