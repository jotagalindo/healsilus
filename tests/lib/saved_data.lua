-- Datos guardados en las pruebas: pone ArsilusDB y HealsilusDB (para el traspaso) en el entorno, registra los
-- apartados de los módulos cargados que aún no lo estén (en el juego lo hace su Bootstrap) y arranca la base de
-- datos del núcleo como en ADDON_LOADED. false en vez de nil: en un entorno permisivo un global ausente
-- devuelve un objeto falso.
local SavedData = {}

-- saved: { arsilus = tabla de ArsilusDB, healsilus = tabla de HealsilusDB }, ambas opcionales.
-- Devuelve ArsilusDB ya normalizado.
function SavedData.Start(environment, addons, saved)
  saved = saved or {}
  environment.ArsilusDB = saved.arsilus or false
  environment.HealsilusDB = saved.healsilus or false
  local Database = addons.core.Database
  for _, key in ipairs({ "healing", "tank" }) do
    local module = addons[key]
    if module and module.Database and module.Database.Register and not Database.sections[key] then
      module.Database.Register()
    end
  end
  return Database:Initialize()
end

-- Arranca ArsilusDB con la curación como en el juego (si se da un HealsilusDB, lo trae el traspaso con sus pasos
-- antiguos) y devuelve la parte de la cuenta de la curación (ArsilusDB.global.healing: estilos, plantillas,
-- posiciones de los bloques y modo mover), que es lo que antes devolvía Database:Initialize de Healsilus.
function SavedData.StartHealing(environment, addons, saved)
  SavedData.Start(environment, addons, saved)
  return addons.healing.Database.db
end

return SavedData
