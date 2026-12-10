-- Textos en inglés del módulo de recursos: se cargan siempre y sirven de respaldo para cualquier idioma.
-- Lo que no está aquí sale de los textos del núcleo (Arsilus/Locales).
local _, ns = ...
local L = ns.L

-- Pestaña Recursos (UI/TabPower.lua)
L.TAB_POWER = "Power"
L.POWER_MANA = "Mana"
L.POWER_ENERGY = "Energy"
L.POWER_RAGE = "Rage"
L.POWER_SHOW = "Show the bar"
L.POWER_WHEN = "When"
L.POWER_WHEN_NOT_CURRENT = "Only when it is not my current power"
L.POWER_WHEN_ALWAYS = "Always"
L.POWER_LOOK_TITLE = "Look"
L.POWER_HEIGHT = "Bar height"
L.POWER_TEXT = "Text with the % and the value"
L.POWER_SMOOTH = "Smooth bars (they slide to the new value)"
L.POWER_POSITION_TITLE = "Position"
L.POWER_OFFSET_X = "Horizontal (X)"
L.POWER_OFFSET_Y = "Vertical (Y)"
L.POWER_NOTE = "The bars go under Blizzard's player frame (and under the druid's combo points) and follow it if you move it; X and Y move them from that spot. A bar only shows if your character has that power: a druid in cat or bear form sees its mana."

-- Diagnóstico de las barras (/ars diag)
L.DIAG_POWER = "Player power bars: %s · anchored %s · current power: %s · %s"
L.DIAG_POWER_ANCHOR_CONTAINER = "under the player frame's bottom area"
L.DIAG_POWER_ANCHOR_PLAYER = "under the player frame"
L.DIAG_POWER_ANCHOR_NONE = "nowhere (no PlayerFrame)"
L.DIAG_POWER_ANCHOR_NOT_YET = "not yet"
L.DIAG_POWER_UNKNOWN = "unknown"
L.DIAG_POWER_NO_BARS = "no bar ticked"
L.DIAG_POWER_BAR = "%s %s, %s / %s"
L.DIAG_POWER_SHOWN = "shown"
L.DIAG_POWER_HIDDEN = "hidden"
L.DIAG_POWER_SECRET = "secret"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Power"
