-- El GearScore en la hoja de personaje y en la ventana de inspeccionar de Blizzard
-- (Arsilus_GearScore/Frames/PaperDoll.lua): dónde va, cuándo se pinta y qué pasa con lo que aún no ha llegado.
local Harness = require("harness")
local GearScoreWorld = require("gearscore_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil =
  Harness.assertEquals, Harness.assertTrue, Harness.assertFalse, Harness.assertNil

local FILES = { "Arsilus_GearScore/Core/Database.lua", "Arsilus_GearScore/Core/Score.lua",
  "Arsilus_GearScore/Core/Inspect.lua", "Arsilus_GearScore/Frames/Tooltips.lua", "Arsilus_GearScore/Frames/PaperDoll.lua" }

local SECOND = "Player-1-0003"
local GOLD = { 1, 0.82, 0 }

local function LoadPaperDoll(options)
  local ns, environment, world = GearScoreWorld.LoadModule(FILES, options)
  ns.Events:Fire("READY")
  return ns, environment, world
end

local function Settings(ns)
  return ns.Profiles.active.gear
end

-- Lo que enseña un bloque: { score, scoreColor, itemLevel (nil si está escondido), shown }.
local function Shows(block)
  return {
    score = block.score:GetText(),
    scoreColor = block.score.textColor,
    itemLevel = block.itemLevel:IsShown() and block.itemLevel:GetText() or nil,
    shown = block.frame:IsShown(),
  }
end

local function ColorOf(ns, score)
  local red, green, blue = ns.Score.Color(score)
  return { red, green, blue }
end

describe("PaperDoll on the character sheet", function()
  it("puts your GearScore and item level to the left of the main hand slot when the sheet opens", function()
    local ns, environment, world = LoadPaperDoll()
    local block = ns.PaperDoll.blocks.character
    assertTrue(block.frame:GetParent() == environment.PaperDollItemsFrame)
    local point, anchor, relativePoint, x, y = block.score:GetPoint()
    assertEquals({ point, relativePoint, x, y }, { "BOTTOMRIGHT", "LEFT", -8, 1 })
    assertTrue(anchor == environment.CharacterMainHandSlot)
    point, anchor, relativePoint, x, y = block.itemLevel:GetPoint()
    assertEquals({ point, relativePoint, x, y }, { "TOPRIGHT", "LEFT", -8, -1 })
    assertTrue(anchor == environment.CharacterMainHandSlot)
    world.units.player.equipment[16] = nil
    world:OpenCharacter()
    assertEquals(Shows(block), {
      score = "GS " .. (GearScoreWorld.SET_SCORE - 118), scoreColor = ColorOf(ns, GearScoreWorld.SET_SCORE - 118),
      itemLevel = "iLvl 70", shown = true,
    })
    assertEquals(block.itemLevel.textColor, GOLD)
  end)

  it("repaints when your gear changes while the sheet is open, and not while it is closed", function()
    local ns, environment, world = LoadPaperDoll()
    local block = ns.PaperDoll.blocks.character
    world:OpenCharacter()
    world.units.player.equipment[16] = nil
    environment.__fireEvent("PLAYER_EQUIPMENT_CHANGED", 16, true)
    assertEquals(block.score:GetText(), "GS " .. (GearScoreWorld.SET_SCORE - 118))
    world:CloseCharacter()
    world.units.player.equipment[16] = 19019
    environment.__fireEvent("PLAYER_EQUIPMENT_CHANGED", 16, false)
    assertEquals(block.score:GetText(), "GS " .. (GearScoreWorld.SET_SCORE - 118))
    world:OpenCharacter()
    assertEquals(block.score:GetText(), "GS " .. GearScoreWorld.SET_SCORE)
  end)

  it("repaints when an item that was still loading arrives, and stops listening once everything is read", function()
    local ns, environment, world = LoadPaperDoll()
    local block = ns.PaperDoll.blocks.character
    world.uncached[19019] = true
    world:OpenCharacter()
    assertEquals(block.score:GetText(), "GS " .. (GearScoreWorld.SET_SCORE - 118))
    assertTrue(ns.PaperDoll.characterIncomplete)
    world.uncached[19019] = nil
    environment.__fireEvent("GET_ITEM_INFO_RECEIVED", 19019, true)
    assertEquals(block.score:GetText(), "GS " .. GearScoreWorld.SET_SCORE)
    assertFalse(ns.PaperDoll.characterIncomplete)
    block.score:SetText("painted by hand")
    environment.__fireEvent("GET_ITEM_INFO_RECEIVED", 3000, true)
    assertEquals(block.score:GetText(), "painted by hand")
  end)

  it("says it is waiting, in grey, with nothing equipped", function()
    local ns, _, world = LoadPaperDoll()
    world.units.player.equipment = {}
    world:OpenCharacter()
    assertEquals(Shows(ns.PaperDoll.blocks.character), {
      score = "GS …", scoreColor = { 0.55, 0.55, 0.55 }, shown = true,
    })
  end)

  it("hides the item level, the whole block, or everything with the module off, as soon as it changes", function()
    local ns, _, world = LoadPaperDoll()
    local block = ns.PaperDoll.blocks.character
    world:OpenCharacter()
    Settings(ns).itemLevel = false
    ns.Events:Fire("SETTINGS_CHANGED", "gear")
    assertNil(Shows(block).itemLevel)
    assertTrue(block.frame:IsShown())
    Settings(ns).character = false
    ns.Events:Fire("SETTINGS_CHANGED", "gear")
    assertFalse(block.frame:IsShown())
    Settings(ns).character = true
    ns.Events:Fire("PROFILE_CHANGED")
    assertTrue(block.frame:IsShown())
    world.enabled = false
    ns.PaperDoll:Refresh()
    assertFalse(block.frame:IsShown())
  end)

  it("notes it in /ars diag and hooks nothing when a frame of the sheet is missing", function()
    local ns, environment = GearScoreWorld.LoadModule(FILES)
    environment.CharacterMainHandSlot = nil
    ns.Events:Fire("READY")
    assertNil(ns.PaperDoll.blocks.character)
    assertEquals(ns.PaperDoll:Summary(), { character = false, inspect = false })
    local errors = environment.__addons.Arsilus.Diagnostics.errors
    assertEquals(errors[#errors].context, "GearScore:Hook")
  end)
end)

describe("PaperDoll on the inspect window", function()
  it("hooks the window when Blizzard loads it, waits for the inspection and then paints who it shows", function()
    local ns, environment, world = LoadPaperDoll()
    assertEquals(ns.PaperDoll:Summary(), { character = true, inspect = false })
    world:LoadInspect()
    assertEquals(ns.PaperDoll:Summary(), { character = true, inspect = true })
    local block = ns.PaperDoll.blocks.inspect
    assertTrue(block.frame:GetParent() == environment.InspectPaperDollItemsFrame)
    assertTrue(select(2, block.score:GetPoint()) == environment.InspectMainHandSlot)
    world:AddPlayer("target", SECOND)
    world:OpenInspect("target")
    assertEquals(Shows(block), { score = "GS …", scoreColor = { 0.55, 0.55, 0.55 }, shown = true })
    world.inspectItemLevels.target = 66
    world:Ready("target")
    assertEquals(Shows(block), {
      score = "GS " .. GearScoreWorld.SET_SCORE, scoreColor = ColorOf(ns, GearScoreWorld.SET_SCORE),
      itemLevel = "iLvl 66", shown = true,
    })
  end)

  it("hooks the window at READY when Blizzard loaded it before the module", function()
    local ns, _, world = LoadPaperDoll({ inspectLoaded = true })
    assertEquals(ns.PaperDoll:Summary(), { character = true, inspect = true })
    world:AddPlayer("target", SECOND)
    ns.Inspect.known[SECOND] = { score = 700, itemLevel = 64, complete = true, time = 1000 }
    world:OpenInspect("target")
    assertEquals(ns.PaperDoll.blocks.inspect.score:GetText(), "GS 700")
  end)

  it("does not paint the inspection of someone else than who the window shows", function()
    local ns, _, world = LoadPaperDoll()
    world:LoadInspect()
    world:AddPlayer("target", SECOND)
    world:AddPlayer("mouseover", "Player-1-0002")
    world:OpenInspect("target")
    world:Ready("mouseover")
    assertTrue(ns.Inspect.known["Player-1-0002"] ~= nil)
    assertEquals(ns.PaperDoll.blocks.inspect.score:GetText(), "GS …")
  end)

  it("hides its block with the inspect window off", function()
    local ns, _, world = LoadPaperDoll()
    world:LoadInspect()
    world:AddPlayer("target", SECOND)
    Settings(ns).inspect = false
    world:OpenInspect("target")
    world:Ready("target")
    assertFalse(ns.PaperDoll.blocks.inspect.frame:IsShown())
  end)
end)
