local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/UI/Theme.lua", "Arsilus/UI/Themes/Flat.lua", "Arsilus/UI/Themes/Vanilla.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua" }

local function Noop() end

local function LoadConfig()
  local environment = Stubs.NewEnvironment()
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid" }
  local ns = Loader.LoadAddons(environment, FILES).core
  ns.Profiles = {
    source = "class", characterKey = "Arsilus-Bah", classToken = "DRUID", active = {}, specNames = {},
    ActiveSpecGroup = function()
      return 2
    end,
  }
  -- Lo que la ventana pregunta del perfil editado: aquí siempre el activo, salvo que la prueba ponga edited.
  function ns.Profiles:IsEditingActive()
    return self.edited == nil
  end
  function ns.Profiles:Editing()
    return self.edited or self.active
  end
  ns.Profiles.SpecName = function(characterKey, specIndex)
    return ns.Profiles.specNames[characterKey .. ":" .. specIndex]
  end
  ns.Profiles.EntryOf = function(profile)
    return ns.Profiles.entries and ns.Profiles.entries[profile]
  end
  return ns, environment
end

-- Marcos de mentira para construir la ventana fuera del juego.
local function UseMockFrames(environment)
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  environment.UIParent = Stubs.NewMock()
end

-- Marcos falsos que recuerdan puntos, texto, tamaño y visibilidad (tests/lib/fake_frames.lua).
local function UseFakeFrames(environment)
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
end

-- Un único punto: point de relativeTo, con su relativePoint y su desplazamiento.
local function AssertOnlyPoint(object, point, relativeTo, relativePoint, x, y, message)
  assertEquals(#object.points, 1, message)
  local only = object.points[1]
  assertTrue(only.relativeTo == relativeTo, message)
  assertEquals({ only.point, only.relativePoint, only.x, only.y }, { point, relativePoint, x, y }, message)
end

-- Cada título de grupo (con su nombre, visible) y cada botón de pestaña en su fila de la barra lateral: arriba a la
-- izquierda, a 14 y 8 px del borde y a la altura que dan SidebarOffsets(SidebarRows()).
local function AssertSidebarLayout(config)
  local rows = config:SidebarRows()
  local offsets = config.SidebarOffsets(rows)
  for position, row in ipairs(rows) do
    if row.kind == "group" then
      local title = config.groupLabels[row.key]
      assertEquals(title.text, row.label, "title of " .. row.key)
      assertTrue(title.shown, "title of " .. row.key .. " shown")
      AssertOnlyPoint(title, "TOPLEFT", config.sidebar, "TOPLEFT", 14, offsets[position] - 4, "title of " .. row.key)
    else
      AssertOnlyPoint(config.tabs[row.key].button, "TOPLEFT", config.sidebar, "TOPLEFT", 8, offsets[position], "tab " .. row.key)
    end
  end
end

-- Cuántos marcos con ese nombre se han creado.
local function CountFrames(environment, name)
  local count = 0
  for _, frame in ipairs(environment.__state.frames) do
    if frame.name == name then
      count = count + 1
    end
  end
  return count
end

describe("Config", function()
  it("describes the active profile source", function()
    local ns = LoadConfig()
    assertEquals(ns.Config.DescribeSource(), "Druid · class profile")
    ns.Profiles.source = "character"
    assertEquals(ns.Config.DescribeSource(), "Arsilus-Bah · own profile")
    ns.Profiles.source = "spec"
    assertEquals(ns.Config.DescribeSource(), "Arsilus-Bah · specialization 2")
  end)

  it("names a spec by its talent branch when it is known", function()
    local ns = LoadConfig()
    ns.Profiles.source = "spec"
    ns.Profiles.specNames["Arsilus-Bah:2"] = "Feral"
    assertEquals(ns.Config.DescribeSource(), "Arsilus-Bah · specialization 2 · Feral")
    assertEquals(ns.Config.DescribeCopySource({ kind = "spec", characterKey = "Arsilus-Bah", specIndex = 2 }),
      "Arsilus-Bah · specialization 2 · Feral")
  end)

  it("announces changes only while editing the profile in use, except styles, and always refreshes", function()
    local ns = LoadConfig()
    local announced, refreshed = {}, 0
    ns.Events:Register("SETTINGS_CHANGED", function(section, part)
      announced[#announced + 1] = section .. ":" .. tostring(part)
    end)
    ns.Config.Refresh = function()
      refreshed = refreshed + 1
    end
    ns.Config:Changed("plates")
    ns.Profiles.edited = {}
    ns.Config:Changed("plates")
    ns.Config:Changed("style", "bar")
    assertEquals(announced, { "plates:nil", "style:bar" })
    assertEquals(refreshed, 3)
  end)

  it("describes copy sources", function()
    local ns = LoadConfig()
    assertEquals(ns.Config.DescribeCopySource({ kind = "class", classToken = "PRIEST" }), "PRIEST · class profile")
    assertEquals(ns.Config.DescribeCopySource({ kind = "character", characterKey = "Otro-Bah" }), "Otro-Bah · own profile")
    assertEquals(ns.Config.DescribeCopySource({ kind = "spec", characterKey = "Otro-Bah", specIndex = 1 }), "Otro-Bah · specialization 1")
  end)

  it("groups the tabs by module in the group order, with General last", function()
    local ns = LoadConfig()
    ns.Config:RegisterGroup("tank", "Tank", 20)
    ns.Config:RegisterGroup("healing", "Healing", 10)
    ns.Config:RegisterTab("plates", "Aggro", Noop, nil, "tank icon", "tank")
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:RegisterTab("clicks", "Clicks", Noop, nil, "clicks icon", "healing")
    ns.Config:RegisterTab("frames", "Frames", Noop, nil, "frames icon", "healing")
    assertEquals(ns.Config:SidebarRows(), {
      { kind = "group", key = "healing", label = "Healing" }, { kind = "tab", key = "clicks" }, { kind = "tab", key = "frames" },
      { kind = "group", key = "tank", label = "Tank" }, { kind = "tab", key = "plates" },
      { kind = "group", key = "core", label = "General" }, { kind = "tab", key = "profiles" },
    })
    assertEquals(ns.Config.tabs.profiles.icon, "Interface\\AddOns\\Arsilus\\Media\\Icons\\profiles")
    assertEquals(ns.Config.tabs.plates.icon, "tank icon")
  end)

  it("leaves out groups without tabs and puts a tab of an unknown group at the end", function()
    local ns = LoadConfig()
    ns.Config:RegisterGroup("bags", "Bags", 30)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:RegisterTab("mystery", "Mystery", Noop, nil, nil, "elsewhere")
    assertEquals(ns.Config:SidebarRows(), {
      { kind = "group", key = "core", label = "General" }, { kind = "tab", key = "profiles" },
      { kind = "group", key = "elsewhere", label = "elsewhere" }, { kind = "tab", key = "mystery" },
    })
  end)

  it("refuses a group registered twice", function()
    local ns = LoadConfig()
    assertFalse(pcall(ns.Config.RegisterGroup, ns.Config, "core", "Again", 1))
  end)

  it("refuses a tab registered twice and keeps the first one", function()
    local ns = LoadConfig()
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    assertFalse(pcall(ns.Config.RegisterTab, ns.Config, "profiles", "Again", Noop, nil, nil, "elsewhere"))
    assertEquals(ns.Config.tabOrder, { "profiles" })
    assertEquals(ns.Config.tabs.profiles.label, "Profiles")
  end)

  it("places group titles and tabs one under the other from the top of the sidebar", function()
    local ns = LoadConfig()
    local rows = {
      { kind = "group" }, { kind = "tab" }, { kind = "tab" }, { kind = "group" }, { kind = "tab" },
    }
    assertEquals(ns.Config.SidebarOffsets(rows), { -70, -90, -126, -162, -182 })
  end)

  it("builds the themed window with the first tab of the first group selected", function()
    local ns, environment = LoadConfig()
    UseMockFrames(environment)
    local built = {}
    ns.Config:RegisterGroup("healing", "Healing", 10)
    ns.Config:RegisterTab("profiles", "Profiles", function()
      built[#built + 1] = "profiles"
    end)
    ns.Config:RegisterTab("clicks", "Clicks", function()
      built[#built + 1] = "clicks"
    end, nil, nil, "healing")
    ns.Config:Build()
    assertEquals(built, { "profiles", "clicks" })
    assertEquals(environment.UISpecialFrames, { "ArsilusConfigFrame" })
    assertTrue(ns.Config.tabs.clicks.button.selected)
    assertEquals(ns.Config.tabs.profiles.button.selected, false)
    ns.Config:SelectTab("profiles")
    assertTrue(ns.Config.tabs.profiles.button.selected)
    assertEquals(ns.Config.SIZE.content, { 780, 506 })
  end)

  it("builds a tab registered after the window already exists", function()
    local ns, environment = LoadConfig()
    UseMockFrames(environment)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:Build()
    local builtPanel
    ns.Config:RegisterGroup("bags", "Bags", 30)
    ns.Config:RegisterTab("bags", "Bags", function(panel)
      builtPanel = panel
    end, nil, "Interface\\AddOns\\Arsilus_Bags\\Media\\Bags", "bags")
    assertTrue(builtPanel ~= nil, "the late tab is built at once")
    ns.Config:SelectTab("bags")
    assertTrue(ns.Config.tabs.bags.button.selected)
    assertEquals(ns.Config.tabs.profiles.button.selected, false)
  end)

  it("places every group title and tab button in its row of the sidebar when the window is built", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    ns.Config:RegisterGroup("healing", "Healing", 10)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:RegisterTab("clicks", "Clicks", Noop, nil, nil, "healing")
    ns.Config:RegisterTab("frames", "Frames", Noop, nil, nil, "healing")
    ns.Config:Build()
    AssertSidebarLayout(ns.Config)
  end)

  it("shrinks the tabs so that seven groups and fifteen tabs end above the version line", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    local groups = { healing = 7, tank = 1, bags = 1, power = 1, groups = 1, gearscore = 1 }
    for order, key in ipairs({ "healing", "tank", "bags", "power", "groups", "gearscore" }) do
      ns.Config:RegisterGroup(key, key, order * 10)
      for number = 1, groups[key] do
        ns.Config:RegisterTab(key .. number, key .. number, Noop, nil, nil, key)
      end
    end
    for _, key in ipairs({ "modules", "profiles", "theme" }) do
      ns.Config:RegisterTab(key, key, Noop)
    end
    ns.Config:Build()
    AssertSidebarLayout(ns.Config)
    local rows = ns.Config:SidebarRows()
    assertEquals(#rows, 22)
    local offsets, tabHeight, overflow = ns.Config.SidebarOffsets(rows)
    assertEquals({ tabHeight, overflow }, { 23, 0 })
    -- La versión ocupa los 30 px de abajo de la barra, que empieza 3 px bajo el borde y acaba 1 px sobre él.
    assertTrue(offsets[#rows] - tabHeight >= -(ns.Config.SIZE.height - 4 - 30), "last tab above the version")
    for _, key in ipairs(ns.Config.tabOrder) do
      assertEquals(ns.Config.tabs[key].button.height, 23, "height of " .. key)
    end
    assertEquals(ns.Config.frame.height, ns.Config.SIZE.height)
  end)

  it("keeps the tabs readable and makes the window taller when not even shrunk tabs fit", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    for number = 1, 30 do
      ns.Config:RegisterTab("tab" .. number, "Tab " .. number, Noop)
    end
    ns.Config:Build()
    AssertSidebarLayout(ns.Config)
    local _, tabHeight, overflow = ns.Config.SidebarOffsets(ns.Config:SidebarRows())
    assertEquals(tabHeight, 22)
    -- Un título (20) y 30 pestañas de 22 + 4 = 800 px, en 660 - 4 - 70 - 30 = 556.
    assertEquals(overflow, 244)
    assertEquals(ns.Config.tabs.tab30.button.height, 22)
    assertEquals(ns.Config.frame.height, ns.Config.SIZE.height + 244)
  end)

  it("starts the header lines under the gold header of the vanilla style, as Blizzard does under its dialog header", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:Build()
    assertTrue(ns.Theme:Set("vanilla"))
    -- La cabecera dorada (UI-DialogBox-Header, 64 px desde 12 px por encima del borde): ColorPickerFrame de Classic
    -- empieza su contenido a 32 px del borde de arriba; aquí la línea del perfil, con lo demás de la cabecera debajo.
    local header = ns.Config.frame.arsilusSkins.vanilla.header
    AssertOnlyPoint(header, "TOP", ns.Config.frame, "TOP", 0, 12, "gold header")
    local sourcePoints = ns.Config.sourceText.points
    assertEquals({ sourcePoints[1].point, sourcePoints[1].relativePoint, sourcePoints[1].y }, { "TOPLEFT", "TOPLEFT", -32 })
    -- La línea de debajo (perfil editado o pendientes) acaba a 61 px y su botón, de 18 px, a 65: la raya va a 70.
    for _, point in ipairs(ns.Config.divider.points) do
      assertEquals(point.y, -70, "divider " .. point.point)
    end
    assertEquals(ns.Config.SIZE.height, 660)
  end)

  it("lays the whole sidebar out again when a group or a tab arrives after the window is built", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:RegisterTab("plates", "Aggro", Noop, nil, nil, "tank")
    ns.Config:Build()
    AssertSidebarLayout(ns.Config)
    assertEquals(ns.Config.groupLabels.tank.text, "tank")
    -- El grupo llega tarde: su título deja de ser la clave y pasa delante de General.
    ns.Config:RegisterGroup("tank", "Tank", 20)
    AssertSidebarLayout(ns.Config)
    assertEquals(ns.Config.groupLabels.tank.text, "Tank")
    ns.Config:RegisterGroup("bags", "Bags", 30)
    ns.Config:RegisterTab("bags", "Bags", Noop, nil, nil, "bags")
    AssertSidebarLayout(ns.Config)
    assertEquals(ns.Config:SidebarRows()[5], { kind = "group", key = "core", label = "General" })
  end)

  it("adds the header buttons of the modules, before or after the window is built", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    local clicked = {}
    ns.Config:AddHeaderButton("Move frames", 130, function()
      clicked[#clicked + 1] = "move"
    end, "primary")
    ns.Config:Build()
    ns.Config:AddHeaderButton("Other", 100, Noop)
    local first, second = ns.Config.headerButtons[1].button, ns.Config.headerButtons[2].button
    assertEquals(first.variant, "primary")
    assertEquals(second.variant, "normal")
    AssertOnlyPoint(first, "TOPRIGHT", ns.Config.frame, "TOPRIGHT", -44, -26, "first header button")
    AssertOnlyPoint(second, "RIGHT", first, "LEFT", -8, 0, "second header button")
    -- La línea del perfil activo acaba antes del último botón añadido.
    local sourcePoints = ns.Config.sourceText.points
    local last = sourcePoints[#sourcePoints]
    assertTrue(last.relativeTo == second)
    assertEquals({ last.point, last.relativePoint, last.x, last.y }, { "RIGHT", "LEFT", -12, 0 })
    ns.Config.headerButtons[1].onClick()
    assertEquals(clicked, { "move" })
  end)

  it("shows the notes of the modules in the header when the window refreshes", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:Build()
    ns.Config.frame:Show()
    assertEquals(ns.Config.sourceText.text, "Active profile: Druid · class profile")
    ns.Config:AddHeaderNote(function()
      return "style: Healsilus"
    end)
    ns.Config:Refresh()
    assertEquals(ns.Config.sourceText.text, "Active profile: Druid · class profile · style: Healsilus")
  end)

  it("builds the window once even if the tab of a module fails to build, and never refreshes that tab", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    local built, refreshed = {}, {}
    local function Tab(key, failing)
      ns.Config:RegisterTab(key, key, function()
        if failing then
          error("broken tab")
        end
        built[#built + 1] = key
      end, function()
        refreshed[#refreshed + 1] = key
      end)
    end
    Tab("profiles")
    Tab("broken", true)
    Tab("modules")
    ns.Config:Toggle()
    assertTrue(ns.Config.built)
    assertEquals(built, { "profiles", "modules" })
    assertEquals(ns.Diagnostics.errors[1].context, "Config:tab:broken")
    ns.Config:SelectTab("broken")
    ns.Config:SelectTab("modules")
    assertEquals(refreshed, { "profiles", "modules" })
    ns.Config:Toggle()
    ns.Config:Toggle()
    assertEquals(CountFrames(environment, "ArsilusConfigFrame"), 1)
    assertEquals(environment.UISpecialFrames, { "ArsilusConfigFrame" })
  end)

  it("adds the notes of the modules to the active profile line and skips a failing one", function()
    local ns = LoadConfig()
    ns.Config:AddHeaderNote(function()
      return "style: Healsilus"
    end)
    ns.Config:AddHeaderNote(function()
      return nil
    end)
    ns.Config:AddHeaderNote(function()
      error("broken note")
    end)
    assertEquals(ns.Config.HeaderText(), "Active profile: Druid · class profile · style: Healsilus")
    assertEquals(ns.Diagnostics.errors[1].context, "Config:note")
  end)

  it("refreshes without an active profile only the tabs that do not need one", function()
    local ns, environment = LoadConfig()
    UseFakeFrames(environment)
    local refreshed = {}
    local function Refresh(key)
      return function()
        refreshed[#refreshed + 1] = key
      end
    end
    ns.Config:RegisterTab("modules", "Modules", Noop, Refresh("modules"), nil, nil, { needsProfile = false })
    ns.Config:RegisterTab("profiles", "Profiles", Noop, Refresh("profiles"))
    ns.Config:RegisterTab("bags", "Bags", Noop, Refresh("bags"), nil, "bags", { needsProfile = false })
    ns.Config:Build()
    ns.Config.frame:Show()
    ns.Profiles.active = nil
    refreshed = {}
    for _, key in ipairs({ "modules", "profiles", "bags" }) do
      ns.Config:SelectTab(key)
    end
    assertEquals(refreshed, { "modules", "bags" })
    -- Con perfil, todas.
    ns.Profiles.active = {}
    refreshed = {}
    for _, key in ipairs({ "modules", "profiles", "bags" }) do
      ns.Config:SelectTab(key)
    end
    assertEquals(refreshed, { "modules", "profiles", "bags" })
  end)

  it("refreshes when a module is switched on or off", function()
    local ns = LoadConfig()
    local refreshed = 0
    ns.Config.Refresh = function()
      refreshed = refreshed + 1
    end
    ns.Events:Fire("MODULE_TOGGLED", "tank", false)
    assertEquals(refreshed, 1)
  end)

  it("registers a confirmation dialog that runs the accepted action", function()
    local _, environment = LoadConfig()
    local ran = false
    environment.StaticPopupDialogs.ARSILUS_CONFIRM.OnAccept(nil, function()
      ran = true
    end)
    assertTrue(ran)
  end)
end)
