-- Botones de objeto de las ventanas de bolsas.
-- Vivos: los de Blizzard (ContainerFrameItemButtonTemplate), con todo lo de siempre: usar, arrastrar,
-- vender, equipar, partir montones, enfriamiento y tooltip. Cada uno es de un hueco fijo: cuelga de un
-- marco por bolsa con el número de la bolsa como ID y lleva el hueco como su propio ID, como Bagnon (la
-- plantilla saca la bolsa del ID del padre; nunca se escribe button.bagID). Se les quitan OnEvent y
-- OnShow: los repinta el módulo. Estilo de Arsilus: fondo del tema, borde de 1 px del color de la
-- calidad (dorado en los objetos de misión) y sin el marco ni el borde de calidad de Blizzard; las marcas
-- de misión sí, las de Blizzard. Lo que el cliente marca como nuevo (C_NewItems) brilla como en sus bolsas, hasta
-- pasar el ratón por encima. Lo que se venderá al abrir un mercader (Junk) lleva la moneda de Blizzard.
-- De solo lectura: botones propios para lo guardado (otros personajes, tu banco lejos del banquero):
-- icono, borde, número, marca de misión y tooltip del enlace. No se usan ni se arrastran.
-- Nuestros campos en los botones llevan el prefijo healsilus.
local _, ns = ...

local ItemButton = { created = 0 }
ns.ItemButton = ItemButton

ItemButton.TEMPLATE = "ContainerFrameItemButtonTemplate"
ItemButton.DIMMED_ALPHA = 0.25
local COMMON_QUALITY = 1
-- Recorte del icono para quitarle el borde que ya trae la textura.
local ICON_CROP = 0.08

-- Marcas de misión de Blizzard (Blizzard_FrameXMLBase/Constants.lua): exclamación y reborde amarillo.
ItemButton.QUEST_TEXTURES = { bang = TEXTURE_ITEM_QUEST_BANG, border = TEXTURE_ITEM_QUEST_BORDER }
-- Por encima del icono, como IconQuestTexture en ContainerFrameItemButtonTemplate.
local QUEST_LAYER, QUEST_SUBLEVEL = "OVERLAY", 2

local function Theme()
  return ns.Widgets.THEME
end

-- La textura de la marca de misión cubre el botón entero: la de la plantilla mide 37 x 38 (el botón de
-- Blizzard) y la nuestra cambia de tamaño con la opción. Escondida hasta que haya una marca.
local function FitQuestTexture(button, texture)
  texture:ClearAllPoints()
  texture:SetAllPoints(button)
  texture:Hide()
  button.healsilusQuest = texture
end

-- mark: "bang", "border" o nil (sin marca), el questMark de Inventory. Solo pinta: vale en combate.
function ItemButton.PaintQuest(button, mark)
  local texture = button.healsilusQuest
  local path = mark and ItemButton.QUEST_TEXTURES[mark]
  if path then
    texture:SetTexture(path)
    texture:Show()
  else
    texture:Hide()
  end
end

-- Color del borde de 1 px de un objeto de misión: el de la línea de fuera de UI-Icon-QuestBorder y
-- UI-Icon-QuestBang (255, 215, 82). Nuestro borde va por encima de la marca de misión y taparía esa línea;
-- en las bolsas de Blizzard la marca va por encima del borde de calidad, así que la misión gana a la calidad.
ItemButton.QUEST_BORDER_COLOR = { 1, 0.84, 0.32 }

-- Color del borde: el dorado de misión si el objeto lleva marca de misión (questMark); si no, el de la
-- calidad si es poco común o mejor; el gris del tema si es común, pobre o el cliente aún no la sabe.
function ItemButton.BorderColor(quality, questMark)
  if questMark then
    local gold = ItemButton.QUEST_BORDER_COLOR
    return gold[1], gold[2], gold[3]
  end
  if type(quality) == "number" and quality > COMMON_QUALITY and C_Item and C_Item.GetItemQualityColor then
    local red, green, blue = C_Item.GetItemQualityColor(quality)
    if red then
      return red, green, blue
    end
  end
  local border = Theme().border
  return border[1], border[2], border[3]
end

-- Si el borde lleva color propio (misión o calidad mejor que común); si no, es el gris del estilo (el vanilla no lo
-- pinta).
function ItemButton.HasBorderColor(quality, questMark)
  return questMark ~= nil or (type(quality) == "number" and quality > COMMON_QUALITY)
end

-- questMark: el de Inventory ("bang", "border" o nil). Se guardan en el botón: el estilo general vuelve a pintar el
-- borde al cambiar (el gris de lo común es del estilo).
function ItemButton.PaintBorder(button, quality, questMark)
  button.healsilusQuality, button.healsilusQuestMark = quality, questMark
  ns.Theme:Paint(button)
end

-- Fondo debajo del icono y borde por encima, con la piel del estilo general (papel itemSlot): el borde lleva el color
-- de BorderColor con la calidad y la marca de misión guardadas en el botón.
local function AddStyle(button)
  local background = button:CreateTexture(nil, "BACKGROUND", nil, -8)
  background:SetAllPoints(button)
  local border = CreateFrame("Frame", nil, button, "BackdropTemplate")
  border:SetAllPoints(button)
  border:SetFrameLevel(button:GetFrameLevel() + 2)
  button.healsilusBackground = background
  button.healsilusBorder = border
  ns.Theme:Skin(button, "itemSlot", {
    background = background, border = border, icon = button.icon,
    borderColor = function()
      return ItemButton.BorderColor(button.healsilusQuality, button.healsilusQuestMark)
    end,
    colored = function()
      return ItemButton.HasBorderColor(button.healsilusQuality, button.healsilusQuestMark)
    end,
  })
end

local function FitIcon(button)
  local icon = button.icon
  icon:ClearAllPoints()
  icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
end

-- Objetos nuevos, como las bolsas de Blizzard (ContainerFrameItemButtonMixin:UpdateNewItem en
-- Mainline/ContainerFrame.lua de Forever): el brillo de la plantilla (NewItemTexture) con el atlas de la calidad
-- (ColorManager; blanco si el cliente aún no la sabe), que parpadea (newitemglowAnim) tras un destello (flash y
-- flashAnim). Pasar el ratón lo olvida: el OnEnter de la plantilla, que no se quita, llama a
-- C_NewItems.RemoveNewItem y apaga el brillo. Cerrar la ventana no lo olvida (RememberedNew).
-- Más brillo que en las de Blizzard: encima va una segunda capa del mismo atlas que suma luz (ADD) y no parpadea
-- (healsilusNewBoost). El parpadeo de la plantilla baja al 20 % cada medio segundo; con la capa fija, lo nuevo
-- nunca se apaga y en lo más alto brilla el doble.
ItemButton.NEW_ITEM_ATLAS = "bags-glow-white"
-- Misma capa y subcapa que NewItemTexture en ContainerFrame.xml de Forever: la suma de luz no depende del orden.
local NEW_ITEM_LAYER, NEW_ITEM_SUBLEVEL = "OVERLAY", 2

function ItemButton.NewItemAtlas(quality)
  local atlas = quality ~= nil and ColorManager and ColorManager.GetAtlasDataForNewItemQuality(quality)
  return atlas or ItemButton.NEW_ITEM_ATLAS
end

-- true si el cliente marca como nuevo el objeto de ese hueco; una respuesta secreta no se puede comparar.
function ItemButton.IsNew(bag, slot)
  if not (C_NewItems and C_NewItems.IsNewItem) then
    return false
  end
  local isNew = C_NewItems.IsNewItem(bag, slot)
  return not ns.IsSecret(isNew) and isNew == true
end

-- Lo que se vio nuevo y aún no ha tenido el ratón encima: { ["bolsa:hueco"] = itemID }. El cliente deja de marcarlo
-- al cerrar las bolsas: las de Blizzard, escondidas, se abren y se cierran con las nuestras, y al cerrarse lo quitan
-- (CloseBag y ContainerFrame_OnHide → UpdateNewItemList en Mainline/ContainerFrame.lua de Forever). Al usuario no le
-- gustaba que lo nuevo se apagara solo con abrir y cerrar la bolsa: aquí sigue hasta pasar el ratón. Se guarda en el
-- personaje (ArsilusBagsDB.characters[PJ].newItems, solo si alguna vez hubo algo) para que dure tras /reload o salir
-- del juego; sin datos guardados del personaje aún, en sessionNew, que pasa al personaje en cuanto lo hay.
ItemButton.sessionNew = {}
-- Los datos guardados del personaje, buscados una vez (el personaje no cambia en la sesión).
local savedCharacter = nil

-- La tabla de lo recordado. create: se va a escribir (se le crea al personaje si no la tiene). Sin crear y sin nada
-- recordado, nil.
function ItemButton.RememberedNew(create)
  if not savedCharacter then
    savedCharacter = ns.db and ns.db.characters[ns.CharacterKey()]
    if not savedCharacter then
      return ItemButton.sessionNew
    end
  end
  local pending = next(ItemButton.sessionNew) ~= nil
  local remembered = savedCharacter.newItems
  if remembered == nil and (create or pending) then
    remembered = {}
    savedCharacter.newItems = remembered
  end
  if pending then
    for key, itemID in pairs(ItemButton.sessionNew) do
      remembered[key] = remembered[key] or itemID
    end
    ItemButton.sessionNew = {}
  end
  return remembered
end

local function ForgetRemembered(key)
  local remembered = ItemButton.RememberedNew(false)
  if remembered then
    remembered[key] = nil
  end
end

-- ¿Brilla el objeto del botón? Si el cliente lo marca como nuevo, se recuerda; si no, brilla si se recuerda ese mismo
-- objeto en su hueco. Otro objeto en el hueco (o el hueco vacío) lo olvida; uno cuyo número llega secreto (itemID
-- nil) no cambia lo recordado.
local function ShowsNew(button, item)
  local key = button.healsilusSlotKey
  if item == nil then
    ForgetRemembered(key)
    return false
  end
  local itemID = item.itemID
  if ItemButton.IsNew(button.healsilusBag, button:GetID()) then
    if itemID ~= nil then
      ItemButton.RememberedNew(true)[key] = itemID
    end
    return true
  end
  local remembered = ItemButton.RememberedNew(false)
  local kept = remembered and remembered[key]
  if kept == nil or itemID == nil then
    return false
  end
  if kept == itemID then
    return true
  end
  remembered[key] = nil
  return false
end

-- Enciende o apaga el brillo (healsilusNew dice cómo quedó). Solo pinta: vale en combate.
function ItemButton.PaintNew(button, isNew, quality)
  local glow = button.NewItemTexture
  if not glow then
    return
  end
  button.healsilusNew = isNew
  local boost = button.healsilusNewBoost
  local flash, pulse = button.flashAnim, button.newitemglowAnim
  if isNew then
    local atlas = ItemButton.NewItemAtlas(quality)
    glow:SetAtlas(atlas)
    glow:Show()
    boost:SetAtlas(atlas)
    boost:Show()
    if not flash:IsPlaying() and not pulse:IsPlaying() then
      flash:Play()
      pulse:Play()
    end
  else
    glow:Hide()
    boost:Hide()
    if flash:IsPlaying() or pulse:IsPlaying() then
      flash:Stop()
      pulse:Stop()
    end
  end
end

-- El brillo del objeto del botón (healsilusItem, el que pintó UpdateLive): lo que diga el cliente o lo recordado.
function ItemButton.UpdateNew(button)
  local item = button.healsilusItem
  ItemButton.PaintNew(button, ShowsNew(button, item), item and item.quality)
end

-- El ratón pasó por encima: deja de ser nuevo, para el cliente y para lo recordado, y se apaga.
function ItemButton.Seen(button)
  ForgetRemembered(button.healsilusSlotKey)
  if C_NewItems and C_NewItems.RemoveNewItem then
    C_NewItems.RemoveNewItem(button.healsilusBag, button:GetID())
  end
  ItemButton.UpdateNew(button)
end

-- El brillo y su destello, del tamaño del botón: la plantilla les da el del atlas (para su botón de 37 px) y el
-- nuestro cambia de tamaño con la opción. Con la capa fija que lo refuerza, del mismo tamaño. Apagado hasta que haya
-- algo nuevo. El OnEnter de la plantilla solo apaga su brillo: el gancho, que corre después, lo olvida también en
-- lo recordado y apaga la capa fija (Seen).
local function FitNewItemGlow(button)
  if not button.NewItemTexture then
    return
  end
  for _, key in ipairs({ "NewItemTexture", "flash" }) do
    local texture = button[key]
    if texture then
      texture:ClearAllPoints()
      texture:SetAllPoints(button)
    end
  end
  local boost = button:CreateTexture(nil, NEW_ITEM_LAYER, nil, NEW_ITEM_SUBLEVEL)
  boost:SetBlendMode("ADD")
  boost:SetAllPoints(button)
  button.healsilusNewBoost = boost
  ItemButton.PaintNew(button, false)
  button:HookScript("OnEnter", ItemButton.Seen)
end

-- holder: marco de la bolsa (su ID es el número de la bolsa). Solo fuera de combate.
function ItemButton.CreateLive(holder, slot, size)
  ItemButton.created = ItemButton.created + 1
  local button = CreateFrame("ItemButton", "HealsilusBagsItem" .. ItemButton.created, holder, ItemButton.TEMPLATE)
  button:SetID(slot)
  button:SetSize(size, size)
  button:SetScript("OnEvent", nil)
  button:SetScript("OnShow", nil)
  button.healsilusBag = holder:GetID()
  button.healsilusSlotKey = button.healsilusBag .. ":" .. slot
  button.healsilusCooldown = button.Cooldown or _G[button:GetName() .. "Cooldown"]
  if button.ClearNormalTexture then
    button:ClearNormalTexture()
  end
  if button.IconBorder then
    button.IconBorder:SetAlpha(0)
  end
  FitNewItemGlow(button)
  if button.BattlepayItemTexture then
    button.BattlepayItemTexture:Hide()
  end
  -- La textura de misión de la plantilla, la misma que pinta Blizzard.
  FitQuestTexture(button, button.IconQuestTexture)
  FitIcon(button)
  AddStyle(button)
  return button
end

-- Enfriamiento del objeto de su hueco, como Bagnon (CooldownFrame_Set). Si el cliente lo da como
-- secreto no se puede comparar: se pasa tal cual al marco de enfriamiento, que sí lo acepta. Usa
-- button.hasItem, que pone UpdateLive; vale en combate.
function ItemButton.UpdateCooldown(button)
  local cooldown = button.healsilusCooldown
  if not cooldown then
    return
  end
  if not button.hasItem then
    CooldownFrame_Set(cooldown, 0, 0, 0)
    return
  end
  local start, duration, enable = C_Container.GetContainerItemCooldown(button.healsilusBag, button:GetID())
  local IsSecret = ns.IsSecret
  if IsSecret(start) or IsSecret(duration) or IsSecret(enable) then
    cooldown:SetCooldown(start, duration)
    return
  end
  CooldownFrame_Set(cooldown, start, duration, enable)
end

-- ¿Pintan lo mismo dos lecturas de un hueco? Los campos de Inventory.ReadSlot nunca son secretos (Readable), así que
-- se pueden comparar. Dos huecos vacíos pintan lo mismo.
function ItemButton.SamePaint(before, after)
  if before == nil or after == nil then
    return before == after
  end
  return before.itemID == after.itemID and before.count == after.count and before.locked == after.locked
    and before.quality == after.quality and before.questMark == after.questMark and before.icon == after.icon
    and before.readable == after.readable
end

-- item: el de Inventory.ReadSlot, o nil si el hueco está vacío. Solo pinta (también el brillo de objeto nuevo): vale
-- en combate. Si pinta lo mismo que ya tiene (SamePaint) no repinta icono, número, gris, borde, marca ni
-- enfriamiento: los enfriamientos se ponen al día con su aviso (RefreshCooldowns). El brillo se mira siempre.
-- hasItem y readable son los campos que lee la plantilla de Blizzard (como hace Bagnon).
function ItemButton.UpdateLive(button, item)
  local unchanged = button.healsilusPainted and ItemButton.SamePaint(button.healsilusItem, item)
  button.healsilusItem = item
  button.hasItem = item ~= nil or nil
  button.readable = item ~= nil and item.readable == true or nil
  if not unchanged then
    button.healsilusPainted = true
    SetItemButtonTexture(button, item and item.icon or nil)
    SetItemButtonCount(button, item and item.count or 0)
    SetItemButtonDesaturated(button, item ~= nil and item.locked == true)
    ItemButton.UpdateCooldown(button)
    ItemButton.PaintBorder(button, item and item.quality, item and item.questMark)
    ItemButton.PaintQuest(button, item and item.questMark)
  end
  ItemButton.UpdateJunk(button)
  ItemButton.UpdateNew(button)
end

-- La moneda de Blizzard (JunkIcon de la plantilla: atlas bags-junkcoin, arriba a la izquierda) en lo que se vende al
-- abrir un mercader (Junk.WillSell). Las bolsas de Blizzard solo la ponen en los grises y con el mercader abierto;
-- aquí sale siempre, para ver antes lo que se venderá. Solo en la ventana de bolsas (los botones con la capa del modo
-- vender): lo del banco no se vende. Solo cambia si cambia la respuesta (healsilusJunk).
function ItemButton.UpdateJunk(button)
  ItemButton.PaintJunk(button, button.healsilusMarker ~= nil and ns.Junk.WillSell(button.healsilusItem))
end

function ItemButton.PaintJunk(button, marked)
  local icon = button.JunkIcon
  if not icon or button.healsilusJunk == marked then
    return
  end
  button.healsilusJunk = marked
  icon:SetShown(marked)
end

-- Cursor del modo vender: el de comprar y vender del mercader de Blizzard (MerchantFrame de Forever lo pone con
-- SetCursor("BUY_CURSOR")), para que se vea que un clic marca el objeto en vez de usarlo.
ItemButton.SELL_CURSOR = "BUY_CURSOR"

-- Con el ratón en la capa (healsilusHovered), el cursor de vender; con un hechizo esperando objetivo, el del hechizo,
-- como hace la plantilla con los suyos.
local function ShowSellCursor(marker)
  if marker.healsilusHovered and marker:IsShown() and not SpellIsTargeting() then
    SetCursor(ItemButton.SELL_CURSOR)
  end
end

-- Modo vender: una capa encima del botón (healsilusMarker) se queda los clics, izquierdo o derecho, y llama a
-- onMark(botón) en vez de usar o coger el objeto. Con el ratón encima, el tooltip del objeto y deja de ser nuevo, como
-- en el botón, y el cursor es el de vender. Escondida hasta que se enciende el modo (SetMarking). No es protegida: vale
-- en combate.
function ItemButton.AddMarker(button, onMark)
  local marker = CreateFrame("Button", nil, button)
  marker:SetAllPoints(button)
  marker:SetFrameLevel(button:GetFrameLevel() + 4)
  marker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  marker:SetScript("OnClick", function()
    onMark(button)
  end)
  marker:SetScript("OnEnter", function()
    marker.healsilusHovered = true
    local onEnter = button:GetScript("OnEnter")
    if onEnter then
      onEnter(button)
    end
    ItemButton.Seen(button)
    ShowSellCursor(marker)
  end)
  marker:SetScript("OnLeave", function()
    marker.healsilusHovered = false
    local onLeave = button:GetScript("OnLeave")
    if onLeave then
      onLeave(button)
    end
  end)
  -- El tooltip de la plantilla se pone al día cada poco: GameTooltip llama a UpdateTooltip de su dueño (el botón), que
  -- es el OnUpdate de ContainerFrameItemButtonMixin y deja el cursor de serie. Detrás, el de vender otra vez.
  if type(button.UpdateTooltip) == "function" then
    hooksecurefunc(button, "UpdateTooltip", function()
      ShowSellCursor(marker)
    end)
  end
  marker:Hide()
  button.healsilusMarker = marker
end

-- Al apagar el modo con el ratón encima de un objeto (cerrar la ventana), el cursor vuelve al de serie.
function ItemButton.SetMarking(button, marking)
  local marker = button.healsilusMarker
  if not marker then
    return
  end
  if not marking and marker.healsilusHovered then
    marker.healsilusHovered = false
    if not SpellIsTargeting() then
      ResetCursor()
    end
  end
  marker:SetShown(marking)
end

-- Los objetos que no coinciden con el buscador se apagan enteros (icono, número, fondo, borde, marca de misión y
-- enfriamiento, que cuelgan del botón); no se mueven. En Forever, ItemButtonMixin tapa el SetAlpha del marco en los
-- botones de la plantilla con uno que solo cambia icon, IconBorder, IconOverlay, Stock y Count
-- (Blizzard_ItemButton/Shared/ItemButtonTemplate.lua): el fondo, el borde y la marca se quedaban encendidos y el
-- IconBorder que escondemos volvía a tener alfa. Se usa el del marco: el de UIParent, que no lleva ese mixin.
-- Solo cambia el alfa si cambia la respuesta (healsilusMatched).
function ItemButton.SetMatched(button, matched)
  if button.healsilusMatched == matched then
    return
  end
  button.healsilusMatched = matched
  UIParent.SetAlpha(button, matched and 1 or ItemButton.DIMMED_ALPHA)
end

-- onMove(button) con Alt + clic derecho. La plantilla de Blizzard no hace nada con ese clic (va a
-- OnModifiedClick); el gancho corre después de su OnClick.
function ItemButton.HookMove(button, onMove)
  button:HookScript("OnClick", function(self, mouseButton)
    if mouseButton == "RightButton" and IsAltKeyDown() then
      onMove(self)
    end
  end)
end

local function ShowSavedTooltip(button)
  local item = button.healsilusItem
  if item and item.link then
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(item.link)
    GameTooltip:Show()
  end
end

local function HideTooltip()
  GameTooltip:Hide()
end

-- Botón de solo lectura: tooltip del enlace, Mayús + clic lo enlaza en el chat (o lo que diga el
-- clic modificado del cliente) y Alt + clic derecho abre el menú de apartados (onMove).
function ItemButton.CreateSaved(parent, size, onMove)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(size, size)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  FitIcon(button)
  button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
  FitQuestTexture(button, button:CreateTexture(nil, QUEST_LAYER, nil, QUEST_SUBLEVEL))
  AddStyle(button)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:SetScript("OnEnter", ShowSavedTooltip)
  button:SetScript("OnLeave", HideTooltip)
  button:SetScript("OnClick", function(self, mouseButton)
    local item = self.healsilusItem
    if not item then
      return
    end
    if mouseButton == "RightButton" and IsAltKeyDown() then
      onMove(self)
    elseif item.link and IsModifiedClick() then
      HandleModifiedItemClick(item.link)
    end
  end)
  return button
end

-- item: uno de Inventory.FromSaved.
function ItemButton.UpdateSaved(button, item)
  button.healsilusItem = item
  button.icon:SetTexture(item.icon)
  button.Count:SetText(item.count > 1 and tostring(item.count) or "")
  ItemButton.PaintBorder(button, item.quality, item.questMark)
  ItemButton.PaintQuest(button, item.questMark)
end
