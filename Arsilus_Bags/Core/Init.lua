-- Arsilus Bags: tabla del módulo y acceso al núcleo de Arsilus (el global Arsilus).
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

-- Núcleo de Arsilus: IsSecret, CharacterKey, RecordError, Print, CombatQueue, Events, Modules, Widgets,
-- Config, Commands, Diagnostics y Media. El TOC declara la dependencia, así que ya está cargado.
ns.Core = Arsilus

ns.name = addonName
-- La del núcleo: todas las TOC dicen la misma (tests/bags/test_init.lua, tools/check.lua).
ns.version = ns.Core.version
ns.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName) .. "\\Media\\"

-- Traducciones: los ficheros de Locales rellenan esta tabla. Si falta una clave, se muestra la clave.
ns.L = setmetatable({}, {
  __index = function(_, key)
    return key
  end,
})

-- Los errores del módulo salen en /ars diag con el prefijo "Bags:".
function ns.RecordError(context, message)
  ns.Core.RecordError("Bags:" .. context, message)
end

function ns.Print(message)
  ns.Core.Print(message)
end

-- Ejecuta action protegida: si falla, se anota y devuelve false; si no, true.
function ns.Protect(context, action, ...)
  local ok, failure = pcall(action, ...)
  if not ok then
    ns.RecordError(context, failure)
  end
  return ok
end

-- ¿Bolsas encendidas en este personaje? (pestaña Módulos, menú del minimapa, /ars on|off bags). Antes de que el
-- núcleo conozca al personaje, encendidas.
function ns.IsEnabled()
  return ns.Core.Modules.IsEnabled("bags")
end
