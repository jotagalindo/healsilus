# Aggro en las placas de los enemigos — diseño

Fecha: 2026-11-30. Elegido por el usuario: "Mi % + mob suelto" (maqueta enseñada en la conversación).

## Qué se ve

En la placa de nombre de cada enemigo, solo en combate y **dentro de la barra de vida**, con
contorno negro. Fuera no cabe: en las placas de Forever, a la derecha de la barra va el recuadro
del nivel y a la izquierda la calavera o el icono de élite (primera prueba en el juego, 2026-11-30).

- **Pegado a la derecha: tu % de amenaza** con ese mob (`scaledPercentage` de
  `UnitDetailedThreatSituation("player", placa)`; 100 % = lo tienes tú). Color por tramos:
  gris claro por debajo de 50 %, amarillo de 50 a 79 %, naranja de 80 a 99 % y rojo claro al
  100 % (el rojo puro no se ve sobre la barra). Si no estás en su lista de amenaza (el cliente no da
  nada): "100%" si el mob va a por ti, "0%" si pelea (con tu grupo o con otro) y nada si no pelea o
  no se puede saber (secreto). Antes no salía nada y, de nueve mobs iguales peleando con el grupo,
  solo llevaban % los que te tenían en su lista (2026-12-02).
- **Debajo de la barra: a quién pega el mob.** Si es otro jugador de tu grupo, "» Nombre" con el
  color de su clase. Tanque = rol de tanque o tanque principal de la banda (la misma regla que los
  buffs). Si alguien del grupo es tanque, no se avisa cuando el mob va a por un tanque; si nadie
  tiene ese rol (lo normal en Forever), se dice siempre a quién pega. Sin grupo no avisa. Si te
  pega a ti tampoco: ya lo dice tu %. Al principio iba dentro de la barra, a la izquierda, y decía
  "¡A ti!" cuando eras tú; tras probarlo, el usuario lo quitó ("quitar eso de a ti") y pidió el
  nombre fuera de la barra (2026-11-30).
  A quién pega se saca de la amenaza de cada uno del grupo con el mob (`UnitThreatSituation(miembro,
  placa)`, 2 o 3 = va a por él), no del objetivo del mob: en mazmorras y bandas comparar
  `nameplateNtarget` contigo da siempre un secreto, y su nombre también, y el nombre no salía nunca
  (2026-12-03).

- **En el centro: el % de vida**, en todas las placas (también amigas) y siempre, también fuera
  de combate. Lo pidió el usuario después de la primera prueba. Blizzard tiene su propia opción
  (`nameplateInfoDisplay`), pero pone el número dentro de la barra a la derecha, donde va tu
  amenaza; por eso Healsilus pinta el suyo en el centro. Tu % de la derecha llega como mucho
  hasta él.

## Opciones (pestaña Aggro)

Lo pidió el usuario después: activar y desactivar cada texto y cambiarle la posición. Cada texto
tiene su sección en el perfil, `plates.health`, `plates.threat` y `plates.target`, con `show`
(activado de serie), `position` (uno de los nueve puntos de la barra de vida, un lado por fuera:
ABOVE, BELOW, OUTSIDE_LEFT u OUTSIDE_RIGHT, como los iconos de auras, o ABOVE_LEVEL, justo encima
del recuadro del nivel, que solo admiten las placas: `Database.PATH_ENUMS`; de serie CENTER, RIGHT
y BELOW), `background` (fondo oscuro detrás, desactivado de serie), `x` e `y` (desplazamiento, −60 a 60, además del margen de 4 px de los
textos pegados a un lado y de 2 px de los de encima y debajo) y `size` (6 a 24, de serie 10). La
pestaña Aggro tiene un recuadro por texto (casilla, selector de posición con los nueve puntos y
los cuatro lados de fuera, desplazamiento y tamaño), una placa de ejemplo que se coloca con el
mismo código que las de verdad (`NamePlateThreat.LayoutTexts`) y, en su esquina, un botón que
devuelve posiciones y tamaños a los de serie sin tocar las casillas. Elegir otra posición pone el
desplazamiento a 0.

- Encima del nivel (lo pidió el usuario tras ver la placa, 2026-11-30): el recuadro del nivel de
  Forever no tiene un nombre conocido, así que se busca dentro de la placa (hasta 4 niveles) el texto
  que dice `UnitLevel(unidad)` y se usa su marco si es pequeño (menos de media barra), o el propio
  texto. Se busca al colocar la placa y se guarda en ella; sin nivel legible o sin encontrarlo, el
  texto va a 14 px a la derecha del borde derecho de la barra, por encima. Queda 6 px por encima
  (con 2 se pisaba con el borde del recuadro en el juego). `/hs diag` dice en cuántas placas se
  encontró.
- Con varios mobs el cliente recicla placas a menudo: si una placa llega para otra unidad antes de
  que se quite la anterior, la anterior deja de apuntar a ella, y quitarla después no oculta los
  textos de la nueva.
- Fondo (también pedido entonces): textura negra al 60 % detrás del texto, 2 px de margen. Detrás de
  un % mide el ancho de "100%" con su tamaño de letra (2,8 px por punto) y se pega al mismo punto
  por el que se ancla el texto, para no depender de cuánto mide un texto secreto. Detrás del nombre
  (legible) se ajusta a sus bordes. Se ve solo cuando se ve su texto.
- Todos los textos se anclan solo a la barra (o al recuadro del nivel), nunca a otro texto. Los % no llevan ancho máximo:
  llegan secretos en combate y el cliente no sabe medir un texto secreto. En la primera versión
  tu % llegaba hasta el borde del % de vida y en el juego salía aplastado, como una marquita en el
  borde de la barra (2026-11-30).
- Solo el nombre de a quién pega el mob, si va dentro y pegado a un lado, tiene ancho máximo: si en
  su fila (TOP, medio o BOTTOM) hay un texto en el centro, llega hasta 1,3 px por punto de tamaño de
  ese texto antes del centro de la barra (el hueco de "100%"), más el margen; si no, hasta el centro
  de la barra cuando al otro lado de la fila hay otro texto, o hasta el otro borde. Los textos de
  fuera de la barra no cuentan.
- Los cambios recolocan al momento las placas visibles; las recicladas (`layoutVersion`) se
  recolocan al volver a salir. Cambiar de perfil también las recoloca.
- Migración 7 → 8: las casillas `frames.healthOnPlates`, `frames.threatOnPlates` y
  `frames.plateLooseWarning` pasan a `plates.*.show` y se borran de `frames`. La versión 8 de
  desarrollo guardaba `point` en vez de `position`: al normalizar se pasa a `position`, salvo el de
  `target`, que vuelve a la posición de serie (debajo). También se quitan textos y campos que no
  existen. La importación de perfiles comprueba cada campo de `plates` (nombre, tipo y posición).

## Valores secretos

- El % de vida sale de `UnitHealthPercent(unit, false, Curves:Percent())` con `string.format`,
  como en las barras de grupo. Sin curvas, solo con la vida legible. Si el cliente lo rechaza, se
  anota una vez y desde entonces solo se muestra con la vida legible.
- El % puede llegar secreto en combate. Se pasa sin leerlo: `string.format("%.0f%%", valor)` (lo
  mismo que el % de vida). Si el cliente lo rechaza, se anota una vez (`NamePlateThreat:Percent`)
  y se prueba `FontString:SetFormattedText("%.0f%%", valor)`, que formatea dentro del cliente. Si
  también lo rechaza (`NamePlateThreat:PercentFormatted`), sale "100%" cuando el estado (2 o 3) o
  "lo tienes tú" se pueden leer y dicen que el mob te pega a ti; si no, no sale nada.
- El color de un % secreto **no** puede salir de una curva: en el juego (2026-11-30),
  `ColorCurve:Evaluate` con un secreto da "Secret values are only allowed during untainted
  execution for this argument" (solo vale en código de Blizzard). Sale del estado de amenaza, el
  2.º valor de `UnitDetailedThreatSituation`: 0 gris, 1 naranja (a punto de quitárselo al tanque),
  2 y 3 rojo claro (lo tienes tú). Si el estado también es secreto, del 1.º valor ("lo tienes tú"):
  legible, rojo claro o gris; secreto, el color lo elige el cliente con
  `C_CurveUtil.EvaluateColorFromBoolean` (como el nombre verde de quien resucitan). Si eso falla, se
  anota una vez (`NamePlateThreat:Color`) y el número sigue saliendo, en blanco.
- A quién pega y su rol: hay que compararlos, así que si alguno es secreto el aviso no sale.

## Cómo se engancha

- Módulo nuevo `Frames/NamePlateThreat.lua`. Placas con `NAME_PLATE_UNIT_ADDED/REMOVED` y
  `C_NamePlate.GetNamePlateForUnit(unit)` (sin las prohibidas). En cada placa, un marco hijo con
  tres textos anclados a la barra de vida de Blizzard (o a la placa si no la encuentra).
- Se actualiza con `UNIT_THREAT_LIST_UPDATE` y `UNIT_TARGET` del mob y, en combate, cada 0,3 s;
  la vida, con `UNIT_HEALTH` y `UNIT_MAXHEALTH`. Al salir de combate se ocultan la amenaza y el
  aviso; la vida se queda.
- `ns.IsTank`, `ns.ReadableRole` e `ns.IsSet` pasan a Core/Init.lua para compartirlos con los
  buffs.
- El repaso de cada 0,3 s es lo que mantiene al día las placas de los mobs que te pegan pero a los
  que no pegas tú: su lista de amenaza casi no cambia y `UNIT_THREAT_LIST_UPDATE` apenas llega para
  ellos. En el juego (2026-12-01), con 3 mobs pegándole, el usuario vio el % solo en el que golpeaba.
  Por eso la entrada en combate (`PLAYER_REGEN_DISABLED`) se escucha en el propio marco del módulo y
  no en el bus (`COMBAT_STARTED`), donde un fallo de otro módulo anterior deja sin aviso a los
  siguientes; al entrar se repasan las placas en el siguiente fotograma. Un fallo ahí se anota
  (`NamePlateThreat:CombatStart`).
- "En combate" es `InCombatLockdown()` o `UnitAffectingCombat("player")` legible y cierto: el bloqueo
  empieza justo después de `PLAYER_REGEN_DISABLED`, y el primer aviso de amenaza de cada mob puede
  llegar antes y ocultaba el %.
- Si el cliente recicla una placa para otro mob antes de avisar de que la quita del anterior, la
  unidad anterior deja de apuntar a ella y su REMOVED tardío no borra los textos del mob nuevo.
- El marco interior de la placa (`plate.UnitFrame`, con la barra de vida y el recuadro del nivel) no es
  fijo: Blizzard lo saca de un conjunto compartido con cada `NAME_PLATE_UNIT_ADDED` y lo devuelve con el
  REMOVED (`NamePlateBaseMixin:AcquireUnitFrame` en Blizzard_NamePlates). La barra y el recuadro del
  nivel se guardaban una sola vez por placa; con mobs que se suman a una pelea ya empezada (placas
  recicladas) tu % quedaba anclado al recuadro del nivel de otro marco, escondido o en otra placa, y no
  se veía (en el juego, 2026-12-01, con el % "encima del nivel"). Ahora, al añadir la placa y en cada
  repaso o cambio de vida, si la placa tiene otro marco se cogen su barra y su recuadro y se recolocan
  los textos (también si el aviso de placa nueva llega antes de que Blizzard le dé el marco).
- Al entrar al mundo, al empezar cada combate y antes de cada repaso de 0,3 s en combate se repasan las
  placas que hay (`C_NamePlate.GetNamePlates` y `GetUnit` de cada una): se añaden las que no llegaron
  con `NAME_PLATE_UNIT_ADDED` (por ejemplo tras `/reload`) y se quitan las que ya no son de su unidad.
  Antes solo se hacía al entrar en combate: un mob que se sumaba a la pelea dependía del aviso de su
  placa y, si ese aviso se perdía o llegaba desordenado, se quedaba sin % hasta el siguiente combate
  (en el juego, 2026-12-01, tras el arreglo del marco interior aún faltaba "a veces" en mobs nuevos). El
  reloj corre en combate aunque no haya placas vigiladas.
- `/hs diag` cuenta aparte las placas de enemigo que aparecieron con el combate ya empezado (cómo llegó
  tu % en ellas), cuántas placas recogió o soltó el repaso sin aviso y en cuántas tu % se escribió pero
  no tenía sitio en pantalla (`GetBottom` nil: anclado a un marco sin colocar). Así se sabe en qué paso
  se pierde el % de un mob nuevo: sin vigilar, fuera de su lista o escrito en un sitio que no se ve.
- Cada placa se repasa protegida (`pcall`): un fallo en una no deja sin repasar las demás (antes
  cortaba el bucle de cada 0,3 s siempre en la misma placa) y se anota una vez por mensaje
  (`NamePlateThreat:Update`).
- `/hs diag` añade una línea: si está activado, cuántas placas de enemigo hay a la vista y, del
  combate en curso o del último, en cuántas placas de enemigo y cómo llegó tu % en cada una (lo
  mejor que se vio: legible, secreto, siempre fuera de su lista o sin repasar, si la placa estaba en
  combate pero nunca se leyó tu %). Cuenta también las placas ya
  quitadas: antes solo contaba las que seguían a la vista y, tras matar a todos, salía 0. Un mob
  nuevo en una placa reciclada cuenta aparte. Se pone a cero al empezar un combate.

## Pruebas

Offline (tests/test_nameplate_threat.lua): % legible con sus colores, % secreto coloreado por el
estado o por "lo tienes tú", reserva con `SetFormattedText` y con "100%", fallos del cliente
anotados una vez, fuera de lista y fuera de combate ocultos, varios mobs a la vez (también tras
morir, en /hs diag), tres mobs que te pegan con sus placas a la vista desde antes y otro módulo que
falla al empezar el combate, placas sin repasar, aviso de amenaza antes del bloqueo, un fallo en una placa sin cortar las demás,
REMOVED tardío de una placa reciclada, placas recogidas al empezar el combate, aviso con tanque, sin tanque, nada si
te pega a ti, secretos, casillas desactivadas, posiciones dentro y fuera de la barra y placas que
se reciclan. En el juego: sección
nueva de docs/testing/in-game-checklist.md.
