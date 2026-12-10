-- Arsilus_Power: tus otras barras de recurso (maná, energía, ira) debajo del marco de jugador de Blizzard, como el
-- maná del druida en forma de gato u oso. Recibe del núcleo sus servicios (Arsilus.Share) y ve en
-- ns.Profiles.active solo su apartado ("power").
local addonName, ns = ...

Arsilus.Share(ns, addonName, "power")
