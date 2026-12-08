-- Arsilus Bags: tabla del módulo. Recibe del núcleo de Arsilus sus servicios con Arsilus.Share, como Curación y
-- Tanque, pero sin apartado en los perfiles: sus datos son de la cuenta (ArsilusBagsDB, Core/Database.lua). Así
-- tiene IsSecret, CharacterKey, Print, RecordError, Protect, CombatQueue, Events, Modules, Widgets, Config,
-- Commands, Diagnostics y Media del núcleo, IsEnabled (bolsas encendidas en este personaje), RegisterTab y textos
-- propios que caen en los del núcleo. El TOC declara la dependencia, así que el núcleo ya está cargado. Sus errores
-- salen en /ars diag con el prefijo "Bags:" en el contexto.
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

Arsilus.Share(ns, addonName, "bags", { section = false })
