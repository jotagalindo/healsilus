-- Datos guardados en las pruebas: pone ArsilusDB y HealsilusDB (para el traspaso) en el entorno, registra los
-- apartados de los módulos cargados que aún no lo estén (en el juego lo hace su Bootstrap) y arranca la base de
-- datos del núcleo como en ADDON_LOADED. false en vez de nil: en un entorno permisivo un global ausente
-- devuelve un objeto falso. También la entrada al juego con el arranque de verdad del núcleo (Login, EnterWorld).
local Loader = require("loader")

local SavedData = {}

-- saved: { arsilus = tabla de ArsilusDB, healsilus = tabla de HealsilusDB }, ambas opcionales.
-- Devuelve ArsilusDB ya normalizado.
function SavedData.Start(environment, addons, saved)
  saved = saved or {}
  environment.ArsilusDB = saved.arsilus or false
  environment.HealsilusDB = saved.healsilus or false
  local Database = addons.core.Database
  for _, key in ipairs({ "healing", "tank", "power", "groups", "gearscore" }) do
    local module = addons[key]
    if module and module.Database and module.Database.Register and not Database.sections[key] then
      module.Database.Register()
    end
  end
  return Database:Initialize()
end

-- Entrada al mundo como la manda el cliente, con los addons ya cargados y su ADDON_LOADED ya avisado: PLAYER_LOGIN
-- (el arranque del núcleo, Arsilus/Core/Bootstrap.lua), PLAYER_ENTERING_WORLD de una entrada nueva,
-- BAG_UPDATE_DELAYED (las bolsas ya están leídas) y el primer fotograma (lo que se pidió con C_Timer.After(0)).
function SavedData.EnterWorld(environment)
  environment.__fireEvent("PLAYER_LOGIN")
  environment.__fireEvent("PLAYER_ENTERING_WORLD", true, false)
  environment.__fireEvent("BAG_UPDATE_DELAYED")
  environment.__runTimers()
end

-- Entrada al juego con el arranque de verdad del núcleo para las pruebas de un módulo: carga Arsilus/Core/Bootstrap.lua
-- (si no estaba), pone ArsilusDB y HealsilusDB (saved, como en Start), avisa ADDON_LOADED del núcleo, luego el de
-- cada módulo de saved.modules con sus datos guardados, y entra al mundo (EnterWorld). Los apartados los registra
-- el Bootstrap de cada módulo cargado. saved.modules: lista de { folder = carpeta del addon, variables = { nombre de
-- la variable guardada = su contenido o false } }, en el orden del cliente. Devuelve las tablas de los addons
-- cargados.
function SavedData.Login(environment, saved)
  saved = saved or {}
  local addons = Loader.LoadAddons(environment, { "Arsilus/Core/Bootstrap.lua" })
  environment.ArsilusDB = saved.arsilus or false
  environment.HealsilusDB = saved.healsilus or false
  environment.__fireEvent("ADDON_LOADED", "Arsilus")
  for _, module in ipairs(saved.modules or {}) do
    for name, content in pairs(module.variables) do
      environment[name] = content
    end
    environment.__fireEvent("ADDON_LOADED", module.folder)
  end
  SavedData.EnterWorld(environment)
  return addons
end

-- Arranca ArsilusDB con la curación como en el juego (si se da un HealsilusDB, lo trae el traspaso con sus pasos
-- antiguos) y devuelve la parte de la cuenta de la curación (ArsilusDB.global.healing: estilos, plantillas,
-- posiciones de los bloques y modo mover), que es lo que antes devolvía Database:Initialize de Healsilus.
function SavedData.StartHealing(environment, addons, saved)
  SavedData.Start(environment, addons, saved)
  return addons.healing.Database.db
end

return SavedData
