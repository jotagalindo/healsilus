-- Arranque del núcleo: ArsilusDB al cargarse el núcleo y, al entrar al mundo, el orden en que confían los
-- módulos: LOGIN_STARTED (Curación lee el libro de hechizos), perfil activo, PROFILES_READY (Curación crea sus
-- marcos), página de Opciones, botón del minimapa y READY. Los avisos a los módulos van protegidos.
-- También elige otro perfil al cambiar de especialización y pone al día el nombre de cada una al cambiar talentos.
local addonName, ns = ...

-- El orden de ADDON_LOADED del núcleo y de los módulos da igual: Database.RegisterSection prepara al momento el
-- apartado de un módulo si ArsilusDB ya está cargado y, si no, lo prepara Database:Initialize.
ns.Events:RegisterGameEvent("ADDON_LOADED", function(_, loadedName)
  if loadedName == addonName then
    ns.Database:Initialize()
    -- El estilo general guardado, antes de construir ninguna ventana (las de bolsas nacen con READY).
    ns.Protect("Theme:load", ns.Theme.Load, ns.Theme)
  end
end)

ns.Events:RegisterGameEvent("PLAYER_LOGIN", function()
  ns.Events:FireProtected("LOGIN_STARTED")
  -- Sin perfil activo ningún módulo crea sus marcos (no hay PROFILES_READY), pero la página de Opciones, el botón
  -- del minimapa y READY llegan igual: /ars diag cuenta qué pasó. Cada paso va protegido (si falla, se anota en
  -- /ars diag) para no impedir los siguientes.
  local profilesReady = ns.Protect("Login:profiles", function()
    ns.Profiles:Initialize()
  end)
  if profilesReady then
    ns.Events:FireProtected("PROFILES_READY")
  end
  ns.Protect("Login:settings", function()
    ns.Config:RegisterSettingsCategory()
  end)
  ns.Protect("Login:minimap", function()
    ns.MinimapButton:Initialize()
  end)
  ns.Events:FireProtected("READY")
end)

local function OnSpecializationChanged(_, unit)
  if unit and unit ~= "player" then
    return
  end
  if ns.Profiles.active then
    ns.Profiles:Refresh()
  end
end

ns.Events:RegisterGameEvent("PLAYER_SPECIALIZATION_CHANGED", OnSpecializationChanged)
ns.Events:RegisterGameEvent("ACTIVE_TALENT_GROUP_CHANGED", OnSpecializationChanged)

-- Al poner o quitar puntos de talento puede cambiar la rama con más puntos, que da nombre a la especialización.
ns.Events:RegisterGameEvent("PLAYER_TALENT_UPDATE", function()
  if ns.Profiles.active then
    ns.Profiles:UpdateSpecNames()
    ns.Config:Refresh()
  end
end)
