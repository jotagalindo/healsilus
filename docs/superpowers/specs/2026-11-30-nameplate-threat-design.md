# Aggro en las placas de los enemigos — diseño

Fecha: 2026-11-30. Elegido por el usuario: "Mi % + mob suelto" (maqueta enseñada en la conversación).

## Qué se ve

En la placa de nombre de cada enemigo, solo en combate y **dentro de la barra de vida**, con
contorno negro. Fuera no cabe: en las placas de Forever, a la derecha de la barra va el recuadro
del nivel y a la izquierda la calavera o el icono de élite (primera prueba en el juego, 2026-11-30).

- **Pegado a la derecha: tu % de amenaza** con ese mob (`scaledPercentage` de
  `UnitDetailedThreatSituation("player", placa)`; 100 % = lo tienes tú). Color por tramos:
  gris claro por debajo de 50 %, amarillo de 50 a 79 %, naranja de 80 a 99 % y rojo claro al
  100 % (el rojo puro no se ve sobre la barra). Si no estás en su lista de amenaza, no sale nada.
- **Pegado a la izquierda: a quién pega el mob.** "¡A ti!" en amarillo intenso si eres tú; si es
  otro jugador de tu grupo, "» Nombre" con el color de su clase. Tanque = rol de tanque o tanque
  principal de la banda (la misma regla que los buffs). Si alguien del grupo es tanque, no se avisa
  cuando el mob va a por un tanque; si nadie tiene ese rol (lo normal en Forever), se dice siempre
  a quién pega. Sin grupo no avisa (en solitario siempre te pegan a ti).

- **En el centro: el % de vida**, en todas las placas (también amigas) y siempre, también fuera
  de combate. Lo pidió el usuario después de la primera prueba. Blizzard tiene su propia opción
  (`nameplateInfoDisplay`), pero pone el número dentro de la barra a la derecha, donde va tu
  amenaza; por eso Healsilus pinta el suyo en el centro. El aviso de la izquierda y tu % de la
  derecha llegan como mucho hasta él: un nombre largo se corta.

Tres casillas en Marcos → "Placas de nombre", activadas de serie: `frames.healthOnPlates`,
`frames.threatOnPlates` y `frames.plateLooseWarning`. No hace falta migración: FillDefaults pone
las claves nuevas.

## Valores secretos

- El % de vida sale de `UnitHealthPercent(unit, false, Curves:Percent())` con `string.format`,
  como en las barras de grupo. Sin curvas, solo con la vida legible. Si el cliente lo rechaza, se
  anota una vez y desde entonces solo se muestra con la vida legible.
- El % puede llegar secreto en combate. Se pasa sin leerlo: `string.format("%.0f%%", valor)` (lo
  mismo que el % de vida) y el color sale de una curva de color escalonada de `C_CurveUtil`
  (`ColorCurve:Evaluate` admite secretos). Si el cliente lo rechaza, se anota una vez en
  `/hs diag` y el número se oculta.
- A quién pega y su rol: hay que compararlos, así que si alguno es secreto el aviso no sale.

## Cómo se engancha

- Módulo nuevo `Frames/NamePlateThreat.lua`. Placas con `NAME_PLATE_UNIT_ADDED/REMOVED` y
  `C_NamePlate.GetNamePlateForUnit(unit)` (sin las prohibidas). En cada placa, un marco hijo con
  dos textos anclados a la barra de vida de Blizzard (o a la placa si no la encuentra).
- Se actualiza con `UNIT_THREAT_LIST_UPDATE` y `UNIT_TARGET` del mob y, en combate, cada 0,3 s;
  la vida, con `UNIT_HEALTH` y `UNIT_MAXHEALTH`. Al salir de combate se ocultan la amenaza y el
  aviso; la vida se queda.
- `ns.IsTank`, `ns.ReadableRole` e `ns.IsSet` pasan a Core/Init.lua para compartirlos con los
  buffs.
- `/hs diag` añade una línea: si está activado, cuántas placas de enemigo se vigilan y en cuántas
  tu % llegó legible, secreto o vacío en el último combate.

## Pruebas

Offline (tests/test_nameplate_threat.lua): % legible con sus colores, % secreto por la curva,
fallo del cliente anotado una vez, fuera de lista y fuera de combate ocultos, aviso con tanque,
sin tanque, a ti, secretos, casillas desactivadas y placas que se reciclan. En el juego: sección
nueva de docs/testing/in-game-checklist.md.
