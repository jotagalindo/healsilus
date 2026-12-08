-- Monedas seguidas en la mochila (la casilla "Mostrar en la mochila" de la ventana de Monedas), encima del pie de la
-- ventana de bolsas, como la barra de monedas de las bolsas de Blizzard (BackpackTokenFrame, Blizzard_TokenUI de
-- Forever): icono y cantidad de cada una, su tooltip de Blizzard (GameTooltip:SetBackpackToken) y Mayús + clic la
-- enlaza en el chat. Se leen con C_CurrencyInfo.GetBackpackCurrencyInfo(1, 2...) hasta la primera que falte. Si no
-- caben en una fila, siguen en otra; la ventana crece por abajo, sin mover los objetos. Solo con lo de ahora, no con
-- lo guardado de otro personaje.
local _, ns = ...

local CurrencyRow = {}
ns.CurrencyRow = CurrencyRow

CurrencyRow.TOKEN_WIDTH = 56
CurrencyRow.ROW_HEIGHT = 16
CurrencyRow.ICON_SIZE = 12
CurrencyRow.ICON_GAP = 3
-- Como las bolsas de Blizzard: una cantidad de cinco cifras o más se abrevia ("12,5 K") para caber en su sitio.
CurrencyRow.SHORTEN_FROM = 10000
-- Tope de monedas que se leen: Forever deja seguir más de las que caben en una fila.
CurrencyRow.MAX_TOKENS = 30

-- Las que sigues, en orden: { { index, quantity, icon, currencyID } }. Sin la función (otro cliente), ninguna.
function CurrencyRow.Read()
  local tokens = {}
  local GetInfo = C_CurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo
  if not GetInfo then
    return tokens
  end
  for index = 1, CurrencyRow.MAX_TOKENS do
    local info = GetInfo(index)
    if not info then
      break
    end
    tokens[#tokens + 1] = {
      index = index, quantity = info.quantity, icon = info.iconFileID, currencyID = info.currencyTypesID,
    }
  end
  return tokens
end

-- Cantidad como en las bolsas de Blizzard: "9,999" y desde cinco cifras "12,5 K". Una secreta no se puede comparar:
-- va abreviada tal cual (las dos funciones del cliente aceptan secretos).
function CurrencyRow.QuantityText(quantity)
  if ns.IsSecret(quantity) or quantity >= CurrencyRow.SHORTEN_FROM then
    return AbbreviateNumbers(quantity)
  end
  return BreakUpLargeNumbers(quantity)
end

local function ShowTooltip(button)
  GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
  GameTooltip:SetBackpackToken(button:GetID())
  GameTooltip:Show()
end

local function HideTooltip()
  GameTooltip:Hide()
end

local function OnClick(button)
  if IsModifiedClick("CHATLINK") and C_CurrencyInfo.GetCurrencyLink then
    HandleModifiedItemClick(C_CurrencyInfo.GetCurrencyLink(button.healsilusCurrencyID))
  end
end

local function CreateToken(parent)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(CurrencyRow.TOKEN_WIDTH, CurrencyRow.ROW_HEIGHT)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetSize(CurrencyRow.ICON_SIZE, CurrencyRow.ICON_SIZE)
  button.icon:SetPoint("LEFT", button, "LEFT", 0, 0)
  button.Count = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  button.Count:SetPoint("LEFT", button.icon, "RIGHT", CurrencyRow.ICON_GAP, 0)
  button.Count:SetJustifyH("LEFT")
  button:RegisterForClicks("LeftButtonUp")
  button:SetScript("OnEnter", ShowTooltip)
  button:SetScript("OnLeave", HideTooltip)
  button:SetScript("OnClick", OnClick)
  return button
end

local Row = {}
Row.__index = Row

-- parent: la ventana. left: margen izquierdo. bottom: alto del pie, que queda debajo de la fila.
function CurrencyRow.New(parent, left, bottom)
  return setmetatable({ parent = parent, left = left, bottom = bottom, buttons = {}, rows = 0 }, Row)
end

-- Cuántas caben por fila en una ventana de ese ancho (al menos una).
function Row:PerRow(width)
  return math.max(1, math.floor((width - 2 * self.left) / CurrencyRow.TOKEN_WIDTH))
end

-- Alto que ocupa ahora (0 sin monedas).
function Row:Height()
  return self.rows * CurrencyRow.ROW_HEIGHT
end

-- tokens: los de CurrencyRow.Read. width: el de la ventana. Las coloca de izquierda a derecha y de arriba abajo,
-- la última fila justo encima del pie, y esconde las que sobran. Devuelve el alto que ocupan.
function Row:Show(tokens, width)
  local perRow = self:PerRow(width)
  local rows = math.ceil(#tokens / perRow)
  for position, token in ipairs(tokens) do
    local button = self.buttons[position]
    if not button then
      button = CreateToken(self.parent)
      self.buttons[position] = button
    end
    local column = (position - 1) % perRow
    local line = math.floor((position - 1) / perRow)
    button:ClearAllPoints()
    button:SetPoint("BOTTOMLEFT", self.parent, "BOTTOMLEFT", self.left + column * CurrencyRow.TOKEN_WIDTH,
      self.bottom + (rows - 1 - line) * CurrencyRow.ROW_HEIGHT)
    button:SetID(token.index)
    button.healsilusCurrencyID = token.currencyID
    button.icon:SetTexture(token.icon)
    button.Count:SetText(CurrencyRow.QuantityText(token.quantity))
    button:Show()
  end
  for position = #tokens + 1, #self.buttons do
    self.buttons[position]:Hide()
  end
  self.rows = rows
  return self:Height()
end

-- Sin monedas (lo guardado de otro personaje).
function Row:Clear()
  return self:Show({}, 0)
end
