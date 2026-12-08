-- Textos en español del módulo de tanque (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Placas de nombre: % de vida y aggro (Frames/NamePlateThreat.lua, pestaña Aggro)
L.TAB_PLATES = "Aggro"
L.PLATES_HEALTH_TITLE = "% de vida"
L.PLATES_HEALTH_SHOW = "En todas las placas"
L.PLATES_THREAT_TITLE = "Mi % de amenaza"
L.PLATES_THREAT_SHOW = "En cada enemigo (en combate)"
L.PLATES_TARGET_TITLE = "A quién pega el mob"
L.PLATES_TARGET_SHOW = "En grupo, en combate, si pega a:"
L.PLATES_TARGET_TANK = "Tanque"
L.PLATES_TARGET_OTHERS = "Otros"
L.PLATES_TARGET_ME = "Mí"
L.PLATES_SAMPLE = "Placa de ejemplo"
L.PLATES_BACKGROUND = "Fondo oscuro detrás"
L.PLATES_POSITION_ABOVE_LEVEL = "Justo encima del nivel"
L.PLATES_NOTE = "Cada texto va dentro de la barra de vida o junto a ella (encima, debajo o a un lado) y cambia en cuanto lo mueves. Dentro, un texto a un lado llega como mucho hasta el del centro de su fila."
L.PLATES_RESET = "Restablecer posiciones y tamaños"
L.PLATES_RESET_CONFIRM = "¿Devolver los tres textos de las placas a su sitio y tamaño de serie?"

-- Diagnóstico de las placas (/ars diag)
L.DIAG_PLATE_LEVEL = "Placas: recuadro del nivel encontrado en %d de %d (si no, \"Justo encima del nivel\" usa un sitio aproximado)"
L.DIAG_PLATES = "Placas de nombre: %s · placas de enemigo a la vista: %d · último combate: %d placas de enemigo, tu %% legible en %d, secreto en %d, fuera de su lista en %d, sin repasar en %d"
L.DIAG_THREAT_NOW = "Amenaza ahora (tu %% · tu estado · el mob pelea): %s"
L.DIAG_THREAT_NOW_ENTRY = "%s: %s · %s · %s"
L.DIAG_VALUE_SECRET = "secreto"
L.DIAG_VALUE_NOTHING = "nada"
L.DIAG_PLATES_JOINED = "Placas que aparecieron a mitad del último combate: %d, tu %% legible en %d, secreto en %d, fuera de su lista en %d, sin repasar en %d · placas recogidas sin aviso: %d · tu %% sin sitio en pantalla en %d"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Tanque"
