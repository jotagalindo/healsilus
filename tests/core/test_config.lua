local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = {
  "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua",
  "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua",
}

local function LoadConfig()
  local environment = Stubs.NewEnvironment()
  environment.StaticPopupDialogs = {}
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid" }
  local ns = Loader.Load(environment, FILES)
  ns.Profiles = {
    source = "class", characterKey = "Arsilus-Bah", classToken = "DRUID", active = ns.Database.DefaultProfile(),
    ActiveSpecGroup = function()
      return 2
    end,
  }
  return ns, environment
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

  it("keeps tabs in registration order", function()
    local ns = LoadConfig()
    ns.Config:RegisterTab("clicks", "Clicks", function() end)
    ns.Config:RegisterTab("frames", "Frames", function() end)
    assertEquals(ns.Config.tabOrder, { "clicks", "frames" })
  end)

  it("writes section settings into the active profile and announces the section", function()
    local ns = LoadConfig()
    local announced = {}
    ns.Events:Register("SETTINGS_CHANGED", function(section)
      announced[#announced + 1] = section
    end)
    ns.Widgets.SectionSetter("frames", "width")(90)
    assertEquals(ns.Profiles.active.frames.width, 90)
    assertEquals(ns.Widgets.SectionGetter("frames", "width")(), 90)
    assertEquals(announced, { "frames" })
  end)

  it("builds the themed window with one sidebar tab per registered tab", function()
    local ns, environment = LoadConfig()
    environment.CreateFrame = function()
      return Stubs.NewMock()
    end
    environment.UIParent = Stubs.NewMock()
    environment.UISpecialFrames = {}
    local enabled = true
    ns.Headers = {
      IsEnabled = function()
        return enabled
      end,
    }
    local built = {}
    ns.Config:RegisterTab("clicks", "Clicks", function()
      built[#built + 1] = "clicks"
    end)
    ns.Config:RegisterTab("frames", "Frames", function()
      built[#built + 1] = "frames"
    end)
    ns.Config:Build()
    assertEquals(built, { "clicks", "frames" })
    assertEquals(environment.UISpecialFrames, { "HealsilusConfigFrame" })
    assertTrue(ns.Config.tabs.clicks.button.selected)
    assertEquals(ns.Config.tabs.frames.button.selected, false)

    ns.Config:SelectTab("frames")
    assertEquals(ns.Config.tabs.clicks.button.selected, false)
    assertTrue(ns.Config.tabs.frames.button.selected)
    -- El interruptor va en rojo mientras Healsilus está activo y en verde cuando está apagado.
    assertEquals(ns.Config.toggleButton.variant, "danger")
    enabled = false
    ns.Config:Refresh()
    assertEquals(ns.Config.toggleButton.variant, "primary")
    -- Área de las pestañas: cabe la columna de la barra en Aspecto (unos 455 px de alto).
    assertEquals(ns.Config.SIZE.content, { 780, 480 })
  end)

  it("builds a tab registered after the window already exists, with the icon it brings", function()
    local ns, environment = LoadConfig()
    environment.CreateFrame = function()
      return Stubs.NewMock()
    end
    environment.UIParent = Stubs.NewMock()
    environment.UISpecialFrames = {}
    ns.Headers = {
      IsEnabled = function()
        return true
      end,
    }
    local icons = {}
    local originalSidebarTab = ns.Widgets.SidebarTab
    ns.Widgets.SidebarTab = function(parent, text, icon, ...)
      icons[text] = icon
      return originalSidebarTab(parent, text, icon, ...)
    end
    ns.Config:RegisterTab("clicks", "Clicks", function() end)
    ns.Config:Build()
    local builtPanel = nil
    ns.Config:RegisterTab("bags", "Bags", function(panel)
      builtPanel = panel
    end, nil, "Interface\\AddOns\\Healsilus_Bags\\Media\\Bags")
    assertTrue(builtPanel ~= nil, "the late tab is built at once")
    assertEquals(ns.Config.tabOrder, { "clicks", "bags" })
    assertEquals(icons.Bags, "Interface\\AddOns\\Healsilus_Bags\\Media\\Bags")
    assertEquals(icons.Clicks, "Interface\\AddOns\\Healsilus\\Media\\Icons\\clicks")
    ns.Config:SelectTab("bags")
    assertTrue(ns.Config.tabs.bags.button.selected)
    assertEquals(ns.Config.tabs.clicks.button.selected, false)
  end)

  it("registers a confirmation dialog that runs the accepted action", function()
    local ns, environment = LoadConfig()
    local ran = false
    environment.StaticPopupDialogs.HEALSILUS_CONFIRM.OnAccept(nil, function()
      ran = true
    end)
    assertTrue(ran)
  end)
end)
