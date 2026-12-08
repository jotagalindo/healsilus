-- Arranque del tanque: su apartado de los perfiles y su interruptor. Al momento también en combate: las placas
-- no son marcos protegidos y sus textos se pueden esconder o enseñar siempre.
local _, ns = ...
local L = ns.L

ns.Database.Register()

ns.Modules.Register("tank", {
  label = L.MODULE_NAME, order = 20,
  setEnabled = function(enabled)
    ns.NamePlateThreat:ApplyEnabled(enabled)
  end,
})
