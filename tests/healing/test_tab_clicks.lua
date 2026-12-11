local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus_Healing/Data/Spells.lua", "Arsilus_Healing/Frames/ClickCast.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua", "Arsilus_Healing/UI/TabClicks.lua",
}

local function LoadTabClicks()
  local environment = Stubs.NewEnvironment({
    spells = {
      [5185] = { name = "Toque de sanación", icon = 136041 },
      [2893] = { name = "Suprimir veneno" },
      [8946] = { name = "Curar envenenamiento" },
      [424242] = { name = "Nunca aprendido" },
    },
    spellbook = {
      { spellID = 5185, name = "Toque de sanación", subName = "Rango 1" },
      { spellID = 8946, name = "Curar envenenamiento", subName = "" },
    },
  })
  environment.StaticPopupDialogs = {}
  local ns = Loader.LoadAddons(environment, FILES).healing
  ns.Spells:Scan()
  return ns
end

describe("TabClicks.Describe", function()
  it("explains the defaults of empty left and right clicks", function()
    local ns = LoadTabClicks()
    assertEquals({ ns.TabClicks.Describe(nil, "1") }, { "Target (default)", nil, true })
    assertEquals({ ns.TabClicks.Describe(nil, "2") }, { "Menu (default)", nil, true })
    assertEquals({ ns.TabClicks.Describe(nil, "shift-3") }, { "-", nil, true })
  end)

  it("shows a learned spell with its icon as valid", function()
    local ns = LoadTabClicks()
    local text, icon, valid, badge = ns.TabClicks.Describe({ kind = "spell", spellID = 5185 }, "1")
    assertEquals(text, "Toque de sanación")
    assertEquals(icon, 136041)
    assertTrue(valid)
    -- Un solo rango aprendido: no hay rango que enseñar.
    assertNil(badge)
  end)

  it("marks spells and ranks that are not learned", function()
    local ns = LoadTabClicks()
    local _, _, valid = ns.TabClicks.Describe({ kind = "spell", spellID = 424242 }, "1")
    assertFalse(valid)
    local text, badge
    text, _, valid, badge = ns.TabClicks.Describe({ kind = "spell", spellID = 5185, rank = 4 }, "1")
    assertEquals(text, "Toque de sanación")
    assertEquals(badge, "R4")
    assertFalse(valid)
  end)

  it("accepts a binding whose fallback spell is learned", function()
    local ns = LoadTabClicks()
    local _, _, valid = ns.TabClicks.Describe({ kind = "spell", spellID = 2893, fallbackSpellID = 8946 }, "ctrl-1")
    assertTrue(valid)
  end)

  it("labels macros, targeting and the unit menu", function()
    local ns = LoadTabClicks()
    assertEquals((ns.TabClicks.Describe({ kind = "macro", text = "/cast X" }, "4")), "Macro")
    assertEquals((ns.TabClicks.Describe({ kind = "target" }, "4")), "Target")
    local text, icon = ns.TabClicks.Describe({ kind = "menu" }, "4")
    assertEquals(text, "Unit menu")
    assertNil(icon)
  end)
end)

-- Toque de sanación con los niveles de vanilla a los que se aprende cada rango (1, 8, 14 y 20).
local LEVELED_SPELLS = {
  [5185] = { name = "Toque de sanación", level = 1 },
  [5186] = { name = "Toque de sanación", level = 8 },
  [5187] = { name = "Toque de sanación", level = 14 },
  [5188] = { name = "Toque de sanación", level = 20 },
  [17116] = { name = "Rapidez de la naturaleza", level = 30 },
}

local LEVELED_BOOK = {
  { spellID = 5185, name = "Toque de sanación", subName = "Rango 1" },
  { spellID = 5186, name = "Toque de sanación", subName = "Rango 2" },
  { spellID = 5187, name = "Toque de sanación", subName = "Rango 3" },
  { spellID = 5188, name = "Toque de sanación", subName = "Rango 4" },
  { spellID = 17116, name = "Rapidez de la naturaleza", subName = "" },
}

-- Menú contextual falso de Blizzard (MenuUtil): cada entrada guarda su texto, su acción y sus hijas.
local function FakeMenuEntry(label, onClick)
  local entry = { label = label, onClick = onClick, children = {} }
  function entry:CreateButton(childLabel, childClick)
    local child = FakeMenuEntry(childLabel, childClick)
    self.children[#self.children + 1] = child
    return child
  end
  function entry:CreateTitle(title)
    self.title = title
  end
  function entry:SetScrollMode() end
  function entry:Find(childLabel)
    for _, child in ipairs(self.children) do
      if child.label == childLabel then
        return child
      end
    end
    error("no menu entry " .. childLabel)
  end
  function entry:Labels()
    local labels = {}
    for position, child in ipairs(self.children) do
      labels[position] = child.label
    end
    return labels
  end
  return entry
end

local function LoadLeveledTab()
  local environment = Stubs.NewEnvironment({ spells = LEVELED_SPELLS, spellbook = LEVELED_BOOK })
  environment.StaticPopupDialogs = {}
  environment.MenuUtil = {
    CreateContextMenu = function(owner, generator)
      environment.__menu = FakeMenuEntry("root")
      generator(owner, environment.__menu)
    end,
  }
  local ns = Loader.LoadAddons(environment, FILES).healing
  ns.Spells:Scan()
  ns.Profiles = { editing = { bindings = {} } }
  ns.Config.Changed = function() end
  return ns, environment
end

describe("TabClicks ranks", function()
  it("shows which rank each spell click casts in a short badge", function()
    local ns = LoadLeveledTab()
    local function Badge(binding)
      return (select(4, ns.TabClicks.Describe(binding, "1")))
    end
    assertEquals(Badge({ kind = "spell", spellID = 5188 }), "max")
    assertEquals(Badge({ kind = "spell", spellID = 5187, rank = 3 }), "R3")
    assertEquals(Badge({ kind = "spell", spellID = 5188, byLevel = true }), "auto")
    -- Rapidez de la naturaleza no tiene rangos.
    assertNil(Badge({ kind = "spell", spellID = 17116 }))
    assertNil(Badge({ kind = "target" }))
    -- Los menús de Buffs y Debuffs nombran el clic con su rango.
    assertEquals(ns.TabClicks.Label({ kind = "spell", spellID = 5187, rank = 3 }, "1"), "Toque de sanación (R3)")
    assertEquals(ns.TabClicks.Label({ kind = "target" }, "1"), "Target")
  end)

  it("lists in the tooltip every learned rank with its level and the one the click casts", function()
    local ns = LoadLeveledTab()
    local lines = ns.TabClicks.TooltipLines({ kind = "spell", spellID = 5186, rank = 2 })
    assertEquals(lines[1], { text = "Always casts Rango 2" })
    assertEquals(lines[2], { text = "Rango 4 · level 20", rank = true, current = false })
    assertEquals(lines[4], { text = "Rango 2 · level 8", rank = true, current = true })
    assertEquals(#lines, 6)
    lines = ns.TabClicks.TooltipLines({ kind = "spell", spellID = 5185 })
    assertEquals(lines[1].text, "Highest rank: now Rango 4")
    assertTrue(lines[2].current)
    lines = ns.TabClicks.TooltipLines({ kind = "spell", spellID = 5185, byLevel = true })
    assertEquals(lines[1].text, "Rank by the target's level")
    assertFalse(lines[2].current)
    assertTrue(lines[6].note)
    assertEquals(ns.TabClicks.TooltipLines({ kind = "spell", spellID = 17116 }), {})
    assertEquals(ns.TabClicks.TooltipLines({ kind = "macro", text = "/cast X" }), {})
  end)

  it("offers in each spell's submenu the highest rank, the rank by the target's level and every rank with its level", function()
    local ns, environment = LoadLeveledTab()
    local cell = { key = "shift-1", title = "Shift + Left" }
    ns.TabClicks:OpenMenu(cell)
    local spell = environment.__menu:Find("Spell"):Find("Toque de sanación")
    assertEquals(spell:Labels(), {
      "Highest rank", "By the target's level", "Rango 4 (level 20)", "Rango 3 (level 14)", "Rango 2 (level 8)",
      "Rango 1 (level 1)",
    })
    spell:Find("By the target's level").onClick()
    assertEquals(ns.Profiles.editing.bindings["shift-1"], { kind = "spell", spellID = 5188, byLevel = true })
    spell:Find("Rango 2 (level 8)").onClick()
    assertEquals(ns.Profiles.editing.bindings["shift-1"], { kind = "spell", spellID = 5186, rank = 2 })
  end)

  it("keeps the rank dragged from the spellbook when it is not the highest", function()
    local ns, environment = LoadLeveledTab()
    local cursor
    environment.GetCursorInfo = function()
      return "spell", 3, "spell", cursor
    end
    environment.ClearCursor = function() end
    local cell = { key = "2" }
    cursor = 5186
    ns.TabClicks:ReceiveDrag(cell)
    assertEquals(ns.Profiles.editing.bindings["2"], { kind = "spell", spellID = 5186, rank = 2 })
    -- El más alto (o el libro sin "todos los rangos") sigue al más alto que se aprenda.
    cursor = 5188
    ns.TabClicks:ReceiveDrag(cell)
    assertEquals(ns.Profiles.editing.bindings["2"], { kind = "spell", spellID = 5188 })
    cursor = 17116
    ns.TabClicks:ReceiveDrag(cell)
    assertEquals(ns.Profiles.editing.bindings["2"], { kind = "spell", spellID = 17116 })
  end)
end)
