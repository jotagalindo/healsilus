-- Arsilus_Healing: marcos de curación con click-casting. Recibe del núcleo sus servicios con los nombres de
-- siempre (Arsilus.Share) y ve en ns.Profiles.active solo su apartado ("healing") del perfil activo.
local addonName, ns = ...

Arsilus.Share(ns, addonName, "healing")

-- Prefijos de modificador en orden canónico (alt, ctrl, shift) y botones del ratón admitidos.
-- La clave de una asignación es prefijo .. botón: "1", "shift-1", "alt-ctrl-2"...
ns.BINDING_PREFIXES = { "", "alt-", "ctrl-", "shift-", "alt-ctrl-", "alt-shift-", "ctrl-shift-", "alt-ctrl-shift-" }
ns.MOUSE_BUTTONS = { "1", "2", "3", "4", "5" }
