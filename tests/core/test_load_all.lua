local Harness = require("harness")
local GameWorld = require("game_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Los cinco addons del repositorio cargados y arrancados juntos como en el juego (tests/lib/game_world.lua).

-- Globales que pueden escribir: los suyos (sin contar los marcos con nombre).
local OWN_GLOBALS = {
  "Arsilus", "ArsilusBagsDB", "ArsilusDB", "Arsilus_OnAddonCompartmentClick", "Arsilus_OnAddonCompartmentEnter",
  "Arsilus_OnAddonCompartmentLeave", "HealsilusDB", "SLASH_ARSILUS1", "SLASH_ARSILUS2", "SLASH_ARSILUS3",
}

-- Único icono que aún no está en el repositorio: lo generará tools/icons/build.py desde modules.svg. Esta prueba
-- falla en cuanto exista, para quitarlo de aquí.
local ICONS_NOT_BUILT_YET = { "Arsilus/Media/Icons/modules.tga" }

-- Todos instalados, con una cuenta de Healsilus que traer. Comprueba que el arranque no anota ningún error.
local function StartAll()
  local game = GameWorld.New()
  local addons = game:Start(GameWorld.FOLDERS, { HealsilusDB = { version = 8 } })
  assertEquals(game:Errors(), {})
  return game, addons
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

describe("The five addons together", function()
  it("declare the dependencies the client loads them by, and their saved data", function()
    for _, folder in ipairs({ "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags" }) do
      local required, optional = GameWorld.Dependencies(folder)
      assertEquals({ required, optional }, { { "Arsilus" }, {} }, folder)
    end
    assertEquals({ GameWorld.Dependencies("Arsilus") }, { {}, { "Healsilus" } })
    assertEquals({ GameWorld.Dependencies("Healsilus") }, { {}, {} })
    -- Alfabético salvo por las dependencias: Healsilus antes que el núcleo, y el núcleo antes que los módulos.
    assertEquals(GameWorld.LoadOrder(GameWorld.FOLDERS),
      { "Healsilus", "Arsilus", "Arsilus_Bags", "Arsilus_Healing", "Arsilus_Tank" })
    local saved = {}
    for _, folder in ipairs(GameWorld.FOLDERS) do
      saved[folder] = GameWorld.SavedVariableNames(folder)
    end
    assertEquals(saved, {
      Arsilus = { "ArsilusDB" }, Arsilus_Bags = { "ArsilusBagsDB" }, Arsilus_Healing = {}, Arsilus_Tank = {},
      Healsilus = { "HealsilusDB" },
    })
  end)

  it("load and log in like the game, with every module started and nothing recorded as an error", function()
    local game, addons = StartAll()
    Has(addons.core, { "Events", "CombatQueue", "Handover", "Database", "Modules", "Profiles", "Serializer", "Media",
      "Curves", "Widgets", "Config", "TabModules", "TabProfiles", "MinimapButton", "Diagnostics", "Commands" })
    Has(addons.healing, { "Database", "Spells", "Styles", "ClickCast", "Prediction", "Containers", "MissingBuffs",
      "UnitButton", "Headers", "Preview", "MoveMode", "HealingDiagnostics" })
    Has(addons.tank, { "Database", "NamePlateThreat", "TabPlates", "TankDiagnostics" })
    Has(addons.bags, { "Database", "Inventory", "BagWindow", "BlizzardBags", "Bags" })
    assertEquals(addons.core.Modules.KeyList(), { "healing", "tank", "bags" })
    assertEquals(addons.core.Database.sectionOrder, { "healing", "tank" })
    assertEquals(game.environment.ArsilusDB.legacyImported, { healing = true, tank = true })
    assertTrue(addons.healing.Headers.initialized)
    assertTrue(game.environment.HealsilusHeader_party:IsShown())
    assertEquals(addons.tank.Profiles.active.plates, addons.tank.Database.DefaultPlates())
    assertTrue(addons.bags.Bags.started)
    assertTrue(addons.bags.BlizzardBags.installed)
    assertTrue(addons.core.MinimapButton.button ~= nil)
    assertTrue(addons.core.Config.settingsCategory ~= nil)
  end)

  it("group the settings tabs by module: healing, tank, bags, then the general ones", function()
    local _, addons = StartAll()
    assertEquals(Tabs(addons.core.Config:SidebarRows()), {
      "[Healing]", "clicks", "frames", "appearance", "auras", "debuffs", "buffs", "styles",
      "[Tank]", "plates",
      "[Bags]", "bags",
      "[General]", "modules", "profiles",
    })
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
    assertEquals(missing, ICONS_NOT_BUILT_YET)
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
      return addons.bags.BlizzardBags.installed
    end
    environment.__state.inCombat = true
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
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
    environment.__state.inCombat = true
    environment.__fireEvent("PLAYER_REGEN_DISABLED")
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
