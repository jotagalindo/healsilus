-- Líneas del tanque en /ars diag: si los textos de las placas están activados, cómo llegó tu % de amenaza en el
-- último combate, las placas de mobs que se sumaron a la pelea y el recuadro del nivel.
local _, ns = ...
local L = ns.L

local TankDiagnostics = {}
ns.TankDiagnostics = TankDiagnostics

-- Textos en las placas: ¿está activada alguna casilla, cuántas placas de enemigo hay a la vista y, en el
-- último combate (también las de mobs ya muertos), en cuántas placas de enemigo y cómo llegó tu % de
-- amenaza en ellas (legible, secreto, vacío o sin repasar)? Con el tanque apagado en este personaje o sin su
-- apartado (no se pudo preparar en esta sesión) no sale ningún texto, así que dice que no; el porqué lo dice la
-- línea del módulo.
function TankDiagnostics.PlatesLine()
  local plates = ns.Modules.IsEnabled("tank") and ns.Profiles.active and ns.Profiles.active.plates
  local enabled = plates and (plates.health.show or plates.threat.show or plates.target.show)
  local summary = ns.NamePlateThreat:ReadSummary()
  local total = summary.readable + summary.secret + summary.none + summary.unread
  return string.format(L.DIAG_PLATES, enabled and L.DIAG_YES or L.DIAG_NO, ns.NamePlateThreat:EnemyCount(),
    total, summary.readable, summary.secret, summary.none, summary.unread)
end

-- Placas de enemigo que aparecieron con el combate ya empezado (mobs que se suman a la pelea): cómo llegó
-- tu % en ellas, cuántas placas tuvo que recoger o soltar el repaso porque no llegó su aviso y en cuántas
-- placas tu % se escribió sin sitio en pantalla. Dice en cuál de esos pasos se pierde el % de un mob nuevo.
function TankDiagnostics.PlateJoinLine()
  local summary, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
  local total = summary.readable + summary.secret + summary.none + summary.unread
  return string.format(L.DIAG_PLATES_JOINED, total, summary.readable, summary.secret, summary.none, summary.unread,
    recovered, unplaced)
end

-- Si algún texto de las placas va encima del recuadro del nivel: en cuántas placas se encontró ese
-- recuadro. nil si no se ha buscado en ninguna.
function TankDiagnostics.PlateLevelLine()
  local found, searched = ns.NamePlateThreat:LevelSummary()
  if searched == 0 then
    return nil
  end
  return string.format(L.DIAG_PLATE_LEVEL, found, searched)
end

function TankDiagnostics.Lines()
  local lines = { TankDiagnostics.PlatesLine(), TankDiagnostics.PlateJoinLine() }
  local levelLine = TankDiagnostics.PlateLevelLine()
  if levelLine then
    lines[#lines + 1] = levelLine
  end
  return lines
end

ns.Diagnostics.AddLines(TankDiagnostics.Lines)
