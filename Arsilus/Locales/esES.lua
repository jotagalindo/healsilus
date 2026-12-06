-- Textos en español (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Errores registrados
L.ERROR_RECORDED = "error en %s: %s (consulta /ars diag)"

-- Ventana de configuración
L.CONFIG_TITLE = "Healsilus"
L.CONFIG_PENDING = "Pendiente: se aplicará al salir de combate"
L.PROFILES_ACTIVE = "Perfil activo: %s"
L.SOURCE_SPEC = "%s · especialización %d"
L.SOURCE_CHARACTER = "%s · perfil propio"
L.SOURCE_CLASS = "%s · perfil de clase"
L.SETTINGS_DESCRIPTION = "Marcos de curación con click-casting para WoW Forever. Escribe /hs para abrir la configuración cuando quieras."
L.SETTINGS_OPEN = "Abrir la configuración de Healsilus"
L.ACCEPT = "Aceptar"
L.CLOSE = "Cerrar"
L.MENU_UNAVAILABLE = "Los menús no están disponibles en este cliente (consulta /ars diag)."
L.REMOVE = "Quitar"

-- Texturas de barra
L.TEXTURE_BLIZZARD = "Blizzard"
L.TEXTURE_RAID = "Banda"
L.TEXTURE_FLAT = "Plana"

-- Selector de color
L.COLOR_PICKER_UNAVAILABLE = "El selector de color no está disponible en este cliente."

-- Pestaña Perfiles
L.TAB_PROFILES = "Perfiles"
L.PROFILES_USE_CLASS = "Usar el perfil compartido de la clase"
L.PROFILES_USE_SPEC = "Perfil distinto por especialización"
L.PROFILES_SPEC_GROUP = "Especialización activa: %d"
L.PROFILES_COPY = "Copiar desde..."
L.PROFILES_COPY_CONFIRM = "¿Sustituir el perfil activo por una copia de %s?"
L.PROFILES_RESET = "Restablecer"
L.PROFILES_RESET_CONFIRM = "¿Restablecer el perfil activo a los valores de serie?"
L.PROFILES_EXPORT = "Exportar"
L.PROFILES_EXPORT_TITLE = "Copia este texto (Ctrl+C) para compartir el perfil"
L.PROFILES_IMPORT = "Importar"
L.PROFILES_IMPORT_TITLE = "Pega un perfil de Arsilus o de Healsilus (Ctrl+V)"
L.IMPORT_FAILED = "No se pudo importar: %s"
L.IMPORT_CONFIRM = "¿Sustituir en el perfil activo los ajustes que trae este texto? El resto del perfil se queda como está."
L.PROFILES_NO_SOURCES = "Aún no hay otros perfiles."
L.PROFILES_COMBAT_NOTE = "Los cambios hechos en combate se aplican al salir de combate."

-- Diagnóstico y comandos
L.DIAG_HEADER = "Arsilus %s · cliente %s (%s) · Interface %s"
L.DIAG_OK = "OK"
L.DIAG_MISSING = "FALTA"
L.DIAG_EVENT = "evento %s: %s"
L.DIAG_PROFILE = "Origen del perfil: %s · acciones en cola: %d"
L.DIAG_FIXES = "Datos guardados corregidos: %s"
L.DIAG_NO_ERRORS = "Sin errores registrados."
L.DEBUG_ON = "Mensajes de depuración activados."
L.DEBUG_OFF = "Mensajes de depuración desactivados."
L.HELP = "Comandos: /ars (configuración), /ars diag, /ars debug, /ars minimap, /ars on|off <módulo> (también valen /arsilus y /hs)"

-- Botón del minimapa
L.MINIMAP_TOOLTIP_LEFT = "Clic izquierdo: configuración"
L.MINIMAP_TOOLTIP_DRAG = "Arrastrar: mover este botón"
L.MINIMAP_SHOW = "Botón del minimapa"
L.MINIMAP_HIDDEN = "Botón del minimapa oculto. Escribe /hs minimap para volver a mostrarlo."
L.MINIMAP_SHOWN = "Botón del minimapa visible."

-- Fuentes
L.FONT_FRIZQT = "Friz Quadrata"
L.FONT_ARIALN = "Arial Narrow"
L.FONT_MORPHEUS = "Morpheus"
L.FONT_SKURRI = "Skurri"

-- Tamaño y posición de un elemento
L.APPEARANCE_SIZE = "Tamaño"
L.APPEARANCE_POINT = "Posición"

-- Puntos de anclaje
L.POINT_TOPLEFT = "Arriba izquierda"
L.POINT_TOP = "Arriba"
L.POINT_TOPRIGHT = "Arriba derecha"
L.POINT_LEFT = "Izquierda"
L.POINT_CENTER = "Centro"
L.POINT_RIGHT = "Derecha"
L.POINT_BOTTOMLEFT = "Abajo izquierda"
L.POINT_BOTTOM = "Abajo"
L.POINT_BOTTOMRIGHT = "Abajo derecha"

-- Desplazamientos
L.APPEARANCE_OFFSET_X = "Desplazamiento horizontal"
L.APPEARANCE_OFFSET_Y = "Desplazamiento vertical"

-- Sí y no del diagnóstico
L.DIAG_YES = "sí"
L.DIAG_NO = "no"

-- Posiciones de los iconos de auras por fuera de la barra
L.AURA_POSITION_ABOVE = "Encima de la barra"
L.AURA_POSITION_BELOW = "Debajo de la barra"
L.AURA_POSITION_OUTSIDE_LEFT = "A la izquierda de la barra"
L.AURA_POSITION_OUTSIDE_RIGHT = "A la derecha de la barra"

-- Interruptor de activar y desactivar (clic derecho del minimapa y botón de la ventana)
L.MINIMAP_TOOLTIP_RIGHT = "Clic derecho: desactivar o activar Healsilus"
L.MINIMAP_STATE_ON = "Activado en este personaje"
L.MINIMAP_STATE_OFF = "Desactivado en este personaje"
L.CONFIG_DISABLE = "Desactivar Healsilus"
L.CONFIG_ENABLE = "Activar Healsilus"

-- Módulos (Core/Modules.lua): /ars on|off, pestaña Módulos, menú del minimapa y /ars diag.
L.MODULE_ENABLED = "Módulo %s: activado."
L.MODULE_DISABLED = "Módulo %s: desactivado en este personaje. Actívalo en la pestaña Módulos, en el menú del minimapa o con /ars on %s."
L.MODULE_AFTER_COMBAT = "Se aplicará al salir de combate."
L.MODULE_UNKNOWN = "Módulo desconocido."
L.MODULE_USAGE = "Uso: /ars on|off <módulo>."
L.MODULE_LIST = "Módulos: %s"
L.MODULE_NOT_APPLIED = "Módulo %s: guardado, pero no se pudo aplicar ahora (consulta /ars diag); se aplicará la próxima vez que entres."
L.MODULE_ON = "activado"
L.MODULE_OFF = "desactivado"
L.DIAG_MODULE = "Módulo %s: %s"
L.DIAG_HANDOVER = "Configuración traída de %s · módulos ya traspasados: %s"
L.DIAG_NONE = "ninguno"
L.DIAG_MODULE_NOT_RUNNING = "Módulo %s: %s en este personaje · no funciona en esta sesión: no se pudo preparar su configuración (mira los errores de abajo)"
L.DIAG_MODULE_NOT_APPLIED = "el último cambio está guardado pero no se pudo aplicar (mira los errores de abajo); se aplicará la próxima vez que entres"
L.DIAG_SECTION_FAILED = "Apartado %s: no se pudo preparar su configuración (mira los errores de abajo)"
