-- Auras con contenedores nativos (AuraContainer): Blizzard pinta los datos secretos; el addon nunca los lee.
-- Reglas (técnica de HealBot/DandersFrames probada en 12.1):
--   * crear y activar (SetEnabled) solo fuera de combate: en combate es un error del cliente que pcall no captura;
--   * orden: CreateFrame → anclar → SetUnit → AddAuraGroup → SetEnabled al final;
--   * Show/Hide y SetUnit sí se permiten en combate (tras Show se llama a UpdateAllAuras);
--   * nunca se lee nada de los botones de aura ni se ramifica con su contenido.
local _, ns = ...

local Containers = { supported = nil, pending = {} }
ns.Containers = Containers

local function Layout(size)
  return {
    elementWidth = size, elementHeight = size, elementSpacing = 1, lineSpacing = 1, groupSpacing = 0,
    elementSpacingX = 1, elementSpacingY = 1, gapX = 0,
  }
end

local function DispelOptions()
  local options = { customDispelColorMap = ns.Media.DispelColorMap(ns.Styles.active.auras.dispelColors) }
  if Enum.CustomAuraButtonDispelTypeTextureStyle then
    options.style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset
  end
  return options
end

local function AddDispelTexture(auraButton, texture)
  if auraButton.AddDispelTypeTexture then
    auraButton:AddDispelTypeTexture(texture, DispelOptions())
  elseif auraButton.SetAuraBorder then
    auraButton:SetAuraBorder(texture, DispelOptions())
  end
end

local function DisableMouse(frame)
  if frame.SetMouseClickEnabled then
    frame:SetMouseClickEnabled(false)
  end
  if frame.SetMouseMotionEnabled then
    frame:SetMouseMotionEnabled(false)
  end
end

-- Icono + cuenta atrás + acumulaciones; los debuffs llevan además un borde con el color del tipo de dispel.
local function MakeIconInitializer(size, withDispelBorder)
  return function(auraButton)
    if auraButton.healsilusReady then
      return
    end
    local ok, failure = pcall(function()
      auraButton:SetSize(size, size)
      DisableMouse(auraButton)
      local icon = auraButton:CreateTexture(nil, "ARTWORK")
      icon:SetAllPoints(auraButton)
      icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      auraButton:SetIcon(icon)
      if auraButton.SetDurationCooldown then
        local cooldown = CreateFrame("Cooldown", nil, auraButton, "CooldownFrameTemplate")
        cooldown:SetAllPoints(auraButton)
        cooldown:SetReverse(true)
        cooldown:SetDrawEdge(false)
        if cooldown.SetHideCountdownNumbers then
          cooldown:SetHideCountdownNumbers(false)
        end
        local countdown = cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()
        if countdown then
          countdown:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(size * 0.6)), "OUTLINE")
        end
        auraButton:SetDurationCooldown(cooldown)
      end
      if auraButton.SetApplicationCount then
        local count = auraButton:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        count:SetPoint("BOTTOMRIGHT", auraButton, "BOTTOMRIGHT", 1, -1)
        auraButton:SetApplicationCount(count, {})
      end
      if withDispelBorder then
        local border = auraButton:CreateTexture(nil, "BACKGROUND")
        border:SetPoint("TOPLEFT", auraButton, "TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", auraButton, "BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(1, 1, 1, 1)
        AddDispelTexture(auraButton, border)
      end
      auraButton.healsilusReady = true
    end)
    if not ok then
      ns.RecordError("Containers:InitializeIcon", failure)
    end
  end
end

-- Bordes del anillo dentro del margen que deja la barra (UnitButton.BAR_INSET): arriba y abajo de lado a
-- lado, izquierda y derecha entre los dos. Cada uno: { punto, x, y, otro punto, x, y, medida fija }.
local function RingEdges(thickness)
  return {
    { "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0, "HEIGHT" },
    { "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0, "HEIGHT" },
    { "TOPLEFT", 0, -thickness, "BOTTOMLEFT", 0, thickness, "WIDTH" },
    { "TOPRIGHT", 0, -thickness, "BOTTOMRIGHT", 0, thickness, "WIDTH" },
  }
end

-- Un único "aura" de 1x1 que pinta un anillo con el color del debuff que puedes quitar alrededor de la
-- barra. Solo el borde: una textura que cubriera todo el botón se vería por la parte vacía de la barra de
-- vida (transparente) y la barra entera parecería llena de ese color. SetAuraBorder (clientes sin
-- AddDispelTypeTexture) solo admite una textura: ahí el aviso se queda en el borde de arriba.
local function MakeHighlightInitializer(unitButton)
  return function(auraButton)
    if auraButton.healsilusReady then
      return
    end
    local ok, failure = pcall(function()
      auraButton:SetSize(1, 1)
      DisableMouse(auraButton)
      local thickness = ns.UnitButton.BAR_INSET
      local edges = RingEdges(thickness)
      local edgeCount = auraButton.AddDispelTypeTexture and #edges or 1
      for position = 1, edgeCount do
        local edge = edges[position]
        local ring = auraButton:CreateTexture(nil, "ARTWORK")
        ring:SetPoint(edge[1], unitButton, edge[1], edge[2], edge[3])
        ring:SetPoint(edge[4], unitButton, edge[4], edge[5], edge[6])
        if edge[7] == "HEIGHT" then
          ring:SetHeight(thickness)
        else
          ring:SetWidth(thickness)
        end
        ring:SetColorTexture(1, 1, 1, 1)
        AddDispelTexture(auraButton, ring)
      end
      auraButton.healsilusReady = true
    end)
    if not ok then
      ns.RecordError("Containers:InitializeHighlight", failure)
    end
  end
end

-- Variante "barra": la textura cubre la parte llena de la barra de vida y la tiñe del color del debuff,
-- como hace HealBot en Forever (HealBot_ForeverFrames.lua:113).
local BAR_TINT_ALPHA = 0.75

local function MakeBarTintInitializer(unitButton)
  return function(auraButton)
    if auraButton.healsilusReady then
      return
    end
    local ok, failure = pcall(function()
      auraButton:SetSize(1, 1)
      DisableMouse(auraButton)
      local tint = auraButton:CreateTexture(nil, "ARTWORK")
      tint:SetAllPoints(unitButton.healsilus.healthBar:GetStatusBarTexture())
      tint:SetColorTexture(1, 1, 1, 1)
      tint:SetAlpha(BAR_TINT_ALPHA)
      AddDispelTexture(auraButton, tint)
      auraButton.healsilusReady = true
    end)
    if not ok then
      ns.RecordError("Containers:InitializeBarTint", failure)
    end
  end
end

-- Tapa del aviso de buff que falta (partida PvP, ver MissingBuffs:NativeMode). El juego solo la enseña en
-- quien lleva el buff y la pone encima del aviso: el aviso solo queda en quien no lo tiene.
--   * Aviso dentro de la barra ("window"): la tapa es una ventana a la propia barra, copias del fondo del
--     botón y del relleno de vida recortadas por una máscara al sitio del aviso, pintadas igual que la
--     barra (UnitButton.PaintCover). En quien lleva el buff no se ve nada.
--   * Aviso fuera del botón ("icon"): ahí detrás no hay barra que copiar; la tapa es el icono del buff que
--     lleva (lo pone el juego) sobre un cuadrado opaco.
local COVER_BACKGROUND = { 0.05, 0.05, 0.05, 1 }
local COVER_WINDOW_MASK = "Interface\\Buttons\\WHITE8X8"

function Containers.CoverMode(group)
  return Containers.Anchor(group).relativeTo == "BAR" and "window" or "icon"
end

local function BuildCoverWindow(auraButton, unitButton)
  local visual = unitButton.healsilus
  local window = auraButton:CreateMaskTexture()
  window:SetTexture(COVER_WINDOW_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  window:SetAllPoints(auraButton)
  local background = auraButton:CreateTexture(nil, "ARTWORK", nil, 0)
  background:SetAllPoints(unitButton)
  background:AddMaskTexture(window)
  local fill = auraButton:CreateTexture(nil, "ARTWORK", nil, 1)
  fill:SetAllPoints(visual.healthBar:GetStatusBarTexture())
  fill:AddMaskTexture(window)
  ns.UnitButton.AddCoverPatch(visual, background, fill)
end

local function BuildCoverIcon(auraButton)
  local background = auraButton:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints(auraButton)
  background:SetColorTexture(COVER_BACKGROUND[1], COVER_BACKGROUND[2], COVER_BACKGROUND[3], COVER_BACKGROUND[4])
  local icon = auraButton:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints(auraButton)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  auraButton:SetIcon(icon)
end

local function MakeCoverInitializer(unitButton, size, mode)
  return function(auraButton)
    if auraButton.healsilusReady then
      return
    end
    local ok, failure = pcall(function()
      auraButton:SetSize(size, size)
      DisableMouse(auraButton)
      if mode == "window" then
        BuildCoverWindow(auraButton, unitButton)
      else
        BuildCoverIcon(auraButton)
      end
      auraButton.healsilusReady = true
    end)
    if not ok then
      ns.RecordError("Containers:InitializeCover", failure)
    end
  end
end

-- El anclaje de cada grupo (posición, desplazamiento, dirección) se calcula en Core/StyleData.lua, que
-- también usan el aviso de buff que falta y la vista previa.
Containers.Anchor = ns.StyleData.AuraAnchor

-- Anillo y tinte de dispel: un único elemento de 1 × 1 en la esquina (su textura cubre la barra).
local TOPLEFT_GROUP = { position = "TOPLEFT", x = 0, y = 0, grow = "RIGHT" }

-- Colores de dispel como texto (los fija el inicializador de cada icono al crearlo).
local function DispelColorKey()
  local colors = ns.Styles.active.auras.dispelColors or {}
  local parts = {}
  for _, dispelType in ipairs(ns.Database.DISPEL_TYPES) do
    local color = colors[dispelType]
    if color then
      parts[#parts + 1] = string.format("%s=%.3f,%.3f,%.3f", dispelType, color.r, color.g, color.b)
    end
  end
  return table.concat(parts, ";")
end

-- Huella de lo que un contenedor ya creado no puede cambiar: grupo, filtro, cantidad, tamaño, orden,
-- hechizos vigilados y colores de dispel. Con la misma huella se reutiliza y solo se recoloca; si
-- cambia, hace falta uno nuevo (los marcos no se pueden destruir: crear de más los acumula).
function Containers.Signature(spec)
  local parts = { spec.key, spec.filter, tostring(spec.maxCount), tostring(spec.size), tostring(spec.sortMethod) }
  local spellIDs = spec.candidateFilters and spec.candidateFilters.includeSpellIDs
  if spellIDs then
    local sorted = {}
    for spellID in pairs(spellIDs) do
      sorted[#sorted + 1] = spellID
    end
    table.sort(sorted)
    parts[#parts + 1] = table.concat(sorted, ",")
  end
  if spec.dispelColors then
    parts[#parts + 1] = spec.dispelColors
  end
  -- La tapa del aviso de buff se hace al crear el icono: si cambia de forma, hace falta otra.
  if spec.coverMode then
    parts[#parts + 1] = spec.coverMode
  end
  return table.concat(parts, "|")
end

-- Posición, sentido de crecimiento y nivel: se pueden cambiar en un contenedor ya creado.
local function PlaceContainer(container, unitButton, spec)
  local anchor = Containers.Anchor(spec.group)
  local relativeFrame = anchor.relativeTo == "BUTTON" and unitButton or unitButton.healsilus.healthBar
  container:ClearAllPoints()
  container:SetPoint(anchor.point, relativeFrame, anchor.relativePoint, anchor.x, anchor.y)
  if container.SetFlowLayoutAnchorPoint then
    container:SetFlowLayoutAnchorPoint(anchor.point)
  end
  if container.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
    local horizontal = AnchorUtil.FlowDirection[anchor.horizontal]
    local vertical = AnchorUtil.FlowDirection[anchor.vertical]
    if horizontal ~= nil and vertical ~= nil then
      container:SetFlowLayoutGrowthDirection(horizontal, vertical)
    end
  end
  container:SetFrameLevel(unitButton:GetFrameLevel() + spec.levelOffset)
end

local function BuildContainer(unitButton, spec, signature)
  local container = CreateFrame("AuraContainer", nil, unitButton, "CustomAuraContainerTemplate")
  container:Hide()
  PlaceContainer(container, unitButton, spec)
  DisableMouse(container)
  container:SetUnit(unitButton.unit)
  local options = {
    maxFrameCount = spec.maxCount,
    initializeFrame = spec.initializer,
    layout = Layout(spec.size),
    candidateFilters = spec.candidateFilters,
    sortMethod = spec.sortMethod,
  }
  container:AddAuraGroup(spec.key, spec.filter, options)
  container:SetEnabled(true)
  container.healsilusSignature = signature
  return container
end

local function Retire(container)
  container:Hide()
  container:SetEnabled(false)
end

function Containers:IsSupported()
  if self.supported ~= nil then
    return self.supported
  end
  if InCombatLockdown() then
    return false
  end
  local ok, probe = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
  if not ok then
    ns.RecordError("AuraContainer", probe)
    self.supported = false
    return false
  end
  self.supported = probe ~= nil and type(probe.AddAuraGroup) == "function"
  if probe then
    probe:Hide()
  end
  return self.supported
end

function Containers:Detach(button)
  local built = button.healsilusAuras
  if not built then
    return
  end
  for _, container in pairs(built) do
    Retire(container)
  end
  button.healsilusAuras = nil
end

-- Qué contenedores necesita la barra según el perfil (qué se vigila) y el estilo activo (tamaño,
-- esquinas, colores y forma del aviso de dispel).
function Containers:Specs(button)
  local auras = ns.Profiles.active.auras
  local look = ns.Styles.active.auras
  local sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.UnitFrameDebuff
  local specs = {}
  if auras.hotsEnabled and auras.hotsMax > 0 then
    local spellIDs = ns.Spells:ExpandRanks(auras.hotSpellIDs)
    if next(spellIDs) then
      specs.hots = {
        key = "healsilusHots", filter = "HELPFUL|PLAYER", maxCount = auras.hotsMax, size = look.hots.iconSize,
        initializer = MakeIconInitializer(look.hots.iconSize, false), group = look.hots,
        levelOffset = 8, candidateFilters = { includeSpellIDs = spellIDs },
      }
    end
  end
  if auras.debuffsEnabled and auras.debuffsMax > 0 then
    local dispelColors = DispelColorKey()
    specs.debuffs = {
      key = "healsilusDebuffs", filter = auras.debuffsDispellableOnly and "HARMFUL|RAID" or "HARMFUL",
      maxCount = auras.debuffsMax, size = look.debuffs.iconSize, initializer = MakeIconInitializer(look.debuffs.iconSize, true),
      group = look.debuffs, levelOffset = 8, sortMethod = sortMethod, dispelColors = dispelColors,
    }
    if look.dispelMode ~= "BAR" then
      specs.highlight = {
        key = "healsilusDispel", filter = "HARMFUL|RAID", maxCount = 1, size = 1,
        initializer = MakeHighlightInitializer(button), group = TOPLEFT_GROUP,
        levelOffset = 1, sortMethod = sortMethod, dispelColors = dispelColors,
      }
    end
    if look.dispelMode ~= "RING" then
      specs.tint = {
        key = "healsilusDispelTint", filter = "HARMFUL|RAID", maxCount = 1, size = 1,
        initializer = MakeBarTintInitializer(button), group = TOPLEFT_GROUP,
        levelOffset = 3, sortMethod = sortMethod, dispelColors = dispelColors,
      }
    end
  end
  local cover = ns.MissingBuffs and ns.MissingBuffs:CoverInfo()
  if cover then
    local size = look.buffs.iconSize
    local mode = Containers.CoverMode(look.buffs)
    specs.buffCover = {
      key = "healsilusBuffCover", filter = "HELPFUL", maxCount = 1, size = size,
      initializer = MakeCoverInitializer(button, size, mode), group = look.buffs, levelOffset = 10,
      candidateFilters = { includeSpellIDs = cover.spellIDs }, coverMode = mode,
    }
  end
  return specs
end

function Containers:Attach(button)
  if not button.unit then
    return
  end
  if InCombatLockdown() then
    self.pending[button] = true
    return
  end
  self.pending[button] = nil
  if not self:IsSupported() then
    return
  end
  -- Los que no cambian de huella se quedan (solo se recolocan); los demás se crean de nuevo y los
  -- viejos se apagan.
  local previous = button.healsilusAuras or {}
  button.healsilusAuras = nil
  local built = {}
  local ok, failure = pcall(function()
    for name, spec in pairs(self:Specs(button)) do
      local signature = Containers.Signature(spec)
      local container = previous[name]
      if container and container.healsilusSignature == signature then
        previous[name] = nil
        PlaceContainer(container, button, spec)
        container:SetUnit(button.unit)
      else
        container = BuildContainer(button, spec, signature)
      end
      built[name] = container
    end
  end)
  for _, container in pairs(previous) do
    Retire(container)
  end
  if not ok then
    for _, container in pairs(built) do
      Retire(container)
    end
    ns.RecordError("Containers:Attach", failure)
    return
  end
  button.healsilusAuras = built
  self:UpdateVisibility(button)
end

function Containers:UpdateVisibility(button)
  local built = button.healsilusAuras
  if not built then
    return
  end
  -- Muertos y desconectados no enseñan iconos: su texto de estado puede ir donde estaban. La tapa del aviso
  -- de buff solo va mientras MissingBuffs la pide (ShowCover).
  for name, container in pairs(built) do
    local wanted = name ~= "buffCover" or button.healsilusCoverShown == true
    if button.unit and not button.healsilusState and wanted then
      container:Show()
      container:UpdateAllAuras()
    else
      container:Hide()
    end
  end
end

-- MissingBuffs pide o quita la tapa del aviso de buff (Show/Hide se permiten también en combate).
-- Solo se toca la tapa cuando cambia: MissingBuffs la pide en cada repaso de la barra.
function Containers:ShowCover(button, shown)
  local wanted = shown == true
  if button.healsilusCoverShown == wanted then
    return
  end
  button.healsilusCoverShown = wanted
  local cover = button.healsilusAuras and button.healsilusAuras.buffCover
  if not cover then
    return
  end
  if wanted and button.unit and not button.healsilusState then
    cover:Show()
    cover:UpdateAllAuras()
  else
    cover:Hide()
  end
end

function Containers:SetUnit(button, unit)
  local built = button.healsilusAuras
  if not built then
    if unit then
      self:Attach(button)
    end
    return
  end
  if unit then
    for key, container in pairs(built) do
      local ok, failure = pcall(container.SetUnit, container, unit)
      if not ok then
        container:Hide()
        built[key] = nil
        ns.RecordError("Containers:SetUnit", failure)
      end
    end
  end
  self:UpdateVisibility(button)
end

function Containers:RebuildAll()
  ns.CombatQueue:Run("auras", function()
    if not ns.UnitButton then
      return
    end
    for button in pairs(ns.UnitButton.buttons) do
      Containers:Attach(button)
    end
  end)
end

ns.Events:Register("COMBAT_ENDED", function()
  local pending = Containers.pending
  Containers.pending = {}
  for button in pairs(pending) do
    Containers:Attach(button)
  end
end)

-- Varios cambios seguidos (un deslizador, aplicar una plantilla) se juntan en una sola reconstrucción,
-- REBUILD_DELAY segundos después del último.
Containers.REBUILD_DELAY = 0.3
Containers.rebuildRequest = 0

function Containers:RebuildSoon()
  self.rebuildRequest = self.rebuildRequest + 1
  local request = self.rebuildRequest
  C_Timer.After(Containers.REBUILD_DELAY, function()
    if request == Containers.rebuildRequest then
      Containers:RebuildAll()
    end
  end)
end

local function Rebuild()
  Containers:RebuildSoon()
end
ns.Events:Register("PROFILE_CHANGED", Rebuild)
ns.Events:Register("STYLE_CHANGED", Rebuild)
ns.Events:Register("SPELLBOOK_UPDATED", Rebuild)
-- Del estilo solo importa la parte de auras; sin part (una plantilla entera) se rehace todo.
ns.Events:Register("SETTINGS_CHANGED", function(section, part)
  if section == "auras" or (section == "style" and (part == nil or part == "auras")) then
    Rebuild()
  end
end)
