local Harness = require("harness")
local GameWorld = require("game_world")
local FakeFrames = require("fake_frames")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

-- Pestañas de dos columnas de la curación (Buffs y Debuffs), abiertas en el mundo de punta a punta con los seis addons.
-- Los textos falsos (tests/lib/fake_frames.lua) miden su alto con su ancho y el largo de su texto, como el cliente:
-- así se comprueba que ningún texto se sale de su columna ni pisa al de debajo, en inglés y en español.

local LOCALES = { "enUS", "esES" }

-- La pestaña se construyó sin fallos (los de otras pestañas, que la ventana también construye, no cuentan aquí).
local function AssertTabBuilt(game, key)
  for _, message in ipairs(game:Errors()) do
    assertTrue(not string.find(message, "Config:tab:" .. key .. ":", 1, true), message)
  end
end

-- La ventana de opciones abierta en la pestaña key, con el cliente en ese idioma.
local function OpenTab(locale, key)
  local game = GameWorld.New()
  game.environment.__state.locale = locale
  local addons = game:Start(GameWorld.FOLDERS, {})
  game:Command("")
  addons.core.Config:SelectTab(key)
  AssertTabBuilt(game, key)
  return addons.healing, addons.core
end

-- Punto de un control colocado por una columna: TOPLEFT del panel, con x e y.
local function Place(region)
  assertEquals(#region.points, 1, "a single point")
  local point = region.points[1]
  assertEquals(point.point, "TOPLEFT")
  return point.x, point.y
end

local function TextHeight(text)
  return text:GetStringHeight()
end

-- Arriba y abajo de lo que se ve de un control en una columna. Casilla (18 px) y cuadro de color (22 px) llevan el
-- texto centrado a su derecha; un deslizador, su texto, 4 px y la barra de 16; una nota, solo su texto.
local function Extent(control, y)
  if control.kind == "CheckButton" then
    local labelHeight = TextHeight(control.label)
    return math.max(y, y - 9 + labelHeight / 2), math.min(y - 18, y - 9 - labelHeight / 2)
  end
  if control.label then
    local labelHeight = TextHeight(control.label)
    return math.max(y, y - 11 + labelHeight / 2), math.min(y - 22, y - 11 - labelHeight / 2)
  end
  if control.slider then
    local label = control.slider.points[1].relativeTo
    return y, y - TextHeight(label) - 4 - 16
  end
  return y, y - TextHeight(control)
end

-- Cada control de una columna acaba por encima de donde empieza el siguiente. Devuelve el final de la columna.
local function AssertStacked(stack, extra)
  local bottom
  for position, control in ipairs(stack.controls) do
    local _, y = Place(control)
    local top, controlBottom = Extent(control, y)
    if extra and extra[control] then
      top, controlBottom = extra[control](y, top, controlBottom)
    end
    if bottom then
      assertTrue(top < bottom, "control " .. position .. " starts below the one above")
    end
    bottom = controlBottom
  end
  return bottom
end

-- Ancho que ocupa un texto: el suyo si lo tiene (se parte en líneas dentro de él) o, sin ancho, todo su largo en una
-- línea.
local function DrawnWidth(text)
  local width = text:GetWidth()
  if width and width > 0 then
    return width
  end
  return FakeFrames.TextWidth(text)
end

-- Ancho que ocupa una casilla con su texto.
local function CheckboxWidth(checkbox)
  return 18 + 8 + DrawnWidth(checkbox.label)
end

describe("The Buffs tab", function()
  it("keeps the left column, the note and its options apart and puts the list below both columns", function()
    for _, locale in ipairs(LOCALES) do
      local ns, core = OpenTab(locale, "buffs")
      local TabBuffs, Widgets = ns.TabBuffs, ns.Widgets
      local panelWidth, panelHeight = core.Config.SIZE.content[1], core.Config.SIZE.content[2]
      -- A lo ancho: las casillas, el color y el deslizador caben en la columna de la izquierda, que acaba antes de
      -- la de la derecha; lo de la derecha cabe hasta el borde del panel.
      local left = TabBuffs.options.controls
      assertTrue(CheckboxWidth(left[1]) <= TabBuffs.LEFT_WIDTH, locale .. ": warn label fits")
      assertTrue(CheckboxWidth(left[2]) <= TabBuffs.LEFT_WIDTH, locale .. ": color bar label fits")
      assertTrue(Widgets.SWATCH_SIZE + 8 + DrawnWidth(left[3].label) <= TabBuffs.LEFT_WIDTH, locale .. ": color label fits")
      assertTrue(left[4]:GetWidth() <= TabBuffs.LEFT_WIDTH, locale .. ": slider fits")
      assertTrue(TabBuffs.LEFT_WIDTH < TabBuffs.RIGHT_X)
      local rightWidth = panelWidth - TabBuffs.RIGHT_X
      assertEquals(TabBuffs.help:GetWidth(), rightWidth)
      assertTrue(CheckboxWidth(TabBuffs.overrideCheckbox) <= rightWidth, locale .. ": override label fits")
      for kind, label in pairs(TabBuffs.clickLabels) do
        local button = TabBuffs.clickButtons[kind]
        assertTrue(DrawnWidth(label) + 8 + button:GetWidth() <= rightWidth, locale .. ": " .. kind .. " row fits")
      end
      -- A lo alto: la nota mide sus líneas y la casilla de debajo empieza donde acaba la nota.
      local _, helpY = Place(TabBuffs.help)
      local _, overrideY = Place(TabBuffs.overrideCheckbox)
      assertTrue(TextHeight(TabBuffs.help) > Widgets.LINE_HEIGHT, locale .. ": the note takes several lines")
      assertEquals(overrideY, helpY - TextHeight(TabBuffs.help) - Widgets.NOTE_GAP)
      -- Cada fila de una columna, debajo de la anterior: la de los clics lleva su botón centrado en el texto.
      local buttonRows = {}
      for kind, label in pairs(TabBuffs.clickLabels) do
        local button = TabBuffs.clickButtons[kind]
        buttonRows[label] = function(y, top, bottom)
          local center = y - TextHeight(label) / 2
          return math.max(top, center + button:GetHeight() / 2), math.min(bottom, center - button:GetHeight() / 2)
        end
      end
      local leftBottom = AssertStacked(TabBuffs.options)
      local rightBottom = AssertStacked(TabBuffs.clicks, buttonRows)
      -- La lista empieza debajo de las dos y sus filas caben en el panel.
      local _, titleY = Place(TabBuffs.listTitle)
      assertTrue(titleY < math.min(leftBottom, rightBottom), locale .. ": list title below both columns")
      assertTrue(TabBuffs.listTop < titleY - TextHeight(TabBuffs.listTitle), locale .. ": rows below the title")
      assertTrue(TabBuffs.listTop - Widgets.MAX_LIST_ROWS * 25 >= -panelHeight, locale .. ": a full list fits")
    end
  end)

  it("moves the options under the note down when the note takes more lines", function()
    local ns = OpenTab("enUS", "buffs")
    local short = ns.TabBuffs.help
    local _, shortY = Place(ns.TabBuffs.overrideCheckbox)
    -- Otra ventana con una nota del doble de larga: la casilla de debajo baja lo que crece la nota.
    local game = GameWorld.New()
    local addons = game:Start(GameWorld.FOLDERS, {})
    local L = addons.healing.L
    L.BUFFS_HELP = L.BUFFS_HELP .. " " .. L.BUFFS_HELP
    game:Command("")
    addons.core.Config:SelectTab("buffs")
    AssertTabBuilt(game, "buffs")
    local TabBuffs = addons.healing.TabBuffs
    local _, longY = Place(TabBuffs.overrideCheckbox)
    local growth = TextHeight(TabBuffs.help) - TextHeight(short)
    assertTrue(growth > 0)
    assertEquals(longY, shortY - growth)
  end)
end)

describe("The Debuffs tab", function()
  it("keeps the left column clear of the right one and the dispel types below it", function()
    for _, locale in ipairs(LOCALES) do
      local ns = OpenTab(locale, "debuffs")
      local TabDebuffs = ns.TabDebuffs
      local appearanceX = Place(TabDebuffs.appearance.controls[1])
      for _, control in ipairs(TabDebuffs.stack.controls) do
        if control.kind == "CheckButton" then
          assertTrue(CheckboxWidth(control) < appearanceX, locale .. ": checkbox label stays left")
        else
          assertTrue(control:GetWidth() < appearanceX, locale .. ": slider stays left")
        end
      end
      local leftBottom = AssertStacked(TabDebuffs.stack)
      -- El título de los tipos va encima de sus filas y debajo de lo que se ve de la columna.
      assertTrue(TabDebuffs.rowsTop + 26 < leftBottom, locale .. ": types title below the left column")
    end
  end)
end)

describe("The Clicks tab", function()
  -- La ayuda habla también de los rangos: no puede bajar hasta los títulos de los botones del ratón.
  it("keeps the help above the mouse button headers", function()
    for _, locale in ipairs(LOCALES) do
      local ns = OpenTab(locale, "clicks")
      local _, helpY = Place(ns.TabClicks.help)
      local _, headerY = Place(ns.TabClicks.headers[1])
      assertTrue(helpY - TextHeight(ns.TabClicks.help) > headerY, locale .. ": help above the headers")
    end
  end)
end)
