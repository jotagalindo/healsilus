-- Textos en español del módulo de recursos (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Pestaña Recursos (UI/TabPower.lua)
L.TAB_POWER = "Recursos"
L.POWER_MANA = "Maná"
L.POWER_ENERGY = "Energía"
L.POWER_RAGE = "Ira"
L.POWER_SHOW = "Ver la barra"
L.POWER_WHEN = "Cuándo"
L.POWER_WHEN_NOT_CURRENT = "Solo cuando no es mi recurso de ahora"
L.POWER_WHEN_ALWAYS = "Siempre"
L.POWER_LOOK_TITLE = "Aspecto"
L.POWER_HEIGHT = "Alto de las barras"
L.POWER_TEXT = "Texto con el % y el valor"
L.POWER_SMOOTH = "Barras suaves (se deslizan hasta el valor nuevo)"
L.POWER_POSITION_TITLE = "Posición"
L.POWER_OFFSET_X = "Horizontal (X)"
L.POWER_OFFSET_Y = "Vertical (Y)"
L.POWER_NOTE = "Las barras van debajo del marco de jugador de Blizzard (y debajo de los puntos de combo del druida) y lo siguen si lo mueves; X e Y las mueven desde ese sitio. Una barra solo sale si tu personaje tiene ese recurso: un druida en forma de gato u oso ve su maná."

-- Diagnóstico de las barras (/ars diag)
L.DIAG_POWER = "Barras de recurso del jugador: %s · ancladas %s · recurso de ahora: %s · %s"
L.DIAG_POWER_ANCHOR_CONTAINER = "debajo de la zona inferior del marco de jugador"
L.DIAG_POWER_ANCHOR_PLAYER = "debajo del marco de jugador"
L.DIAG_POWER_ANCHOR_NONE = "en ningún sitio (no hay PlayerFrame)"
L.DIAG_POWER_ANCHOR_NOT_YET = "aún no"
L.DIAG_POWER_UNKNOWN = "no se sabe"
L.DIAG_POWER_NO_BARS = "ninguna barra marcada"
L.DIAG_POWER_BAR = "%s %s, %s / %s"
L.DIAG_POWER_SHOWN = "se ve"
L.DIAG_POWER_HIDDEN = "no se ve"
L.DIAG_POWER_SECRET = "secreto"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Recursos"
