-- Textos en inglés: se cargan siempre y sirven de respaldo para cualquier idioma.
local _, ns = ...
local L = ns.L

-- Errores registrados
L.ERROR_RECORDED = "error in %s: %s (see /ars diag)"

-- Ventana de configuración
L.CONFIG_TITLE = "Arsilus"
L.CONFIG_PENDING = "Pending: applies when combat ends"
L.PROFILES_ACTIVE = "Active profile: %s"
L.SOURCE_SPEC = "%s · specialization %d"
L.SOURCE_SPEC_NAMED = "%s · specialization %d · %s"
L.SOURCE_CHARACTER = "%s · own profile"
L.SOURCE_CLASS = "%s · class profile"
L.SETTINGS_DESCRIPTION = "Arsilus: healing frames, nameplate aggro and bags for WoW Forever, each one a module you can turn off. Type /ars to open the settings at any time."
L.SETTINGS_OPEN = "Open Arsilus settings"
L.ACCEPT = "Accept"
L.CLOSE = "Close"
L.MENU_UNAVAILABLE = "Menus are not available in this client (see /ars diag)."
L.REMOVE = "Remove"

-- Texturas de barra
L.TEXTURE_BLIZZARD = "Blizzard"
L.TEXTURE_RAID = "Raid"
L.TEXTURE_FLAT = "Flat"

-- Selector de color
L.COLOR_PICKER_UNAVAILABLE = "The color picker is not available in this client."

-- Pestaña Perfiles
L.TAB_PROFILES = "Profiles"
L.PROFILES_USE_CLASS = "Use the shared class profile"
L.PROFILES_USE_SPEC = "Separate profile per specialization"
L.PROFILES_SPEC_GROUP = "Active specialization: %d"
L.PROFILES_SPEC_GROUP_NAMED = "Active specialization: %d · %s"
L.PROFILES_COPY = "Copy from..."
L.PROFILES_COPY_CONFIRM = "Replace %s with a copy of %s?"
L.PROFILES_RESET = "Reset"
L.PROFILES_RESET_CONFIRM = "Reset %s to its defaults?"
L.PROFILES_EXPORT = "Export"
L.PROFILES_EXPORT_TITLE = "Copy this text (Ctrl+C) to share the profile"
L.PROFILES_IMPORT = "Import"
L.PROFILES_IMPORT_TITLE = "Paste an Arsilus or Healsilus profile (Ctrl+V)"
L.IMPORT_FAILED = "Import failed: %s"
L.IMPORT_CONFIRM = "Replace the settings this text brings in %s? The rest of the profile stays as it is."
L.PROFILES_NO_SOURCES = "No other profiles yet."
L.PROFILES_COMBAT_NOTE = "Changes made in combat apply when combat ends."
L.PROFILES_SAVED = "Saved profiles"
L.PROFILES_SAVED_CLASS = "Class"
L.PROFILES_IN_USE = "%s (in use)"
L.PROFILES_COPY_ROW = "Copy"
L.PROFILES_EDIT_ROW = "Edit"
L.PROFILES_EDITING_ROW = "%s (editing)"
L.PROFILES_MISSING_ROW = "%s (no profile yet)"
L.PROFILES_EDITING = "Editing: %s"
L.PROFILES_EDIT_NOTE = "Editing a profile that is not in use changes nothing until you use it."
L.PROFILES_EDITING_BACK = "Back to the one in use"
L.PROFILES_SAVED_MORE = "and %d more (all of them are in Copy from...)"

-- Diagnóstico y comandos
L.DIAG_HEADER = "Arsilus %s · client %s (%s) · Interface %s"
L.DIAG_OK = "OK"
L.DIAG_MISSING = "MISSING"
L.DIAG_EVENT = "event %s: %s"
L.DIAG_PROFILE = "Profile source: %s · queued actions: %d"
L.DIAG_FIXES = "Saved data corrected: %s"
L.DIAG_NO_ERRORS = "No errors recorded."
L.DEBUG_ON = "Debug messages on."
L.DEBUG_OFF = "Debug messages off."
L.DEBUG_NO_SAVED_DATA = "Arsilus could not load its saved data this session (see /ars diag): debug messages cannot be switched until it does."
L.HELP = "Commands: /ars (settings), /ars diag, /ars debug, /ars minimap, /ars on|off <module>, /ars theme [name] (/arsilus and /hs work too)"
L.DIAG_THEME = "General theme: %s (%s) · pieces it paints: %d"
L.THEME_CURRENT = "General theme: %s. Themes: %s. Type /ars theme <name> to change it."
L.THEME_CHOSEN = "General theme: %s."
L.THEME_UNKNOWN = "There is no general theme called %s. Themes: %s."

-- Botón del minimapa
L.MINIMAP_TOOLTIP_LEFT = "Left-click: settings"
L.MINIMAP_TOOLTIP_RIGHT = "Right click: turn modules on or off"
L.MINIMAP_TOOLTIP_DRAG = "Drag: move this button"
L.MINIMAP_SHOW = "Minimap button"
L.MINIMAP_HIDDEN = "Minimap button hidden. Type /ars minimap to show it again."
L.MINIMAP_SHOWN = "Minimap button shown."
-- Línea de un módulo en el tooltip (Diagnostics.ModuleLine con forTooltip): corta y remitiendo a /ars diag.
L.MINIMAP_MODULE_NOT_RUNNING = "Module %s: %s · not running this session (see /ars diag)"
L.MINIMAP_MODULE_NOT_APPLIED = "last switch not applied yet (see /ars diag)"

-- Fuentes
L.FONT_FRIZQT = "Friz Quadrata"
L.FONT_ARIALN = "Arial Narrow"
L.FONT_MORPHEUS = "Morpheus"
L.FONT_SKURRI = "Skurri"

-- Tamaño y posición de un elemento
L.APPEARANCE_SIZE = "Size"
L.APPEARANCE_POINT = "Position"

-- Puntos de anclaje
L.POINT_TOPLEFT = "Top left"
L.POINT_TOP = "Top"
L.POINT_TOPRIGHT = "Top right"
L.POINT_LEFT = "Left"
L.POINT_CENTER = "Center"
L.POINT_RIGHT = "Right"
L.POINT_BOTTOMLEFT = "Bottom left"
L.POINT_BOTTOM = "Bottom"
L.POINT_BOTTOMRIGHT = "Bottom right"

-- Desplazamientos
L.APPEARANCE_OFFSET_X = "Horizontal offset"
L.APPEARANCE_OFFSET_Y = "Vertical offset"

-- Sí y no del diagnóstico
L.DIAG_YES = "yes"
L.DIAG_NO = "no"

-- Posiciones de los iconos de auras por fuera de la barra
L.AURA_POSITION_ABOVE = "Above the bar"
L.AURA_POSITION_BELOW = "Below the bar"
L.AURA_POSITION_OUTSIDE_LEFT = "Left of the bar"
L.AURA_POSITION_OUTSIDE_RIGHT = "Right of the bar"

-- Módulos (Core/Modules.lua): /ars on|off, pestaña Módulos, menú del minimapa y /ars diag.
L.MODULE_ENABLED = "Module %s: on."
L.MODULE_DISABLED = "Module %s: off for this character. Turn it on in the Modules tab, the minimap menu or with /ars on %s."
L.MODULE_AFTER_COMBAT = "It will apply when combat ends."
L.MODULE_UNKNOWN = "Unknown module."
L.MODULE_NO_SAVED_DATA = "Arsilus could not load its saved data this session (see /ars diag): modules cannot be switched until it does."
L.MODULE_USAGE = "Usage: /ars on|off <module>."
L.MODULE_LIST = "Modules: %s"
L.MODULE_NOT_APPLIED = "Module %s: saved, but it could not be applied now (see /ars diag); it will apply the next time you log in."
L.SECTION_NOT_READY = "%s is not running this session: its settings could not be prepared (see /ars diag)."
L.MODULE_ON = "on"
L.MODULE_OFF = "off"
L.DIAG_MODULE = "Module %s: %s"
L.DIAG_HANDOVER = "Settings brought over from %s · modules done: %s"
L.DIAG_NONE = "none"
L.DIAG_MODULE_NOT_RUNNING = "Module %s: %s for this character · not running this session: its settings could not be prepared (see the errors below)"
L.DIAG_MODULE_NOT_APPLIED = "the last switch is saved but could not be applied (see the errors below); it will apply the next time you log in"
L.DIAG_SECTION_FAILED = "Section %s: settings could not be prepared (see the errors below)"

-- Ventana: grupo del núcleo y pestaña Módulos.
L.GROUP_GENERAL = "General"
L.TAB_MODULES = "Modules"
L.MODULES_TITLE = "On for this character"
L.MODULES_NOTE = "Each switch applies at once and is saved for this character. The tabs of a module that is off stay here, so you can still change its options."
L.MODULES_NONE = "No module is loaded: enable Arsilus_Healing, Arsilus_Tank, Arsilus_Bags, Arsilus_Power, Arsilus_Groups or Arsilus_GearScore in the AddOns list."
L.MODULES_ACCOUNT = "Whole account"

-- Pestaña Apariencia (estilo general de las ventanas).
L.TAB_THEME = "Appearance"
L.THEME_TITLE = "General theme"
L.THEME_DROPDOWN = "Look of the Arsilus windows"
L.THEME_NOTE = "Changes at once the settings window, the bags and the bank, and every button, check box and list in them, for the whole account. The healing frames keep their own styles (Healing > Styles) and the nameplates do not change."
L.THEME_FLAT = "Flat"
L.THEME_VANILLA = "Vanilla"
