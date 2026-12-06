-- Arsilus_Healing: marcos de curación con click-casting. Recibe del núcleo sus servicios con los nombres de
-- siempre (Arsilus.Share) y ve en ns.Profiles.active solo su apartado ("healing") del perfil activo.
local addonName, ns = ...

Arsilus.Share(ns, addonName, "healing")

-- Prefijos de modificador en orden canónico (alt, ctrl, shift) y botones del ratón admitidos.
-- La clave de una asignación es prefijo .. botón: "1", "shift-1", "alt-ctrl-2"...
ns.BINDING_PREFIXES = { "", "alt-", "ctrl-", "shift-", "alt-ctrl-", "alt-shift-", "ctrl-shift-", "alt-ctrl-shift-" }
ns.MOUSE_BUTTONS = { "1", "2", "3", "4", "5" }

-- La única comprobación de que el apartado de la curación está listo en esta sesión (si no se pudo preparar, el
-- error está en /ars diag y ns.Profiles.active es false). Se decide al entrar al mundo y no cambia después.
function ns.SectionReady()
  return ns.Core.Database.IsReady("healing")
end

-- Para comandos y botones que necesitan el apartado: si no está listo, dice por qué y devuelve false.
function ns.RequireSection()
  if ns.SectionReady() then
    return true
  end
  ns.Print(ns.L.HEALING_NOT_READY)
  return false
end

-- Pestañas de la curación: sin su apartado, la pestaña solo dice por qué y no se refresca (sus controles leen y
-- escriben el apartado). La ventana se construye después de entrar al mundo, cuando ya se sabe si está listo.
local RegisterTab = ns.RegisterTab
function ns.RegisterTab(key, label, build, refresh)
  RegisterTab(key, label, function(panel)
    if not ns.SectionReady() then
      local note = ns.Widgets.Label(panel, ns.L.HEALING_NOT_READY)
      note:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
      return
    end
    build(panel)
  end, refresh and function(panel)
    if ns.SectionReady() then
      refresh(panel)
    end
  end)
end
