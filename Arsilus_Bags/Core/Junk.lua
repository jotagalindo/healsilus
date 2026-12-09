-- Objetos para vender. Se venden los marcados a mano en el modo vender de la ventana de bolsas (ArsilusBagsDB.junk,
-- por número de objeto: todos los montones iguales, también los que lleguen después) y los grises (calidad pobre),
-- salvo los que se marcaron para quedárselos (ArsilusBagsDB.keep). Al abrir un mercader se venden solos
-- (Junk:Sell, con MERCHANT_SHOW) y el chat dice cuántos y por cuánto. Como al vender a mano con clic derecho:
-- C_Container.UseContainerItem con el mercader abierto. Fuera de combate y por tandas: el servidor no acepta
-- cientos de ventas en el mismo instante. Un objeto sin valor (hasNoValue) no se puede vender ni marcar.
local _, ns = ...
local L = ns.L

-- selling: la venta en marcha ({ list, nextPosition, count, money }) o nil. merchantOpen: entre MERCHANT_SHOW y
-- MERCHANT_CLOSED (al cerrarse, la venta se para en la tanda siguiente).
local Junk = { selling = nil, merchantOpen = false }
ns.Junk = Junk

Junk.POOR_QUALITY = 0
Junk.BATCH_SIZE = 10
Junk.BATCH_DELAY = 0.3

-- item: uno de Inventory.ReadSlot (itemID, quality). ¿Se vende al abrir un mercader? Un gris, salvo si se queda; otro
-- objeto, si se marcó. Sin datos guardados (antes de cargarse) no hay nada marcado.
function Junk.IsMarked(item)
  local db = ns.db
  if item == nil or item.itemID == nil or db == nil then
    return false
  end
  if item.quality == Junk.POOR_QUALITY then
    return not db.keep[item.itemID]
  end
  return db.junk[item.itemID] == true
end

-- Marca o desmarca el objeto y todos los iguales. Devuelve si queda marcado, o nil si no se puede vender (no tiene
-- valor o no se sabe qué objeto es): entonces no cambia nada.
function Junk.Toggle(item)
  local db = ns.db
  if db == nil or item == nil or item.itemID == nil or item.noValue then
    return nil
  end
  local itemID = item.itemID
  if item.quality == Junk.POOR_QUALITY then
    db.keep[itemID] = (not db.keep[itemID]) or nil
  else
    db.junk[itemID] = (not db.junk[itemID]) or nil
  end
  return Junk.IsMarked(item)
end

-- ¿Se venderá este objeto leído al abrir un mercader? Marcado, con valor y fuera del llavero. Es lo que lleva la moneda.
function Junk.WillSell(item)
  return item ~= nil and Junk.IsMarked(item) and not item.noValue and not ns.Inventory.IsKeyring(item.bag)
end

-- ¿Se vende ahora? Lo de WillSell y sin candado (se está moviendo).
local function Sellable(item)
  return Junk.WillSell(item) and not item.locked
end

-- Lo que se vende ahora, de las bolsas del personaje.
function Junk.ToSell()
  local list = {}
  for _, item in ipairs(ns.Inventory.Read(ns.Inventory.BagIDs()).items) do
    if Sellable(item) then
      list[#list + 1] = item
    end
  end
  return list
end

-- Lo que da el mercader por un montón (precio de venta por la cantidad); 0 si el cliente aún no lo sabe.
function Junk.Price(item)
  local sellPrice = select(11, C_Item.GetItemInfo(item.itemID))
  if ns.IsSecret(sellPrice) or type(sellPrice) ~= "number" then
    return 0
  end
  return sellPrice * (item.count or 1)
end

-- MERCHANT_SHOW: vende lo marcado. Una sola venta a la vez y nunca en combate.
function Junk:Sell()
  if self.selling or ns.CombatQueue:InCombat() then
    return
  end
  local list = Junk.ToSell()
  if #list == 0 then
    return
  end
  self.selling = { list = list, nextPosition = 1, count = 0, money = 0 }
  self:SellBatch()
end

-- Una tanda. Cada hueco se vuelve a leer justo antes: si ya tiene otro objeto, se desmarcó o tiene candado (se está
-- moviendo), se deja. Con el mercader cerrado o en combate, la venta termina con lo vendido hasta ahí.
function Junk:SellBatch()
  local selling = self.selling
  if not selling then
    return
  end
  if not self.merchantOpen or ns.CombatQueue:InCombat() then
    self:Finish()
    return
  end
  local last = math.min(#selling.list, selling.nextPosition + Junk.BATCH_SIZE - 1)
  for position = selling.nextPosition, last do
    local planned = selling.list[position]
    local item = ns.Inventory.ReadSlot(planned.bag, planned.slot)
    if Sellable(item) and item.itemID == planned.itemID then
      selling.money = selling.money + Junk.Price(item)
      selling.count = selling.count + 1
      C_Container.UseContainerItem(item.bag, item.slot)
    end
  end
  selling.nextPosition = last + 1
  if selling.nextPosition > #selling.list then
    self:Finish()
    return
  end
  C_Timer.After(Junk.BATCH_DELAY, function()
    ns.Protect("Bags:Junk:Sell", Junk.SellBatch, Junk)
  end)
end

function Junk:Finish()
  local selling = self.selling
  self.selling = nil
  if selling and selling.count > 0 then
    ns.Print(string.format(L.JUNK_SOLD, selling.count, ns.BagWindow.MoneyText(selling.money)))
  end
end

-- MERCHANT_SHOW / MERCHANT_CLOSED. enabled: el módulo encendido (con él apagado no se vende nada).
function Junk:MerchantChanged(open, enabled)
  self.merchantOpen = open
  if open and enabled then
    self:Sell()
  end
end
