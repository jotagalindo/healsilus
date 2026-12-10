-- Arsilus_Groups: filtro por clase en la ventana de Buscar grupo de Blizzard (oculta o marca los grupos y jugadores
-- que ya llevan una clase, como otro druida). Recibe del núcleo sus servicios (Arsilus.Share) y ve en
-- ns.Profiles.active solo su apartado ("groups").
local addonName, ns = ...

Arsilus.Share(ns, addonName, "groups")
