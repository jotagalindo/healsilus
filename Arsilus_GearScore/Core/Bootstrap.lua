-- Arranque del módulo de GearScore: su apartado de los perfiles, los tooltips y su interruptor. Al momento también en
-- combate: nada de lo que toca es protegido.
local _, ns = ...
local L = ns.L

ns.Database.Register()
ns.Tooltips:Initialize()

ns.Modules.Register("gearscore", {
  label = L.MODULE_NAME, order = 60,
  setEnabled = function()
    ns.PaperDoll:Refresh()
  end,
})
