-- Filtro por clase de Buscar grupo (Arsilus_Groups/Frames/GroupFinder.lua): qué entradas llevan la clase, ocultarlas
-- o marcarlas en la ventana de Blizzard, los secretos de dentro de una mazmorra, la carga de la ventana y lo que la
-- vuelve a filtrar.
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")
local GroupFinderWorld = require("group_finder_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus_Groups/Core/Database.lua", "Arsilus_Groups/Frames/GroupFinder.lua",
  "Arsilus_Groups/UI/FinderBar.lua" }

-- Un druida con la ventana de Buscar grupo de Forever sin cargar y marcos falsos. La lista: 1 un grupo con un druida,
-- 2 uno sin, 3 un druida suelto, 4 tu propia entrada (con un druida, tú) y 5 un pícaro suelto. El módulo, encendido
-- (state.enabled), con su apartado listo y el perfil de serie con el filtro encendido; ya recibió READY.
local function LoadFinder(options)
  options = options or {}
  local environment = Stubs.NewEnvironment({ classToken = options.classToken })
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  local hooked = {}
  environment.hooksecurefunc = function(name, hook)
    hooked[#hooked + 1] = name
    local original = environment[name]
    environment[name] = function(...)
      original(...)
      hook(...)
    end
  end
  local world = GroupFinderWorld.Install(environment)
  world.hooked = hooked
  world.results = {
    [1] = { members = { "WARRIOR", "DRUID", "PRIEST" } },
    [2] = { members = { "WARRIOR", "MAGE" } },
    [3] = { members = { "DRUID" } },
    [4] = { members = { "DRUID", "ROGUE" }, hasSelf = true },
    [5] = { members = { "ROGUE" } },
  }
  world.order = { 1, 2, 3, 4, 5 }
  world.enabled = true
  local ns = Loader.LoadAddons(environment, FILES).groups
  local profile = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {})
  profile.finder.filter = true
  ns.Profiles = { active = profile, editing = profile }
  ns.SectionReady = function()
    return true
  end
  ns.IsEnabled = function()
    return world.enabled
  end
  ns.Events:Fire("READY")
  return ns, environment, world
end

local function Settings(ns)
  return ns.Profiles.active.finder
end

describe("GroupFinder.Classify", function()
  it("tells groups and players with the class from those without it, and never touches your own listing", function()
    local ns = LoadFinder()
    local kinds = {}
    for resultID = 1, 5 do
      kinds[resultID] = ns.GroupFinder.Classify(resultID, "DRUID")
    end
    assertEquals(kinds, { "has", "clear", "has", "self", "clear" })
    assertEquals(ns.GroupFinder.Classify(5, "ROGUE"), "has")
  end)

  it("leaves unknown what comes secret or empty, without comparing a secret, unless someone read has the class", function()
    local ns, _, world = LoadFinder()
    world.results[6] = { members = { "WARRIOR", "SECRET" } }
    world.results[7] = { members = { "SECRET", "DRUID" } }
    world.results[8] = { members = {}, secret = true }
    world.results[9] = { members = { "MAGE", false } }
    assertEquals(ns.GroupFinder.Classify(6, "DRUID"), "unknown")
    assertEquals(ns.GroupFinder.Classify(7, "DRUID"), "has")
    assertEquals(ns.GroupFinder.Classify(8, "DRUID"), "unknown")
    assertEquals(ns.GroupFinder.Classify(9, "DRUID"), "unknown")
    assertEquals(ns.GroupFinder.Classify(99, "DRUID"), "unknown")
  end)
end)

describe("GroupFinder in the group finder window", function()
  it("hooks the window when it loads, after the module started, and builds its bar under it", function()
    local ns, environment, world = LoadFinder()
    assertFalse(ns.GroupFinder.installed)
    world:Load()
    assertTrue(ns.GroupFinder.installed)
    assertEquals(world.hooked, { "LFGBrowseUtil_SortSearchResults", "LFGBrowseSearchEntry_Update" })
    assertTrue(ns.FinderBar.frame.parent == environment.LFGBrowseFrame)
    assertEquals(ns.FinderBar.frame.points[1].relativePoint, "BOTTOMLEFT")
    -- Otro ADDON_LOADED de la misma ventana no engancha dos veces.
    environment.__fireEvent("ADDON_LOADED", GroupFinderWorld.BLIZZARD_ADDON)
    assertEquals(#world.hooked, 2)
    assertEquals(ns.Diagnostics.errors, {})
  end)

  it("hooks a window that was already loaded when the module starts", function()
    local environment = Stubs.NewEnvironment()
    local state = environment.__state
    environment.CreateFrame = function(kind, name, parent, template)
      return FakeFrames.New(state, kind, name, parent, template)
    end
    environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
    environment.hooksecurefunc = function() end
    local world = GroupFinderWorld.Install(environment)
    world:Load()
    local ns = Loader.LoadAddons(environment, FILES).groups
    ns.Profiles = { active = ns.Database.DefaultProfile() }
    ns.SectionReady = function()
      return true
    end
    ns.IsEnabled = function()
      return true
    end
    assertFalse(ns.GroupFinder.installed)
    ns.Events:Fire("READY")
    assertTrue(ns.GroupFinder.installed)
  end)

  it("hides every group and player with your class, keeps your listing and counts the list", function()
    local ns, _, world = LoadFinder()
    world:Load()
    assertEquals(world:Shown(), { 2, 4, 5 })
    assertEquals(ns.GroupFinder.last, { entries = 5, matched = 2, hidden = 2, unknown = 0 })
    assertEquals(ns.FinderBar.count.text, "2 hidden")
    -- Otra búsqueda: la lista nueva del cliente pasa otra vez por el filtro.
    world.order = { 5, 3, 2 }
    world:Search()
    assertEquals(world:Shown(), { 5, 2 })
  end)

  it("filters the class chosen instead of yours", function()
    local ns, _, world = LoadFinder()
    Settings(ns).class = "ROGUE"
    world:Load()
    assertEquals(world:Shown(), { 1, 2, 3, 4 })
  end)

  it("marks instead of hiding: dimmed with the class icon, and the recycled rows go back to normal", function()
    local ns, _, world = LoadFinder()
    Settings(ns).mode = "MARK"
    world:Load()
    assertEquals(world:Shown(), { 1, 2, 3, 4, 5 })
    local rows = world.rows
    assertEquals({ rows[1].alpha, rows[2].alpha, rows[3].alpha, rows[4].alpha }, { 0.45, 1, 0.45, 1 })
    local mark = rows[1].arsilusGroupsMark
    assertTrue(mark:IsShown())
    assertEquals(mark.atlas, "groupfinder-icon-class-druid")
    assertTrue(mark.points[1].relativeTo == rows[1].DataDisplay)
    assertEquals(rows[2].arsilusGroupsMark, nil)
    assertEquals(ns.FinderBar.count.text, "2 marked")
    -- La fila 1 pasa a pintar un grupo sin druida.
    world.order = { 2, 5 }
    world:Search()
    assertEquals(rows[1].alpha, 1)
    assertFalse(rows[1].arsilusGroupsMark:IsShown())
  end)

  it("counts apart what it cannot read inside a dungeon and leaves it in the list", function()
    local ns, _, world = LoadFinder()
    world.results[6] = { members = { "SECRET", "WARRIOR" } }
    world.order = { 6, 1, 2 }
    world:Load()
    assertEquals(world:Shown(), { 6, 2 })
    assertEquals(ns.GroupFinder.last, { entries = 3, matched = 1, hidden = 1, unknown = 1 })
    assertEquals(ns.FinderBar.count.text, "1 hidden · 1 unreadable")
  end)

  it("touches nothing with the filter off, the module off or your class unknown", function()
    local ns, environment, world = LoadFinder()
    Settings(ns).filter = false
    world:Load()
    assertEquals(world:Shown(), { 1, 2, 3, 4, 5 })
    assertEquals(ns.GroupFinder.last, nil)
    assertEquals(ns.FinderBar.count.text, "")
    Settings(ns).filter = true
    world.enabled = false
    world:Search()
    assertEquals(world:Shown(), { 1, 2, 3, 4, 5 })
    assertFalse(ns.FinderBar.frame:IsShown())
    world.enabled = true
    environment.UnitClass = function()
      return "Druid", Stubs.MakeSecret()
    end
    world:Search()
    assertEquals(world:Shown(), { 1, 2, 3, 4, 5 })
  end)

  it("filters again at once when a setting, the profile or the switch changes with the window open", function()
    local ns, environment, world = LoadFinder()
    world:Load()
    assertEquals(world:Shown(), { 2, 4, 5 })
    Settings(ns).mode = "MARK"
    ns.Events:Fire("SETTINGS_CHANGED", "finder")
    assertEquals(world:Shown(), { 1, 2, 3, 4, 5 })
    assertEquals(world.rows[1].alpha, 0.45)
    world.enabled = false
    ns.GroupFinder:Refresh()
    assertEquals(world.rows[1].alpha, 1)
    world.enabled = true
    Settings(ns).mode = "HIDE"
    ns.Events:Fire("PROFILE_CHANGED")
    assertEquals(world:Shown(), { 2, 4, 5 })
    -- Con la ventana cerrada no se pide la lista: Blizzard la rehace al abrirla.
    local sorts = world.sorts
    environment.LFGParentFrame:Hide()
    ns.Events:Fire("SETTINGS_CHANGED", "finder")
    ns.Events:Fire("SETTINGS_CHANGED", "playerBars")
    assertEquals(world.sorts, sorts)
  end)

  it("notes in /ars diag a window without the functions it hooks, and hooks nothing", function()
    local ns, environment, world = LoadFinder()
    world.loaded = true
    environment.LFGBrowseFrame = FakeFrames.New(environment.__state, "Frame", "LFGBrowseFrame", environment.UIParent)
    environment.__fireEvent("ADDON_LOADED", GroupFinderWorld.BLIZZARD_ADDON)
    assertFalse(ns.GroupFinder.installed)
    assertEquals(world.hooked, {})
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "Groups:Install")
  end)

  it("offers your class first with its name, then the nine classes of vanilla", function()
    local ns = LoadFinder()
    local options = ns.GroupFinder.ClassOptions()
    assertEquals(options[1], { value = "PLAYER", label = "My class (Druid)" })
    assertEquals(#options, 10)
    assertEquals(options[10], { value = "DRUID", label = "Druid" })
  end)
end)
