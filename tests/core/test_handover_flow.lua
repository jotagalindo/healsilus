local Harness = require("harness")
local GameWorld = require("game_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

-- Pruebas de punta a punta del traspaso: los addons cargados y arrancados como en el juego (tests/lib/game_world.lua)
-- con datos de Healsilus con la forma de los que guardaban sus versiones publicadas.

local ALL = GameWorld.FOLDERS
-- Sin el módulo del tanque ni el de bolsas: el tanque se activa en una sesión posterior.
local WITHOUT_TANK = { "Healsilus", "Arsilus", "Arsilus_Healing" }
-- Los siete de Arsilus, con la carpeta de Healsilus ya quitada.
local WITHOUT_HEALSILUS = { "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags", "Arsilus_Power",
  "Arsilus_Groups", "Arsilus_GearScore" }

-- Campos de un perfil de Healsilus que pasan a cada apartado (el diseño, "Traspaso desde Healsilus").
local HEALING_FIELDS = { "bindings", "clicks", "frames", "auras", "buffs", "styleRules" }
local TANK_FIELDS = { "plates" }
-- Lo de la cuenta que se lleva la curación.
local HEALING_GLOBAL_FIELDS = { "styles", "barLayouts", "framePositions", "moveMode", "presetsInstalled" }

local HANDOVER_DONE = "|cff33ff99Arsilus:|r Settings brought over from HealsilusDB · modules done: %s"
local NO_ERRORS = "|cff33ff99Arsilus:|r No errors recorded."
local TANK_NOT_BROUGHT = "section tank: HealsilusDB not loaded, Healsilus settings not brought over"

-- Los campos fields de un perfil de Healsilus.
local function Part(profile, fields)
  local part = {}
  for _, field in ipairs(fields) do
    part[field] = profile[field]
  end
  return part
end

-- Cada valor de source, hasta las hojas, está igual en target: lo que el usuario tenía llega entero aunque target
-- lleve además lo que el módulo pone de serie.
local function AssertCarried(source, target, path)
  if type(source) ~= "table" then
    assertEquals(target, source, path)
    return
  end
  assertEquals(type(target), "table", path)
  for key, value in pairs(source) do
    AssertCarried(value, target[key], path .. "." .. tostring(key))
  end
end

-- Placas de Healsilus 0.0.5 (versión 8) con valores que no son los de serie.
local function Plates(threatPosition, threatSize)
  return {
    health = { show = false, position = "CENTER", x = 0, y = 2, size = 11, background = false },
    threat = { show = true, position = threatPosition, x = 3, y = -1, size = threatSize, background = true },
    target = { show = true, position = "BELOW", x = 0, y = 0, size = 9, background = false },
  }
end

-- Perfil de druida de Healsilus 0.0.5 con todo lo que guardaba y ningún valor de serie: así se ve que cada uno
-- llega. styleRule: el estilo de las situaciones solo y grupo.
local function DruidProfile(styleRule, threatPosition, threatSize)
  return {
    bindings = {
      ["1"] = { kind = "spell", spellID = 9858 },
      ["2"] = { kind = "spell", spellID = 408120 },
      ["3"] = { kind = "target" },
      ["5"] = { kind = "menu" },
      ["shift-1"] = { kind = "spell", spellID = 9889, rank = 9, fallbackSpellID = 5185 },
      ["alt-1"] = { kind = "buff" },
      ["alt-2"] = { kind = "buffGroup" },
      ["ctrl-1"] = { kind = "macro", text = "/cast [@mouseover] Remove Curse" },
    },
    clicks = {
      targetOnClick = true, avoidBlueCursor = true, dispelOverride = false, buffOverride = false, resurrectOverride = false,
    },
    frames = {
      showMain = true, showSolo = false, showInParty = true, showInRaid = false, moveTogether = true, snapDistance = 20,
      showTanks = false, showPets = true, showTarget = false, showFocus = false, hideBlizzard = false, locked = false,
      castOnDown = true,
    },
    auras = {
      hotsEnabled = true, hotsMax = 5, hotSpellIDs = { [774] = true, [8936] = true, [408120] = true },
      debuffsEnabled = false, debuffsMax = 4, debuffsDispellableOnly = false,
    },
    buffs = {
      enabled = true, colorBar = false, barColor = { r = 0, g = 0, b = 0 }, refreshBelow = 2,
      watched = { { spellID = 1126, groupSpellID = 21849, targets = "ALL" }, { spellID = 467, targets = "TANKS" } },
    },
    styleRules = { solo = styleRule, party = styleRule, raid10 = "Healsilus", raid20 = "Compact raid", raid40 = "Healsilus" },
    plates = Plates(threatPosition, threatSize),
  }
end

-- Cuenta de Healsilus 0.0.5 (versión 8) con la forma de las de verdad: perfil de clase, un druida con perfil por
-- especialización (el activo), un sacerdote con perfil propio y Healsilus apagado, estilos propios y de serie,
-- una plantilla, posiciones de los bloques, modo mover, minimapa y depuración.
local function HealsilusV8()
  return {
    version = 8, debug = true, presetsInstalled = true,
    minimap = { angle = 202.5, hide = true },
    disabledCharacters = { ["Otro-Bah"] = true },
    framePositions = { party = { "BOTTOMLEFT", 2773.5, 698 }, tanks = { "BOTTOMLEFT", 2631.25, 698 } },
    moveMode = { grid = false, gridSize = 16, snapToGrid = false, fill = 10 },
    styles = {
      ["Mi estilo"] = { layout = { width = 120, height = 40, columns = 2 }, bar = { texture = "RAID", fullHealthAlpha = 0.5 } },
      Healsilus = { layout = { width = 140, height = 52, spacing = 4 } },
      ["Compact raid"] = { layout = { width = 90, height = 36, spacing = 4 } },
    },
    barLayouts = { ["Mi plantilla"] = { style = { ["layout.width"] = 120, ["text.name.size"] = 12 }, profile = { ["auras.hotsMax"] = 4 } } },
    classProfiles = { DRUID = DruidProfile("Healsilus", "RIGHT", 12) },
    characters = {
      ["Arsilus-Bah"] = {
        class = "DRUID", useClassProfile = true, useSpecProfiles = true,
        specs = { [1] = DruidProfile("Mi estilo", "ABOVE_LEVEL", 14) },
      },
      ["Otro-Bah"] = {
        class = "PRIEST", useClassProfile = false, useSpecProfiles = false,
        own = { frames = { showPets = true, showTanks = false }, plates = { health = { show = false } } }, specs = {},
      },
    },
  }
end

-- Los perfiles de una cuenta de Healsilus con su sitio en ArsilusDB: visit(perfil de Healsilus, perfil de
-- Arsilus, nombre para los mensajes).
local function EachProfilePair(legacy, stored, visit)
  for classToken, profile in pairs(legacy.classProfiles) do
    visit(profile, stored.classProfiles[classToken], "class " .. classToken)
  end
  for characterKey, character in pairs(legacy.characters) do
    local target = stored.characters[characterKey]
    if character.own then
      visit(character.own, target.own, characterKey .. " own")
    end
    for specIndex, profile in pairs(character.specs) do
      visit(profile, target.specs[specIndex], characterKey .. " spec " .. specIndex)
    end
  end
end

-- ¿Hay, entre lo escrito en el chat desde la posición from, una línea igual a line (o que contiene line, si
-- partial)?
local function PrintedSince(game, from, line, partial)
  local printed = game:Printed()
  for position = from + 1, #printed do
    if printed[position] == line or (partial and string.find(printed[position], line, 1, true)) then
      return true
    end
  end
  return false
end

-- /ars diag: escribe cada línea de lines y ninguna que contenga un texto de absent.
local function AssertDiag(game, lines, absent)
  local from = #game:Printed()
  game:Command("diag")
  for _, line in ipairs(lines) do
    assertTrue(PrintedSince(game, from, line), line)
  end
  for _, text in ipairs(absent or {}) do
    assertFalse(PrintedSince(game, from, text, true), text)
  end
end

-- Una sesión con los addons installed y los datos guardados saved (reverse: los addons independientes en el otro
-- orden, GameWorld.LoadOrder); comprueba que no anota ningún error ni lee nada sin revisar.
local function Session(installed, saved, reverse)
  local game = GameWorld.New()
  local addons = game:Start(installed, saved, reverse)
  assertEquals(game:Errors(), {})
  assertEquals(game:Unreviewed(), {})
  return game, addons
end

-- Los dos órdenes en que el cliente puede cargar los addons independientes entre sí.
local LOAD_ORDERS = { false, true }

describe("Handover from Healsilus, end to end", function()
  it("brings every setting of a Healsilus 0.0.5 account into the core and every module on the first login", function()
    local results = {}
    for _, reverse in ipairs(LOAD_ORDERS) do
      local game, addons = Session(ALL, { HealsilusDB = HealsilusV8() }, reverse)
      local stored = game.environment.ArsilusDB
      assertEquals(stored.migratedFrom, "HealsilusDB")
      -- Recursos y Grupos no existían en Healsilus: sus apartados empiezan con lo de serie, sin nada que traer.
      assertEquals(stored.legacyImported, { healing = true, tank = true })
      assertEquals(stored.sectionVersions, { healing = 1, tank = 1, power = 2, groups = 1, gearscore = 1 })
      assertEquals(addons.core.Database.fixes, {})
      local legacy = HealsilusV8()
      EachProfilePair(legacy, stored, function(profile, target, name)
        AssertCarried(Part(profile, HEALING_FIELDS), target.healing, name .. " healing")
        AssertCarried(Part(profile, TANK_FIELDS), target.tank, name .. " tank")
        assertEquals(target.healing.plates, nil, name)
        assertEquals(target.tank.frames, nil, name)
      end)
      AssertCarried(Part(legacy, HEALING_GLOBAL_FIELDS), stored.global.healing, "global healing")
      assertEquals(stored.global.core, { minimap = { angle = 202.5, hide = true }, debug = true, theme = "flat" })
      assertEquals(stored.characters["Arsilus-Bah"].disabledModules, {})
      assertTrue(stored.characters["Arsilus-Bah"].useSpecProfiles)
      assertEquals(stored.characters["Otro-Bah"].disabledModules, { healing = true })
      assertFalse(stored.characters["Otro-Bah"].useClassProfile)
      assertEquals(game.environment.HealsilusDB, HealsilusV8())
      -- Lo que ve el jugador: su perfil de especialización con su estilo, sus placas y el botón del minimapa oculto.
      local spec = stored.characters["Arsilus-Bah"].specs[1]
      assertEquals(addons.core.Profiles.source, "spec")
      assertTrue(addons.healing.Profiles.active == spec.healing)
      assertTrue(addons.tank.Profiles.active == spec.tank)
      assertEquals(addons.healing.Styles.activeName, "Mi estilo")
      assertEquals(addons.tank.Profiles.active.plates.threat.position, "ABOVE_LEVEL")
      assertFalse(addons.core.MinimapButton.button:IsShown())
      assertTrue(addons.bags.Bags.started)
      -- En Forever la API del grupo de especialización existe, y /ars diag no mira las de otros clientes.
      AssertDiag(game, {
        string.format(HANDOVER_DONE, "healing, tank"), "|cff33ff99Arsilus:|r C_SpecializationInfo.GetActiveSpecGroup: OK",
        "|cff33ff99Arsilus:|r SetAlphaFromBoolean: OK", NO_ERRORS,
      }, { "GetActiveTalentGroup", "MISSING" })
      results[#results + 1] = game:SavedVariables().ArsilusDB
    end
    -- El orden de los módulos no cambia lo que queda guardado.
    assertEquals(results[2], results[1])
  end)

  it("brings nothing again on the next login and changes nothing that was saved", function()
    local first, addons = Session(ALL, { HealsilusDB = HealsilusV8() })
    addons.healing.Profiles.active.frames.showTanks = true
    addons.tank.Profiles.active.plates.threat.size = 20
    local saved = first:SavedVariables()
    -- Otra copia de lo guardado: la de saved la usa la segunda sesión y puede cambiar.
    local expected = first:SavedVariables()
    local second, again = Session(ALL, {
      ArsilusDB = saved.ArsilusDB, ArsilusBagsDB = saved.ArsilusBagsDB, HealsilusDB = HealsilusV8(),
    })
    assertEquals(second:SavedVariables(), { ArsilusDB = expected.ArsilusDB, ArsilusBagsDB = expected.ArsilusBagsDB, HealsilusDB = HealsilusV8() })
    assertEquals(again.core.Database.fixes, {})
    assertTrue(again.healing.Profiles.active.frames.showTanks)
    assertEquals(again.tank.Profiles.active.plates.threat.size, 20)
    AssertDiag(second, { string.format(HANDOVER_DONE, "healing, tank"), NO_ERRORS })
  end)

  it("brings a module's part the first time it loads in a later session, and the other part not again", function()
    local first, addons = Session(WITHOUT_TANK, { HealsilusDB = HealsilusV8() })
    local stored = first.environment.ArsilusDB
    assertEquals(stored.legacyImported, { healing = true })
    assertEquals(stored.classProfiles.DRUID.tank, nil)
    assertEquals(stored.characters["Arsilus-Bah"].specs[1].tank, nil)
    AssertDiag(first, { string.format(HANDOVER_DONE, "healing") })
    addons.healing.Profiles.active.frames.showTanks = true
    local saved = first:SavedVariables()
    local second, again = Session(ALL, { ArsilusDB = saved.ArsilusDB, HealsilusDB = HealsilusV8() })
    local now = second.environment.ArsilusDB
    assertEquals(now.legacyImported, { healing = true, tank = true })
    assertTrue(again.healing.Profiles.active.frames.showTanks)
    EachProfilePair(HealsilusV8(), now, function(profile, target, name)
      AssertCarried(Part(profile, TANK_FIELDS), target.tank, name .. " tank")
    end)
    assertEquals(again.tank.Profiles.active.plates.threat.size, 14)
    assertEquals(again.core.Database.fixes, {})
    AssertDiag(second, { string.format(HANDOVER_DONE, "healing, tank"), NO_ERRORS })
  end)

  it("starts a module with its defaults when it first loads after the Healsilus folder was removed, and says so", function()
    local first = Session(WITHOUT_TANK, { HealsilusDB = HealsilusV8() })
    local saved = first:SavedVariables()
    local second, addons = Session(WITHOUT_HEALSILUS, { ArsilusDB = saved.ArsilusDB })
    local stored = second.environment.ArsilusDB
    local defaults = { plates = addons.tank.Database.DefaultPlates() }
    assertEquals(addons.tank.Profiles.active, defaults)
    assertEquals(stored.classProfiles.DRUID.tank, defaults)
    assertEquals(stored.legacyImported, { healing = true })
    assertEquals(stored.sectionVersions, { healing = 1, tank = 1, power = 2, groups = 1, gearscore = 1 })
    assertEquals(addons.core.Database.fixes, { TANK_NOT_BROUGHT })
    AssertDiag(second, {
      string.format(HANDOVER_DONE, "healing"), "|cff33ff99Arsilus:|r Saved data corrected: " .. TANK_NOT_BROUGHT, NO_ERRORS,
    })
    -- Volver a poner la carpeta de Healsilus no pisa lo que el tanque ya tiene.
    local third, again = Session(ALL, { ArsilusDB = second:SavedVariables().ArsilusDB, HealsilusDB = HealsilusV8() })
    assertEquals(again.tank.Profiles.active, defaults)
    assertEquals(third.environment.ArsilusDB.legacyImported, { healing = true })
    assertEquals(again.core.Database.fixes, {})
  end)

  it("starts from scratch without Healsilus data: the druid's own defaults and no handover line", function()
    -- Sin la carpeta de Healsilus y con ella instalada pero sin HealsilusDB (nunca se usó en esta cuenta).
    for _, installed in ipairs({ WITHOUT_HEALSILUS, ALL }) do
      local game, addons = Session(installed)
      local name = table.concat(installed, ", ")
      local stored = game.environment.ArsilusDB
      assertEquals(stored.migratedFrom, nil, name)
      assertEquals(stored.legacyImported, {}, name)
      assertEquals(stored.sectionVersions, { healing = 1, tank = 1, power = 2, groups = 1, gearscore = 1 }, name)
      assertEquals(addons.core.Database.fixes, {}, name)
      assertEquals(addons.healing.Profiles.active.bindings["1"], { kind = "spell", spellID = 5185 }, name)
      assertEquals(addons.tank.Profiles.active, { plates = addons.tank.Database.DefaultPlates() }, name)
      assertEquals(addons.healing.Styles.activeName, "Healsilus", name)
      AssertDiag(game, { NO_ERRORS }, { "Settings brought over" })
    end
  end)
end)

-- Cuenta de Healsilus 0.0.1 (versión 1): lo visual aún en el perfil y cuatro HoTs de serie.
local function HealsilusV1()
  return {
    version = 1, debug = false,
    framePositions = { party = { "TOPLEFT", 40, -200 } },
    classProfiles = {
      DRUID = {
        bindings = { ["1"] = { kind = "spell", spellID = 774 }, ["shift-2"] = { kind = "menu" } },
        frames = {
          width = 120, height = 40, spacing = 3, columns = 4, unitsPerColumn = 10, sortBy = "CLASS", growth = "RIGHT",
          showSolo = false, showTanks = false, showPets = true, showTarget = true, showFocus = false,
          hideBlizzard = true, locked = true, castOnDown = true,
          texture = "RAID", colorMode = "HEALTH", healthText = "PERCENT", outOfRangeAlpha = 0.5,
        },
        auras = {
          hotsEnabled = true, hotsMax = 4, hotSpellIDs = { [774] = true }, debuffsEnabled = true, debuffsMax = 3,
          debuffsDispellableOnly = false, iconSize = 16,
        },
        buffs = { enabled = true, watched = { { spellID = 1126, groupSpellID = 21849, targets = "ALL" } } },
      },
    },
    characters = { ["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, useSpecProfiles = false, specs = {} } },
  }
end

-- Cuenta de Healsilus 0.0.2 o 0.0.3 (versión 6): estilos de serie aún con la disposición de entonces, bandas de
-- 20 con "Healsilus" y cuatro HoTs (los de serie de entonces).
local function HealsilusV6()
  return {
    version = 6, presetsInstalled = true, minimap = { angle = 90, hide = false },
    styles = {
      Healsilus = { layout = { width = 110, height = 34, spacing = 2 }, bar = { texture = "FLAT" } },
      ["Compact raid"] = { layout = { width = 80, height = 30, spacing = 2 }, bar = { texture = "RAID" } },
    },
    classProfiles = {
      DRUID = {
        clicks = { targetOnClick = true, avoidBlueCursor = false, dispelOverride = true, buffOverride = true },
        frames = { showTanks = false, snapDistance = 16 },
        auras = { hotsMax = 4, debuffsMax = 2 },
        styleRules = { solo = "Healsilus", party = "Healsilus", raid10 = "Healsilus", raid20 = "Healsilus", raid40 = "Compact raid" },
      },
    },
    characters = { ["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, useSpecProfiles = false, specs = {} } },
  }
end

-- Cuenta de una compilación de desarrollo de la 0.0.5 (versión 7): las casillas de las placas aún en frames.
local function HealsilusDevelopmentV7()
  return {
    version = 7, presetsInstalled = true,
    classProfiles = {
      DRUID = { frames = { showPets = true, healthOnPlates = false, threatOnPlates = true, plateLooseWarning = false } },
    },
    characters = { ["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, useSpecProfiles = false, specs = {} } },
  }
end

describe("Handover from older Healsilus accounts, end to end", function()
  it("takes a Healsilus 0.0.1 account (version 1) through every old step of each module", function()
    local game, addons = Session(ALL, { HealsilusDB = HealsilusV1() })
    local healing = addons.healing.Profiles.active
    local style = game.environment.ArsilusDB.global.healing.styles["My style"]
    assertEquals(style.layout, { width = 120, height = 40, spacing = 3, columns = 4, unitsPerColumn = 10, sortBy = "CLASS", growth = "RIGHT" })
    assertEquals({ style.bar.texture, style.bar.colorMode, style.bar.outOfRangeAlpha }, { "RAID", "HEALTH", 0.5 })
    assertEquals(style.text.health.mode, "PERCENT")
    assertEquals({ style.auras.hots.iconSize, style.auras.debuffs.iconSize }, { 16, 16 })
    assertEquals(healing.styleRules, { solo = "My style", party = "My style", raid10 = "My style", raid20 = "My style", raid40 = "My style" })
    assertEquals(addons.healing.Styles.activeName, "My style")
    assertEquals({ healing.frames.width, healing.frames.texture, healing.frames.healthText, healing.auras.iconSize }, {})
    assertFalse(healing.frames.showTanks)
    assertTrue(healing.frames.castOnDown)
    assertEquals(healing.auras.hotsMax, 3)
    assertEquals(healing.auras.debuffsMax, 3)
    assertEquals(healing.bindings, { ["1"] = { kind = "spell", spellID = 774 }, ["shift-2"] = { kind = "menu" } })
    assertEquals(healing.buffs.watched, { { spellID = 1126, groupSpellID = 21849, targets = "ALL" } })
    assertTrue(game.environment.ArsilusDB.global.healing.styles.Healsilus ~= nil)
    assertEquals(game.environment.ArsilusDB.global.healing.framePositions.party, { "TOPLEFT", 40, -200 })
    assertEquals(addons.tank.Profiles.active, { plates = addons.tank.Database.DefaultPlates() })
    assertEquals(game.environment.ArsilusDB.legacyImported, { healing = true, tank = true })
    assertEquals(game.environment.HealsilusDB, HealsilusV1())
    AssertDiag(game, { string.format(HANDOVER_DONE, "healing, tank"), NO_ERRORS })
  end)

  it("takes a Healsilus 0.0.2 or 0.0.3 account (version 6) to the default layouts of version 8", function()
    local game, addons = Session(ALL, { HealsilusDB = HealsilusV6() })
    local styles = game.environment.ArsilusDB.global.healing.styles
    assertEquals(styles.Healsilus.layout.width, 140)
    assertEquals(styles.Healsilus.layout.height, 52)
    assertEquals(styles.Healsilus.bar.texture, "FLAT")
    assertEquals(styles["Compact raid"].layout.width, 90)
    assertEquals(styles["Compact raid"].bar.texture, "RAID")
    local healing = addons.healing.Profiles.active
    assertEquals(healing.styleRules.raid20, "Compact raid")
    assertEquals(healing.auras.hotsMax, 3)
    assertFalse(healing.frames.showTanks)
    assertEquals(healing.frames.snapDistance, 16)
    assertTrue(healing.clicks.targetOnClick)
    assertTrue(healing.clicks.resurrectOverride)
    assertEquals(addons.tank.Profiles.active, { plates = addons.tank.Database.DefaultPlates() })
    assertEquals(game.environment.ArsilusDB.global.core.minimap, { angle = 90, hide = false })
    assertEquals(game.environment.HealsilusDB, HealsilusV6())
  end)

  it("turns the nameplate checkboxes of a 0.0.5 development account (version 7) into tank settings", function()
    local _, addons = Session(ALL, { HealsilusDB = HealsilusDevelopmentV7() })
    local frames = addons.healing.Profiles.active.frames
    assertTrue(frames.showPets)
    assertEquals({ frames.healthOnPlates, frames.threatOnPlates, frames.plateLooseWarning }, {})
    local plates = addons.tank.Profiles.active.plates
    assertEquals({ plates.health.show, plates.threat.show, plates.target.show }, { false, true, false })
    assertEquals(addons.core.Database.fixes, {})
  end)
end)

-- Pega un texto de perfil HS2: con el perfil flat en el diálogo de importar de la pestaña Perfiles y lo acepta.
-- Hasta aceptar, el perfil sigue como estaba.
local function ImportHealsilusText(game, addons, flat)
  local before = addons.core.DeepCopy(addons.core.Profiles.active)
  addons.core.TabProfiles.ImportText(addons.core.Serializer.Encode("HS2:", flat))
  assertEquals(addons.core.Profiles.active, before)
  game:AcceptConfirmation()
end

-- Textos de perfil de Healsilus pegados en la pestaña Perfiles, con los ocho addons cargados y los marcos ya
-- creados: HS2 como los exportaban la 0.0.2 (datos de la versión 6), la 0.0.5 (versión 8) y sus compilaciones de
-- desarrollo (casillas de las placas aún en frames), y HS1 de la 0.0.1, que ya no se puede importar.
describe("Healsilus profile texts, end to end", function()
  it("imports a 0.0.2 text: keeps its four HoTs and leaves your tank settings alone", function()
    local game, addons = Session(ALL)
    addons.tank.Profiles.active.plates.threat.show = false
    ImportHealsilusText(game, addons, {
      clicks = { targetOnClick = true, avoidBlueCursor = false, dispelOverride = true, buffOverride = true },
      frames = { showTanks = false }, auras = { hotsMax = 4 },
      styleRules = { solo = "Healsilus", party = "Healsilus", raid10 = "Healsilus", raid20 = "Healsilus", raid40 = "Compact raid" },
    })
    local healing = addons.healing.Profiles.active
    assertEquals(healing.auras.hotsMax, 4)
    assertFalse(healing.frames.showTanks)
    assertEquals(healing.styleRules.raid20, "Healsilus")
    assertFalse(addons.tank.Profiles.active.plates.threat.show)
    assertEquals(game:Errors(), {})
  end)

  it("imports a 0.0.5 text into both modules", function()
    local game, addons = Session(ALL)
    local flat = DruidProfile("Healsilus", "ABOVE_LEVEL", 14)
    ImportHealsilusText(game, addons, flat)
    AssertCarried(Part(flat, HEALING_FIELDS), addons.healing.Profiles.active, "healing")
    AssertCarried(Part(flat, TANK_FIELDS), addons.tank.Profiles.active, "tank")
    assertEquals(game:Errors(), {})
  end)

  it("turns the nameplate checkboxes of a 0.0.5 development text into tank settings", function()
    local game, addons = Session(ALL)
    ImportHealsilusText(game, addons, { frames = { showPets = true, healthOnPlates = false, threatOnPlates = true } })
    local frames = addons.healing.Profiles.active.frames
    assertTrue(frames.showPets)
    assertEquals({ frames.healthOnPlates, frames.threatOnPlates }, {})
    local plates = addons.tank.Profiles.active.plates
    assertEquals({ plates.health.show, plates.threat.show, plates.target.show }, { false, true, true })
    assertEquals(game:Errors(), {})
  end)

  it("refuses a 0.0.1 text and changes nothing", function()
    local game, addons = Session(ALL)
    local before = addons.core.DeepCopy(addons.core.Profiles.active)
    local text = "HS1:" .. addons.core.Serializer.EncodeBase64("{}")
    addons.core.TabProfiles.ImportText(text)
    local printed = game:Printed()
    assertEquals(printed[#printed], "|cff33ff99Arsilus:|r Import failed: profile from an older version")
    assertEquals(#game.world.confirmations, 0)
    assertEquals(addons.core.Profiles.active, before)
  end)
end)
