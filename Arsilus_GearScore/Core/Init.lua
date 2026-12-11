-- Arsilus_GearScore: el GearScore y el nivel de objeto medio (tuyos y de quien inspeccionas) en el tooltip de los
-- jugadores y de los objetos, en la hoja de personaje y en la ventana de inspeccionar. Recibe del núcleo sus servicios
-- (Arsilus.Share) y ve en ns.Profiles.active solo su apartado ("gearscore").
local addonName, ns = ...

Arsilus.Share(ns, addonName, "gearscore")
