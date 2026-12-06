local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua" }

local function Noop() end

local function LoadConfig()
  local environment = Stubs.NewEnvironment()
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid" }
  local ns = Loader.LoadAddons(environment, FILES).core
  ns.Profiles = {
    source = "class", characterKey = "Arsilus-Bah", classToken = "DRUID", active = {},
    ActiveSpecGroup = function()
      return 2
    end,
  }
  return ns, environment
end

-- Marcos de mentira para construir la ventana fuera del juego.
local function UseMockFrames(environment)
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  environment.UIParent = Stubs.NewMock()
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
    assertEquals(ns.Config.SIZE.content, { 780, 480 })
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

  it("adds the header buttons of the modules, before or after the window is built", function()
    local ns, environment = LoadConfig()
    UseMockFrames(environment)
    local clicked = {}
    ns.Config:AddHeaderButton("Move frames", 130, function()
      clicked[#clicked + 1] = "move"
    end, "primary")
    ns.Config:Build()
    ns.Config:AddHeaderButton("Other", 100, Noop)
    assertTrue(ns.Config.headerButtons[1].button ~= nil)
    assertTrue(ns.Config.headerButtons[2].button ~= nil)
    ns.Config.headerButtons[1].onClick()
    assertEquals(clicked, { "move" })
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
