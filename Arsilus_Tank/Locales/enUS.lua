-- Textos en inglés del módulo de tanque: se cargan siempre y sirven de respaldo para cualquier idioma.
-- Lo que no está aquí sale de los textos del núcleo (Arsilus/Locales).
local _, ns = ...
local L = ns.L

-- Placas de nombre: % de vida y aggro (Frames/NamePlateThreat.lua, pestaña Aggro)
L.TAB_PLATES = "Aggro"
L.PLATES_HEALTH_TITLE = "Health %"
L.PLATES_HEALTH_SHOW = "On every nameplate"
L.PLATES_THREAT_TITLE = "My threat %"
L.PLATES_THREAT_SHOW = "On each enemy (in combat)"
L.PLATES_TARGET_TITLE = "Who the mob is hitting"
L.PLATES_TARGET_SHOW = "In a group, in combat, when it hits:"
L.PLATES_TARGET_TANK = "Tank"
L.PLATES_TARGET_OTHERS = "Others"
L.PLATES_TARGET_ME = "Me"
L.PLATES_SAMPLE = "Sample nameplate"
L.PLATES_BACKGROUND = "Dark background behind"
L.PLATES_POSITION_ABOVE_LEVEL = "Just above the level"
L.PLATES_NOTE = "Each text goes inside the health bar or next to it (above, below or on a side) and changes as soon as you move it. Inside, a text on one side stops at the one in the middle of its row."
L.PLATES_RESET = "Reset positions and sizes"
L.PLATES_RESET_CONFIRM = "Put the three nameplate texts back in their default place and size?"

-- Diagnóstico de las placas (/ars diag)
L.DIAG_PLATE_LEVEL = "Nameplates: level box found on %d of %d (if not, \"Just above the level\" uses an approximate spot)"
L.DIAG_PLATES = "Nameplates: %s · enemy plates in sight: %d · last combat: %d enemy plates, your %% readable on %d, secret on %d, not on its list on %d, never refreshed on %d"
L.DIAG_THREAT_NOW = "Threat now (your %% · your status · the mob fights): %s"
L.DIAG_THREAT_NOW_ENTRY = "%s: %s · %s · %s"
L.DIAG_VALUE_SECRET = "secret"
L.DIAG_VALUE_NOTHING = "nothing"
L.DIAG_PLATES_JOINED = "Nameplates that showed up mid-fight in the last combat: %d, your %% readable on %d, secret on %d, not on its list on %d, never refreshed on %d · plates picked up without notice: %d · your %% with no spot on screen on %d"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Tank"
