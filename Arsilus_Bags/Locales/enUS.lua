-- Textos en inglés del módulo de bolsas: se cargan siempre y sirven de respaldo para cualquier idioma.
local _, ns = ...
local L = ns.L

-- Ventanas
L.BAGS_TITLE = "Bags"
L.BANK_TITLE = "Bank"
L.TITLE_OTHER = "%s · %s"
L.SEARCH_HINT = "Search"
L.CHARACTERS_BUTTON = "Characters"
L.BANK_BUTTON = "Bank"
L.DELETE_CHARACTER = "Delete character…"
L.DELETE_CONFIRM = "Delete the saved bags and bank of %s?"
L.NO_BANK_SAVED = "No bank saved for %s yet: visit a banker with that character."
L.FOOTER_SLOTS = "%d/%d free"
L.FOOTER_SAVED = "%d items (saved)"
-- Libres de una bolsa de profesión en el título de Libres: "Herbs 3/12".
L.FREE_SPECIAL = "%s %d/%d"
L.FAMILY_QUIVER = "Quiver"
L.FAMILY_AMMO = "Ammo"
L.FAMILY_SOUL = "Soul"
L.FAMILY_LEATHERWORKING = "Leatherworking"
L.FAMILY_INSCRIPTION = "Inscription"
L.FAMILY_HERB = "Herbs"
L.FAMILY_ENCHANTING = "Enchanting"
L.FAMILY_ENGINEERING = "Engineering"
L.FAMILY_GEM = "Gems"
L.FAMILY_MINING = "Mining"
L.FAMILY_PROFESSION = "Profession"
-- Botón Limpiar de la ventana de bolsas (C_Container.SortBags, como el de Blizzard).
L.CLEANUP_BUTTON = "Clean up"
L.CLEANUP_TOOLTIP = "Sorts and stacks the items like Blizzard's button, and moves into each profession bag what fits there."
L.CLEANUP_IN_COMBAT = "The bags cannot be cleaned up in combat."
L.SELL_MODE_TITLE = "Sell mode"
L.SELL_MODE_TOOLTIP = "Click an item to mark or unmark it, and every item like it, for selling. Marked items, and grey items you did not unmark, are sold as soon as you open a merchant. Click this button again or close the bags to stop."
L.JUNK_NO_VALUE = "Merchants do not buy that item: it cannot be marked for selling."
L.JUNK_SOLD = "Sold %d marked items for %s."
L.MOVE_MENU_TITLE = "Show in section"
L.BAG_SLOT_EMPTY = "Empty bag slot"
L.BAG_BACKPACK = "Backpack"
L.BAG_BACKPACK_HINT = "Drop an item here to put it in your backpack."
L.BAG_SLOT_HINT = "Drop a bag here to put it in this slot (it swaps the one there). Drag this one to take it out or move it."
L.BANK_SLOT_BUY = "Buy this bank bag slot"
L.BANK_SLOT_COST = "Price: %s"
L.BANK_SLOT_BUY_CLICK = "Click to buy it (the game asks you to confirm)."
L.BANK_SLOT_BUY_COMBAT = "You can buy it out of combat."
L.BANK_SLOT_LOCKED = "Bank bag slot not bought"
L.BANK_SLOT_BUY_FIRST = "Buy the ones before it first."

-- Apartados
L.CATEGORY_EQUIPMENT = "Equipment"
L.CATEGORY_CONSUMABLES = "Consumables"
L.CATEGORY_MATERIALS = "Materials"
L.CATEGORY_QUEST = "Quest"
L.CATEGORY_KEYS = "Keys"
L.CATEGORY_OTHER = "Other"
L.CATEGORY_JUNK = "Junk"
L.CATEGORY_FREE = "Free"
L.CATEGORY_AUTOMATIC = "Automatic"

-- Tooltips
L.TOOLTIP_LINE = "%d (bags %d, bank %d)"
L.TOOLTIP_TOTAL = "Total"

-- Pestaña de opciones
L.TAB_LABEL = "Bags"
L.TAB_SECTION = "Bags window"
L.OPTION_REPLACE = "Use these bags instead of Blizzard's"
L.OPTION_COLUMNS = "Items per row"
L.OPTION_SIZE = "Item size"
L.OPTION_TOOLTIPS = "Show how many your characters have in item tooltips"
L.OPTION_KEYRING = "Show the keyring in the bags"
L.OPTION_COMPACT = "Compact sections: small ones side by side"
L.TAB_HELP = "B, the backpack button and \"open all bags\" open this window. Drag it by any part that is not an item or a button to move it, also in combat. Alt + right-click an item to move it to another section; \"Automatic\" puts it back."
L.OPEN_BAGS = "Open the bags"
L.RESET_POSITIONS = "Put the windows back in place"

-- Comando y diagnóstico
L.COMMAND_HELP = "/ars bags (open or close the bags)"
L.DIAG_LINE = "Bags: replaces Blizzard's %s, saved characters %d, items the client could not classify %d, item buttons %d for %d slots"
L.DIAG_TRACE_HEADER = "Bags, last full reads (newest first). Auction house open now: %s; items waiting for the client: %d"
L.DIAG_TRACE_LINE = "  #%d by %s · auction house %s · %d items: without quality %d (secret %d), completed with the last known %d, with a quest mark %d"
L.DIAG_TRACE_NO_EVENT = "login or a settings change"
L.DIAG_NOT_LOADED = "Bags: saved data not loaded yet"
L.YES = "yes"
L.NO = "no"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana) y aviso de /ars bags apagadas.
L.MODULE_NAME = "Bags"
L.DISABLED_NOTE = "Bags are off for this character: turn them on in the Modules tab, the minimap menu or with /ars on bags."
-- Aviso de /ars bags si las bolsas no pudieron arrancar en esta sesión.
L.NOT_STARTED = "Bags could not start this session: the error is in /ars diag."
