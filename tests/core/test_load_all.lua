local Harness = require("harness")
local GameWorld = require("game_world")
local Stubs = require("wow_stubs")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Los ocho addons del repositorio cargados y arrancados juntos como en el juego (tests/lib/game_world.lua).

-- Globales que pueden escribir: los suyos (sin contar los marcos con nombre nuevos). HealsilusDB no: solo se lee.
local OWN_GLOBALS = {
  "Arsilus", "ArsilusBagsDB", "ArsilusDB", "Arsilus_OnAddonCompartmentClick", "Arsilus_OnAddonCompartmentEnter",
  "Arsilus_OnAddonCompartmentLeave", "SLASH_ARSILUS1", "SLASH_ARSILUS2", "SLASH_ARSILUS3",
}

-- Todos instalados, con una cuenta de Healsilus que traer (reverse: los addons independientes en el otro orden,
-- GameWorld.LoadOrder). Comprueba que el arranque no anota ningún error ni lee nada sin revisar.
local function StartAll(reverse)
  local game = GameWorld.New()
  local addons = game:Start(GameWorld.FOLDERS, { HealsilusDB = { version = 8 } }, reverse)
  assertEquals(game:Errors(), {})
  assertEquals(game:Unreviewed(), {})
  return game, addons
end

-- Nombres de una lista como conjunto (nombre → true), para comparar sin depender del orden.
local function AsSet(list)
  local set = {}
  for _, name in ipairs(list) do
    set[name] = true
  end
  return set
end

local function Has(ns, names)
  for _, name in ipairs(names) do
    assertTrue(type(ns[name]) == "table", name)
  end
end

-- Filas de la barra lateral: "[Grupo]" por cada título y la clave de cada pestaña.
local function Tabs(rows)
  local keys = {}
  for _, row in ipairs(rows) do
    keys[#keys + 1] = row.kind == "group" and ("[" .. row.label .. "]") or row.key
  end
  return keys
end

-- Fichero del repositorio de una textura del juego: "Interface\AddOns\Arsilus\Media\Logo" → "Arsilus/Media/Logo.tga".
local function TextureFile(texture)
  local path = string.match(texture, "^Interface\\AddOns\\(.+)$")
  assertTrue(path ~= nil, texture)
  return (string.gsub(path, "\\", "/")) .. ".tga"
end

local function FileExists(path)
  local handle = io.open(path, "rb")
  if handle then
    handle:close()
    return true
  end
  return false
end

describe("The eight addons together", function()
  it("declare the dependencies the client loads them by, and their saved data", function()
    for _, folder in ipairs({ "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags", "Arsilus_Power", "Arsilus_Groups",
      "Arsilus_GearScore" }) do
      local required, optional = GameWorld.Dependencies(folder)
      assertEquals({ required, optional }, { { "Arsilus" }, {} }, folder)
    end
    assertEquals({ GameWorld.Dependencies("Arsilus") }, { {}, { "Healsilus" } })
    assertEquals({ GameWorld.Dependencies("Healsilus") }, { {}, {} })
    -- Alfabético salvo por las dependencias: Healsilus antes que el núcleo, y el núcleo antes que los módulos.
    assertEquals(GameWorld.LoadOrder(GameWorld.FOLDERS),
      { "Healsilus", "Arsilus", "Arsilus_Bags", "Arsilus_GearScore", "Arsilus_Groups", "Arsilus_Healing", "Arsilus_Power",
        "Arsilus_Tank" })
    -- El otro orden que el cliente puede elegir: las dependencias siguen delante.
    assertEquals(GameWorld.LoadOrder(GameWorld.FOLDERS, true),
      { "Healsilus", "Arsilus", "Arsilus_Tank", "Arsilus_Power", "Arsilus_Healing", "Arsilus_Groups", "Arsilus_GearScore",
        "Arsilus_Bags" })
    local saved = {}
    for _, folder in ipairs(GameWorld.FOLDERS) do
      saved[folder] = GameWorld.SavedVariableNames(folder)
    end
    assertEquals(saved, {
      Arsilus = { "ArsilusDB" }, Arsilus_Bags = { "ArsilusBagsDB" }, Arsilus_GearScore = {}, Arsilus_Groups = {},
      Arsilus_Healing = {},
      Arsilus_Power = {},
      Arsilus_Tank = {}, Healsilus = { "HealsilusDB" },
    })
  end)

  it("read every TOC field the client loads by, and refuse the load fields the game world does not follow", function()
    local fields = GameWorld.LoadFields("Test.toc", {
      Dependencies = "Arsilus", RequiredDeps = "Uno, Dos", Dep1 = "Tres", OptionalDeps = "Healsilus",
      SavedVariables = "TestDB, OtherDB", Title = "Test", ["Notes-esES"] = "Prueba",
    })
    assertEquals(fields, {
      required = { "Tres", "Arsilus", "Uno", "Dos" }, optional = { "Healsilus" }, savedVariables = { "TestDB", "OtherDB" },
    })
    for _, name in ipairs({ "SavedVariablesPerCharacter", "LoadOnDemand", "LoadWith", "LoadManagers", "OptionalDep" }) do
      local ok, failure = pcall(GameWorld.LoadFields, "Test.toc", { [name] = "1" })
      assertFalse(ok, name)
      assertTrue(string.find(failure, "Test.toc: the game world does not understand the field " .. name, 1, true) ~= nil, failure)
    end
  end)

  it("load and log in like the game in either order of the modules, with every module started and nothing recorded as an error", function()
    local results = {}
    for _, reverse in ipairs({ false, true }) do
      local game, addons = StartAll(reverse)
      local environment = game.environment
      Has(addons.core, { "Events", "CombatQueue", "Handover", "Database", "Modules", "Profiles", "Serializer", "Media",
        "Curves", "Widgets", "Config", "TabModules", "TabProfiles", "MinimapButton", "Diagnostics", "Commands" })
      Has(addons.healing, { "Database", "Spells", "Styles", "ClickCast", "Prediction", "Containers", "MissingBuffs",
        "UnitButton", "Headers", "Preview", "MoveMode", "HealingDiagnostics" })
      Has(addons.tank, { "Database", "NamePlateThreat", "TabPlates", "TankDiagnostics" })
      Has(addons.bags, { "Database", "Inventory", "BagWindow", "BlizzardBags", "Bags" })
      Has(addons.power, { "Database", "PowerBars", "TabPower", "PowerDiagnostics" })
      Has(addons.groups, { "Database", "GroupFinder", "FinderBar", "TabGroups", "GroupsDiagnostics" })
      Has(addons.gearscore, { "Database", "Score", "Inspect", "Tooltips", "PaperDoll", "TabGearScore",
        "GearScoreDiagnostics" })
      assertEquals(AsSet(addons.core.Modules.KeyList()),
        AsSet({ "healing", "tank", "bags", "power", "groups", "gearscore" }))
      assertEquals(AsSet(addons.core.Database.sectionOrder), AsSet({ "healing", "tank", "power", "groups", "gearscore" }))
      assertEquals(environment.ArsilusDB.legacyImported, { healing = true, tank = true })
      -- Las cabeceras nacen ocultas (SecureGroupHeaderTemplate): la curación las muestra y antes crea todos sus
      -- botones, para no tener que crearlos en combate.
      local headers = addons.healing.Headers
      assertTrue(headers.initialized)
      assertTrue(environment.HealsilusHeader_party:IsShown())
      local buttons = {}
      for _, kind in ipairs({ "party", "tanks", "pets" }) do
        buttons[kind] = headers:CountButtons(headers.byKind[kind])
      end
      assertEquals(buttons, { party = 40, tanks = 8, pets = 20 })
      assertEquals(addons.tank.Profiles.active.plates, addons.tank.Database.DefaultPlates())
      -- El druida en forma normal: su maná es el recurso de ahora y la barra de serie (solo el maná, cuando no es el
      -- recurso de ahora) no sale; al pasar a gato, sale dentro del marco de jugador con su valor, y el marco cambia
      -- al que tiene hueco para ella. Rehacer el marco de Blizzard pasa por el gancho del módulo sin fallar.
      local powerBars = addons.power.PowerBars
      assertEquals(powerBars.place, "art")
      assertFalse(powerBars.holder:IsShown())
      game.power.currentType = 3
      environment.__fireEvent("UNIT_DISPLAYPOWER", "player")
      assertTrue(powerBars.holder:IsShown())
      assertEquals(powerBars.bars.mana:GetValue(), 1884)
      assertEquals(powerBars.bars.mana:GetStatusBarTexture().texture, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana")
      assertEquals(powerBars.bars.mana.rightText:GetText(), "1884")
      local playerFrameContainer = environment.PlayerFrame.PlayerFrameContainer
      environment.PlayerFrame_ToPlayerArt()
      assertTrue(playerFrameContainer.AlternatePowerFrameTexture:IsShown())
      assertFalse(playerFrameContainer.FrameTexture:IsShown())
      game.power.currentType = 0
      environment.__fireEvent("UPDATE_SHAPESHIFT_FORM")
      assertFalse(powerBars.holder:IsShown())
      assertTrue(playerFrameContainer.FrameTexture:IsShown())
      -- Las bolsas de Blizzard, en el marco oculto; la ventana propia, cerrada hasta abrir una bolsa.
      local blizzardBags = addons.bags.BlizzardBags
      assertTrue(addons.bags.Bags.started)
      assertTrue(environment.ContainerFrameCombinedBags:GetParent() == blizzardBags.hiddenParent)
      assertTrue(environment.ContainerFrame1:GetParent() == blizzardBags.hiddenParent)
      assertFalse(environment.HealsilusBagsFrame:IsShown())
      environment.ToggleBag(0)
      assertTrue(environment.HealsilusBagsFrame:IsShown())
      environment.ToggleBag(0)
      assertFalse(environment.HealsilusBagsFrame:IsShown())
      assertTrue(addons.core.MinimapButton.button:IsShown())
      -- Los marcos tienen SetAlphaFromBoolean, como en Forever: la curación atenúa con ella la distancia secreta.
      assertTrue(addons.healing.UnitButton.alphaFromBooleanWorks)
      assertTrue(addons.core.Config.settingsCategory ~= nil)
      -- El GearScore: la hoja de personaje enganchada y tu GS en tu tooltip.
      assertEquals(addons.gearscore.PaperDoll:Summary(), { character = true, inspect = false })
      game.gearScore:ShowUnit("player")
      assertEquals(game.gearScore.lines[1].left, "GearScore 963")
      assertEquals(game:Errors(), {})
      results[#results + 1] = game:SavedVariables()
    end
    -- El orden de los módulos no cambia lo que queda guardado.
    assertEquals(results[2], results[1])
  end)

  -- Las barras de curación ponen su tooltip con GameTooltip_SetDefaultAnchor + SetUnit("target"); en Forever, GetUnit
  -- puede no dar unidad ahí. El GearScore sale igual, sin que un módulo use el otro.
  it("shows the GearScore in the tooltip of a healing bar even when GetUnit gives no unit", function()
    local game, addons = StartAll()
    local gearScore = game.gearScore
    gearScore:AddPlayer("target", "Player-1-0002")
    gearScore.tokenless = true
    local bar = game.environment.HealsilusUnit_target
    assertEquals(addons.healing.UnitButton.buttons[bar], true)
    bar:RunScript("OnEnter")
    assertEquals(gearScore.notified, { "target" })
    gearScore:Ready("target")
    assertEquals(gearScore.lines[#gearScore.lines].left, "GearScore 963")
    assertEquals(game:Errors(), {})
    assertEquals(game:Unreviewed(), {})
  end)

  it("read from the permissive world only globals reviewed against Forever, all of them", function()
    local game, addons = StartAll()
    for _, key in ipairs(addons.core.Modules.KeyList()) do
      game:Command("off " .. key)
      game:Command("on " .. key)
    end
    game:Command("diag")
    local reviewed = {}
    for name in pairs(GameWorld.FOREVER_GLOBALS) do
      reviewed[#reviewed + 1] = name
    end
    table.sort(reviewed)
    assertEquals(game:ServedGlobals(), reviewed)
    assertEquals(game:Unreviewed(), {})
  end)

  it("group the settings tabs by module: healing, tank, bags, power, groups, gearscore, then the general ones", function()
    local _, addons = StartAll()
    assertEquals(Tabs(addons.core.Config:SidebarRows()), {
      "[Healing]", "clicks", "frames", "appearance", "auras", "debuffs", "buffs", "styles",
      "[Tank]", "plates",
      "[Bags]", "bags",
      "[Power]", "power",
      "[Groups]", "groups",
      "[GearScore]", "gearscore",
      "[General]", "modules", "profiles", "theme",
    })
  end)

  it("filter the group finder that Blizzard loads in the middle of the session, from the bar under its list", function()
    local game, addons = StartAll()
    local finder = game.groupFinder
    finder.results = {
      [1] = { members = { "WARRIOR", "DRUID" } }, [2] = { members = { "MAGE" } }, [3] = { members = { "DRUID" } },
    }
    finder.order = { 1, 2, 3 }
    local groups = addons.groups
    assertFalse(groups.GroupFinder.installed)
    finder:Load()
    assertTrue(groups.GroupFinder.installed)
    -- De serie, el filtro apagado: la lista tal cual y la barra a la vista.
    assertEquals(finder:Shown(), { 1, 2, 3 })
    local bar = groups.FinderBar
    assertTrue(bar.frame:IsShown())
    assertEquals(bar.classButton.text, "Druid")
    bar.checkbox:SetChecked(true)
    bar.checkbox:Click()
    assertEquals(finder:Shown(), { 2 })
    assertEquals(bar.count.text, "2 hidden")
    bar.mode.buttons[2]:Click()
    assertEquals(finder:Shown(), { 1, 2, 3 })
    assertEquals({ finder.rows[1].alpha, finder.rows[2].alpha }, { 0.45, 1 })
    assertEquals(addons.core.Profiles.active.groups.finder, { filter = true, class = "PLAYER", mode = "MARK" })
    -- Apagado en este personaje: la lista vuelve a ser la de Blizzard y la barra se esconde.
    game:Command("off groups")
    assertEquals(finder.rows[1].alpha, 1)
    assertFalse(bar.frame:IsShown())
    game:Command("diag")
    assertEquals(game:Errors(), {})
    assertEquals(game:Unreviewed(), {})
  end)

  it("have a file for every tab icon, the logo and each icon of the addon list", function()
    local _, addons = StartAll()
    local textures = { addons.core.MEDIA_PATH .. "Logo" }
    for _, tab in pairs(addons.core.Config.tabs) do
      textures[#textures + 1] = tab.icon
    end
    for _, folder in ipairs(GameWorld.FOLDERS) do
      textures[#textures + 1] = GameWorld.TocField(folder, "IconTexture")
    end
    local missing, seen = {}, {}
    for _, texture in ipairs(textures) do
      local file = TextureFile(texture)
      if not seen[file] and not FileExists(file) then
        missing[#missing + 1] = file
      end
      seen[file] = true
    end
    table.sort(missing)
    assertEquals(missing, {})
  end)

  it("fade a party bar out of range with SetAlphaFromBoolean when the range flag is secret", function()
    local game, addons = StartAll()
    local environment = game.environment
    local secret = Stubs.MakeSecret()
    environment.UnitIsUnit = function(unit, other)
      return unit == other
    end
    environment.UnitInRange = function()
      return secret, true
    end
    local button = environment.HealsilusHeader_partyUnitButton1
    button.unit = "party1"
    addons.healing.UnitButton:UpdateRange(button)
    -- Como en el juego: con un booleano secreto, la transparencia del marco también pasa a ser secreta.
    assertTrue(Stubs.IsSecret(button:GetAlpha()))
    environment.UnitInRange = function()
      return false, true
    end
    addons.healing.UnitButton:UpdateRange(button)
    assertEquals(button:GetAlpha(), addons.healing.Styles.active.bar.outOfRangeAlpha)
    assertEquals(game:Errors(), {})
  end)

  it("give every healing bar the secure snippet that aims its click macros at the unit the header hands it", function()
    local game, addons = StartAll()
    local environment = game.environment
    local clickCast = addons.healing.ClickCast
    local macro = clickCast.SpellMacro("Rejuvenecimiento", { targetOnClick = true })
    local list = { { name = "macrotext1", value = macro }, { name = clickCast.UNIT_MACROS, value = "macrotext1" } }
    -- Un botón creado por la cabecera: la copia de sus clics (initialConfigFunction) y luego su unidad.
    local button = environment.HealsilusHeader_partyUnitButton1
    assertEquals(button:GetAttribute("_onattributechanged"), clickCast.UNIT_SNIPPET)
    clickCast.ApplyToButton(button, list)
    button:SetAttribute("unit", "party2")
    assertEquals(button:GetAttribute("macrotext1"), "/target [@party2]\n/cast Rejuvenecimiento")
    -- Los bloques de objetivo y foco, que no son de una cabecera, llevan el mismo fragmento.
    local focus = environment.HealsilusUnit_focus
    assertEquals(focus:GetAttribute("_onattributechanged"), clickCast.UNIT_SNIPPET)
    clickCast.ApplyToButton(focus, list)
    assertEquals(focus:GetAttribute("macrotext1"), "/target [@focus]\n/cast Rejuvenecimiento")
    assertEquals(game:Errors(), {})
  end)

  it("write no globals but their own, besides the frames they name", function()
    local game = StartAll()
    assertEquals(game:WrittenGlobals(), OWN_GLOBALS)
  end)

  it("switch each module off and on after login with /ars, for this character and with nothing recorded as an error", function()
    local game, addons = StartAll()
    local core = addons.core
    local character = game.environment.ArsilusDB.characters["Arsilus-Bah"]
    for _, key in ipairs(core.Modules.KeyList()) do
      game:Command("off " .. key)
      assertFalse(core.Modules.IsEnabled(key), key)
      assertEquals(character.disabledModules, { [key] = true }, key)
      game:Command("on " .. key)
      assertTrue(core.Modules.IsEnabled(key), key)
      assertEquals(character.disabledModules, {}, key)
    end
    for _, key in ipairs(core.Modules.KeyList()) do
      game:Command("off " .. key)
    end
    assertTrue(core.MinimapButton.icon.desaturated)
    for _, key in ipairs(core.Modules.KeyList()) do
      game:Command("on " .. key)
    end
    assertFalse(core.MinimapButton.icon.desaturated)
    assertEquals(core.Modules.notApplied, {})
    assertEquals(game:Errors(), {})
  end)

  it("switch the tank at once in combat, and healing and bags when the combat ends", function()
    local game, addons = StartAll()
    local environment = game.environment
    local threat = addons.tank.NamePlateThreat
    -- Lo que se ve de cada uno encendido: los bloques de curación y las bolsas propias en vez de las de Blizzard.
    local function HealingShown()
      return environment.HealsilusHeader_party:IsShown()
    end
    local function BagsShown()
      return environment.ContainerFrameCombinedBags:GetParent() == addons.bags.BlizzardBags.hiddenParent
    end
    -- Como el cliente: PLAYER_REGEN_DISABLED llega justo antes del bloqueo de combate.
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    assertTrue(threat.ticking)
    for _, key in ipairs({ "tank", "healing", "bags" }) do
      game:Command("off " .. key)
    end
    assertFalse(threat.ticking)
    assertTrue(HealingShown())
    assertTrue(BagsShown())
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertFalse(HealingShown())
    assertFalse(BagsShown())
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    assertFalse(threat.ticking)
    for _, key in ipairs({ "tank", "healing", "bags" }) do
      game:Command("on " .. key)
    end
    assertTrue(threat.ticking)
    assertFalse(HealingShown())
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(HealingShown())
    assertTrue(BagsShown())
    assertEquals(addons.core.Modules.notApplied, {})
    assertEquals(game:Errors(), {})
  end)
end)

-- Lo último escrito en el chat, sin el prefijo de Arsilus.
local function LastPrinted(game)
  local printed = game:Printed()
  return (string.gsub(printed[#printed] or "", "^|cff33ff99Arsilus:|r ", ""))
end

describe("The core without any module", function()
  for _, installed in ipairs({ { "Arsilus" }, { "Healsilus", "Arsilus" } }) do
    it("logs in, answers /ars diag, refuses /ars off tank and opens no minimap menu: " .. table.concat(installed, " + "),
      function()
        local game = GameWorld.New()
        local core = game:Start(installed, { HealsilusDB = { version = 8 } }).core
        local L = core.L
        assertEquals(core.Modules.KeyList(), {})
        game:Command("diag")
        -- /ars diag llega al final: la lista de errores, vacía.
        assertEquals(LastPrinted(game), L.DIAG_NO_ERRORS)
        game:Command("off tank")
        assertEquals(LastPrinted(game), L.MODULE_UNKNOWN .. " " .. L.MODULE_USAGE)
        core.MinimapButton.button:Click("RightButton")
        assertEquals(LastPrinted(game), L.MODULES_NONE)
        assertEquals(game.world.menus, {})
        assertEquals(game:Errors(), {})
        assertEquals(game:Unreviewed(), {})
      end)
  end
end)

describe("A character with every module switched off", function()
  -- Una sesión apaga los tres módulos y sale; la siguiente entra con lo que el cliente guardó.
  local function LoginSwitchedOff()
    local first = GameWorld.New()
    first:Start(GameWorld.FOLDERS, { HealsilusDB = { version = 8 } })
    for _, key in ipairs({ "healing", "tank", "bags" }) do
      first:Command("off " .. key)
    end
    local game = GameWorld.New()
    local addons = game:Start(GameWorld.FOLDERS, first:SavedVariables())
    return game, addons
  end

  it("logs in without healing blocks, with Blizzard's bags and without the tank, and gets all three back with /ars on",
    function()
    local game, addons = LoginSwitchedOff()
    local environment = game.environment
    local headers = addons.healing.Headers
    local blizzardBags = addons.bags.BlizzardBags
    assertEquals(environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules,
      { healing = true, tank = true, bags = true })
    for kind, header in pairs(headers.byKind) do
      assertFalse(header:IsShown(), kind)
    end
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    assertTrue(environment.ContainerFrameCombinedBags:GetParent() == environment.UIParent)
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    assertFalse(addons.tank.NamePlateThreat.ticking)
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertEquals(game:Errors(), {})
    game:Command("on healing")
    game:Command("on bags")
    game:Command("on tank")
    assertTrue(environment.HealsilusHeader_party:IsShown())
    assertTrue(environment.ContainerFrame1:GetParent() == blizzardBags.hiddenParent)
    assertTrue(environment.ContainerFrameCombinedBags:GetParent() == blizzardBags.hiddenParent)
    environment.ToggleBag(0)
    assertTrue(environment.HealsilusBagsFrame:IsShown())
    -- El tanque vuelve a repasar las placas en combate.
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
    environment.__state.inCombat = true
    assertTrue(addons.tank.NamePlateThreat.ticking)
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertEquals(game:Errors(), {})
    assertEquals(game:Unreviewed(), {})
  end)
end)

describe("The settings window without ArsilusDB", function()
  it("shows the Modules and Bags tabs with no profile, the minimap switch working for the session and no error", function()
    local game, addons = StartAll()
    local core, L = addons.core, addons.core.L
    -- Como si ArsilusDB no se hubiera podido cargar: sin datos ni perfil activo.
    core.Database.db = nil
    core.Profiles.active = nil
    game:Command("")
    core.Config:SelectTab("modules")
    local sections = core.TabModules.column.sections
    local healingSwitch, minimapSwitch = sections[1].controls[1], sections[2].controls[1]
    assertTrue(minimapSwitch:GetChecked())
    assertTrue(healingSwitch:GetChecked())
    -- Sin datos el botón del minimapa se puede esconder, solo en esta sesión.
    minimapSwitch:SetChecked(false)
    minimapSwitch:Click()
    assertFalse(core.MinimapButton.button:IsShown())
    assertTrue(core.MinimapButton:IsHidden())
    -- Un módulo no se puede apagar: no hay dónde guardarlo, y se dice.
    healingSwitch:SetChecked(false)
    healingSwitch:Click()
    assertEquals(LastPrinted(game), L.MODULE_NO_SAVED_DATA)
    assertTrue(core.Modules.IsEnabled("healing"))
    assertTrue(healingSwitch:GetChecked())
    -- Los comandos que guardan algo dicen lo mismo en vez de fallar.
    game:Command("off tank")
    assertEquals(LastPrinted(game), L.MODULE_NO_SAVED_DATA)
    assertTrue(core.Modules.IsEnabled("tank"))
    game:Command("debug")
    assertEquals(LastPrinted(game), L.DEBUG_NO_SAVED_DATA)
    core.Config:SelectTab("bags")
    assertTrue(addons.bags.TabBags.controls.replace:GetChecked())
    assertEquals(game:Errors(), {})
    assertEquals(game:Unreviewed(), {})
  end)
end)
