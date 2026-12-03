local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertNil

local FILES = {
  "Core/Init.lua", "Locales/enUS.lua", "Core/Events.lua", "Core/CombatQueue.lua", "Core/Database.lua", "Core/StyleData.lua",
  "Data/Spells.lua", "Frames/Media.lua", "Auras/Containers.lua",
}

local CONTAINER_METHODS = {
  "Hide", "Show", "ClearAllPoints", "SetPoint", "SetFrameLevel", "SetMouseClickEnabled",
  "SetMouseMotionEnabled", "SetUnit", "AddAuraGroup", "SetEnabled", "UpdateAllAuras",
}

local function LoadContainers(options)
  options = options or {}
  local environment = Stubs.NewEnvironment({ spells = { [774] = { name = "Rejuvenecimiento" } } })
  local containers = {}
  environment.CreateColor = function(red, green, blue, alpha)
    return { r = red, g = green, b = blue, a = alpha }
  end
  local baseCreateFrame = environment.CreateFrame
  environment.CreateFrame = function(frameType, name, parent, template)
    if frameType ~= "AuraContainer" then
      return baseCreateFrame(frameType, name, parent, template)
    end
    if options.unsupported then
      error("unknown frame type AuraContainer")
    end
    local container = { calls = {} }
    for _, method in ipairs(CONTAINER_METHODS) do
      container[method] = function(self, ...)
        if method == "SetUnit" and options.failingUnit and (...) == options.failingUnit then
          error("bad unit")
        end
        self.calls[#self.calls + 1] = { method, ... }
      end
    end
    containers[#containers + 1] = container
    return container
  end
  local ns = Loader.Load(environment, FILES)
  local profile = ns.Database.DefaultProfile()
  profile.auras.hotSpellIDs = { [774] = true }
  ns.Profiles = { active = profile }
  ns.Styles = { active = ns.StyleData.DefaultStyle() }
  ns.UnitButton = { buttons = {}, BAR_INSET = 2 }
  return ns, environment, containers
end

-- Botón de aura falso: guarda cada textura creada con sus anclajes y medidas, y las que se registran
-- como textura de dispel. withoutDispelList: cliente que solo tiene SetAuraBorder.
local function FakeAuraButton(withoutDispelList)
  local auraButton = { textures = {}, dispelTextures = {} }
  function auraButton:SetSize() end
  function auraButton:SetMouseClickEnabled() end
  function auraButton:SetMouseMotionEnabled() end
  function auraButton:CreateTexture()
    local texture = { points = {} }
    function texture:SetPoint(point, relative, relativePoint, x, y)
      self.points[#self.points + 1] = { point, relative, relativePoint, x, y }
    end
    function texture:SetAllPoints(relative)
      self.allPoints = relative
    end
    function texture:SetHeight(height)
      self.height = height
    end
    function texture:SetWidth(width)
      self.width = width
    end
    function texture:SetColorTexture() end
    function texture:SetAlpha() end
    self.textures[#self.textures + 1] = texture
    return texture
  end
  local function Register(self, texture)
    self.dispelTextures[#self.dispelTextures + 1] = texture
  end
  if withoutDispelList then
    auraButton.SetAuraBorder = Register
  else
    auraButton.AddDispelTypeTexture = Register
  end
  return auraButton
end

local function FakeButton(unit)
  return {
    unit = unit,
    GetFrameLevel = function()
      return 5
    end,
    healsilus = { healthBar = {} },
  }
end

local function GroupCall(container)
  for _, call in ipairs(container.calls) do
    if call[1] == "AddAuraGroup" then
      return call
    end
  end
  return nil
end

local function MethodPosition(container, method)
  for position, call in ipairs(container.calls) do
    if call[1] == method then
      return position
    end
  end
  return nil
end

describe("Containers", function()
  it("builds HoT, debuff and dispel-highlight containers with the right filters", function()
    local ns = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local built = button.healsilusAuras
    local hots = GroupCall(built.hots)
    assertEquals(hots[3], "HELPFUL|PLAYER")
    assertEquals(hots[4].maxFrameCount, 3)
    assertEquals(hots[4].candidateFilters.includeSpellIDs, { [774] = true })
    assertEquals(GroupCall(built.debuffs)[3], "HARMFUL|RAID")
    assertEquals(GroupCall(built.debuffs)[4].maxFrameCount, 2)
    assertEquals(GroupCall(built.highlight)[3], "HARMFUL|RAID")
    assertEquals(GroupCall(built.highlight)[4].maxFrameCount, 1)
  end)

  it("follows the order the client requires and shows the containers afterwards", function()
    local ns = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    for _, container in pairs(button.healsilusAuras) do
      local unitAt = MethodPosition(container, "SetUnit")
      local groupAt = MethodPosition(container, "AddAuraGroup")
      local enabledAt = MethodPosition(container, "SetEnabled")
      local shownAt = MethodPosition(container, "Show")
      assertTrue(unitAt < groupAt and groupAt < enabledAt and enabledAt < shownAt)
    end
  end)

  it("marks dispellable debuffs with a ring, a tinted bar or both, as the style says", function()
    local ns = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    assertTrue(button.healsilusAuras.highlight ~= nil)
    assertNil(button.healsilusAuras.tint)
    ns.Styles.active.auras.dispelMode = "BAR"
    ns.Containers:Attach(button)
    assertNil(button.healsilusAuras.highlight)
    assertEquals(GroupCall(button.healsilusAuras.tint)[3], "HARMFUL|RAID")
    ns.Styles.active.auras.dispelMode = "BOTH"
    ns.Containers:Attach(button)
    assertTrue(button.healsilusAuras.highlight ~= nil and button.healsilusAuras.tint ~= nil)
  end)

  it("draws the dispel ring only in the margin around the bar, never over the empty part of the bar", function()
    local ns = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local auraButton = FakeAuraButton()
    GroupCall(button.healsilusAuras.highlight)[4].initializeFrame(auraButton)
    assertEquals(ns.Diagnostics.errors, {})
    assertEquals(#auraButton.dispelTextures, 4)
    local edges = {}
    for _, texture in ipairs(auraButton.dispelTextures) do
      assertNil(texture.allPoints)
      assertTrue(texture.points[1][2] == button and texture.points[2][2] == button)
      edges[#edges + 1] = {
        texture.points[1][1], texture.points[1][4], texture.points[1][5],
        texture.points[2][1], texture.points[2][4], texture.points[2][5],
        texture.height or 0, texture.width or 0,
      }
    end
    assertEquals(edges, {
      { "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0, 2, 0 },
      { "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0, 2, 0 },
      { "TOPLEFT", 0, -2, "BOTTOMLEFT", 0, 2, 0, 2 },
      { "TOPRIGHT", 0, -2, "BOTTOMRIGHT", 0, 2, 0, 2 },
    })
  end)

  it("keeps a single ring edge on clients that take only one dispel texture", function()
    local ns = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local auraButton = FakeAuraButton(true)
    GroupCall(button.healsilusAuras.highlight)[4].initializeFrame(auraButton)
    assertEquals(ns.Diagnostics.errors, {})
    assertEquals(#auraButton.textures, 1)
    assertEquals(#auraButton.dispelTextures, 1)
    assertNil(auraButton.textures[1].allPoints)
    assertEquals(auraButton.textures[1].height, 2)
  end)

  it("tints only the filled part of the health bar", function()
    local ns = LoadContainers()
    ns.Styles.active.auras.dispelMode = "BAR"
    local button = FakeButton("party1")
    local fill = {}
    button.healsilus.healthBar.GetStatusBarTexture = function()
      return fill
    end
    ns.Containers:Attach(button)
    local auraButton = FakeAuraButton()
    GroupCall(button.healsilusAuras.tint)[4].initializeFrame(auraButton)
    assertEquals(ns.Diagnostics.errors, {})
    assertEquals(#auraButton.dispelTextures, 1)
    assertTrue(auraButton.dispelTextures[1].allPoints == fill)
  end)

  it("places HoT and debuff icons in the corners chosen by the style", function()
    local ns = LoadContainers()
    ns.Styles.active.auras.hots = ns.StyleData.AuraGroup("TOPLEFT", 14)
    ns.Styles.active.auras.debuffs = ns.StyleData.AuraGroup("BOTTOMRIGHT", 14)
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local function PointCall(container)
      for _, call in ipairs(container.calls) do
        if call[1] == "SetPoint" then
          return { call[2], call[4], call[5], call[6] }
        end
      end
    end
    assertEquals(PointCall(button.healsilusAuras.hots), { "TOPLEFT", "TOPLEFT", 1, -1 })
    assertEquals(PointCall(button.healsilusAuras.debuffs), { "BOTTOMRIGHT", "BOTTOMRIGHT", -1, 1 })
  end)

  it("places icons outside the bar, anchored to the whole button, when the style asks for a side", function()
    local ns = LoadContainers()
    ns.Styles.active.auras.hots = ns.StyleData.AuraGroup("BELOW", 14)
    ns.Styles.active.auras.debuffs = ns.StyleData.AuraGroup("OUTSIDE_RIGHT", 14)
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local function PointCall(container)
      for _, call in ipairs(container.calls) do
        if call[1] == "SetPoint" then
          return call
        end
      end
    end
    local hots = PointCall(button.healsilusAuras.hots)
    assertTrue(hots[3] == button)
    assertEquals({ hots[2], hots[4], hots[5], hots[6] }, { "TOPLEFT", "BOTTOMLEFT", 0, -3 })
    local debuffs = PointCall(button.healsilusAuras.debuffs)
    assertTrue(debuffs[3] == button)
    assertEquals({ debuffs[2], debuffs[4], debuffs[5], debuffs[6] }, { "TOPLEFT", "TOPRIGHT", 3, 0 })
  end)

  it("grows icons away from the bar on each side and towards the center in corners", function()
    local ns = LoadContainers()
    local function Growth(position)
      local anchor = ns.Containers.Anchor(ns.StyleData.AuraGroup(position, 14))
      return { anchor.relativeTo, anchor.horizontal, anchor.vertical }
    end
    assertEquals(Growth("ABOVE"), { "BUTTON", "Right", "Up" })
    assertEquals(Growth("BELOW"), { "BUTTON", "Right", "Down" })
    assertEquals(Growth("OUTSIDE_LEFT"), { "BUTTON", "Left", "Down" })
    assertEquals(Growth("OUTSIDE_RIGHT"), { "BUTTON", "Right", "Down" })
    assertEquals(Growth("TOPRIGHT"), { "BAR", "Left", "Down" })
    assertEquals(Growth("BOTTOMLEFT"), { "BAR", "Right", "Up" })
    for position in pairs(ns.Database.ENUMS.position) do
      assertTrue(ns.Containers.Anchor(ns.StyleData.AuraGroup(position, 14)).point ~= nil, position)
    end
  end)

  it("moves each group by the chosen offset and grows it the chosen way", function()
    local ns = LoadContainers()
    local group = { position = "CENTER", x = 5, y = -2, iconSize = 14, grow = "LEFT" }
    local anchor = ns.Containers.Anchor(group)
    assertEquals({ anchor.relativeTo, anchor.point, anchor.x, anchor.y, anchor.horizontal }, { "BAR", "CENTER", 5, -2, "Left" })
    group.position, group.x, group.y = "TOPLEFT", 2, 0
    anchor = ns.Containers.Anchor(group)
    assertEquals({ anchor.x, anchor.y, anchor.vertical }, { 3, -1, "Down" })
    -- Encima de la barra creciendo a la izquierda: empieza en la esquina derecha.
    group.position, group.x, group.y = "ABOVE", 0, 4
    anchor = ns.Containers.Anchor(group)
    assertEquals({ anchor.point, anchor.relativePoint, anchor.y, anchor.horizontal }, { "BOTTOMRIGHT", "TOPRIGHT", 7, "Left" })
  end)

  it("uses the plain harmful filter when every debuff should be shown", function()
    local ns = LoadContainers()
    ns.Profiles.active.auras.debuffsDispellableOnly = false
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    assertEquals(GroupCall(button.healsilusAuras.debuffs)[3], "HARMFUL")
  end)

  it("skips the HoT container when HoTs are off or the list is empty", function()
    local ns = LoadContainers()
    ns.Profiles.active.auras.hotSpellIDs = {}
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    assertNil(button.healsilusAuras.hots)
    ns.Profiles.active.auras.hotSpellIDs = { [774] = true }
    ns.Profiles.active.auras.hotsEnabled = false
    ns.Containers:Attach(button)
    assertNil(button.healsilusAuras.hots)
  end)

  it("never creates containers in combat and builds them when combat ends", function()
    local ns, environment, containers = LoadContainers()
    environment.__state.inCombat = true
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    assertEquals(#containers, 0)
    assertTrue(ns.Containers.pending[button])
    environment.__state.inCombat = false
    environment.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(button.healsilusAuras ~= nil)
    assertNil(ns.Containers.pending[button])
  end)

  it("hides a container whose unit change fails and records the error", function()
    local ns = LoadContainers({ failingUnit = "raid40" })
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    ns.Containers:SetUnit(button, "raid40")
    assertNil(button.healsilusAuras.hots)
    assertEquals(ns.Diagnostics.errors[1].context, "Containers:SetUnit")
  end)

  it("records an unsupported client and builds nothing", function()
    local ns = LoadContainers({ unsupported = true })
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    assertNil(button.healsilusAuras)
    assertEquals(ns.Diagnostics.errors[1].context, "AuraContainer")
  end)
end)

-- Partida PvP con la Marca secreta (Auras/MissingBuffs.lua, NativeMode): un contenedor de la Marca, en el
-- sitio y del tamaño del aviso de buff que falta y por encima de él, que la tapa en quien la lleva.
local function LastCall(container, first, second)
  local found
  for _, call in ipairs(container.calls) do
    if call[1] == first or call[1] == second then
      found = call[1]
    end
  end
  return found
end

describe("Containers cover for the missing-buff mark", function()
  local function WithCover(ns)
    ns.MissingBuffs = {
      CoverInfo = function()
        return { label = "Marca de lo Salvaje", spellIDs = { [1126] = true, [21849] = true } }
      end,
    }
  end

  it("builds a one-icon container of the watched Mark over the mark, hidden until asked", function()
    local ns = LoadContainers()
    WithCover(ns)
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local cover = button.healsilusAuras.buffCover
    local group = GroupCall(cover)
    assertEquals(group[3], "HELPFUL")
    assertEquals(group[4].maxFrameCount, 1)
    assertEquals(group[4].candidateFilters.includeSpellIDs, { [1126] = true, [21849] = true })
    assertEquals(group[4].layout.elementWidth, ns.Styles.active.auras.buffs.iconSize)
    assertEquals(LastCall(cover, "Show", "Hide"), "Hide")
    assertEquals(LastCall(button.healsilusAuras.hots, "Show", "Hide"), "Show")
  end)

  it("shows the cover only while the native mark is on and keeps that through updates", function()
    local ns = LoadContainers()
    WithCover(ns)
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local cover = button.healsilusAuras.buffCover
    ns.Containers:ShowCover(button, true)
    assertEquals(LastCall(cover, "Show", "Hide"), "Show")
    ns.Containers:UpdateVisibility(button)
    assertEquals(LastCall(cover, "Show", "Hide"), "Show")
    ns.Containers:ShowCover(button, false)
    ns.Containers:UpdateVisibility(button)
    assertEquals(LastCall(cover, "Show", "Hide"), "Hide")
  end)

  it("paints the buff's own icon on an opaque square over a mark outside the button", function()
    local ns, _, containers = LoadContainers()
    WithCover(ns)
    ns.Styles.active.auras.buffs.position = "OUTSIDE_LEFT"
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local options = GroupCall(button.healsilusAuras.buffCover)[4]
    local auraButton = FakeAuraButton()
    auraButton.textures = {}
    function auraButton:CreateTexture()
      local texture = { points = {} }
      function texture:SetAllPoints(relative)
        self.allPoints = relative
      end
      function texture:SetColorTexture(red, green, blue, alpha)
        self.color = { red, green, blue, alpha }
      end
      function texture:SetTexCoord() end
      self.textures[#self.textures + 1] = texture
      return texture
    end
    function auraButton:SetIcon(texture)
      self.icon = texture
    end
    options.initializeFrame(auraButton)
    assertEquals(ns.Diagnostics.errors, {})
    assertEquals(#auraButton.textures, 2)
    assertTrue(auraButton.textures[1].allPoints == auraButton)
    assertTrue(auraButton.textures[2].allPoints == auraButton)
    assertEquals(auraButton.textures[1].color[4], 1)
    -- El icono lo pone el juego: el del buff que lleva, no un visto.
    assertTrue(auraButton.icon == auraButton.textures[2])
    assertTrue(#containers > 0)
  end)

  -- Con el aviso dentro de la barra, la tapa es una ventana a la propia barra (fondo y relleno recortados
  -- al sitio del aviso): en quien lleva el buff no se ve nada, ni icono ni cuadrado.
  it("covers a mark inside the bar with a window onto the bar itself, not with an icon", function()
    local ns = LoadContainers()
    WithCover(ns)
    local patches = {}
    ns.UnitButton.AddCoverPatch = function(visual, background, fill)
      patches[#patches + 1] = { visual = visual, background = background, fill = fill }
    end
    local fillTexture = {}
    local button = FakeButton("party1")
    button.healsilus.healthBar = { GetStatusBarTexture = function()
      return fillTexture
    end }
    ns.Containers:Attach(button)
    local options = GroupCall(button.healsilusAuras.buffCover)[4]
    local auraButton = FakeAuraButton()
    auraButton.textures, auraButton.masks = {}, {}
    function auraButton:CreateTexture(_, layer, _, sublevel)
      local texture = { layer = layer, sublevel = sublevel, masks = {} }
      function texture:SetAllPoints(relative)
        self.allPoints = relative
      end
      function texture:AddMaskTexture(mask)
        self.masks[#self.masks + 1] = mask
      end
      function texture:SetTexCoord() end
      self.textures[#self.textures + 1] = texture
      return texture
    end
    function auraButton:CreateMaskTexture()
      local mask = {}
      function mask:SetTexture(file, horizontalWrap, verticalWrap)
        self.file, self.wrap = file, { horizontalWrap, verticalWrap }
      end
      function mask:SetAllPoints(relative)
        self.allPoints = relative
      end
      self.masks[#self.masks + 1] = mask
      return mask
    end
    function auraButton:SetIcon(texture)
      self.icon = texture
    end
    options.initializeFrame(auraButton)
    assertEquals(ns.Diagnostics.errors, {})
    assertNil(auraButton.icon)
    assertEquals(#auraButton.masks, 1)
    local window = auraButton.masks[1]
    assertTrue(window.allPoints == auraButton)
    assertEquals(window.wrap, { "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE" })
    assertEquals(#patches, 1)
    assertTrue(patches[1].visual == button.healsilus)
    assertTrue(patches[1].background.allPoints == button)
    assertTrue(patches[1].fill.allPoints == fillTexture)
    assertTrue(patches[1].background.masks[1] == window)
    assertTrue(patches[1].fill.masks[1] == window)
    assertTrue(patches[1].background.sublevel < patches[1].fill.sublevel)
  end)

  it("keeps the icon cover for a mark outside the button and rebuilds when the mark moves", function()
    local ns = LoadContainers()
    WithCover(ns)
    ns.Styles.active.auras.buffs.position = "ABOVE"
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local outside = button.healsilusAuras.buffCover
    local auraButton = FakeAuraButton()
    function auraButton:SetIcon(texture)
      self.icon = texture
    end
    function auraButton:CreateTexture()
      local texture = {}
      function texture:SetAllPoints() end
      function texture:SetColorTexture() end
      function texture:SetTexCoord() end
      return texture
    end
    GroupCall(outside)[4].initializeFrame(auraButton)
    assertTrue(auraButton.icon ~= nil)
    ns.Styles.active.auras.buffs.position = "BOTTOM"
    ns.Containers:Attach(button)
    assertTrue(button.healsilusAuras.buffCover ~= outside)
  end)

  it("builds no cover when no buff is watched on everyone", function()
    local ns = LoadContainers()
    ns.MissingBuffs = {
      CoverInfo = function()
        return nil
      end,
    }
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    assertNil(button.healsilusAuras.buffCover)
    ns.Containers:ShowCover(button, true)
  end)
end)

local function LastEnabled(container)
  local enabled
  for _, call in ipairs(container.calls) do
    if call[1] == "SetEnabled" then
      enabled = call[2]
    end
  end
  return enabled
end

describe("Containers reuse", function()
  it("keeps a container whose content is the same and only moves it", function()
    local ns, _, containers = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local created = #containers
    local hots = button.healsilusAuras.hots
    ns.Styles.active.auras.hots.x = 4
    ns.Styles.active.auras.hots.position = "BOTTOMLEFT"
    ns.Containers:Attach(button)
    assertEquals(#containers, created)
    assertTrue(button.healsilusAuras.hots == hots)
    assertEquals(LastEnabled(hots), true)
    local lastPoint
    for _, call in ipairs(hots.calls) do
      if call[1] == "SetPoint" then
        lastPoint = call[2]
      end
    end
    assertEquals(lastPoint, "BOTTOMLEFT")
  end)

  it("builds a new container when the icon size changes and switches the old one off", function()
    local ns, _, containers = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local created = #containers
    local oldHots, oldDebuffs = button.healsilusAuras.hots, button.healsilusAuras.debuffs
    ns.Styles.active.auras.hots.iconSize = 20
    ns.Containers:Attach(button)
    assertEquals(#containers, created + 1)
    assertTrue(button.healsilusAuras.hots ~= oldHots)
    assertEquals(LastEnabled(oldHots), false)
    assertTrue(button.healsilusAuras.debuffs == oldDebuffs)
  end)

  it("builds new debuff containers when a dispel colour changes", function()
    local ns = LoadContainers()
    local button = FakeButton("party1")
    ns.Containers:Attach(button)
    local oldHots, oldDebuffs = button.healsilusAuras.hots, button.healsilusAuras.debuffs
    ns.Styles.active.auras.dispelColors.Magic = { r = 1, g = 0, b = 1 }
    ns.Containers:Attach(button)
    assertTrue(button.healsilusAuras.hots == oldHots)
    assertTrue(button.healsilusAuras.debuffs ~= oldDebuffs)
  end)

  it("joins quick changes into a single rebuild after the last one", function()
    local ns, environment = LoadContainers()
    local rebuilds = 0
    ns.Containers.RebuildAll = function()
      rebuilds = rebuilds + 1
    end
    ns.Events:Fire("SETTINGS_CHANGED", "style", "auras")
    ns.Events:Fire("SETTINGS_CHANGED", "style", "auras")
    ns.Events:Fire("SETTINGS_CHANGED", "auras")
    assertEquals(rebuilds, 0)
    assertEquals(environment.__state.timers[1].delay, ns.Containers.REBUILD_DELAY)
    environment.__runTimers()
    assertEquals(rebuilds, 1)
  end)

  it("leaves the auras alone when another part of the style changes", function()
    local ns, environment = LoadContainers()
    local rebuilds = 0
    ns.Containers.RebuildAll = function()
      rebuilds = rebuilds + 1
    end
    for _, part in ipairs({ "bar", "text", "layout", "power", "role", "aggro" }) do
      ns.Events:Fire("SETTINGS_CHANGED", "style", part)
    end
    assertEquals(#environment.__state.timers, 0)
    ns.Events:Fire("SETTINGS_CHANGED", "style")
    environment.__runTimers()
    assertEquals(rebuilds, 1)
  end)
end)
