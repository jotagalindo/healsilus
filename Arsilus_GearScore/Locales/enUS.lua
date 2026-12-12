-- Textos en inglés del módulo de GearScore: se cargan siempre y sirven de respaldo para cualquier idioma.
-- Lo que no está aquí sale de los textos del núcleo (Arsilus/Locales).
local _, ns = ...
local L = ns.L

-- Tooltips de jugadores y objetos (Frames/Tooltips.lua)
L.GEARSCORE_VALUE = "GearScore %d"
L.GEARSCORE_LOADING = "GearScore: loading…"
L.GEARSCORE_UNAVAILABLE = "GearScore: no data"
L.ITEM_LEVEL_VALUE = "iLvl %d"

-- Hoja de personaje e inspeccionar (Frames/PaperDoll.lua)
L.SHEET_GEARSCORE = "GS %d"
L.SHEET_ITEM_LEVEL = "iLvl %d"
L.SHEET_WAITING = "GS …"

-- Pestaña GearScore (UI/TabGearScore.lua)
L.TAB_GEARSCORE = "GearScore"
L.GEAR_PLACES_TITLE = "Where to show it"
L.GEAR_PLAYERS = "Player tooltips (yours and the players you inspect)"
L.GEAR_ITEMS = "Item tooltips (gear you can equip)"
L.GEAR_CHARACTER = "Character sheet"
L.GEAR_INSPECT = "Inspect window"
L.GEAR_MORE_TITLE = "More"
L.GEAR_ITEM_LEVEL = "Show the average item level next to it"
L.GEAR_AUTO_INSPECT = "Inspect the players you point at (out of combat)"
L.GEAR_NOTE = "GearScore as in GearScoreLite, the one of the Classic addons: each item counts by its item level, its quality and its slot (the shirt does not count; hunters count their ranged weapon more). Colours go in steps of 200: grey, white, green, blue, purple and orange (Naxxramas gear is about 1200). The item level of the sheet is the one the game gives. Other players are inspected once every 5 minutes; inside dungeons, raids and PvP the game may hide who they are from addons, and then they are not inspected."

-- Diagnóstico (/ars diag)
L.DIAG_GEAR = "GearScore: module %s · your GS %d (iLvl %d, %s) · players remembered %d · inspections: asked %d (%d after waiting their turn, %d of the group), read %d, expired %d, hidden identity %d · character sheet hooked %s · inspect window hooked %s"
L.DIAG_GEAR_COMPLETE = "every item read"
L.DIAG_GEAR_INCOMPLETE = "some items not loaded yet"
L.DIAG_GEAR_TOOLTIPS = "GearScore, where the player of each tooltip came from: the tooltip %d, its frame (healing bars) %d, the mouseover %d, only their GUID %d, nothing readable %d"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "GearScore"
