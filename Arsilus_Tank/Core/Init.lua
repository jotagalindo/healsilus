-- Arsilus_Tank: tu % de amenaza, el % de vida y a quién pega cada enemigo, en las placas de nombre. Recibe del
-- núcleo sus servicios con los nombres de siempre (Arsilus.Share) y ve en ns.Profiles.active solo su apartado
-- ("tank").
local addonName, ns = ...

Arsilus.Share(ns, addonName, "tank")
