-- Textos en español del módulo de bolsas (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Ventanas
L.BAGS_TITLE = "Bolsas"
L.BANK_TITLE = "Banco"
L.TITLE_OTHER = "%s · %s"
L.SEARCH_HINT = "Buscar"
L.CHARACTERS_BUTTON = "Personajes"
L.BANK_BUTTON = "Banco"
L.DELETE_CHARACTER = "Borrar personaje…"
L.DELETE_CONFIRM = "¿Borrar las bolsas y el banco guardados de %s?"
L.NO_BANK_SAVED = "Aún no hay banco guardado de %s: visita a un banquero con ese personaje."
L.FOOTER_SLOTS = "%d/%d libres"
L.FOOTER_SAVED = "%d objetos (guardados)"
-- Libres de una bolsa de profesión en el título de Libres: "Hierbas 3/12".
L.FREE_SPECIAL = "%s %d/%d"
L.FAMILY_QUIVER = "Carcaj"
L.FAMILY_AMMO = "Munición"
L.FAMILY_SOUL = "Almas"
L.FAMILY_LEATHERWORKING = "Peletería"
L.FAMILY_INSCRIPTION = "Inscripción"
L.FAMILY_HERB = "Hierbas"
L.FAMILY_ENCHANTING = "Encantamiento"
L.FAMILY_ENGINEERING = "Ingeniería"
L.FAMILY_GEM = "Gemas"
L.FAMILY_MINING = "Minería"
L.FAMILY_PROFESSION = "Profesión"
-- Botón Limpiar de la ventana de bolsas (C_Container.SortBags, como el de Blizzard).
L.CLEANUP_BUTTON = "Limpiar"
L.CLEANUP_TOOLTIP = "Ordena y junta los objetos como el botón de Blizzard, y mete en cada bolsa de profesión lo que cabe en ella."
L.CLEANUP_IN_COMBAT = "Las bolsas no se pueden limpiar en combate."
L.SELL_MODE_TITLE = "Modo vender"
L.SELL_MODE_TOOLTIP = "Haz clic en un objeto para marcarlo o desmarcarlo para vender, junto con todos los iguales. Lo marcado, y lo gris que no hayas desmarcado, se vende solo al abrir un mercader. Para terminar, vuelve a pulsar este botón o cierra las bolsas."
L.JUNK_NO_VALUE = "Los mercaderes no compran ese objeto: no se puede marcar para vender."
L.JUNK_SOLD = "Vendidos %d objetos marcados por %s."
L.MOVE_MENU_TITLE = "Mostrar en el apartado"
L.BAG_SLOT_EMPTY = "Hueco de bolsa vacío"
L.BAG_BACKPACK = "Mochila"
L.BAG_BACKPACK_HINT = "Suelta aquí un objeto para guardarlo en la mochila."
L.BAG_SLOT_HINT = "Suelta aquí una bolsa para ponerla en este hueco (cambia la que haya). Arrastra esta para quitarla o moverla."
L.BANK_SLOT_BUY = "Comprar este hueco de bolsa del banco"
L.BANK_SLOT_COST = "Precio: %s"
L.BANK_SLOT_BUY_CLICK = "Haz clic para comprarlo (el juego te pide confirmarlo)."
L.BANK_SLOT_BUY_COMBAT = "Puedes comprarlo fuera de combate."
L.BANK_SLOT_LOCKED = "Hueco de bolsa del banco sin comprar"
L.BANK_SLOT_BUY_FIRST = "Compra antes los anteriores."

-- Apartados
L.CATEGORY_EQUIPMENT = "Equipo"
L.CATEGORY_CONSUMABLES = "Consumibles"
L.CATEGORY_MATERIALS = "Materiales"
L.CATEGORY_QUEST = "Misión"
L.CATEGORY_KEYS = "Llaves"
L.CATEGORY_OTHER = "Otros"
L.CATEGORY_JUNK = "Basura"
L.CATEGORY_FREE = "Libres"
L.CATEGORY_AUTOMATIC = "Automático"

-- Tooltips
L.TOOLTIP_LINE = "%d (bolsas %d, banco %d)"
L.TOOLTIP_TOTAL = "Total"

-- Pestaña de opciones
L.TAB_LABEL = "Bolsas"
L.TAB_SECTION = "Ventana de bolsas"
L.OPTION_REPLACE = "Usar estas bolsas en vez de las de Blizzard"
L.OPTION_COLUMNS = "Objetos por fila"
L.OPTION_SIZE = "Tamaño de los objetos"
L.OPTION_TOOLTIPS = "Cuántos tienen tus personajes en los tooltips de objeto"
L.OPTION_KEYRING = "Ver el llavero en las bolsas"
L.OPTION_COMPACT = "Compactar los apartados: los pequeños, uno al lado de otro"
L.TAB_HELP = "La B, el botón de la mochila y \"abrir todas las bolsas\" abren esta ventana. Para moverla, arrástrala por cualquier parte que no sea un objeto o un botón, también en combate. Alt + clic derecho en un objeto lo cambia de apartado; \"Automático\" lo devuelve a su sitio."
L.OPEN_BAGS = "Abrir las bolsas"
L.RESET_POSITIONS = "Recolocar las ventanas"

-- Comando y diagnóstico
L.COMMAND_HELP = "/ars bags (abrir o cerrar las bolsas)"
L.DIAG_LINE = "Bolsas: sustituye a las de Blizzard %s, personajes guardados %d, objetos que el cliente no supo clasificar %d, botones de objeto %d para %d huecos"
L.DIAG_TRACE_HEADER = "Bolsas, últimas lecturas completas (la más nueva primero). Subasta abierta ahora: %s; objetos que espera del cliente: %d"
L.DIAG_TRACE_LINE = "  nº %d por %s · subasta %s · %d objetos: sin calidad %d (secreta %d), completados con lo último sabido %d, con marca de misión %d"
L.DIAG_TRACE_NO_EVENT = "la entrada o un cambio de opciones"
L.DIAG_NOT_LOADED = "Bolsas: los datos guardados aún no se han cargado"
L.YES = "sí"
L.NO = "no"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana) y aviso de /ars bags apagadas.
L.MODULE_NAME = "Bolsas"
L.DISABLED_NOTE = "Las bolsas están desactivadas en este personaje: actívalas en la pestaña Módulos, en el menú del minimapa o con /ars on bags."
-- Aviso de /ars bags si las bolsas no pudieron arrancar en esta sesión.
L.NOT_STARTED = "Las bolsas no han podido arrancar en esta sesión: el error sale en /ars diag."
