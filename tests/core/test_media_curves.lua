local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadMedia()
  local environment = Stubs.NewEnvironment()
  environment.CreateColor = function(red, green, blue, alpha)
    return { r = red, g = green, b = blue, a = alpha }
  end
  local ns = Loader.LoadAddons(environment, { "Arsilus/Frames/Media.lua", "Arsilus/Frames/Curves.lua" }).core
  return ns, environment
end

describe("Media", function()
  it("maps texture keys to paths and falls back to the Blizzard bar", function()
    local ns = LoadMedia()
    assertEquals(ns.Media.Texture("FLAT"), "Interface\\Buttons\\WHITE8X8")
    assertEquals(ns.Media.Texture("UNKNOWN"), "Interface\\TargetingFrame\\UI-StatusBar")
  end)

  it("gives power colors from PowerBarColor or its own, with its lighter mana always and mana when unknown", function()
    local ns, environment = LoadMedia()
    assertEquals(ns.Media.PowerColor("RAGE"), { r = 1, g = 0, b = 0 })
    assertEquals(ns.Media.PowerColor("ENERGY"), { r = 1, g = 1, b = 0 })
    assertEquals(ns.Media.PowerColor(nil), { r = 0.3, g = 0.55, b = 1 })
    assertEquals(ns.Media.PowerColor("UNKNOWN_POWER"), { r = 0.3, g = 0.55, b = 1 })
    environment.PowerBarColor = { MANA = { r = 0, g = 0, b = 1 }, RAGE = { r = 0.9, g = 0, b = 0 } }
    assertEquals(ns.Media.PowerColor("RAGE"), { r = 0.9, g = 0, b = 0 })
    assertTrue(ns.Media.PowerColor("MANA") == ns.Media.MANA_COLOR)
    assertEquals(ns.Media.PowerColor("ENERGY"), { r = 1, g = 1, b = 0 })
  end)

  it("reads class colors from C_ClassColor, then RAID_CLASS_COLORS, then a fallback", function()
    local ns, environment = LoadMedia()
    environment.RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 } }
    assertEquals({ ns.Media.ClassColor("DRUID") }, { 1, 0.49, 0.04 })
    ns, environment = LoadMedia()
    environment.RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 } }
    environment.C_ClassColor = {
      GetClassColor = function()
        return { r = 0.5, g = 0.5, b = 0.5 }
      end,
    }
    assertEquals({ ns.Media.ClassColor("DRUID") }, { 0.5, 0.5, 0.5 })
    environment.C_ClassColor = nil
    assertEquals({ ns.Media.ClassColor(nil) }, { 0.3, 0.7, 0.3 })
    assertEquals({ ns.Media.ClassColor("MAGE") }, { 0.3, 0.7, 0.3 })
  end)

  it("asks the client for each class color once", function()
    local ns, environment = LoadMedia()
    local asked = 0
    environment.C_ClassColor = {
      GetClassColor = function(classToken)
        asked = asked + 1
        if classToken == "DRUID" then
          return { r = 1, g = 0.49, b = 0.04 }
        end
        return nil
      end,
    }
    for _ = 1, 3 do
      assertEquals({ ns.Media.ClassColor("DRUID") }, { 1, 0.49, 0.04 })
    end
    assertEquals(asked, 1)
    -- Una clase sin color no se guarda: se vuelve a preguntar.
    ns.Media.ClassColor("UNKNOWN")
    ns.Media.ClassColor("UNKNOWN")
    assertEquals(asked, 3)
  end)
end)

describe("Media fonts and shared media", function()
  it("resolves built-in fonts and falls back to the default font", function()
    local ns = LoadMedia()
    assertEquals(ns.Media.Font("ARIALN"), "Fonts\\ARIALN.TTF")
    assertEquals(ns.Media.Font("Unknown"), ns.Media.DEFAULT_FONT)
  end)

  -- Compañeros rusos: en un cliente que no es ruso, FRIZQT__, MORPHEUS y SKURRI no traen letras cirílicas y su
  -- nombre no se veía. Cada fuente propia y la de serie tienen que enseñar el cirílico y las tildes y la eñe.
  it("shows Cyrillic and Spanish letters with every built-in font and the default one", function()
    local ns = LoadMedia()
    for _, key in ipairs(ns.Media.FONT_ORDER) do
      for _, name in ipairs({ "Владимир", "Íñigo", "Gromash" }) do
        assertTrue(Stubs.FontShows(ns.Media.Font(key), name), key .. " " .. name)
      end
    end
    assertTrue(Stubs.FontShows(ns.Media.DEFAULT_FONT, "Владимир"))
    assertTrue(Stubs.FontShows(ns.Media.Font("Unknown"), "Владимир"))
  end)

  it("swaps a shared media font without Cyrillic for its Cyrillic twin and keeps any other one", function()
    local ns, environment = LoadMedia()
    local fonts = {
      ["Friz Quadrata TT"] = "Fonts\\FRIZQT__.TTF",
      ["Skurri"] = "Fonts\\skurri.ttf",
      ["Expressway"] = "Interface\\AddOns\\Shared\\Expressway.ttf",
    }
    environment.LibStub = function()
      return {
        Fetch = function(_, _, key)
          return fonts[key]
        end,
      }
    end
    assertEquals(ns.Media.Font("Friz Quadrata TT"), "Fonts\\FRIZQT___CYR.TTF")
    assertEquals(ns.Media.Font("Skurri"), "Fonts\\SKURRI_CYR.TTF")
    assertTrue(Stubs.FontShows(ns.Media.Font("Friz Quadrata TT"), "Владимир"))
    assertEquals(ns.Media.Font("Expressway"), "Interface\\AddOns\\Shared\\Expressway.ttf")
  end)

  it("uses LibSharedMedia textures and fonts when another addon loaded it", function()
    local ns, environment = LoadMedia()
    local media = {
      statusbar = { ["Smooth"] = "Interface\\AddOns\\Shared\\Smooth" },
      font = { ["Expressway"] = "Interface\\AddOns\\Shared\\Expressway.ttf" },
    }
    environment.LibStub = function(name, silent)
      assertEquals(name, "LibSharedMedia-3.0")
      assertTrue(silent)
      return {
        Fetch = function(_, kind, key)
          return media[kind][key]
        end,
        List = function(_, kind)
          local names = {}
          for key in pairs(media[kind]) do
            names[#names + 1] = key
          end
          return names
        end,
      }
    end
    assertEquals(ns.Media.Texture("Smooth"), "Interface\\AddOns\\Shared\\Smooth")
    assertEquals(ns.Media.Font("Expressway"), "Interface\\AddOns\\Shared\\Expressway.ttf")
    local values = {}
    for _, option in ipairs(ns.Media.TextureOptions()) do
      values[#values + 1] = option.value
    end
    assertEquals(values, { "BLIZZARD", "RAID", "FLAT", "Smooth" })
  end)
end)

describe("Curves", function()
  it("reports support only when every curve API exists", function()
    local ns, environment = LoadMedia()
    assertFalse(ns.Curves.IsSupported())
    Stubs.InstallCurveApi(environment)
    assertTrue(ns.Curves.IsSupported())
  end)

  it("maps health fraction to 0-100 for the percent text", function()
    local ns, environment = LoadMedia()
    Stubs.InstallCurveApi(environment)
    assertEquals(ns.Curves:Percent().points, { { 0, 0 }, { 1, 100 } })
  end)
end)
