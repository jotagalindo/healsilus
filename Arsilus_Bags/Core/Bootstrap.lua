-- Arranque del módulo de bolsas. Al cargarse: su interruptor, la pestaña de opciones, /ars bags y la línea
-- de /ars diag (una sola vez). ADDON_LOADED: datos guardados. READY del núcleo (ya conoce al personaje y su
-- interruptor): ventanas, sustitución de las bolsas de Blizzard y tooltips. Guarda lo que lleva el
-- personaje cada vez que cambia (como mucho una vez por fotograma) y su banco mientras habla con el
-- banquero, también con las bolsas apagadas. Cada evento hace solo su parte (Bags.EVENT_WORK): un candado
-- repinta su hueco, un enfriamiento los enfriamientos, el oro el pie, un cambio del diario de misiones
-- las marcas de misión, una moneda (o marcar o desmarcar una para la mochila) las monedas y un cambio de lo
-- que el cliente marca como nuevo el brillo de los objetos nuevos; solo los cambios de objetos leen, guardan y
-- recolocan.
-- Las ventanas cerradas solo se rehacen (al abrirse o al entrar en combate: PLAYER_REGEN_DISABLED llega antes del
-- bloqueo) si se movió algún objeto; lo demás (oro, enfriamientos, marcas, candados, monedas) lo apuntan
-- (Window:MarkStale) y lo repintan al abrirse. Ese mismo evento quita el botón seguro de comprar huecos del banco
-- (BankSlots), que vuelve con PLAYER_REGEN_ENABLED. Al abrir un mercader (MERCHANT_SHOW) se vende lo marcado
-- (Junk), con el módulo encendido. Tiene su propio marco de eventos y cada manejador va protegido (ns.Protect).
local _, ns = ...
local L = ns.L

-- Lo que queda por hacer en el siguiente fotograma: todo (full), el oro, los enfriamientos, las marcas de
-- misión (quests), las monedas (currencies), el brillo de los objetos nuevos (newItems), los huecos
-- ("bolsa:hueco") con el candado cambiado y las bolsas equipadas (una bolsa cogida o soltada). reasons: los avisos
-- que pidieron leerlo todo, con cuántas veces (para /ars diag).
local function NewPending()
  return {
    full = false, money = false, cooldowns = false, quests = false, currencies = false, newItems = false,
    bagSlots = false, slots = {}, reasons = {},
  }
end

-- trace: las últimas lecturas completas (TRACE_SIZE, la más nueva primero) para /ars diag; reads cuenta todas.
-- auctionOpen: la casa de subastas abierta (AUCTION_HOUSE_SHOW / AUCTION_HOUSE_CLOSED).
local Bags = {
  windows = {}, started = false, updateScheduled = false, pending = NewPending(), trace = {}, reads = 0,
  auctionOpen = false,
}
Bags.TRACE_SIZE = 6
ns.Bags = Bags
ns.bankOpen = false

-- Trabajo de cada evento: full (leer, guardar y recolocar), slot (repintar ese hueco), cooldowns, money,
-- quests (repintar en su sitio las ventanas abiertas: cambió el diario de misiones), currencies (las monedas
-- que sigues en la mochila) o newItems (el brillo de lo que el cliente marca como nuevo: C_NewItems; también
-- cuando lo deja de marcar al pasar el ratón).
-- BANK_TABS_CHANGED: se compró un hueco de bolsa del banco. GET_ITEM_INFO_RECEIVED no está: solo cuenta para
-- un objeto que se leyó sin todo (Inventory.Received), y entonces es "full". Las bolsas de Blizzard repintan
-- sus marcas de misión con QUEST_ACCEPTED y UNIT_QUEST_LOG_CHANGED del jugador; QUEST_REMOVED cubre además
-- abandonar una.
Bags.EVENT_WORK = {
  BAG_UPDATE_DELAYED = "full", BAG_CONTAINER_UPDATE = "full", PLAYERBANKSLOTS_CHANGED = "full",
  BANK_TABS_CHANGED = "full", ITEM_LOCK_CHANGED = "slot",
  BAG_UPDATE_COOLDOWN = "cooldowns", PLAYER_MONEY = "money",
  QUEST_ACCEPTED = "quests", QUEST_REMOVED = "quests", UNIT_QUEST_LOG_CHANGED = "quests",
  CURRENCY_DISPLAY_UPDATE = "currencies", BAG_NEW_ITEMS_UPDATED = "newItems",
}

-- Marcar o desmarcar "Mostrar en la mochila" (ventana de Monedas, o Mayús + clic en las bolsas de Blizzard) no
-- lanza ningún aviso: Blizzard repinta sus bolsas a mano. Se engancha a las dos funciones de C_CurrencyInfo.
Bags.BACKPACK_SETTERS = { "SetCurrencyBackpack", "SetCurrencyBackpackByID" }

-- unit: la unidad de un aviso. Un secreto no se puede comparar: no cuenta como el jugador.
local function IsPlayerUnit(unit)
  return not ns.IsSecret(unit) and unit == "player"
end

local function CloseBankVisit()
  if C_Bank and C_Bank.CloseBankFrame then
    C_Bank.CloseBankFrame()
  elseif CloseBankFrame then
    CloseBankFrame()
  end
end

function Bags.CharacterInfo()
  local _, class = UnitClass("player")
  return { class = class, money = GetMoney() }
end

-- Devuelven lo leído (Inventory.Read) para pintarlo sin volver a leer.
function Bags:SaveBags()
  local read = ns.Inventory.Read(ns.Inventory.BagIDs())
  ns.CharacterStore.Save(ns.db.characters, ns.CharacterKey(), Bags.CharacterInfo(), "bags", read.items)
  return read
end

-- Solo mientras se habla con el banquero (lejos de él, el banco no se puede leer); nil si no.
function Bags:SaveBank()
  if not ns.bankOpen then
    return nil
  end
  local read = ns.Inventory.Read(ns.Inventory.BankIDs())
  ns.CharacterStore.Save(ns.db.characters, ns.CharacterKey(), Bags.CharacterInfo(), "bank", read.items)
  return read
end

-- ¿Esta lectura cambia lo que enseña window? Con avisos de objetos (reasons), solo las ventanas de lo de ahora que se
-- leyeron: las de lo guardado (otro personaje, el banco lejos del banquero) siguen igual. GET_ITEM_INFO_RECEIVED sí
-- les cambia algo (el nombre o la calidad de lo guardado) y sin avisos (arranque, opciones) cambian todas.
function Bags.Affects(window, reads, reasons)
  if reads == nil or reasons == nil or next(reasons) == nil or reasons.GET_ITEM_INFO_RECEIVED then
    return true
  end
  return reads[window.kind] ~= nil and window:IsLive()
end

-- reads: { bags, bank } de SaveBags y SaveBank, opcional; reasons: los avisos que pidieron leer. Las ventanas
-- cerradas solo se marcan.
function Bags:RefreshAll(reads, reasons)
  for _, window in pairs(self.windows) do
    if Bags.Affects(window, reads, reasons) then
      if window:IsOpen() then
        window:Refresh(reads and reads[window.kind])
      else
        window.dirty = true
      end
    end
  end
end

-- Rehace las ventanas cerradas que se quedaron atrás, para que se abran ya hechas (al entrar, al encender
-- las bolsas y justo antes de entrar en combate, cuando aún se pueden crear y colocar botones). Con las
-- bolsas apagadas no se rehace nada: no se pueden abrir.
function Bags:RefreshClosed()
  if not ns.IsEnabled() then
    return
  end
  for _, window in pairs(self.windows) do
    if window.dirty and not window:IsOpen() then
      window:Refresh()
    end
  end
end

-- Justo antes del bloqueo de combate: las ventanas cerradas se rehacen y se quita lo protegido que
-- haya encima de los huecos de bolsa (el botón de comprar del banco), para mover y cerrar en combate.
function Bags:CombatStarting()
  self:RefreshClosed()
  for _, window in pairs(self.windows) do
    window:ReleaseBagSlots()
  end
end

function Bags:CombatEnded()
  for _, window in pairs(self.windows) do
    if window:IsOpen() then
      window:ArrangeBagSlots()
    end
  end
end

-- reasons: los avisos que la pidieron ({ [aviso] = veces }); sin ellos, el arranque o un cambio de opciones.
-- light: lo que pidieron a la vez los avisos que no mueven objetos (NewPending). Recolocar repinta cada botón cuyo
-- objeto cambió, pero no los enfriamientos de los que siguen igual: esos se ponen al día aparte.
function Bags:Update(reasons, light)
  local reads = { bags = self:SaveBags(), bank = self:SaveBank() }
  self:NoteRead(reads.bags, reasons)
  self:RefreshAll(reads, reasons)
  if light and light.cooldowns then
    for _, window in pairs(self.windows) do
      if window:IsOpen() then
        window:RefreshCooldowns()
      else
        window:MarkStale(light, false)
      end
    end
  end
end

-- Apunta en trace una lectura completa de las bolsas: su número, qué la pidió, si la subasta estaba abierta y el
-- recuento de Inventory.Stats.
function Bags:NoteRead(read, reasons)
  self.reads = self.reads + 1
  local names = {}
  for reason, times in pairs(reasons or {}) do
    names[#names + 1] = times > 1 and string.format("%s x%d", reason, times) or reason
  end
  table.sort(names)
  local entry = ns.Inventory.Stats(read.items)
  entry.number = self.reads
  entry.reasons = #names > 0 and table.concat(names, ", ") or L.DIAG_TRACE_NO_EVENT
  entry.auction = self.auctionOpen
  table.insert(self.trace, 1, entry)
  self.trace[Bags.TRACE_SIZE + 1] = nil
end

-- Lo que pide leerlo todo cuenta su aviso en reasons.
function Bags:ScheduleFull(reason)
  local reasons = self.pending.reasons
  reasons[reason] = (reasons[reason] or 0) + 1
  self:ScheduleUpdate("full")
end

-- Lo que no mueve objetos: oro, enfriamientos, marcas de misión, monedas, objetos nuevos y candados. Cada cosa
-- repinta solo lo suyo en las ventanas abiertas; las cerradas lo apuntan y lo repintan al abrirse (Window:MarkStale,
-- Window:Reopen), sin volver a colocar nada. El oro también repinta los huecos de bolsa (el precio de un hueco del
-- banco que se pueda comprar).
function Bags:UpdateLight(pending)
  if pending.money then
    ns.CharacterStore.SaveInfo(ns.db.characters, ns.CharacterKey(), Bags.CharacterInfo())
  end
  local hasSlots = next(pending.slots) ~= nil
  for _, window in pairs(self.windows) do
    if window:IsOpen() then
      if pending.currencies then
        window:UpdateCurrencies()
      end
      if pending.quests then
        window:RepaintQuestMarks()
      end
      if hasSlots then
        window:RepaintSlots(pending.slots)
      end
      if pending.newItems then
        window:RepaintNewItems()
      end
      if pending.cooldowns then
        window:RefreshCooldowns()
      end
      if pending.bagSlots or pending.money then
        window:UpdateBagSlots()
      end
      if pending.money then
        window:UpdateMoney()
      end
    else
      window:MarkStale(pending, hasSlots)
    end
  end
end

function Bags:RunPending()
  local pending = self.pending
  self.pending = NewPending()
  if pending.full then
    self:Update(pending.reasons, pending)
  else
    self:UpdateLight(pending)
  end
end

-- work: el de EVENT_WORK ("full" si no se dice). bag y slot: el hueco de un candado; con solo el primero
-- es un hueco de inventario (una bolsa equipada cogida o soltada, o equipo): se repintan las bolsas del
-- pie. Todo junto se hace una vez, en el siguiente fotograma.
function Bags:ScheduleUpdate(work, bag, slot)
  work = work or "full"
  if work == "slot" then
    if bag == nil then
      return
    end
    if slot == nil then
      self.pending.bagSlots = true
    else
      self.pending.slots[bag .. ":" .. slot] = true
    end
  else
    self.pending[work] = true
  end
  if self.updateScheduled then
    return
  end
  self.updateScheduled = true
  C_Timer.After(0, function()
    Bags.updateScheduled = false
    ns.Protect("Bags:Update", Bags.RunPending, Bags)
  end)
end

-- Todas las ventanas a su sitio de serie.
function Bags:ResetPositions()
  for _, window in pairs(self.windows) do
    window:ResetPosition()
  end
end

-- /ars bags y el botón de la pestaña: con las bolsas apagadas en este personaje, o si no pudieron arrancar en
-- esta sesión (no hay ventanas; el error está en /ars diag), solo un aviso.
function Bags:ToggleBags()
  if not ns.IsEnabled() then
    ns.Print(L.DISABLED_NOTE)
    return
  end
  if not self.started then
    ns.Print(L.NOT_STARTED)
    return
  end
  self.windows.bags:Toggle()
end

-- key: personaje guardado, o nil para el actual.
function Bags:ShowSavedBank(key)
  local bank = self.windows.bank
  bank:ShowCharacter(key)
  bank:Open()
end

-- Con el banquero (al llegar o al encender las bolsas): nuestra ventana de banco abierta con lo de ahora si la de
-- Blizzard está escondida (installed: lo que de verdad hay, también con un cambio del interruptor o de la opción
-- esperando a salir de combate). Si no, abierta desde la de bolsas pasa a lo de ahora y cerrada solo se marca: se
-- rehace al abrirse.
function Bags:ShowLiveBank()
  local bank = self.windows.bank
  if ns.BlizzardBags.installed then
    bank:ShowCharacter(nil)
    bank:Open()
  elseif bank:IsOpen() then
    bank:Refresh()
  else
    bank.dirty = true
  end
end

function Bags:BankOpened()
  ns.bankOpen = true
  self:SaveBank()
  self:ShowLiveBank()
end

-- La visita ya terminó: cerrar la ventana no la vuelve a cerrar (ns.bankOpen ya es false).
function Bags:BankClosed()
  ns.bankOpen = false
  local bank = self.windows.bank
  bank:Close()
  bank.dirty = true
end

-- Cerrar nuestra ventana de banco junto al banquero termina la visita, como la de Blizzard: siempre que la de
-- Blizzard siga escondida (si no, la visita quedaría sin ventana) y, con ella a la vista (opción apagada), si las
-- bolsas están encendidas. Al apagarlas, la visita sigue en el banco de Blizzard, que ya ha vuelto (ApplyEnabled).
function Bags:BankWindowClosed()
  if ns.bankOpen and (ns.BlizzardBags.installed or ns.IsEnabled()) then
    CloseBankVisit()
  end
end

-- Cambio de una opción de la pestaña. Sin arrancar (sin ventanas ni BlizzardBags:Initialize) no se toca nada: la
-- opción queda guardada para la próxima sesión.
function Bags:SettingChanged(key)
  if not self.started then
    return
  end
  if key == "replaceBlizzard" then
    ns.BlizzardBags:Apply()
  elseif key == "showKeyring" then
    -- Las llaves entran o salen de lo leído: lo guardado (tus otros personajes, los recuentos de los tooltips)
    -- sigue a lo que se ve, sin esperar al siguiente cambio de las bolsas.
    self:RefreshAll({ bags = self:SaveBags() })
    return
  end
  self:RefreshAll()
end

-- Interruptor de las bolsas (Modules.Register, abajo). Apagadas: vuelven las bolsas y el banco de Blizzard
-- (si estaban abiertas siguen abiertas, y la visita al banco no se corta) y después se cierran nuestras
-- ventanas, con el botón seguro de comprar huecos del banco. Encendidas: la sustitución vuelve según su
-- opción, nuestra ventana de banco se abre si se está con el banquero y las ventanas cerradas se rehacen.
-- Los tooltips y /ars bags miran el interruptor cada vez y el inventario se sigue guardando. En combate
-- espera a salir (mover marcos de Blizzard y quitar botones seguros no se puede con el bloqueo); si se
-- cambia dos veces, vale la última (la cola guarda solo la última acción de su clave). enabled: el estado que se
-- aplica, el que Modules acaba de guardar.
function Bags:ApplyEnabled(enabled)
  if not self.started then
    return
  end
  ns.CombatQueue:Run("bags:enabled", function()
    ns.BlizzardBags:ApplyNow(enabled)
    if not enabled then
      for _, window in pairs(Bags.windows) do
        window:Close()
      end
      return
    end
    if ns.bankOpen then
      Bags:ShowLiveBank()
    end
    Bags:RefreshClosed()
  end)
end

function Bags:DiagnosticLines()
  if not ns.db then
    return { L.DIAG_NOT_LOADED }
  end
  local characters = 0
  for _ in pairs(ns.db.characters) do
    characters = characters + 1
  end
  local read = ns.Inventory.Read(ns.Inventory.BagIDs())
  local unclassified = 0
  for _, item in ipairs(read.items) do
    if item.classID == nil then
      unclassified = unclassified + 1
    end
  end
  local buttons = self.windows.bags and self.windows.bags.liveCount or 0
  -- Lo que de verdad está puesto: con un cambio esperando a salir de combate, aún lo de antes.
  local replacing = ns.BlizzardBags.installed and L.YES or L.NO
  local lines = { string.format(L.DIAG_LINE, replacing, characters, unclassified, buttons, read.total) }
  local waiting = 0
  for _ in pairs(ns.Inventory.waiting) do
    waiting = waiting + 1
  end
  lines[#lines + 1] = string.format(L.DIAG_TRACE_HEADER, self.auctionOpen and L.YES or L.NO, waiting)
  for _, entry in ipairs(self.trace) do
    lines[#lines + 1] = string.format(L.DIAG_TRACE_LINE, entry.number, entry.reasons,
      entry.auction and L.YES or L.NO, entry.items, entry.unknownQuality, entry.secretQuality, entry.filled,
      entry.questMarks)
  end
  return lines
end

-- Una sola vez: si READY llegara otra vez, no se crean otras ventanas ni se engancha otra vez a los tooltips.
function Bags:Start()
  if self.started then
    return
  end
  if not ns.db then
    ns.Database:Initialize()
  end
  local function RefreshAll()
    Bags:RefreshAll()
  end
  local bags = ns.BagWindow.New("bags", {
    onClosed = function()
      ns.BlizzardBags:OwnWindowClosed()
    end,
    onShowBank = function(key)
      Bags:ShowSavedBank(key)
    end,
    onChanged = RefreshAll,
  })
  local bank = ns.BagWindow.New("bank", {
    onClosed = function()
      Bags:BankWindowClosed()
    end,
    onChanged = RefreshAll,
    anchor = bags.frame,
  })
  self.windows.bags, self.windows.bank = bags, bank
  if C_CurrencyInfo then
    for _, name in ipairs(Bags.BACKPACK_SETTERS) do
      if C_CurrencyInfo[name] then
        hooksecurefunc(C_CurrencyInfo, name, function()
          Bags:ScheduleUpdate("currencies")
        end)
      end
    end
  end
  ns.TooltipCounts:Initialize()
  ns.BlizzardBags:Initialize(bags)
  self.started = true
  self:Update()
  self:RefreshClosed()
end

function Bags:OnEvent(event, ...)
  if event == "ADDON_LOADED" then
    local loadedName = ...
    if loadedName == ns.name then
      ns.Database:Initialize()
    end
  elseif not self.started then
    return
  elseif event == "BANKFRAME_OPENED" then
    self:BankOpened()
  elseif event == "BANKFRAME_CLOSED" then
    self:BankClosed()
  elseif event == "PLAYER_REGEN_DISABLED" then
    self:CombatStarting()
  elseif event == "PLAYER_REGEN_ENABLED" then
    self:CombatEnded()
  elseif event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
    self.auctionOpen = event == "AUCTION_HOUSE_SHOW"
  elseif event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" then
    ns.Junk:MerchantChanged(event == "MERCHANT_SHOW", ns.IsEnabled())
  elseif event == "UNIT_QUEST_LOG_CHANGED" and not IsPlayerUnit(...) then
    -- Las misiones de los demás no cambian tus marcas.
    return
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    -- Llega por cada objeto que el cliente termina de cargar (en la subasta, cientos por búsqueda): solo se rehace
    -- todo si es uno de los nuestros que se leyó sin todo.
    local itemID = ...
    if ns.Inventory.Received(itemID) then
      self:ScheduleFull(event)
    end
  elseif Bags.EVENT_WORK[event] == "full" then
    self:ScheduleFull(event)
  elseif Bags.EVENT_WORK[event] then
    self:ScheduleUpdate(Bags.EVENT_WORK[event], ...)
  end
end

local eventFrame = CreateFrame("Frame")
Bags.eventFrame = eventFrame
local events = {
  "ADDON_LOADED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
}
for event in pairs(Bags.EVENT_WORK) do
  events[#events + 1] = event
end
for _, event in ipairs(events) do
  if ns.IsEventValid(event) then
    eventFrame:RegisterEvent(event)
  end
end
-- El contexto de cada aviso para /ars diag, hecho una vez. GET_ITEM_INFO_RECEIVED llega por cada objeto que carga el
-- cliente (en la subasta, cientos por búsqueda): sin ningún objeto nuestro esperando, ni se entra.
local CONTEXTS = {}
for _, event in ipairs(events) do
  CONTEXTS[event] = "Bags:Event:" .. event
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
  if event == "GET_ITEM_INFO_RECEIVED" and next(ns.Inventory.waiting) == nil then
    return
  end
  ns.Protect(CONTEXTS[event], Bags.OnEvent, Bags, event, ...)
end)

ns.Modules.Register("bags", {
  label = L.MODULE_NAME, order = 30, deferredInCombat = true,
  setEnabled = function(enabled)
    Bags:ApplyEnabled(enabled)
  end,
})

-- Pestaña, /ars bags y la línea de /ars diag: al cargarse el fichero, una sola vez (el núcleo rechaza una pestaña
-- o un comando repetidos), aunque el arranque falle o READY llegue otra vez.
ns.TabBags.Register(function(key)
  Bags:SettingChanged(key)
end, function()
  Bags:ToggleBags()
end, function()
  Bags:ResetPositions()
end)

ns.Commands.Register("bags", function()
  Bags:ToggleBags()
end, L.COMMAND_HELP)

ns.Diagnostics.AddLines("bags", function()
  return Bags:DiagnosticLines()
end)

-- Las bolsas se ponen en marcha cuando el núcleo ya sabe quién es el personaje (READY, tras elegir su perfil):
-- antes no se puede leer su interruptor y se sustituirían las bolsas de Blizzard aunque estén apagadas.
ns.Events:Register("READY", function()
  ns.Protect("Bags:Start", Bags.Start, Bags)
end)
