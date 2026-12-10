-- Textos en inglés del módulo de grupos: se cargan siempre y sirven de respaldo para cualquier idioma.
-- Lo que no está aquí sale de los textos del núcleo (Arsilus/Locales).
local _, ns = ...
local L = ns.L

-- Barra debajo de Buscar grupo (UI/FinderBar.lua)
L.FINDER_WITHOUT = "Without"
L.FINDER_MY_CLASS = "My class (%s)"
L.FINDER_HIDE = "Hide"
L.FINDER_MARK = "Mark"
L.FINDER_HIDDEN = "%d hidden"
L.FINDER_MARKED = "%d marked"
L.FINDER_UNREAD = "%d unreadable"

-- Pestaña Grupos (UI/TabGroups.lua)
L.TAB_GROUPS = "Group finder"
L.FINDER_SECTION_TITLE = "Group finder"
L.FINDER_FILTER = "Filter the group finder by class"
L.FINDER_CLASS = "Class"
L.FINDER_MODE = "Groups and players with that class"
L.FINDER_MODE_HIDE = "Hide them"
L.FINDER_MODE_MARK = "Mark them (dimmed, with the class icon)"
L.FINDER_NOTE = "The same settings are on a bar under Blizzard's group finder list. They apply to groups and to players looking for a group; your own listing is never touched. Inside a dungeon or raid the game hides the classes of the list from addons: those entries stay as they are and the bar counts them as unreadable."

-- Diagnóstico del filtro (/ars diag)
L.DIAG_GROUPS = "Group finder: module %s · filter %s · %s · %s · window %s · last list: %s"
L.DIAG_GROUPS_HOOKED = "hooked"
L.DIAG_GROUPS_NOT_HOOKED = "loaded but not hooked"
L.DIAG_GROUPS_NOT_LOADED = "not loaded yet"
L.DIAG_GROUPS_NO_LIST = "none yet"
L.DIAG_GROUPS_LIST = "%d entries, %d with the class, %d hidden, %d unreadable"
L.DIAG_GROUPS_UNKNOWN = "unknown"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Groups"
