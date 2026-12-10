-- Arranque del módulo de grupos: su apartado de los perfiles y su interruptor. Al momento también en combate: nada de
-- la ventana de Buscar grupo es protegido.
local _, ns = ...
local L = ns.L

ns.Database.Register()

ns.Modules.Register("groups", {
  label = L.MODULE_NAME, order = 50,
  setEnabled = function()
    ns.GroupFinder:Refresh()
  end,
})
