-- Línea del filtro de Buscar grupo en /ars diag: si filtra, qué clase y cómo, si la ventana de Blizzard está cargada y
-- enganchada, y cómo fue la última lista (entradas, con la clase, ocultas y sin poder leer). Con ella se comprueba en
-- el juego que el filtro ve a los druidas de la lista.
local _, ns = ...
local L = ns.L

local GroupsDiagnostics = {}
ns.GroupsDiagnostics = GroupsDiagnostics

GroupsDiagnostics.MODE_TEXTS = { HIDE = L.FINDER_HIDE, MARK = L.FINDER_MARK }

local function YesNo(value)
  return value and L.DIAG_YES or L.DIAG_NO
end

-- La ventana: sin cargar, cargada pero sin enganchar (falta algo: el error está en /ars diag) o enganchada.
local function WindowText(summary)
  if summary.installed then
    return L.DIAG_GROUPS_HOOKED
  end
  if summary.loaded then
    return L.DIAG_GROUPS_NOT_HOOKED
  end
  return L.DIAG_GROUPS_NOT_LOADED
end

function GroupsDiagnostics.Line()
  local summary = ns.GroupFinder:Summary()
  local last = summary.last
  local list = L.DIAG_GROUPS_NO_LIST
  if last then
    list = string.format(L.DIAG_GROUPS_LIST, last.entries, last.matched, last.hidden, last.unknown)
  end
  local class = summary.class and ns.Config.ClassName(summary.class) or L.DIAG_GROUPS_UNKNOWN
  local mode = summary.mode and GroupsDiagnostics.MODE_TEXTS[summary.mode] or L.DIAG_GROUPS_UNKNOWN
  return string.format(L.DIAG_GROUPS, YesNo(summary.enabled), YesNo(summary.filter), class, mode, WindowText(summary),
    list)
end

function GroupsDiagnostics.Lines()
  return { GroupsDiagnostics.Line() }
end

ns.Diagnostics.AddLines("groups", GroupsDiagnostics.Lines)
