-- Textos en español del módulo de GearScore (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Tooltips de jugadores y objetos (Frames/Tooltips.lua)
L.GEARSCORE_VALUE = "GearScore %d"
L.GEARSCORE_LOADING = "GearScore: cargando…"
L.GEARSCORE_UNAVAILABLE = "GearScore: sin datos"
L.ITEM_LEVEL_VALUE = "iLvl %d"

-- Hoja de personaje e inspeccionar (Frames/PaperDoll.lua)
L.SHEET_GEARSCORE = "GS %d"
L.SHEET_ITEM_LEVEL = "iLvl %d"
L.SHEET_WAITING = "GS …"

-- Pestaña GearScore (UI/TabGearScore.lua)
L.TAB_GEARSCORE = "GearScore"
L.GEAR_PLACES_TITLE = "Dónde se ve"
L.GEAR_PLAYERS = "Tooltip de los jugadores (tú y los que se inspeccionan)"
L.GEAR_ITEMS = "Tooltip de los objetos (lo que se equipa)"
L.GEAR_CHARACTER = "Hoja de personaje"
L.GEAR_INSPECT = "Ventana de inspeccionar"
L.GEAR_MORE_TITLE = "Más"
L.GEAR_ITEM_LEVEL = "Ver al lado el nivel de objeto medio"
L.GEAR_AUTO_INSPECT = "Inspeccionar a quien señalas con el ratón (fuera de combate)"
L.GEAR_NOTE = "GearScore como el de GearScoreLite, el de los addons de Classic: cada objeto cuenta por su nivel de objeto, su calidad y su hueco (la camisa no cuenta; el cazador cuenta más su arma a distancia). Los colores van de 200 en 200: gris, blanco, verde, azul, morado y naranja (el equipo de Naxxramas da unos 1200). El nivel de objeto de la hoja es el que da el juego. A los demás se les inspecciona una vez cada 5 minutos; dentro de mazmorras, bandas y PvP el juego puede esconder a los addons quién es cada uno, y entonces no se les inspecciona."

-- Diagnóstico (/ars diag)
L.DIAG_GEAR = "GearScore: módulo %s · tu GS %d (iLvl %d, %s) · jugadores recordados %d · inspecciones: pedidas %d (%d tras esperar turno, %d del grupo), leídas %d, caducadas %d, identidad oculta %d · hoja de personaje enganchada %s · ventana de inspeccionar enganchada %s"
L.DIAG_GEAR_COMPLETE = "todos los objetos leídos"
L.DIAG_GEAR_INCOMPLETE = "faltan objetos por cargar"
L.DIAG_GEAR_TOOLTIPS = "GearScore, de dónde sale el jugador de cada tooltip: del tooltip %d, del marco (barras de curación) %d, del ratón %d, solo su GUID %d, nada legible %d"

-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "GearScore"
