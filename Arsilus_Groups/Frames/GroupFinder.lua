-- Filtro por clase de la ventana de Buscar grupo de Blizzard. En Forever es Blizzard_GroupFinder_VanillaStyle
-- (Blizzard_LFGVanilla_Browse.lua, rama forever de wow-ui-source), que se carga la primera vez que se abre:
-- LFGBrowseFrame:UpdateResultList pide la lista al cliente, la ordena con la global LFGBrowseUtil_SortSearchResults y
-- la pinta; cada fila se pinta con la global LFGBrowseSearchEntry_Update(fila), que lleva fila.resultID.
-- Se engancha a las dos (hooksecurefunc): al ordenar se cuentan las entradas y, en "ocultar", se quitan de la misma
-- tabla las que llevan la clase; al pintar una fila, en "marcar", se atenúa y lleva el icono de la clase.
-- La clase de cada miembro (C_LFGList.GetSearchResultPlayerInfo) llega secreta dentro de una mazmorra o banda
-- (SecretInChatMessagingLockdown): esas entradas se dejan como están y se cuentan aparte. Nada de esto es protegido.
local _, ns = ...

local GroupFinder = {
  -- Ganchos puestos y barra creada (una vez por sesión).
  installed = false,
  -- La última lista que pasó por el filtro: { entries, matched, hidden, unknown }, o nil si el filtro no estaba
  -- encendido entonces o aún no pasó ninguna.
  last = nil,
}
ns.GroupFinder = GroupFinder

-- El addon de Blizzard con la ventana, sus dos funciones globales y su marco.
GroupFinder.BLIZZARD_ADDON = "Blizzard_GroupFinder_VanillaStyle"
GroupFinder.SORT_FUNCTION = "LFGBrowseUtil_SortSearchResults"
GroupFinder.ENTRY_FUNCTION = "LFGBrowseSearchEntry_Update"
-- Fila marcada: su transparencia y el icono de la clase (el atlas de esa ventana, groupfinder-icon-class-<clase>),
-- a la izquierda de sus iconos de rol (fila.DataDisplay).
GroupFinder.MARKED_ALPHA = 0.45
GroupFinder.MARK_SIZE = 16
GroupFinder.MARK_ATLAS = "groupfinder-icon-class-"

-- Ajustes del filtro, o nil si no se filtra nada: módulo apagado en este personaje, apartado sin preparar o sin
-- perfil activo.
local function Settings()
  if not ns.IsEnabled() or not ns.SectionReady() then
    return nil
  end
  local active = ns.Profiles.active
  return active and active.finder or nil
end
GroupFinder.Settings = Settings

-- Clase del personaje (su nombre de fichero, "DRUID"), o nil si no llega.
function GroupFinder.PlayerClass()
  local _, classFile = UnitClass("player")
  if ns.IsSecret(classFile) or type(classFile) ~= "string" then
    return nil
  end
  return classFile
end

-- Clase que se filtra: la elegida o, con PLAYER, la del personaje (nil si no se sabe).
function GroupFinder.TargetClass(settings)
  if settings.class ~= ns.Database.PLAYER_CLASS then
    return settings.class
  end
  return GroupFinder.PlayerClass()
end

-- Ajustes y clase si el filtro está encendido y se sabe la clase; si no, nil.
function GroupFinder.Active()
  local settings = Settings()
  if not settings or not settings.filter then
    return nil
  end
  local classFile = GroupFinder.TargetClass(settings)
  if not classFile then
    return nil
  end
  return settings, classFile
end

-- Opciones del menú de clase: la del personaje primero ("Mi clase (Druida)") y las nueve de vanilla, con el nombre que
-- da el cliente.
function GroupFinder.ClassOptions()
  local L = ns.L
  local playerClass = GroupFinder.PlayerClass()
  local options = {
    { value = ns.Database.PLAYER_CLASS, label = string.format(L.FINDER_MY_CLASS, ns.Config.ClassName(playerClass)) },
  }
  for _, classFile in ipairs(ns.Database.CLASSES) do
    options[#options + 1] = { value = classFile, label = ns.Config.ClassName(classFile) }
  end
  return options
end

-- Un campo de una tabla que puede llegar secreta (no se puede indexar): nil si la tabla es secreta o no es tabla.
local function Field(values, key)
  if ns.IsSecret(values) or type(values) ~= "table" then
    return nil
  end
  return values[key]
end

-- Qué es una entrada de la lista para la clase classFile: "self" (la tuya, nunca se toca), "has" (alguien de esa
-- clase), "clear" (nadie) o "unknown" (algo llegó secreto o vacío y ninguno de los que se leyeron es de esa clase).
-- Un secreto no se compara.
function GroupFinder.Classify(resultID, classFile)
  local info = C_LFGList.GetSearchResultInfo(resultID)
  local hasSelf, members = Field(info, "hasSelf"), Field(info, "numMembers")
  if ns.IsSecret(hasSelf) or ns.IsSecret(members) or type(members) ~= "number" then
    return "unknown"
  end
  if hasSelf then
    return "self"
  end
  local unread = false
  for member = 1, members do
    local memberClass = Field(C_LFGList.GetSearchResultPlayerInfo(resultID, member), "classFilename")
    if ns.IsSecret(memberClass) or type(memberClass) ~= "string" then
      unread = true
    elseif memberClass == classFile then
      return "has"
    end
  end
  return unread and "unknown" or "clear"
end

-- Gancho de LFGBrowseUtil_SortSearchResults(results): con el filtro encendido, cuenta cada entrada y, en "ocultar",
-- quita de results (la misma tabla, que Blizzard pinta después) las que llevan la clase. Solo reescribe la tabla si
-- quita algo. Después pone al día el recuento de la barra.
function GroupFinder:FilterResults(results)
  local settings, classFile = GroupFinder.Active()
  if not settings or type(results) ~= "table" then
    self.last = nil
    ns.FinderBar:Refresh()
    return
  end
  local counts = { entries = #results, matched = 0, hidden = 0, unknown = 0 }
  local kept = {}
  for _, resultID in ipairs(results) do
    local kind = GroupFinder.Classify(resultID, classFile)
    if kind == "has" then
      counts.matched = counts.matched + 1
    elseif kind == "unknown" then
      counts.unknown = counts.unknown + 1
    end
    if kind == "has" and settings.mode == "HIDE" then
      counts.hidden = counts.hidden + 1
    else
      kept[#kept + 1] = resultID
    end
  end
  if counts.hidden > 0 then
    for position = 1, counts.entries do
      results[position] = kept[position]
    end
  end
  self.last = counts
  ns.FinderBar:Refresh()
end

-- El icono de la clase de una fila, creado la primera vez (las filas las recicla Blizzard: se guarda en la fila).
local function EntryMark(entry)
  local mark = rawget(entry, "arsilusGroupsMark")
  if mark then
    return mark
  end
  mark = entry:CreateTexture(nil, "OVERLAY")
  mark:SetSize(GroupFinder.MARK_SIZE, GroupFinder.MARK_SIZE)
  local roles = rawget(entry, "DataDisplay")
  if roles then
    mark:SetPoint("RIGHT", roles, "LEFT", -4, 0)
  else
    mark:SetPoint("RIGHT", entry, "RIGHT", -4, 0)
  end
  entry.arsilusGroupsMark = mark
  return mark
end

-- Gancho de LFGBrowseSearchEntry_Update(fila): en "marcar", una fila con la clase queda atenuada y con su icono. Una
-- fila que se marcó y ya no toca (otra entrada en la misma fila reciclada, el filtro apagado) vuelve a como estaba;
-- una que nunca se marcó no se toca.
function GroupFinder:MarkEntry(entry)
  local settings, classFile = GroupFinder.Active()
  local resultID = rawget(entry, "resultID")
  local marked = settings ~= nil and settings.mode == "MARK" and resultID ~= nil
    and GroupFinder.Classify(resultID, classFile) == "has"
  if marked then
    local mark = EntryMark(entry)
    mark:SetAtlas(GroupFinder.MARK_ATLAS .. string.lower(classFile))
    mark:Show()
    entry:SetAlpha(GroupFinder.MARKED_ALPHA)
    entry.arsilusGroupsMarked = true
  elseif rawget(entry, "arsilusGroupsMarked") then
    entry.arsilusGroupsMark:Hide()
    entry:SetAlpha(1)
    entry.arsilusGroupsMarked = false
  end
end

-- ¿Está cargada la ventana de Blizzard? C_AddOns.IsAddOnLoaded da (cargándose o cargado, cargado).
function GroupFinder.IsBlizzardLoaded()
  local addOns = C_AddOns
  if not addOns or not addOns.IsAddOnLoaded then
    return false
  end
  local _, loaded = addOns.IsAddOnLoaded(GroupFinder.BLIZZARD_ADDON)
  return loaded == true
end

-- Engancha las dos funciones de la ventana y crea la barra debajo, una vez. Sin ellas (otra versión de la ventana) lo
-- anota en /ars diag y no hace nada.
function GroupFinder:Install()
  if self.installed then
    return
  end
  local sortFunction, entryFunction = _G[GroupFinder.SORT_FUNCTION], _G[GroupFinder.ENTRY_FUNCTION]
  local browseFrame = LFGBrowseFrame
  if type(sortFunction) ~= "function" or type(entryFunction) ~= "function" or not browseFrame then
    ns.RecordError("Groups:Install", "the group finder list functions are missing")
    return
  end
  hooksecurefunc(GroupFinder.SORT_FUNCTION, function(results)
    ns.ProtectOnce("Groups:Filter", GroupFinder.FilterResults, GroupFinder, results)
  end)
  hooksecurefunc(GroupFinder.ENTRY_FUNCTION, function(entry)
    ns.ProtectOnce("Groups:Mark", GroupFinder.MarkEntry, GroupFinder, entry)
  end)
  self.installed = true
  ns.FinderBar:Build(browseFrame)
  self:Refresh()
end

-- Tras cambiar un ajuste, el perfil o el interruptor: la barra al día y, con la ventana a la vista, la lista otra vez
-- (UpdateResultList la vuelve a pedir al cliente y pasa por los ganchos). Cerrada, Blizzard la rehace al abrirla.
function GroupFinder:Refresh()
  ns.FinderBar:Refresh()
  if not self.installed then
    return
  end
  local browseFrame = LFGBrowseFrame
  if browseFrame:IsVisible() then
    browseFrame:UpdateResultList()
  end
end

-- Lo que dice /ars diag. enabled: hay ajustes (módulo encendido y perfil activo).
function GroupFinder:Summary()
  local settings = Settings()
  return {
    enabled = settings ~= nil, filter = settings ~= nil and settings.filter,
    class = settings and GroupFinder.TargetClass(settings), mode = settings and settings.mode,
    loaded = GroupFinder.IsBlizzardLoaded(), installed = self.installed, last = self.last,
  }
end

-- Marco propio: la carga de la ventana de Blizzard, protegida.
local eventFrame = CreateFrame("Frame")
GroupFinder.eventFrame = eventFrame
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(_, _, loadedName)
  if loadedName == GroupFinder.BLIZZARD_ADDON then
    ns.Protect("Groups:Install", GroupFinder.Install, GroupFinder)
  end
end)

-- Del núcleo: perfil listo (READY; si la ventana ya estaba cargada, se engancha ahora), otro perfil y otros ajustes
-- del filtro.
ns.Events:Register("READY", function()
  if GroupFinder.IsBlizzardLoaded() then
    GroupFinder:Install()
  end
  GroupFinder:Refresh()
end)
ns.Events:Register("PROFILE_CHANGED", function()
  GroupFinder:Refresh()
end)
ns.Events:Register("SETTINGS_CHANGED", function(section)
  if section == "finder" then
    GroupFinder:Refresh()
  end
end)
