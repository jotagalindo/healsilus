local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Todo el núcleo menos el arranque, como en el juego antes de ADDON_LOADED.
local function CoreFiles()
  local files = {}
  for _, path in ipairs(Loader.TocFiles("Arsilus/Arsilus.toc")) do
    if path ~= "Arsilus/Core/Bootstrap.lua" then
      files[#files + 1] = path
    end
  end
  return files
end

-- Núcleo cargado con ArsilusDB (saved) y marcos falsos que recuerdan lo que se pinta.
local function Start(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, CoreFiles())
  local ns = addons.core
  local state = environment.__state
  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  SavedData.Start(environment, addons, { arsilus = saved })
  return ns, environment
end

-- Piezas de todas las clases que hay: una ventana con título, un botón, una casilla, un recuadro, un deslizador, un
-- desplegable y una pestaña de la barra lateral.
local function BuildControls(ns, environment)
  local Widgets = ns.Widgets
  local parent = FakeFrames.New(nil, "Frame")
  local window = environment.CreateFrame("Frame", nil, parent, "BackdropTemplate")
  local title = Widgets.Label(window, "Bags", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", window, "TOPLEFT", 10, -14)
  Widgets.Window(window, title, true)
  local controls = {
    window = window, title = title,
    button = Widgets.Button(parent, "Go", 80, function() end),
    checkbox = Widgets.Checkbox(parent, "Lock", function() return true end, function() end),
    section = Widgets.Section(parent, "Frames"),
    slider = Widgets.Slider(parent, "Width", 1, 10, 1, function() return 5 end, function() end),
    dropdown = Widgets.Dropdown(parent, "Theme", 120, function() return {} end, function() return 1 end, function() end),
    tab = Widgets.SidebarTab(parent, "Bags", "icon", 150, function() end),
  }
  controls.checkbox:Refresh()
  return controls
end

-- Piezas que cada estilo creó en un marco (Theme.Piece): estilo → nombre → pieza.
local function Pieces(frame, key)
  return frame.arsilusSkins and frame.arsilusSkins[key] or {}
end

local function AllShown(pieces, shown)
  local count = 0
  for _, piece in pairs(pieces) do
    count = count + 1
    assertEquals(piece:IsShown() == true, shown)
  end
  return count
end

describe("Theme (general look of the Arsilus windows)", function()
  it("registers the flat and the vanilla theme, the same keys the saved data accepts", function()
    local ns = Start()
    local keys = {}
    for _, key in ipairs(ns.Theme.order) do
      keys[key] = true
    end
    assertEquals(keys, ns.Database.THEME_KEYS)
    assertEquals(ns.Theme.order[1], ns.Database.DEFAULT_THEME)
    assertEquals(ns.Theme:Key(), "flat")
  end)

  it("keeps Widgets.THEME as the same table and fills it with the colors of the theme in use", function()
    local ns = Start()
    local palette = ns.Widgets.THEME
    assertTrue(palette == ns.Theme.colors)
    assertEquals(palette.accent, ns.Theme.themes.flat.colors.accent)
    assertTrue(ns.Theme:Set("vanilla"))
    assertTrue(ns.Widgets.THEME == palette)
    assertEquals(palette.accent, ns.Theme.themes.vanilla.colors.accent)
    for name in pairs(ns.Theme.themes.flat.colors) do
      assertTrue(palette[name] ~= nil, name)
    end
  end)

  it("repaints what is already built at once, hiding the pieces of the other theme", function()
    local ns, environment = Start()
    local controls = BuildControls(ns, environment)
    assertTrue(ns.Theme:Set("vanilla"))
    -- La piel vanilla de cada control a la vista; sus piezas de estado (brillo, visto) dependen del ratón y del valor.
    local skin = {
      window = { controls.window, { "header" } },
      button = { controls.button, { "left", "middle", "right" } },
      checkbox = { controls.checkbox, { "box" } },
      tab = { controls.tab, {} },
      dropdown = { controls.dropdown.button, { "left", "middle", "right", "arrow" } },
      slider = { controls.slider.slider, { "thumb" } },
    }
    for name, entry in pairs(skin) do
      AllShown(Pieces(entry[1], "flat"), false)
      for _, piece in ipairs(entry[2]) do
        assertTrue(Pieces(entry[1], "vanilla")[piece]:IsShown(), name .. " " .. piece)
      end
    end
    assertFalse(Pieces(controls.button, "vanilla").highlight:IsShown())
    assertEquals(controls.title.textColor, { 1, 0.82, 0, 1 })
    assertTrue(ns.Theme:Set("flat"))
    AllShown(Pieces(controls.window, "vanilla"), false)
    assertTrue(Pieces(controls.window, "flat").strip:IsShown())
    -- El título vuelve adonde lo puso quien lo creó.
    local points = controls.title.points
    assertEquals(#points, 1)
    assertTrue(points[1].relativeTo == controls.window)
    assertEquals({ points[1].point, points[1].relativePoint, points[1].x, points[1].y }, { "TOPLEFT", "TOPLEFT", 10, -14 })
  end)

  -- La regla del estilo vanilla: solo texturas y atlas que usa la propia interfaz de Forever (rama forever de
  -- wow-ui-source). La cabecera del diálogo es la excepción anotada en Themes/Vanilla.lua.
  it("uses in the vanilla theme only textures and atlases that Forever's own interface uses", function()
    local ns, environment = Start()
    local controls = BuildControls(ns, environment)
    local Widgets = ns.Widgets
    Widgets.ColorSwatch(controls.window, function() return { r = 1, g = 1, b = 1 } end, function() end)
    Widgets.PointPicker(controls.window, "Where", Widgets.POSITION_OPTIONS, function() return "TOP" end, function() end)
    Widgets.CloseButton(controls.window, function() end)
    for _, role in ipairs({ "input", "field", "card", "sidebar", "bagSlot" }) do
      ns.Theme:Skin(environment.CreateFrame("Frame", nil, controls.window, "BackdropTemplate"), role)
    end
    ns.Theme:Skin(environment.CreateFrame("Button", nil, controls.window), "itemSlot", {
      background = FakeFrames.New(environment.__state, "Texture"),
      border = environment.CreateFrame("Frame", nil, controls.window, "BackdropTemplate"),
      borderColor = function() return 0.1, 0.4, 1 end,
      colored = function() return true end,
    })
    assertTrue(ns.Theme:Set("vanilla"))
    local allowed = {}
    for _, name in ipairs({
      "Interface\\DialogFrame\\UI-DialogBox-Border", "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
      "Interface\\DialogFrame\\UI-DialogBox-Header",
      "Interface\\Tooltips\\UI-Tooltip-Border", "Interface\\Tooltips\\UI-Tooltip-Background",
      "Interface\\Buttons\\UI-Panel-Button-Up", "Interface\\Buttons\\UI-Panel-Button-Down",
      "Interface\\Buttons\\UI-Panel-Button-Disabled", "Interface\\Buttons\\UI-Panel-Button-Disabled-Down",
      "Interface\\Buttons\\UI-Panel-Button-Highlight",
      "Interface\\Buttons\\UI-CheckBox-Up", "Interface\\Buttons\\UI-CheckBox-Down",
      "Interface\\Buttons\\UI-CheckBox-Highlight", "Interface\\Buttons\\UI-CheckBox-Check",
      "Interface\\Buttons\\UI-CheckBox-Check-Disabled",
      "Interface\\Buttons\\UI-SliderBar-Background", "Interface\\Buttons\\UI-SliderBar-Border",
      "Interface\\Buttons\\UI-SliderBar-Button-Horizontal",
      "Interface\\Glues\\CharacterCreate\\CharacterCreate-LabelFrame",
      "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down",
      "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Disabled", "Interface\\Buttons\\UI-Common-MouseHilight",
      "Interface\\Common\\Common-Input-Border", "Interface\\QuestFrame\\UI-QuestLogTitleHighlight",
      "Interface\\Buttons\\UI-Quickslot2", "Interface\\Buttons\\UI-EmptySlot-Disabled",
      "Interface\\Buttons\\ButtonHilight-Square", "Interface\\Common\\WhiteIconFrame", "Interface\\Buttons\\WHITE8X8",
      "RedButton-Exit", "RedButton-exit-pressed", "RedButton-Exit-Disabled", "RedButton-Highlight",
    }) do
      allowed[name] = true
    end
    local used, unknown = 0, {}
    local function Check(name)
      if name then
        used = used + 1
        if not allowed[name] then
          unknown[#unknown + 1] = name
        end
      end
    end
    for _, frame in ipairs(ns.Theme.registry) do
      local backdrop = rawget(frame, "backdrop")
      if backdrop then
        Check(backdrop.bgFile)
        Check(backdrop.edgeFile)
      end
      for _, piece in pairs(Pieces(frame, "vanilla")) do
        Check(rawget(piece, "texture"))
        Check(rawget(piece, "atlas"))
      end
    end
    assertEquals(unknown, {})
    assertTrue(used > 30)
  end)

  it("lets each theme place the text of a dropdown: on the left in the flat one, right-aligned in the vanilla one", function()
    local ns, environment = Start()
    local button = BuildControls(ns, environment).dropdown.button
    local caption = button.caption
    assertEquals({ caption.points[1].point, caption.points[1].x }, { "LEFT", 8 })
    assertEquals({ caption.points[2].point, caption.points[2].x }, { "RIGHT", -22 })
    ns.Theme:Set("vanilla")
    assertEquals(#caption.points, 2)
    assertTrue(caption.points[2].relativeTo == Pieces(button, "vanilla").right)
    assertEquals({ caption.points[2].point, caption.points[2].x, caption.points[2].y }, { "RIGHT", -43, 2 })
    ns.Theme:Set("flat")
    assertTrue(caption.points[2].relativeTo == button)
  end)

  it("frames an item in vanilla with its slot and paints the quality frame only on what has a color", function()
    local ns, environment = Start()
    local colored = false
    local background = FakeFrames.New(environment.__state, "Texture")
    local button = environment.CreateFrame("Button", nil, nil)
    button:SetSize(37, 37)
    ns.Theme:Skin(button, "itemSlot", {
      background = background,
      border = environment.CreateFrame("Frame", nil, button, "BackdropTemplate"),
      borderColor = function() return 0, 0.44, 0.87 end,
      colored = function() return colored end,
    })
    ns.Theme:Set("vanilla")
    local pieces = Pieces(button, "vanilla")
    assertFalse(background:IsShown())
    assertTrue(pieces.slot:IsShown() and pieces.frame:IsShown())
    -- UI-Quickslot2 mide 64 px para un botón de 37: sobresale 13,5 px por cada lado y baja 1 px.
    local corner = pieces.frame.points[1]
    assertEquals({ string.format("%.2f", corner.x), string.format("%.2f", corner.y) }, { "-13.50", "12.50" })
    assertFalse(pieces.quality:IsShown())
    colored = true
    ns.Theme:Paint(button)
    assertTrue(pieces.quality:IsShown())
    assertEquals(pieces.quality.vertexColor, { 0, 0.44, 0.87 })
    ns.Theme:Set("flat")
    assertTrue(background:IsShown())
    assertFalse(pieces.quality:IsShown())
  end)

  it("creates nothing new the second time it switches between the same themes", function()
    local ns, environment = Start()
    BuildControls(ns, environment)
    ns.Theme:Set("vanilla")
    ns.Theme:Set("flat")
    local created = #environment.__state.frames
    ns.Theme:Set("vanilla")
    ns.Theme:Set("flat")
    assertEquals(#environment.__state.frames, created)
  end)

  it("saves the theme for the whole account and reads it back when the saved data loads", function()
    local ns, environment = Start()
    assertTrue(ns.Theme:Set("vanilla"))
    assertEquals(environment.ArsilusDB.global.core.theme, "vanilla")
    local loaded = Start({ version = 1, global = { core = { theme = "vanilla" } } })
    loaded.Theme:Load()
    assertEquals(loaded.Theme:Key(), "vanilla")
  end)

  it("refuses a theme that does not exist and keeps the one in use", function()
    local ns, environment = Start()
    assertFalse(ns.Theme:Set("glass"))
    assertEquals(ns.Theme:Key(), "flat")
    assertEquals(environment.ArsilusDB.global.core.theme, "flat")
  end)

  it("tells THEME_CHANGED once when the theme really changes", function()
    local ns = Start()
    local heard = {}
    ns.Events:Register("THEME_CHANGED", function(key)
      heard[#heard + 1] = key
    end)
    ns.Theme:Set("vanilla")
    ns.Theme:Set("vanilla")
    ns.Theme:Set("flat")
    assertEquals(heard, { "vanilla", "flat" })
  end)

  it("notes a skin that fails in /ars diag and still paints the other pieces", function()
    local ns, environment = Start()
    local controls = BuildControls(ns, environment)
    local original = ns.Theme.themes.vanilla.skins.checkbox
    ns.Theme.themes.vanilla.skins.checkbox = { apply = function() error("broken") end }
    ns.Theme:Set("vanilla")
    ns.Theme.themes.vanilla.skins.checkbox = original
    local contexts = {}
    for _, entry in ipairs(ns.Diagnostics.errors) do
      contexts[#contexts + 1] = entry.context
    end
    assertEquals(contexts, { "Theme:checkbox" })
    assertTrue(Pieces(controls.button, "vanilla").left:IsShown())
  end)
end)

describe("Theme command and Appearance tab", function()
  it("/ars theme names the themes, changes to one and refuses an unknown one", function()
    local ns, environment = Start()
    local printed = {}
    ns.Print = function(message)
      printed[#printed + 1] = message
    end
    ns.HandleCommand("theme")
    ns.HandleCommand("theme Vanilla")
    ns.HandleCommand("theme glass")
    assertEquals(printed, {
      "General theme: Flat. Themes: flat (Flat), vanilla (Vanilla). Type /ars theme <name> to change it.",
      "General theme: Vanilla.",
      "There is no general theme called glass. Themes: flat (Flat), vanilla (Vanilla).",
    })
    assertEquals(environment.ArsilusDB.global.core.theme, "vanilla")
  end)

  it("puts an Appearance tab in General that changes the theme from its list", function()
    local ns = Start()
    ns.Config:Build()
    ns.Config.frame:Show()
    ns.Config:SelectTab("theme")
    assertEquals(ns.Config.tabs.theme.group, "core")
    assertFalse(ns.Config.tabs.theme.needsProfile)
    local dropdown = ns.TabTheme.column.sections[1].controls[1]
    assertEquals(dropdown.button:GetText(), "Flat")
    ns.Theme:Set("vanilla")
    ns.Config:Refresh()
    assertEquals(dropdown.button:GetText(), "Vanilla")
  end)
end)
