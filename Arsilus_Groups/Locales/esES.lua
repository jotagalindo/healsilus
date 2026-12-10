-- Textos en español del módulo de grupos (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Barra debajo de Buscar grupo (UI/FinderBar.lua)
L.FINDER_WITHOUT = "Sin"
L.FINDER_MY_CLASS = "Mi clase (%s)"
L.FINDER_HIDE = "Ocultar"
L.FINDER_MARK = "Marcar"
L.FINDER_HIDDEN = "%d ocultos"
L.FINDER_MARKED = "%d marcados"
L.FINDER_UNREAD = "%d sin leer"

-- Pestaña Grupos (UI/TabGroups.lua)
L.TAB_GROUPS = "Buscar grupo"
L.FINDER_SECTION_TITLE = "Buscar grupo"
L.FINDER_FILTER = "Filtrar Buscar grupo por clase"
L.FINDER_CLASS = "Clase"
L.FINDER_MODE = "Grupos y jugadores con esa clase"
L.FINDER_MODE_HIDE = "Ocultarlos"
L.FINDER_MODE_MARK = "Marcarlos (atenuados, con el icono de la clase)"
L.FINDER_NOTE = "Los mismos ajustes están en una barra debajo de la lista de Buscar grupo de Blizzard. Valen para los grupos y para los jugadores que buscan grupo; tu propia entrada nunca se toca. Dentro de una mazmorra o banda el juego esconde a los addons las clases de la lista: esas entradas se quedan como están y la barra las cuenta como sin leer."

-- Diagnóstico del filtro (/ars diag)
L.DIAG_GROUPS = "Buscar grupo: módulo %s · filtro %s · %s · %s · ventana %s · última lista: %s"
L.DIAG_GROUPS_HOOKED = "enganchada"
L.DIAG_GROUPS_NOT_HOOKED = "cargada pero sin enganchar"
L.DIAG_GROUPS_NOT_LOADED = "aún sin cargar"
L.DIAG_GROUPS_NO_LIST = "ninguna aún"
L.DIAG_GROUPS_LIST = "%d entradas, %d con la clase, %d ocultas, %d sin leer"
L.DIAG_GROUPS_UNKNOWN = "no se sabe"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Grupos"
