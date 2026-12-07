local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
  "Arsilus_Healing/Core/BarLayouts.lua", "Arsilus_Healing/Core/Bootstrap.lua",
}

-- La curación con sus piezas de marcos cambiadas por espías: calls recoge lo que se les pide.
local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns, core = addons.healing, addons.core
  local calls = {}
  local function Spy(name)
    return function(_, value)
      calls[#calls + 1] = value == nil and name or (name .. ":" .. tostring(value))
    end
  end
  ns.Spells = { Scan = Spy("Spells:Scan") }
  ns.UnitButton = { Initialize = Spy("UnitButton:Initialize") }
  ns.Headers = { Initialize = Spy("Headers:Initialize"), ApplyEnabled = Spy("Headers:ApplyEnabled") }
  ns.MoveMode = { Toggle = Spy("MoveMode:Toggle"), Start = Spy("MoveMode:Start") }
  ns.Preview = { Show = Spy("Preview:Show"), Hide = Spy("Preview:Hide") }
  core.Events:Register("SPELLBOOK_UPDATED", Spy("SPELLBOOK_UPDATED"))
  return ns, core, environment, calls
end

describe("Healing bootstrap", function()
  it("registers the healing section, its switch and its settings group", function()
    local _, core = LoadBootstrap()
    assertTrue(core.Database.sections.healing ~= nil)
    assertEquals(core.Modules.KeyList(), { "healing" })
    assertEquals(core.Modules.Label("healing"), "Healing")
    assertTrue(core.Modules.registered.healing.deferredInCombat)
    assertEquals(core.Config.groups.healing.order, 10)
  end)

  it("reads the spellbook before the profile and builds its frames once the profile is ready", function()
    local _, _, environment, calls = LoadBootstrap()
    SavedData.Login(environment)
    assertEquals(calls, { "Spells:Scan", "UnitButton:Initialize", "Headers:Initialize" })
  end)

  it("builds no frames when its section could not be prepared, so Blizzard frames stay", function()
    local _, core, environment, calls = LoadBootstrap()
    SavedData.Login(environment, { healsilus = { version = 0, classProfiles = { DRUID = {} } } })
    assertFalse(core.Database.IsReady("healing"))
    assertEquals(core.Diagnostics.errors[1].context, "Database:healing")
    assertEquals(calls, { "Spells:Scan" })
  end)

  it("rescans the spellbook after login only and announces it only when it changed", function()
    local ns, _, environment, calls = LoadBootstrap()
    environment.__fireEvent("SPELLS_CHANGED")
    assertEquals(calls, {})
    SavedData.Login(environment)
    for position = #calls, 1, -1 do
      calls[position] = nil
    end
    environment.__fireEvent("SPELLS_CHANGED")
    assertEquals(calls, { "Spells:Scan", "SPELLBOOK_UPDATED" })
    ns.Spells.Scan = function()
      calls[#calls + 1] = "Spells:Scan:unchanged"
      return false
    end
    environment.__fireEvent("SPELLS_CHANGED")
    assertEquals(calls, { "Spells:Scan", "SPELLBOOK_UPDATED", "Spells:Scan:unchanged" })
  end)

  it("switches healing through its frames, also with /ars toggle", function()
    local _, core, environment, calls = LoadBootstrap()
    SavedData.Login(environment)
    for position = #calls, 1, -1 do
      calls[position] = nil
    end
    core.Modules.SetEnabled("healing", false)
    assertTrue(environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules.healing)
    environment.SlashCmdList.ARSILUS("toggle")
    assertTrue(core.Modules.IsEnabled("healing"))
    assertEquals(calls, { "Headers:ApplyEnabled:false", "Headers:ApplyEnabled:true" })
  end)

  it("keeps /ars lock, move and preview", function()
    local ns, core, environment, calls = LoadBootstrap()
    SavedData.Login(environment)
    for position = #calls, 1, -1 do
      calls[position] = nil
    end
    local sections = {}
    core.Events:Register("SETTINGS_CHANGED", function(section)
      sections[#sections + 1] = section
    end)
    environment.SlashCmdList.ARSILUS("lock")
    assertFalse(ns.Profiles.active.frames.locked)
    assertEquals(sections, { "frames" })
    assertEquals(environment.__state.printed[#environment.__state.printed], "|cff33ff99Arsilus:|r Frames unlocked: drag the blue squares.")
    environment.SlashCmdList.ARSILUS("move")
    environment.SlashCmdList.ARSILUS("preview 10")
    environment.SlashCmdList.ARSILUS("preview 99")
    environment.SlashCmdList.ARSILUS("preview 2.5")
    environment.SlashCmdList.ARSILUS("preview 1")
    environment.SlashCmdList.ARSILUS("preview")
    environment.SlashCmdList.ARSILUS("preview 0")
    assertEquals(calls, {
      "MoveMode:Toggle", "Preview:Show:10", "Preview:Show:40", "Preview:Show:2", "Preview:Show:1", "Preview:Hide",
      "Preview:Hide",
    })
    assertEquals(core.Diagnostics.errors, {})
  end)

  -- /ars lock solo cambia un ajuste del perfil: sirve también con la curación apagada (la vista previa no: la
  -- rechaza Preview:Show).
  it("keeps /ars lock working while healing is off for this character", function()
    local ns, core, environment = LoadBootstrap()
    SavedData.Login(environment)
    core.Modules.SetEnabled("healing", false)
    environment.SlashCmdList.ARSILUS("lock")
    assertFalse(ns.Profiles.active.frames.locked)
    assertEquals(environment.__state.printed[#environment.__state.printed], "|cff33ff99Arsilus:|r Frames unlocked: drag the blue squares.")
    environment.SlashCmdList.ARSILUS("lock")
    assertTrue(ns.Profiles.active.frames.locked)
    assertEquals(core.Diagnostics.errors, {})
  end)

  it("only warns on /ars lock and preview when its section could not be prepared", function()
    local _, core, environment, calls = LoadBootstrap()
    SavedData.Login(environment, { healsilus = { version = 0, classProfiles = { DRUID = {} } } })
    local errors = #core.Diagnostics.errors
    for position = #calls, 1, -1 do
      calls[position] = nil
    end
    local printed = environment.__state.printed
    for _, command in ipairs({ "lock", "preview 5", "preview 0", "preview" }) do
      local before = #printed
      environment.SlashCmdList.ARSILUS(command)
      assertEquals(#printed, before + 1, command)
      assertEquals(printed[#printed], "|cff33ff99Arsilus:|r Healing is not running this session: its settings could not be prepared (see /ars diag).", command)
    end
    assertEquals(calls, {})
    assertEquals(#core.Diagnostics.errors, errors)
  end)

  it("adds its commands to the help, the move button to the header and the active style to the profile line", function()
    local ns, core, environment, calls = LoadBootstrap()
    SavedData.Login(environment)
    for position = #calls, 1, -1 do
      calls[position] = nil
    end
    environment.SlashCmdList.ARSILUS("bogus")
    local printed = environment.__state.printed
    assertTrue(string.find(printed[#printed], "/ars move", 1, true) ~= nil, printed[#printed])
    assertEquals(core.Config.headerButtons[1].label, "Move frames")
    assertEquals(core.Config.headerButtons[1].variant, "primary")
    assertEquals(core.Config.headerButtons[1].width, 130)
    core.Config.headerButtons[1].onClick()
    assertEquals(calls, { "MoveMode:Start" })
    ns.Styles = { activeName = nil }
    assertEquals(string.find(core.Config.HeaderText(), "style", 1, true), nil)
    ns.Styles = { activeName = "Healsilus" }
    assertTrue(string.find(core.Config.HeaderText(), "style: Healsilus", 1, true) ~= nil, core.Config.HeaderText())
  end)
end)

describe("Healing TOC", function()
  it("loads every file and puts its seven tabs in the healing group, in order and with its own icons", function()
    local environment = Stubs.NewEnvironment({ permissive = true })
    local addons = Loader.LoadAddons(environment, Loader.TocFiles("Arsilus_Healing/Arsilus_Healing.toc"))
    local config = addons.core.Config
    local tabs = {}
    for _, key in ipairs(config.tabOrder) do
      local tab = config.tabs[key]
      if tab.group == "healing" then
        tabs[#tabs + 1] = key
        assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_Healing\\Media\\Icons\\" .. key)
      end
    end
    assertEquals(tabs, { "clicks", "frames", "appearance", "auras", "debuffs", "buffs", "styles" })
    assertEquals(addons.core.Diagnostics.errors, {})
  end)
end)
