-- Healsilus Bags: tabla del módulo y acceso al núcleo de Healsilus (el global Healsilus).
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

ns.name = addonName
-- Debe coincidir con "## Version" de Healsilus_Bags.toc y de Healsilus.toc (tests/bags/test_init.lua).
ns.version = "0.0.5"
ns.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName) .. "\\Media\\"

-- Núcleo de Healsilus: IsSecret, CharacterKey, RecordError, Print, CombatQueue, Widgets, Config,
-- Commands, Diagnostics y Media. El TOC declara la dependencia, así que ya está cargado.
ns.Core = Healsilus

-- Traducciones: los ficheros de Locales rellenan esta tabla. Si falta una clave, se muestra la clave.
ns.L = setmetatable({}, {
  __index = function(_, key)
    return key
  end,
})

-- Los errores del módulo salen en /hs diag con el prefijo "Bags:".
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
