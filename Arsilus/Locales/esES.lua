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
L.CONFIG_TITLE = "Arsilus"
L.CONFIG_PENDING = "Pendiente: se aplicará al salir de combate"
L.PROFILES_ACTIVE = "Perfil activo: %s"
L.SOURCE_SPEC = "%s · especialización %d"
L.SOURCE_SPEC_NAMED = "%s · especialización %d · %s"
L.SOURCE_CHARACTER = "%s · perfil propio"
L.SOURCE_CLASS = "%s · perfil de clase"
L.SETTINGS_DESCRIPTION = "Arsilus: marcos de curación, aggro en las placas y bolsas para WoW Forever, cada uno un módulo que puedes apagar. Escribe /ars para abrir la configuración cuando quieras."
L.SETTINGS_OPEN = "Abrir la configuración de Arsilus"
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
L.PROFILES_SPEC_GROUP_NAMED = "Especialización activa: %d · %s"
L.PROFILES_COPY = "Copiar desde..."
L.PROFILES_COPY_CONFIRM = "¿Sustituir %s por una copia de %s?"
L.PROFILES_RESET = "Restablecer"
L.PROFILES_RESET_CONFIRM = "¿Restablecer %s a los valores de serie?"
L.PROFILES_EXPORT = "Exportar"
L.PROFILES_EXPORT_TITLE = "Copia este texto (Ctrl+C) para compartir el perfil"
L.PROFILES_IMPORT = "Importar"
L.PROFILES_IMPORT_TITLE = "Pega un perfil de Arsilus o de Healsilus (Ctrl+V)"
L.IMPORT_FAILED = "No se pudo importar: %s"
L.IMPORT_CONFIRM = "¿Sustituir en %s los ajustes que trae este texto? El resto del perfil se queda como está."
L.PROFILES_NO_SOURCES = "Aún no hay otros perfiles."
L.PROFILES_COMBAT_NOTE = "Los cambios hechos en combate se aplican al salir de combate."
L.PROFILES_SAVED = "Perfiles guardados"
L.PROFILES_SAVED_CLASS = "Clase"
L.PROFILES_IN_USE = "%s (en uso)"
L.PROFILES_COPY_ROW = "Copiar"
L.PROFILES_EDIT_ROW = "Editar"
L.PROFILES_EDITING_ROW = "%s (editando)"
L.PROFILES_MISSING_ROW = "%s (aún sin perfil)"
L.PROFILES_EDITING = "Editando: %s"
L.PROFILES_EDIT_NOTE = "Editar un perfil que no está en uso no cambia nada hasta que lo uses."
L.PROFILES_EDITING_BACK = "Volver al que usas"
L.PROFILES_SAVED_MORE = "y %d más (todos están en Copiar desde...)"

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
L.DEBUG_NO_SAVED_DATA = "Arsilus no pudo cargar sus datos guardados en esta sesión (consulta /ars diag): hasta entonces no se pueden activar ni desactivar los mensajes de depuración."
L.HELP = "Comandos: /ars (configuración), /ars diag, /ars debug, /ars minimap, /ars on|off <módulo>, /ars theme [nombre] (también valen /arsilus y /hs)"
L.DIAG_THEME = "Estilo general: %s (%s) · piezas que pinta: %d"
L.THEME_CURRENT = "Estilo general: %s. Estilos: %s. Escribe /ars theme <nombre> para cambiarlo."
L.THEME_CHOSEN = "Estilo general: %s."
L.THEME_UNKNOWN = "No hay ningún estilo general llamado %s. Estilos: %s."

-- Botón del minimapa
L.MINIMAP_TOOLTIP_LEFT = "Clic izquierdo: configuración"
L.MINIMAP_TOOLTIP_RIGHT = "Clic derecho: activar o desactivar módulos"
L.MINIMAP_TOOLTIP_DRAG = "Arrastrar: mover este botón"
L.MINIMAP_SHOW = "Botón del minimapa"
L.MINIMAP_HIDDEN = "Botón del minimapa oculto. Escribe /ars minimap para volver a mostrarlo."
L.MINIMAP_SHOWN = "Botón del minimapa visible."
-- Línea de un módulo en el tooltip (Diagnostics.ModuleLine con forTooltip): corta y remitiendo a /ars diag.
L.MINIMAP_MODULE_NOT_RUNNING = "Módulo %s: %s · no funciona en esta sesión (consulta /ars diag)"
L.MINIMAP_MODULE_NOT_APPLIED = "último cambio aún sin aplicar (consulta /ars diag)"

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

-- Módulos (Core/Modules.lua): /ars on|off, pestaña Módulos, menú del minimapa y /ars diag.
L.MODULE_ENABLED = "Módulo %s: activado."
L.MODULE_DISABLED = "Módulo %s: desactivado en este personaje. Actívalo en la pestaña Módulos, en el menú del minimapa o con /ars on %s."
L.MODULE_AFTER_COMBAT = "Se aplicará al salir de combate."
L.MODULE_UNKNOWN = "Módulo desconocido."
L.MODULE_NO_SAVED_DATA = "Arsilus no pudo cargar sus datos guardados en esta sesión (consulta /ars diag): hasta entonces no se pueden encender ni apagar módulos."
L.MODULE_USAGE = "Uso: /ars on|off <módulo>."
L.MODULE_LIST = "Módulos: %s"
L.MODULE_NOT_APPLIED = "Módulo %s: guardado, pero no se pudo aplicar ahora (consulta /ars diag); se aplicará la próxima vez que entres."
L.SECTION_NOT_READY = "%s no funciona en esta sesión: sus ajustes no se pudieron preparar (mira /ars diag)."
L.MODULE_ON = "activado"
L.MODULE_OFF = "desactivado"
L.DIAG_MODULE = "Módulo %s: %s"
L.DIAG_HANDOVER = "Configuración traída de %s · módulos ya traspasados: %s"
L.DIAG_NONE = "ninguno"
L.DIAG_MODULE_NOT_RUNNING = "Módulo %s: %s en este personaje · no funciona en esta sesión: no se pudo preparar su configuración (mira los errores de abajo)"
L.DIAG_MODULE_NOT_APPLIED = "el último cambio está guardado pero no se pudo aplicar (mira los errores de abajo); se aplicará la próxima vez que entres"
L.DIAG_SECTION_FAILED = "Apartado %s: no se pudo preparar su configuración (mira los errores de abajo)"

-- Ventana: grupo del núcleo y pestaña Módulos.
L.GROUP_GENERAL = "General"
L.TAB_MODULES = "Módulos"
L.MODULES_TITLE = "Activados en este personaje"
L.MODULES_NOTE = "Cada interruptor se aplica al momento y se guarda en este personaje. Las pestañas de un módulo apagado siguen aquí, para que puedas cambiar sus opciones igual."
L.MODULES_NONE = "No hay ningún módulo cargado: activa Arsilus_Healing, Arsilus_Tank, Arsilus_Bags, Arsilus_Power, Arsilus_Groups o Arsilus_GearScore en la lista de addons."
L.MODULES_ACCOUNT = "Toda la cuenta"

-- Pestaña Apariencia (estilo general de las ventanas).
L.TAB_THEME = "Apariencia"
L.THEME_TITLE = "Estilo general"
L.THEME_DROPDOWN = "Aspecto de las ventanas de Arsilus"
L.THEME_NOTE = "Cambia al momento la ventana de opciones, las bolsas y el banco, y todos sus botones, casillas y listas, para toda la cuenta. Los marcos de curación tienen sus propios estilos (Curación > Estilos) y las placas no cambian."
L.THEME_FLAT = "Plano"
L.THEME_VANILLA = "Vanilla"
