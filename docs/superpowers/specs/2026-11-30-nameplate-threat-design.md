# Aggro en las placas de los enemigos — diseño

Fecha: 2026-11-30. Elegido por el usuario: "Mi % + mob suelto" (maqueta enseñada en la conversación).

## Qué se ve

En la placa de nombre de cada enemigo, solo en combate:

- **A la derecha de la barra: tu % de amenaza** con ese mob (`scaledPercentage` de
  `UnitDetailedThreatSituation("player", placa)`; 100 % = lo tienes tú). Color por tramos:
  gris medio transparente por debajo de 50 %, amarillo de 50 a 79 %, naranja de 80 a 99 % y rojo
  al 100 %. Si no estás en su lista de amenaza, no sale nada.
- **A la izquierda: a quién pega el mob, solo si no es un tanque.** "¡A ti!" en rojo si eres tú;
  si es otro jugador de tu grupo, "» Nombre" con el color de su clase. Tanque = rol de tanque o
  tanque principal de la banda (la misma regla que los buffs). Si nadie del grupo tiene rol de
  tanque, solo avisa cuando va a por ti. Sin grupo no avisa (en solitario siempre te pegan a ti).

Dos casillas en Marcos → "Aggro en placas de enemigos", activadas de serie:
`frames.threatOnPlates` y `frames.plateLooseWarning`. No hace falta migración: FillDefaults pone
las claves nuevas.

## Valores secretos

- El % puede llegar secreto en combate. Se pasa sin leerlo: `string.format("%.0f%%", valor)` (lo
  mismo que el % de vida) y el color sale de una curva de color escalonada de `C_CurveUtil`
  (`ColorCurve:Evaluate` admite secretos). Si el cliente lo rechaza, se anota una vez en
  `/hs diag` y el número se oculta.
- A quién pega y su rol: hay que compararlos, así que si alguno es secreto el aviso no sale.

## Cómo se engancha

- Módulo nuevo `Frames/NamePlateThreat.lua`. Placas con `NAME_PLATE_UNIT_ADDED/REMOVED` y
  `C_NamePlate.GetNamePlateForUnit(unit)` (sin las prohibidas). En cada placa, un marco hijo con
  dos textos anclados a la barra de vida de Blizzard (o a la placa si no la encuentra).
- Se actualiza con `UNIT_THREAT_LIST_UPDATE` y `UNIT_TARGET` del mob y, en combate, cada 0,3 s.
  Al salir de combate se ocultan.
- `ns.IsTank`, `ns.ReadableRole` e `ns.IsSet` pasan a Core/Init.lua para compartirlos con los
  buffs.
- `/hs diag` añade una línea: si está activado y cuántas placas de enemigo se vigilan.

## Pruebas

Offline (tests/test_nameplate_threat.lua): % legible con sus colores, % secreto por la curva,
fallo del cliente anotado una vez, fuera de lista y fuera de combate ocultos, aviso con tanque,
sin tanque, a ti, secretos, casillas desactivadas y placas que se reciclan. En el juego: sección
nueva de docs/testing/in-game-checklist.md.
