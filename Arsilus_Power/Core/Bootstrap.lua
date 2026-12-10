-- Arranque del módulo de recursos: su apartado de los perfiles y su interruptor. Al momento también en combate: las
-- barras no son marcos protegidos y se pueden esconder o enseñar siempre.
local _, ns = ...
local L = ns.L

ns.Database.Register()

ns.Modules.Register("power", {
  label = L.MODULE_NAME, order = 40,
  setEnabled = function(enabled)
    ns.PowerBars:ApplyEnabled(enabled)
  end,
})
