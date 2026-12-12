# Verificación en el juego

Haz cada paso en un druida con Arsilus y sus módulos instalados (o enlazados con `tools/link-addon.ps1`) y HealBot desactivado. Si algo falla, copia la salida de `/ars diag` y el error de Lua. Los comandos viejos (`/hs …`) siguen funcionando, pero la lista usa `/ars`.

## 1. Diagnóstico
- [ ] `/reload` sin errores de Lua.
- [ ] `/ars diag`: la cabecera muestra `Interface 16001`.
- [ ] Todas las APIs salen `OK`. Anota las que salgan `FALTA`.
- [ ] `Contenedores nativos de auras: OK`.
- [ ] `SetAlphaFromBoolean: OK`. Si sale `FALTA`, el rango con secretos usa alfa fija (diseño §11).
- [ ] Fuera de combate, `Auras legibles ahora: sí · buffs vigilados: 2 · barras sin algún buff: N`. Si sale `no`, el cliente devuelve las auras como secretos y no se puede avisar de buffs.
- [ ] `Todos los IDs de hechizo del perfil existen.` Si no, corrige los IDs en `Data/Druid.lua`.
- [ ] `Cabecera party: 40 botones`, `tanks: 8`, `pets: 20`. Si sale menos, la precreación no funciona (diseño §11) y los botones nuevos recibirán auras al salir de combate.

## 2. Valores secretos forzados (fuera de combate)
- [ ] `/console secretCombatRestrictionsForced 1`, `/console secretEncounterRestrictionsForced 1` y `/console secretMapRestrictionsForced 1`.
- [ ] Las barras, la curación entrante, los HoTs y los debuffs siguen funcionando sin errores de Lua.
- [ ] El texto de vida en déficit funciona o cambia solo a porcentaje (queda anotado en `/ars diag`).
- [ ] Vuelve a poner los tres CVars a `0`.

## 3. Muñeco de entrenamiento
- [ ] Cada clic de la tabla lanza su hechizo sobre la barra (izquierdo Toque de sanación, derecho Rejuvenecer, Shift+izquierdo Recrecimiento...).
- [ ] Un rango fijo elegido en la pestaña Clics lanza ese rango.
- [ ] En combate, cambia una casilla: aparece "Pendiente" y se aplica al salir.
- [ ] `/ars preview 20` muestra 20 marcos falsos; al entrar en combate se cierran solos.

## 4. Grupo de mazmorra
- [ ] Las barras atenúan a quien está fuera de rango.
- [ ] Aparece borde rojo con aggro.
- [ ] Maldiciones y venenos pintan el anillo y el icono; Quitar maldición y Anular veneno funcionan con sus clics.
- [ ] Renacer funciona sobre un muerto.
- [ ] La esquina naranja marca a quien no tiene Marca; los tanques también sin Espinas. Fuera de combate se actualiza.

## 5. Banda (10/20/40)
- [ ] Alguien entra en combate y su barra tiene clics.
- [ ] Los tanques aparecen en su bloque (rol de tanque o Main Tank). Si no, revisa `roleFilter` (diseño §11).
- [ ] Mascotas visibles si están activadas.
- [ ] Los marcos de banda de Blizzard están ocultos.

## 6. Perfiles
- [ ] Activa "Perfil distinto por especialización", cambia de especialización y comprueba que el perfil cambia al salir de combate.
- [ ] Exporta el perfil en un PJ e impórtalo en otro.
- [ ] Copiar desde y Restablecer piden confirmación y funcionan.

## 7. Estilos
- [ ] Al entrar, tu configuración anterior aparece como estilo "Mi estilo" y se ve igual que antes.
- [ ] Pestaña Estilos: crea uno desde "Clásico", renómbralo, duplícalo y bórralo. Al borrar el que está en uso, se pasa a Healsilus.
- [ ] Reglas: pon "Compacto banda" para "Banda de 21 a 40"; al entrar en una banda grande cambia solo (si estás en combate, al salir).
- [ ] Pestaña Aspecto: cambia fuente, tamaño y posición del nombre, color del fondo y colores de vida (con "Color de la barra: según la vida").
- [ ] Exporta un estilo e impórtalo: aparece como "Estilo importado".

## 8. Debuffs
- [ ] En cada tipo salen tus hechizos que lo quitan; elige uno y un clic y pulsa Asignar. La pestaña Clics muestra la asignación.
- [ ] "Teñir la barra entera" y "Ambos" colorean la barra con el color del tipo cuando alguien tiene un debuff que puedes quitar.

## 9. Buffs
- [ ] Fuera de combate, la barra de quien no tiene Marca se pinta del color elegido; al entrar en combate vuelve a su color.
- [ ] Asigna "Poner el buff que falta" a un clic: sobre esa barra lanza el buff que le falta.
- [ ] "Fuera de combate, cualquier clic pone el buff que le falta a la barra" viene marcada (pestaña Buffs o Clics): cualquier clic sobre una barra sin Marca lanza Marca de lo Salvaje; cuando ya la tiene, cada clic vuelve a hacer lo suyo.
- [ ] En combate esa barra vuelve a su color de vida, sin marca naranja ni aviso en el tooltip, y los clics hacen lo normal (no pone buffs). Al salir de combate vuelve el aviso.
- [ ] Con los dos overrides marcados, una barra con maldición y sin Marca: el clic quita primero la maldición.
- [ ] Con "Avisar si quedan menos de 5 minutos", un buff a punto de acabar cuenta como que falta.

## 10. Bloques
- [ ] Desbloquea, arrastra un bloque cerca de otro: se pega a su borde o se alinea.
- [ ] Con "Mover todos los bloques juntos", arrastrar uno mueve todos.
- [ ] Desmarca "Bloque principal": desaparece el bloque de grupo/banda.

## 11. Override de dispel
- [ ] "Fuera de combate, cualquier clic quita el debuff que puedas quitar" viene marcada (pestaña Clics o Debuffs).
- [ ] Fuera de combate, a alguien con veneno: un clic izquierdo normal lanza Curar envenenamiento (o Suprimir veneno si lo tienes).
- [ ] Fuera de combate, a un compañero con una maldición: clic izquierdo (o cualquier otro) lanza Quitar maldición. Sin debuff, cada clic vuelve a hacer lo suyo.
- [ ] En combate los clics hacen lo normal (Toque de sanación con el izquierdo), aunque tenga una maldición.

## 12. Texto de vida, rol, aggro y posición de auras
- [ ] Con "Déficit", una barra con la vida llena no muestra nada (antes salía "-0"); al perder vida sale "-1,2 mil". Si sigue saliendo "-0", `/ars diag` anota `UnitButton:DeficitFade`.
- [ ] Aspecto → "Texto de vida" (arriba de la columna del medio): prueba Vida actual (7,5 mil), Actual / máxima (7,5 mil / 10 mil) y Actual y porcentaje. En combate siguen cambiando sin errores (si no, `/ars diag` anota `UnitButton:HealthNumberText` y esa barra pasa a porcentaje).
- [ ] Aspecto → "Mostrar icono de tanque / sanador / DPS": en grupo con roles elegidos sale el icono; sin "Incluir el de DPS" solo tanques y sanadores. Cambia de rol y el icono se actualiza.
- [ ] Aggro: contra un muñeco o un mob, quien tiene el aggro lleva borde rojo y 3 puntos rojos; con mucha amenaza sin tanquear, 1 punto. Desmarca "Borde rojo" o "Puntos rojos" y comprueba que cada uno se quita por separado.
- [ ] `/ars diag` en combate: `Amenaza legible ahora: sí`. Si sale `no`, el juego oculta la amenaza en esa zona y no se puede mostrar (HealBot tampoco).
- [ ] Auras y Debuffs → "Posición de los iconos": Encima, Debajo, A la izquierda y A la derecha de la barra colocan los iconos fuera de la barra; las esquinas, dentro.

## 13. Modo mover y activar/desactivar
- [ ] En la ventana de opciones, "Mover marcos": se cierra la ventana, sale la barra "Arsilus: mover marcos" arriba, la rejilla (líneas rojas en el centro) y todos los bloques activos rellenos con miembros de ejemplo (grupo, tanques, objetivo, foco y mascotas si están activadas).
- [ ] Arrastra un cuadrado azul: al soltarlo, la esquina superior izquierda del bloque cae en una línea de la rejilla. Sin "Pegar a la rejilla" se queda donde lo sueltas (salvo el imán entre bloques).
- [ ] "Rejilla: 32 px" cambia a 64 y 16; "Ejemplo: 5" cambia a 10, 20 y 40 miembros.
- [ ] "Terminar" quita la rejilla y los ejemplos y bloquea los marcos. Al entrar en combate el modo mover se cierra solo. `/ars move` hace lo mismo que el botón.
- [ ] Apagar y encender la curación (antes "Desactivar Healsilus" y el clic derecho del minimapa) ahora va en el apartado 42: pestaña Módulos, menú del clic derecho del minimapa, `/ars off healing` y `/ars toggle`.

## 14. Aspecto de la ventana de opciones
- [ ] `/ars`: ventana oscura con una franja verde arriba, barra lateral con el logo, "Arsilus", "BETA" y las pestañas con su icono, agrupadas por módulo (apartado 42); la elegida lleva fondo verde suave y una raya verde a la izquierda.
- [ ] Al pasar el ratón por botones, casillas, colores y pestañas se ilumina el borde o el fondo. "Mover marcos" va en verde. Ya no hay botón de "Desactivar Healsilus": lo sustituye la pestaña Módulos.
- [ ] Casillas cuadradas con relleno verde al marcarlas; pulsar el texto de la casilla también la cambia.
- [ ] Deslizadores: tramo verde hasta el tirador y el valor en verde a la derecha. Desplegables con el texto a la izquierda y una flecha hacia abajo.
- [ ] Ninguna pestaña se sale de la tarjeta ni se pisa con el título de la pestaña.
- [ ] La barra del modo mover y la ventana de importar/exportar tienen el mismo estilo.

## 15. Barra de maná / energía
- [ ] Cada barra tiene debajo una franja fina con el recurso de esa persona: maná en azul, ira en rojo, energía en amarillo, foco en naranja (mascotas de cazador). La barra de vida queda justo encima, sin pisarse.
- [ ] Gasta maná o ira: la franja baja y sube en tiempo real, también en combate. Si en combate se queda quieta o sale un error, pásame `/ars diag`.
- [ ] Druida: al pasar a felino la franja se vuelve amarilla (energía), en oso roja (ira) y al volver a forma normal, azul.
- [ ] Aspecto → "Barra de maná / energía": desmarca "Mostrar maná, ira o energía" y la franja desaparece y la vida vuelve a ocupar todo el alto. "Solo en los sanadores" la deja solo en quien tiene rol de sanador. "Alto de la barra" la hace más gruesa o fina.
- [ ] La vista previa y el modo mover también muestran la franja en los miembros de ejemplo.

## 16. Opciones ordenadas en recuadros
- [ ] Marcos: tres columnas de recuadros (Tamaño, Disposición · Bloques visibles, Cuándo mostrar · Mover y colocar, Otros). Nada se pisa ni se sale.
- [ ] Aspecto: arriba los botones Barra / Textos / Rol y aggro cambian de página; a la derecha, "Vista de ejemplo" con cuatro barras que cambian al tocar cualquier opción.

## 17. Nombres centrados
- [ ] Aspecto → Textos → Nombre: pulsa el punto del centro del selector. El nombre queda en el centro exacto de la barra de vida y los dos desplazamientos pasan a 0.
- [ ] Un estilo que ya tenías con el nombre en "Centro" (o Arriba/Abajo) aparece centrado tras actualizar, sin tocar nada.

## 18. Opacidad
- [ ] Aspecto → Barra → Opacidad: "Con la vida llena" a 0.3. Las barras a tope se atenúan (relleno, fondo, maná y textos); al recibir daño vuelven a ser opacas al momento, también en combate. El aggro, el rol y las auras no se atenúan.
- [ ] "Fuera de alcance" sigue funcionando y se combina con la anterior. Si sale un error de "FullHealthFade" en `/ars diag`, pásamelo.

## 19. Mover con imán
- [ ] "Mover marcos": cada bloque tiene un recuadro verde con su nombre; se arrastra el bloque entero (ya no hay cuadrados azules).
- [ ] Arrastra un bloque junto a otro: se pega mientras lo arrastras y una línea verde marca el borde o centro con el que se alinea. Con Mayús pulsada se mueve libre.
- [ ] La barra de arriba: "Imán: 12 px" cambia la distancia (o lo apaga) y "Mover juntos" arrastra todos los bloques a la vez.

## 20. Iconos propios
- [ ] **Cierra y vuelve a abrir el juego** tras actualizar (las texturas nuevas no se cargan con `/reload`).
- [ ] La barra lateral muestra el logo nuevo (cruz blanca con una hoja sobre un cuadrado verde) e iconos de línea: en Curación ratón, barras, paleta, hoja, gota tachada, escudo y capas; en Tanque la placa de nombre (raya, barra a medias y flecha); en Bolsas una bolsa; en General tres cuadros y un "+" (Módulos) y una persona (Perfiles). Grises; claros al pasar el ratón; verdes en la pestaña elegida.
- [ ] El botón del minimapa y la lista de addons (pantalla de personajes) usan el mismo logo (Arsilus Bags, su bolsa); con todos los módulos apagados, el del minimapa sale en gris.
- [ ] Si algún icono sale como un cuadrado verde o negro, a la carpeta de ese addon (`AddOns\Arsilus`, `Arsilus_Healing`, `Arsilus_Tank` o `Arsilus_Bags`) le falta su `Media`: dímelo.

## 21. Colocar HoTs, debuffs y buffs
- [ ] Aspecto → Auras: elige HoTs, pulsa otro punto del selector (dentro o uno de los 4 de fuera) y los HoTs reales y los de la vista de ejemplo se mueven ahí. Lo mismo con Debuffs y Buff que falta.
- [ ] "Crecen hacia" Izquierda/Derecha cambia el lado hacia el que se añaden los iconos cuando hay varios.
- [ ] Tamaño y desplazamientos mueven cada grupo por separado. Los iconos de fuera no pisan el borde de aggro.
- [ ] El aviso de buff que falta enseña el icono del buff (Marca, Espinas…) con un marco naranja.
- [ ] Auras y Debuffs tienen un botón "Colocar iconos en la barra…" que abre esa página.

## 22. Parpadeo del borde de aggro
- [ ] Aspecto → Rol y aggro → "Parpadear el borde": el borde rojo de quien tanquea late suave; al perder el aggro se apaga y deja de parpadear.

## 23. Barra de recurso por tipo
- [ ] Aspecto → Barra → "Mostrar la barra de:": desmarca Ira y los guerreros se quedan sin franja (la vida ocupa todo el alto); el resto la mantiene.
- [ ] Desmarca Energía y pasa a felino con un druida: la franja desaparece; al volver a forma normal (maná) vuelve.
- [ ] Foco es el de las mascotas de cazador; "Otros" cubre cualquier recurso sin casilla propia.

## 24. Plantillas de disposición
- [ ] Aspecto → Plantillas → "Sanador" → Aplicar (confirma): las barras pasan a 140 × 52; arriba nombre y debuffs, en medio los puntos de aggro, abajo rol, vida, buff que falta y hasta 3 HoTs. Nada se pisa, ni con un tanque con 3 HoTs, 2 debuffs y aggro.
- [ ] "Banda compacta": barras de 90 × 36, rol pequeño y nombre arriba, debuffs, buff y HoTs abajo, sin número de vida.
- [ ] Los colores, la textura y la fuente del estilo no cambian al aplicar una plantilla.
- [ ] Coloca algo a tu gusto, "Guardar la disposición actual…", ponle nombre: sale en "Tus plantillas" (en todos tus personajes). Aplicar y Borrar funcionan.
- [ ] Muerto o desconectado: el texto de estado sale donde iba la vida y sin iconos de auras encima.
- [ ] Aspecto → Textos → "Ancho máximo del nombre": un nombre largo se corta con "…" antes de llegar a los iconos.

## 25. Deslizadores fluidos
- [ ] En banda (o con la vista previa de 40 abierta), arrastra rápido cualquier deslizador (ancho, alto, tamaño de texto, opacidad, tamaño de iconos): los FPS no caen; el número cambia al momento y las barras siguen el valor unas 6 veces por segundo y quedan con el último al soltar.
- [ ] Mover la posición X/Y de HoTs o debuffs no hace parpadear los iconos; cambiar su tamaño los rehace una sola vez, un instante después de soltar.
- [ ] Cambiar la textura, la fuente o un color no cambia los clics: el clic izquierdo sigue lanzando lo de siempre.
- [ ] Tras varios minutos tocando opciones, la memoria del addon (/ars diag o el gestor de addons) no sube sin parar.

## 26. Distancia de quien no está en tu grupo
- [ ] Pon como objetivo a un jugador amistoso que no está en tu grupo, a tu lado: su barra de objetivo se ve entera (no atenuada).
- [ ] Aléjate más allá del alcance de tu hechizo del clic izquierdo: la barra se atenúa en medio segundo como mucho; al volver, se ve entera.
- [ ] Con alguien de tu grupo como objetivo, la barra de objetivo se atenúa igual que la suya en el grupo.

## 27. Aviso de dispel sin tapar la vida
- [ ] Con "Anillo alrededor de la barra" (Debuffs), alguien con un debuff que puedes quitar y la vida a medias: el color del debuff sale solo en el marco fino alrededor de la barra; la parte vacía de la vida sigue oscura y se ve cuánta vida le queda.
- [ ] Con "Teñir la barra entera" solo se tiñe la parte llena de la vida; con "Ambos", el marco y la parte llena.
- [ ] Con la barra de maná visible, el marco rodea también la de maná y no se cuela color entre las dos barras.

## 28. Estilos de serie con las plantillas
- [ ] Al actualizar desde la 0.0.3, el estilo "Healsilus" queda con la disposición "Sanador" (140 × 52) y "Compacto banda" con "Banda compacta" (90 × 36), con sus colores, texturas y fuentes de antes.
- [ ] Estilos → reglas: banda de 20 y de 40 usan "Compacto banda"; solo, grupo y banda de 10, "Healsilus". Una regla que hubieras cambiado a otro estilo se mantiene.
- [ ] Se ven hasta 3 HoTs (antes 4) y nada se pisa. Un número de HoTs elegido por ti distinto de 4 se mantiene.
- [ ] Estilos → "Nuevo desde uno de serie..." → Healsilus crea uno con la disposición "Sanador".

## 29. Resucitar con un clic
- [ ] Clics → "Fuera de combate, cualquier clic sobre alguien muerto lo resucita" viene marcada.
- [ ] Fuera de combate, con alguien del grupo muerto: cualquier clic sobre su barra (izquierdo, derecho, con Mayús…) lanza tu resurrección (druida: Revivir, nunca Renacer; sacerdote: Resurrección; paladín: Redención; chamán: Espíritu ancestral). Al revivir, sus clics vuelven a ser los de siempre.
- [ ] Si además tenía un debuff o le faltaba un buff, manda la resurrección.
- [ ] En combate, los clics sobre un muerto hacen lo de siempre (por ejemplo, tu Renacer de Ctrl + Derecho).
- [ ] Con la opción desmarcada, los clics sobre un muerto hacen lo de siempre.
- [ ] Un guerrero o un pícaro (sin resurrección) no ve ningún cambio en sus clics.

## 30. Nombre en verde si ya lo están resucitando
- [ ] Alguien empieza a lanzar una resurrección sobre un muerto: su nombre se pone verde en todas las barras donde salga; si cancela o al aceptar la resurrección, vuelve a blanco.
- [ ] Con la barra atenuada (fuera de alcance o con la vida llena), el nombre verde se atenúa igual.
- [ ] /ars diag no muestra errores de "UnitButton:ResurrectColor".

## 31. Placas de nombre: vida y aggro
- [ ] **Cierra y abre el juego** (la pestaña es un archivo nuevo: con `/reload` no aparece). En la barra lateral sale "Aggro" entre Buffs y Estilos. Pestaña "Aggro": los tres textos ("% de vida", "Mi % de amenaza" y "A quién pega el mob") vienen marcados, con la vida en el centro de la barra, tu % dentro a la derecha y el nombre debajo de la barra. El selector de cada texto tiene los nueve puntos de dentro, cuatro casillas por fuera (encima, debajo, izquierda y derecha) y una pequeña encima de la de la derecha ("Justo encima del nivel"). Cada texto tiene además la casilla "Fondo oscuro detrás", desmarcada de serie. En Marcos ya no hay casillas de placas.
- [ ] En todas las placas (enemigos y amigos que tengan barra) sale el % de vida en el centro de la barra, también fuera de combate, y baja al momento con cada golpe. En Opciones de Blizzard → Placas de nombre deja desmarcado su "% de salud actual" para no verlo dos veces.
- [ ] Solo contra un mob (sin grupo), tu % sale entero dentro de la barra, a la derecha: "100%" en rojo claro mientras te pega a ti. No una marquita en el borde.
- [ ] En combate, dentro de la barra de cada enemigo, pegado a la derecha, sale tu % de amenaza: gris por debajo de 50 %, amarillo de 50 a 79 %, naranja de 80 a 99 % y rojo claro al 100 % (lo tienes tú). No lo tapa el recuadro del nivel. Con mobs que pelean sin tenerte en su lista sale "0%" (ver apartado 35).
- [ ] Al curar mucho, el % sube en menos de medio segundo. Al salir de combate desaparece.
- [ ] En grupo sin roles: debajo de la barra, centrado, sale "» Nombre" (color de su clase) de a quién pega cada mob. Dentro de la barra ya no hay nada a la izquierda. Mira que no choque con la barra de lanzamiento del mob; si choca, prueba "Encima" o un lado.
- [ ] En grupo con alguien con rol de tanque: si el mob va a por el tanque no sale nada; si va a por otro, "» Nombre".
- [ ] Si un mob va a por ti no sale ningún texto ("¡A ti!" ya no existe): lo dice tu %.
- [ ] En solitario no sale el nombre; el % sí.
- [ ] Desmarcar cada casilla quita su texto al momento, en las placas y en la placa de ejemplo.
- [ ] Con placas a la vista, elegir otra posición (por ejemplo "Arriba izquierda" para tu % o "A la derecha de la barra" para el nombre), mover los deslizadores de desplazamiento y cambiar el tamaño: los textos se mueven y crecen al momento, igual que en la placa de ejemplo. Las placas que aparecen después salen ya en su sitio nuevo.
- [ ] Con el nombre en "Izquierda" (dentro), se corta antes del % de vida del centro; sin % de vida, en el centro de la barra. Los % nunca se cortan.
- [ ] La placa de ejemplo enseña también los textos de encima y de debajo sin cortarlos y un recuadro de nivel "50" a la derecha; "Restablecer posiciones y tamaños" está en su esquina, sin tapar nada.
- [ ] "Mi % de amenaza" en "Justo encima del nivel": en combate el % sale centrado justo encima del recuadro del nivel (el "50" verde de la derecha), con un poco de aire y sin pisar su borde, en las placas de verdad y en la de ejemplo. /ars diag dice en cuántas placas encontró ese recuadro; si en alguna no, el % sale encima de donde suele estar y se afina con los deslizadores X e Y.
- [ ] "Fondo oscuro detrás" en cada texto: sale un recuadro negro semitransparente detrás del texto, también con el % secreto en combate (del ancho de "100%"), y desaparece cuando el texto no se ve. Detrás del nombre se ajusta a lo largo del nombre. "Restablecer posiciones y tamaños" no quita los fondos.
- [ ] /reload y cerrar y abrir el juego: los textos siguen donde los dejaste. Cambiar de perfil (otra especialización o personaje) usa las posiciones de ese perfil.
- [ ] "Restablecer posiciones y tamaños" pregunta antes y los devuelve a su sitio de serie sin volver a marcar lo que tenías desmarcado.
- [ ] Al actualizar desde la versión anterior se respeta lo que tenías desmarcado en Marcos → "Placas de nombre". Si ya habías probado la pestaña Aggro, la vida y tu % siguen donde los dejaste y el nombre pasa a debajo de la barra.
- [ ] En combate ya no sale en el chat "error en NamePlateThreat:Percent … self:Evaluate(x) … untainted execution". Con el % secreto el número sigue saliendo: gris si vas por debajo del tanque, naranja si estás a punto de quitárselo y rojo claro si lo tienes tú (o en blanco si el juego tampoco deja saber eso; entonces /ars diag anota una vez "NamePlateThreat:Color").
- [ ] Si /ars diag anota "NamePlateThreat:Percent" (el juego no deja formatear el % secreto), el número debe seguir saliendo porque lo escribe el propio texto. Si además anota "NamePlateThreat:PercentFormatted", solo sale "100%" en los mobs que te pegan a ti y nada en el resto: pasa esa salida.
- [ ] Con 4 o más mobs a la vez (solo y en grupo), cada placa enseña su propio % y su vida, también al entrar y salir placas de la pantalla; ninguna se queda vacía ni con el texto de otro mob.
- [ ] Dentro de una mazmorra o banda también sale el %. Si no sale, mira /ars diag después del combate: la línea "Placas de nombre" dice en cuántas placas tu % llegó legible, secreto o fuera de su lista, y si hay errores de "NamePlateThreat".

## 32. Barra de maná más clara
- [ ] La barra de maná es de un azul claro que se distingue bien sobre el fondo oscuro; ira, energía y el resto conservan sus colores.

## 33. Aggro en todas las placas de una pelea
- [ ] Contra 3 o más mobs que te pegan a ti, golpeando solo a uno: **todas** sus placas dicen "100%" (o tu % real) a la vez, no solo la del que golpeas. Prueba con las placas ya a la vista antes de entrar en combate (acércate, espera a ver sus placas y luego atácalos).
- [ ] Lo mismo tras `/reload` con placas a la vista.
- [ ] Con un combate ya empezado, deja que se sumen mobs nuevos (o mata uno y entra otro): sus placas también sacan tu %, en su sitio. Pruébalo con el % "encima del nivel" y en su sitio de serie (dentro, a la derecha), y con el % de vida en el centro de su propia barra.
- [ ] Al terminar, con los mobs ya muertos, `/ars diag`: "placas de enemigo a la vista: 0" y en "último combate" el número de mobs de la pelea (no 0). Lo normal es todo en "legible" o "secreto". Si alguna placa no mostró tu %, pasa esa línea entera: "sin repasar" quiere decir que no llegó a repasarse; "fuera de su lista", que el juego no dio tu amenaza con ese mob. Pasa también cualquier error "NamePlateThreat:Update", "NamePlateThreat:Resync" o "NamePlateThreat:CombatStart".
- [ ] Tras una pelea en la que se sumaron mobs a mitad (sobre todo si alguno no sacó tu %), `/ars diag`, línea "Placas que aparecieron a mitad del último combate": cuántas fueron y cómo llegó tu % en ellas. "placas recogidas sin aviso" mayor que 0 quiere decir que el juego no avisó de alguna placa y el repaso la recogió; "tu % sin sitio en pantalla" mayor que 0, que el % se escribió anclado a algo que no se ve. Si algún mob nuevo se quedó sin %, pasa esa línea y la de "último combate".

## 34. Buffs que faltan en un campo de batalla
(El 33 ya lo usan el PR de amenaza en las placas y el repaso de rendimiento.)
- [ ] En grupo, fuera de combate: a quien no tiene Marca ni Don le sale el icono de la Marca con el marco naranja (y la barra naranja si está activado); al ponérsela, se quita en medio segundo.
- [ ] Entra y sal de combate (pégale a un mob): en combate no hay marcas; **nada más salir** vuelven en todos los que siguen sin el buff, sin esperar a que les cambie ninguna aura. Pasa el ratón por encima: el tooltip dice qué buff falta.
- [ ] En un campo de batalla (banda de 10), en la cueva antes de abrir las puertas: llevan marca exactamente los que no tienen Marca ni Don; los que la tienen, no.
- [ ] Ya dentro, un compañero lejos (en otra base, fuera de la vista) que lleva la Marca **no** sale con marca. Si de lejos no se sabe nada de él, su barra no enseña aviso; al acercarse (a unos 40 m) el aviso se pone al día en menos de un segundo.
- [ ] Cuando entra o sale gente de la banda (también en mitad de una pelea), ninguna barra enseña lo que le faltaba a otra persona: tras salir de combate, cada barra dice lo de quien está en ella.
- [ ] En el campo de batalla, fuera de combate, `/ars diag`: pásame las líneas "Auras legibles ahora" y "Última lectura de buffs por barra". Lo normal es casi todo en "leídas" y algunas en "lejos". Si "Auras legibles ahora" dice "no" fuera de combate, o hay muchas en "auras secretas", el juego no deja leer las auras de los demás ahí y Arsilus no puede saber quién tiene el buff.
- [ ] Espinas solo se avisa en tanques (rol de tanque o tanque principal). En un campo de batalla nadie tiene rol, así que ahí no sale: es lo esperado.

## 35. % en todos los mobs que pelean, aunque no estés en su lista
- [ ] En grupo, contra muchos mobs iguales que pegan a otros (como las Cresas de baba): **todas** sus placas llevan tu %, en su sitio. Los que no has tocado dicen "0%" en gris; los que has golpeado (o cuyo objetivo has curado), tu % real.
- [ ] Un mob que va a por ti dice "100%" en rojo claro aunque aún no le hayas pegado.
- [ ] Un mob que no está peleando (de otro grupo que aún no se ha unido) no lleva nada, ni dentro ni fuera de combate.
- [ ] Si aun así a algún mob que pelea le falta el %, `/ars diag` tras la pelea y pasa las líneas "Placas de nombre" y "Placas que aparecieron a mitad del último combate". "fuera de su lista" sigue contando estos mobs aunque enseñen 0 % o 100 %.

## 36. Buffs que faltan durante una partida PvP
(El 35 ya lo usa el PR de amenaza en mobs sin %.) Con la partida empezada (puertas abiertas), el juego vuelve secretas todas las auras hasta que acaba, también fuera de combate. Arsilus solo puede vigilar ahí los buffs que el juego marca como nunca secretos.
- [ ] En el campo de batalla, con la partida empezada y fuera de combate, `/ars diag`: la línea "Buffs legibles aunque las auras sean secretas (partida PvP)" dice, por cada buff vigilado, "sí" o "no". Pásame esa línea.
- [ ] Si la Marca sale con "sí": fuera de combate, a quien no tiene Marca ni Don le sale la marca, y a quien la lleva no. En "Última lectura de buffs por barra" casi todas salen como "leídas".
- [ ] Si la Marca sale con "no": durante la partida las marcas no se ponen al día (el juego no deja saber quién la lleva). Las de la cueva se quedan hasta que alguien entra o sale de la banda, y entonces se quitan. En "Última lectura de buffs por barra" salen como "sin poder leer".
- [ ] En combate no sale ninguna marca, como siempre, y vuelven al salir.
- [ ] Si `/ars diag` anota un error "MissingBuffs.ShouldSpellAuraBeSecret", pásamelo.
- [ ] **Marca nativa** (la Marca sale "no" en esa línea; hace falta **reiniciar el juego** la primera vez, hay un fichero nuevo `Media/Transparent.tga`): en la partida, fuera de combate, el aviso de la Marca (icono con marco naranja) sale **solo en quien no la tiene**; en quien la lleva (Marca o Regalo) **no se ve nada**: el juego agujerea el aviso. Ponle la Marca a alguien: en menos de un segundo su aviso desaparece. La barra no cambia de color y el tooltip no dice nada del buff (Arsilus no sabe a quién le falta).
- [ ] Si sale el aviso en **todos** (también en quien la lleva) o en **nadie** (tampoco en quien no la tiene), dímelo: es lo que haría el juego si no respeta el agujero o lo deja puesto con el botón escondido. Sin errores en `/ars diag` (si sale "Containers:InitializeCover", pásamelo).
- [ ] En combate no sale ni aviso ni icono; al salir vuelven. Los compañeros lejos no enseñan nada.
- [ ] Al acabar la partida (o al salir), vuelve el aviso normal: solo en quien le falta, sin iconos encima.
- [ ] `/ars diag` en la partida: "Última lectura de buffs por barra" cuenta las barras con "marca nativa".

## 37. Clic para la versión de grupo del buff que falta
- [ ] Pestaña Buffs: bajo "Fuera de combate, cualquier clic pone el buff…" salen "Clic para el buff que falta" y "Clic para su versión de grupo", cada uno con su botón. Elige "Shift + Izquierdo" para la versión de grupo: el menú enseña lo que tiene ahora cada clic. En la pestaña Clics, esa casilla dice "Poner la versión de grupo del buff que falta".
- [ ] Con la opción "cualquier clic pone el buff" activada, fuera de combate y a alguien sin Marca: clic normal pone la **Marca**; Shift + clic pone el **Regalo de lo salvaje** (necesita su componente).
- [ ] A un tanque que tiene la Marca pero no Espinas, Shift + clic le pone Espinas (no tiene versión de grupo).
- [ ] Con la opción desactivada: el clic elegido para el buff pone la Marca y el de la versión de grupo, el Regalo; los demás clics hacen lo suyo.
- [ ] Elegir otro clic para la versión de grupo lo quita del anterior (que vuelve a estar vacío). "Ninguno" lo quita.
- [ ] En una partida PvP (marca nativa, apartado 36), fuera de combate: el clic elegido para el buff pone la Marca y el de grupo el Regalo, en cualquier barra a la vista. Los demás clics siguen curando (ahí "cualquier clic pone el buff" no se aplica: no se sabe a quién le falta). La barra sigue sin el color de "falta un buff".

## 38. El druida resucita con Revivir, no con Renacer
(33 a 37 los usan los PR #5 a #8.) Con "Fuera de combate, cualquier clic sobre alguien muerto lo resucita" activado y jugando druida:
- [ ] Fuera de combate, clic normal, derecho o con Mayús sobre la barra de alguien muerto: lanza **Revivir**, nunca Renacer (Renacer no se gasta y su reutilización no se pone en marcha).
- [ ] Tu clic de Renacer (Ctrl + Derecho de serie) en combate sí lo lanza.
- [ ] Si Revivir no sale (el addon no lo encuentra), los clics sobre un muerto hacen lo de siempre y nada lanza Renacer; dímelo para buscar su ID en `/ars diag`.

## 39. A quién pega el mob, también en mazmorras
- [ ] En una mazmorra, en grupo, cuando un mob pega a otro jugador que no es el tanque: debajo de su placa sale "» Nombre" con el color de su clase. Si pega al tanque o a ti, no sale nada.
- [ ] Lo mismo fuera de mazmorras (mundo abierto en grupo).
- [ ] Un mob que va a por una mascota no lleva nombre.

## 40. Bolsas (Arsilus_Bags)
- [ ] La primera vez, tras cerrar y abrir el juego: "Arsilus Bags" sale en la lista de AddOns y se activa sin errores.
- [ ] La B, el botón de la mochila y "abrir todas las bolsas" abren y cierran la ventana de bolsas; las de Blizzard no se ven. Esc y la X la cierran, y la B la vuelve a abrir a la primera.
- [ ] Arrastrar la ventana de bolsas (y la del banco) por la cabecera, el pie o cualquier hueco sin objeto la mueve a cualquier sitio de la pantalla, también en combate; encima de esas zonas sale el cursor de mover. Tras `/reload` y al volver a entrar sigue donde la dejaste. El banco, mientras no lo muevas, sigue a las bolsas. "Recolocar las ventanas" en la pestaña Bolsas las devuelve a su sitio.
- [ ] Apartados en orden (Equipo, Consumibles, Materiales, Misión, Otros, Basura) con su número, y Libres al final con cuántos huecos quedan. Los grises van a Basura.
- [ ] Clic derecho usa o equipa; arrastrar mueve; Mayús + clic enlaza en el chat; Mayús + arrastrar parte un montón; en el vendedor, clic derecho vende. Enfriamientos y tooltips como en Blizzard.
- [ ] Soltar un objeto en el hueco de Libres lo deja en tus bolsas.
- [ ] Pie de la ventana de bolsas: tus bolsas equipadas con su icono y número de casillas (los huecos vacíos, con el icono de bolsa). Tooltip de cada una con "Suelta aquí una bolsa…". Soltar encima una bolsa más grande (o hacer clic con ella en el cursor) la pone en ese hueco y la vieja se va a tus bolsas; arrastrar una la coge para quitarla o moverla; Mayús + clic la enlaza. Con el ratón encima, solo se encienden sus objetos. En combate no cambia nada. Con las bolsas guardadas de otro personaje no se ven.
- [ ] Alt + clic derecho sobre un objeto: menú de apartados; al elegir otro, el objeto se cambia (en todos tus personajes); "Automático" lo devuelve.
- [ ] El buscador apaga lo que no coincide (sin mover nada) y Esc lo borra.
- [ ] En combate: usar objetos funciona; un objeto nuevo aparece en el hueco donde cae; al salir de combate se reordena. Ningún aviso de "acción bloqueada".
- [ ] Banquero: se abre el banco a la izquierda de las bolsas, con sus apartados; la ventana de Blizzard no se ve. Sacar y meter objetos funciona. Cerrar nuestra ventana de banco termina la visita; alejarse la cierra.
- [ ] Lejos del banquero, el botón "Banco" muestra tu banco guardado (solo lectura).
- [ ] Pie de la ventana del banco (en el banquero): un hueco por cada bolsa del banco que puede haber. Los comprados, con su bolsa y sus casillas (soltar una bolsa encima la cambia, arrastrarla la saca, Mayús + clic la enlaza, con el ratón encima se encienden sus objetos). El siguiente sin comprar, con borde de color y candado: su tooltip dice el precio (en rojo si no te llega) y un clic abre la confirmación de Blizzard; al aceptar se compra (sin avisos de "acción bloqueada") y el borde pasa al siguiente. Los demás, con candado. Entrar en combate con la ventana abierta no da errores y se puede mover y cerrar; al salir, el clic de comprar vuelve a funcionar. Con el banco guardado no se ven.
- [ ] Botón "Personajes": con un segundo personaje que ya entró una vez, se ven sus bolsas y su banco guardados (solo lectura, con tooltips). "Borrar personaje…" pide confirmación y lo quita; el actual no sale para borrar.
- [ ] Tooltip de un objeto que tienen dos personajes: una línea por personaje con el color de su clase ("12 (bolsas 10, banco 2)") y el total.
- [ ] Pestaña Bolsas en `/ars`: objetos por fila y tamaño cambian la ventana al momento; desmarcar "Usar estas bolsas en vez de las de Blizzard" devuelve las de Blizzard (la nuestra solo con `/ars bags`); desmarcar los tooltips los quita.
- [ ] `/ars diag` muestra la línea "Bolsas: …" sin errores de "Bags:".
- [ ] Objetos de misión, como en las bolsas de Blizzard: el que empieza una misión que aún no tienes lleva la exclamación; al aceptar la misión pasa al reborde amarillo sin que se mueva nada (también en combate), y si la abandonas vuelve la exclamación. Los demás objetos de misión llevan el reborde amarillo. En las bolsas guardadas de otro personaje, los objetos de misión llevan el reborde y nunca la exclamación.
- [ ] Las marcas de misión cubren la casilla entera con cualquier tamaño de objeto de la pestaña Bolsas (del más pequeño al más grande). En los objetos de misión (con exclamación o con reborde) la línea de fuera de la casilla es dorada, la del reborde de misión, y no la del color de la calidad, como en las bolsas de Blizzard; el resto de objetos sigue con su borde de 1 px del color de la calidad. Al dejar de ser de misión (entregada la misión, objeto cambiado) vuelve el color de la calidad.
- [ ] Entra en el juego llevando un objeto de una misión que ya tienes en el diario y abre las bolsas enseguida: sale con el reborde amarillo, no con la exclamación.

## 41. Repaso de rendimiento (todo debe funcionar igual que antes)
- [ ] En grupo o banda, en combate: la vida, el color por vida, el texto de vida, la curación entrante, el aggro y la opacidad de "vida llena" se actualizan como siempre en todas las barras.
- [ ] Alguien muere y resucita, o se desconecta: sale "Muerto"/"Desconectado", la barra se pone gris y vuelve a su color al revivir; con "resucitar con un clic", el clic resucita.
- [ ] La barra de maná sigue subiendo y bajando con cada tic; al beber o ponerse un buff de intelecto, el máximo se ajusta. Un druida que pasa a oso o felino cambia a ira o energía.
- [ ] Aprender un hechizo nuevo (o un rango) lo deja listo en los clics y en la pestaña Clics sin /reload. Cambiar de forma o de zona no hace parpadear ni recolocar las barras.
- [ ] Cambiar un clic en la pestaña Clics se aplica al momento; el clic "Poner el buff que falta" pone el buff correcto y, tras ponerlo, vuelve a lo normal.
- [ ] Placas de nombre en combate: tu % y "» Nombre" siguen saliendo y actualizándose; al acabar el combate desaparecen. Al cambiar el rol de tanque en el grupo, el aviso de a quién pega se ajusta.
- [ ] Varios cambios de grupo seguidos (gente que entra y sale de la banda): el aviso de buff que falta se pone al día una sola vez, medio segundo después.
- [ ] /ars diag no anota errores nuevos.

## 42. Arsilus: núcleo, módulos y traspaso desde Healsilus
Con el cliente en inglés, los textos citados salen en inglés ("Module Healing: on", "It will apply when combat ends.").

**Traspaso**
- [ ] Tras instalar (con el juego cerrado, `Healsilus_Bags.lua` ya copiado como `Arsilus_Bags.lua` con `ArsilusBagsDB` dentro): en la lista de AddOns salen Arsilus beta, Arsilus Healing, Arsilus Tank, Arsilus Bags y Healsilus (Arsilus), todos activados y sin errores. `Healsilus_Bags` ya no sale.
- [ ] Al entrar: los bloques de curación están donde los tenías, con tus clics, tu estilo y tus plantillas; las placas con tus textos de Aggro (también tu % "encima del nivel" con fondo); las bolsas con tus apartados a mano y tus otros personajes; el botón del minimapa donde estaba.
- [ ] `/ars diag`: una línea por módulo ("Módulo Curación: activado", "Módulo Tanque: activado", "Módulo Bolsas: activado"), "Configuración traída de HealsilusDB · módulos ya traspasados: healing, tank", la línea "Bolsas: …" y "Sin errores registrados.".
- [ ] Si en algún personaje tenías Healsilus desactivado, al entrar con él la curación sale apagada (pestaña Módulos sin marcar) y lo demás encendido.
- [ ] Desactiva Arsilus Tank en la lista de AddOns antes de la primera entrada, entra, y actívalo en otra sesión (con Healsilus aún activado): trae entonces tus textos de Aggro, y `/ars diag` pasa de "módulos ya traspasados: healing" a "healing, tank".
- [ ] Quitar la carpeta `Healsilus` y entrar: todo sigue igual y `/ars diag` sigue diciendo de dónde vino la configuración. Un módulo que se activa por primera vez sin ella empieza con sus valores de serie y `/ars diag` lo dice en "Datos guardados corregidos" ("HealsilusDB not loaded, Healsilus settings not brought over").
- [ ] Importar un perfil exportado con Healsilus (texto que empieza por `HS2:`) en Perfiles: se importa entero (curación y placas). Exportar da un texto que empieza por `AR1:` y se importa igual en otro personaje.

**Comandos y ventana**
- [ ] `/ars`, `/arsilus` y `/hs` abren la ventana; `/hs diag` y `/arsilus diag` dan lo mismo que `/ars diag`. `/ars nada` enseña la ayuda: la línea del núcleo, la de Curación y "/ars bags (abrir o cerrar las bolsas)".
- [ ] Barra lateral: Curación (Clics, Marcos, Aspecto, Auras, Debuffs, Buffs y Estilos), Tanque (Aggro), Bolsas (Bolsas) y General (Módulos y Perfiles), cada grupo con su título. En la cabecera, "Mover marcos" y el estilo activo.
- [ ] Pestaña Módulos: un interruptor por módulo y, en "Toda la cuenta", "Botón del minimapa" (lo mismo que `/ars minimap`).
- [ ] Sin perfil activo (si `/ars diag` dice que no se pudo elegir) las pestañas Módulos y Bolsas se siguen abriendo al día y sin errores. Si además Arsilus no pudo cargar sus datos guardados, "Botón del minimapa" lo esconde solo durante la sesión y desmarcar un módulo dice "Arsilus no pudo cargar sus datos guardados en esta sesión…" sin cambiar nada.

**Errores y datos corregidos**
- [ ] Con el juego cerrado, poner a mano en `Arsilus_Bags.lua` un valor que no vale (por ejemplo `columns = "x"` en `settings`) y entrar: las bolsas usan el valor de serie y `/ars diag` lo dice en "Datos guardados corregidos" (`bags.settings.columns`).
- [ ] Si el cliente rechaza buscar el recuadro del nivel de una placa, tu % sale donde suele estar ese recuadro y `/ars diag` anota el fallo una sola vez como `NamePlateThreat:LevelText` (no en cada placa).

**Interruptor de cada módulo**
- [ ] Desmarcar Curación en la pestaña Módulos: el chat dice "Módulo Curación: desactivado en este personaje…", desaparecen los bloques y vuelven los marcos de Blizzard al momento; marcarla los devuelve. Tras `/reload` sigue como lo dejaste; en otro personaje no cambia. Con la curación apagada, "Mover marcos" avisa de que está desactivada, y `/ars preview 5` y los botones de vista previa de la pestaña Marcos dicen "La curación está desactivada en este personaje: actívala antes en la pestaña Módulos para ver la vista previa." sin enseñar ningún marco; `/ars lock` sigue cambiando el candado.
- [ ] `/ars toggle` y `/ars off healing` / `/ars on healing` hacen lo mismo que la casilla, y la casilla los sigue con la ventana abierta.
- [ ] Desmarcar Tanque: desaparecen los textos de las placas al momento, también en combate; marcarlo los devuelve (en combate, tu % vuelve en menos de medio segundo). Con el tanque apagado, `/ars diag` dice "Placas de nombre: no".
- [ ] Desmarcar Bolsas: se cierran nuestras bolsas, la B abre las de Blizzard y el banquero el banco de Blizzard; los tooltips ya no cuentan. `/ars bags` dice que están desactivadas en este personaje. Marcarlas las devuelve (en el banquero, se abre nuestro banco).
- [ ] En combate, apagar o encender Curación o Bolsas avisa "Se aplicará al salir de combate." y se aplica al salir, sin "acción bloqueada".
- [ ] Clic derecho en el botón del minimapa: menú con los tres módulos marcados; desmarcar uno lo apaga (y la pestaña Módulos lo sigue). Con los tres apagados, el icono sale en gris; al encender uno vuelve a color.
- [ ] Tooltip del botón del minimapa: "Arsilus", una línea por módulo (en verde los encendidos, en rojo los apagados) y las tres líneas de ayuda (clic izquierdo, clic derecho, arrastrar). Lo mismo en el desplegable de addons del minimapa, si sale Arsilus en él.
- [ ] `/ars off tank` y `/ars on tank` hacen lo mismo que la casilla; `/ars off nada` dice "Módulo desconocido." y qué módulos hay; `/ars off` solo, cómo se usa.

**Módulos desactivados en la lista de AddOns**
- [ ] Desactivar Arsilus Tank en la lista de AddOns y entrar: no sale el grupo Tanque, ni su interruptor, ni sus líneas en `/ars diag`; lo demás funciona. Volver a activarlo: vuelve con tus textos.
- [ ] Lo mismo con Arsilus Bags: sin él, la B abre las bolsas de Blizzard, no sale el grupo Bolsas y `/ars bags` enseña la ayuda. Al volver a activarlo siguen tus apartados a mano y tus otros personajes.
- [ ] Lo mismo con Arsilus Healing: sin él, los marcos de Blizzard, sin grupo Curación ni "Mover marcos"; `/ars move` enseña la ayuda. Al volver a activarlo, tus bloques y tus clics.

## 43. Bolsas: monedas que sigues en la mochila
- [ ] Con monedas marcadas en "Mostrar en la mochila" (ventana de Monedas): en la ventana de bolsas sale una fila encima del pie con el icono y la cantidad de cada una, en el mismo orden que en las bolsas de Blizzard. Sin ninguna marcada, la fila no está y la ventana no deja hueco.
- [ ] Cantidades de cinco cifras o más salen abreviadas, como en Blizzard; las de menos, con su separador de miles.
- [ ] Ratón encima de una: el tooltip de Blizzard de esa moneda. Mayús + clic la enlaza en el chat.
- [ ] Marcar o desmarcar una en la ventana de Monedas, con las bolsas abiertas: la fila se pone al día al momento y la ventana crece o encoge por abajo, sin mover los objetos. Lo mismo al ganar o gastar una moneda, también en combate.
- [ ] Si no caben en una fila, siguen en otra.
- [ ] Con las bolsas de otro personaje (botón de personajes) y en la ventana del banco no salen monedas.

## 44. Bolsas con la casa de subastas abierta
- [ ] Con la subasta y las bolsas abiertas, buscar varias veces (muchos resultados): las bolsas no dan tirones ni parpadean, y ningún objeto cambia de sitio.
- [ ] Poner a la venta parte de un montón, o partirlo con Mayús + clic: los montones de ese objeto siguen en su sitio; solo se mueve lo que de verdad entra o sale de las bolsas.
- [ ] Ver las bolsas guardadas de otro personaje justo al entrar: los objetos cuya calidad el juego aún no tenía cogen su borde de color en cuanto la carga, sin abrir y cerrar.
- [ ] Con la subasta abierta, pasar el ratón por los objetos de las bolsas un rato: los bordes de color, el dorado y las marcas de misión no se van y nada cambia de sitio.
- [ ] Justo después, `/ars diag`: la línea "Bolsas, últimas lecturas completas" dice "Subasta abierta ahora: sí" y, en cada lectura, qué aviso la pidió y cuántos objetos llegaron sin calidad y se completaron con lo último sabido. Pasar esas líneas para confirmar la causa.

## 45. Bolsas: el llavero
- [ ] Con llaves en el llavero: en la ventana de bolsas sale el apartado "Llaves" (entre Misión y Otros) con ellas. Los huecos vacíos del llavero no cuentan en "Libres" ni en el pie.
- [ ] Ratón encima de una llave: su tooltip. Cogerla y soltarla en otro hueco del llavero, o arrastrar una llave de las bolsas al llavero, funciona como en las bolsas de Blizzard; también abrir una puerta con ella.
- [ ] El botón del llavero de la barra (si lo tienes) abre esta ventana.
- [ ] Pestaña Bolsas, desmarcar "Ver el llavero en las bolsas": el apartado Llaves se va al momento (salvo llaves sueltas en las bolsas); marcarla lo devuelve. Con la casilla quitada, tus otros personajes ya no ven tus llaves del llavero ni las cuentan en los tooltips.
- [ ] Alt + clic derecho en un objeto: el menú de apartados tiene "Llaves".

## 46. Bolsas: buscar apaga la casilla entera
- [ ] Escribir en el buscador: en los objetos que no coinciden se apaga la casilla entera (icono, número, fondo, borde de color y marca de misión), no solo el icono. Al borrar la búsqueda vuelven del todo, sin el borde de calidad de Blizzard encima del nuestro.
- [ ] Lo mismo con el ratón encima de una bolsa equipada del pie (solo se encienden los objetos de esa bolsa) y con las bolsas guardadas de otro personaje.

## 47. Tanque: a quién se nombra cuando el mob pega
- [ ] Pestaña Aggro, recuadro "A quién pega el mob": debajo de "En grupo, en combate, si pega a:" hay una fila con "Tanque", "Otros" y "Mí", y de serie solo "Otros" marcada. La ventana de opciones es algo más alta y la placa de ejemplo no se monta sobre los recuadros.
- [ ] En grupo con tanque, con solo "Otros": como hasta ahora, "» Nombre" solo cuando el mob va a por alguien que no es el tanque ni tú.
- [ ] Marcar "Tanque": sale también "» Nombre del tanque" en los mobs que van a por él. Marcar "Mí": sale tu nombre, en el color de tu clase, en los que van a por ti (también si llevas el rol de tanque: ahí cuenta "Mí", no "Tanque").
- [ ] Desmarcar las tres: no sale ningún nombre, y la placa de ejemplo tampoco lo enseña.
- [ ] En un grupo sin nadie con rol de tanque, todos los demás cuentan como "Otros".
- [ ] Cambiar de perfil: cada perfil guarda sus tres casillas.

## 48. Bolsas: los objetos nuevos brillan
- [ ] Despojar o comprar algo con las bolsas abiertas: el objeto sale en su apartado de siempre (Equipo, Materiales...) con un brillo del color de su calidad (verde, azul, morado...; blanco en los comunes) que destella una vez y luego parpadea, más fuerte que en las bolsas de Blizzard: en lo más bajo del parpadeo se sigue viendo bien. Los demás objetos no brillan.
- [ ] Pasar el ratón por encima: el brillo se apaga entero al momento (sin quedar un resto fijo) y no vuelve. El objeto no se mueve.
- [ ] Conseguir algo con las bolsas cerradas y abrirlas: brilla. Cerrarlas (B, la X o Esc) y volver a abrirlas: ya no brilla nada.
- [ ] En combate: lo que se despoja con las bolsas abiertas brilla en el hueco donde cae, sin que se mueva nada; al salir de combate se coloca en su apartado y sigue brillando hasta pasar el ratón o cerrar.
- [ ] Con las bolsas guardadas de otro personaje no brilla nada; al volver a las tuyas, lo tuyo nuevo sigue brillando.
- [ ] Con "Usar estas bolsas en vez de las de Blizzard" desmarcada (pestaña Bolsas), abrir nuestra ventana con `/ars bags`: lo nuevo brilla igual y al cerrarla se olvida.

## 49. Tanque: valores de serie de las placas
- [ ] Perfil nuevo (pestaña Perfiles, crear uno) y pestaña Aggro: % de vida en todas las placas, en el centro y sin fondo; tu % en cada enemigo, justo encima del nivel con fondo y desplazamiento vertical 3; a quién pega el mob en grupo, solo "Otros" marcado, debajo de la barra, con fondo y desplazamiento vertical -4. Todos con tamaño 10.
- [ ] En tu perfil de siempre no cambia nada de lo que ya tenías.
- [ ] "Restablecer posiciones y tamaños" deja las posiciones de arriba (tu % 3 px sobre el nivel y el nombre 4 px debajo de la barra) sin cambiar qué textos se ven.
- [ ] Placa de ejemplo: la nota y el botón de restablecer van a la izquierda y la barra a la derecha. Con los valores de serie se ve todo entero; moviendo un texto mucho (desplazamiento grande), lo que se sale del recuadro se corta y nunca pisa la nota ni el botón.

## 50. Perfiles guardados por clase
- [ ] Pestaña Perfiles: a la derecha, "Perfiles guardados" con el desplegable "Clase" en tu clase. Sale el perfil de clase, y de cada personaje de esa clase su perfil propio y los de cada especialización que tenga guardados; el que usas ahora dice "(en uso)" y no tiene botón.
- [ ] Elegir otra clase en el desplegable: salen los suyos (solo están las clases con algún perfil guardado y la tuya).
- [ ] "Copiar" en una fila pide confirmar y pone una copia de ese perfil en el que usas; la lista sigue diciendo cuál está en uso.
- [ ] Cambiar de especialización o marcar y desmarcar las casillas de arriba: "(en uso)" pasa al perfil que se usa ahora.

## 51. Bolsas: bolsas de profesión, Limpiar y apartados compactos
- [ ] Con una bolsa de hierbas (u otra de profesión) equipada: el pie ("x/y libres") y el número grande de Libres cuentan solo las bolsas normales, como el contador de Blizzard. Con las normales llenas dice 0, aunque la de hierbas tenga sitio.
- [ ] El título de Libres sigue con cada bolsa de profesión y sus huecos: "38 · Hierbas 3/12". En Libres sale una casilla más con el icono de la bolsa de hierbas medio transparente y sus libres encima; soltar ahí una hierba la mete en esa bolsa. Con la bolsa de hierbas llena no hay casilla suya, pero el título sigue diciendo "Hierbas 0/12".
- [ ] Botón "Limpiar" en la cabecera de la ventana de bolsas (no en la del banco): con el ratón encima explica lo que hace; al pulsarlo suena como el de Blizzard, junta los montones y mete las hierbas en su bolsa, dejando sitio en las normales.
- [ ] En combate, "Limpiar" no hace nada y avisa en el chat de que no se puede en combate.
- [ ] Con las bolsas guardadas de otro personaje no sale "Limpiar" (y vuelve al volver a las tuyas).
- [ ] De serie, "Compactar los apartados" (pestaña Bolsas) está marcada: los apartados pequeños van uno al lado de otro en la misma fila mientras quepan, cada uno con su nombre y su recuento encima sin pisarse; uno con más objetos que una fila va solo en la suya.
- [ ] Desmarcarla: cada apartado vuelve a su fila, con el recuento a la derecha de la ventana.

## 52. Curación: estilo de serie en todas las situaciones
- [ ] Perfil nuevo (pestaña Perfiles, crear uno) y pestaña Estilos: "Healsilus" en solitario, en grupo y en las tres bandas (hasta 10, hasta 20 y de 21 a 40). "Compacto banda" sigue en la lista de estilos.
- [ ] En tus perfiles de siempre las reglas no cambian.

## 53. Perfiles: la segunda especialización estrena el suyo
- [ ] Con "Perfil distinto por especialización" marcada y solo la especialización 1 con perfil, cambiar a la 2: la cabecera de la ventana dice "especialización 2" (no "perfil de clase") y todo se ve como en la 1.
- [ ] Cambiar algo en la 2 (un clic, un color): al volver a la 1 sigue como estaba, y en Perfiles guardados el perfil de clase del druida tampoco ha cambiado.
- [ ] Entrar en el juego directamente en la 2: ya usa su propio perfil. Con la casilla desmarcada, la 2 vuelve a usar el de la clase sin crear nada.

## 54. Perfiles: el nombre de cada especialización y editar otro perfil
- [ ] Pestaña Perfiles: "Especialización activa: 1 · Restauración" (la rama con más puntos). En la cabecera y en Perfiles guardados, tus especializaciones llevan también su rama ("especialización 2 · Feral"), la que no usas incluida. Mover puntos de una rama a otra cambia el nombre sin `/reload`.
- [ ] Con "Perfil distinto por especialización" y la 2 aún sin perfil, en Perfiles guardados sale "especialización 2 · Feral (aún sin perfil)" con el botón "Editar": al pulsarlo se crea, copia del de la 1, y pasa a "(editando)".
- [ ] Siendo sanador, "Editar" en el perfil de la especialización feral: la cabecera dice "Editando: … · especialización 2 · Feral" con el botón "Volver al que usas". Las pestañas (Clics, Marcos, Auras, Buffs, Dispel, Estilos, Aggro) enseñan lo de ese perfil.
- [ ] Cambiar ahí un clic, una opción de los marcos o una posición de las placas: tus marcos y placas de ahora no cambian. Al pasar a la especialización feral, se aplica lo cambiado y la cabecera deja de decir "Editando".
- [ ] Mientras editas otro perfil, "Copiar", "Restablecer" e "Importar" nombran ese perfil en la confirmación y no tocan el que usas; "Exportar" saca el editado.
- [ ] En las pestañas Marcos y Estilos se ve el estilo que ese perfil usa en la situación de ahora; cambiar ese estilo sí se nota al momento si lo usas tú también (los estilos son de la cuenta).
- [ ] "Volver al que usas" (o "Editar" en la fila "(en uso)") devuelve las pestañas a tu perfil. Desmarcar "Perfil distinto por especialización" también.
- [ ] Los perfiles de otra clase (desplegable de clases) solo se pueden copiar, no editar.

## 55. Menos trabajo en bolsas, placas y marcos de curación (sin cambios a la vista)
- [ ] Bolsas: con la ventana cerrada, gastar una poción (enfriamiento), coger y soltar un objeto y ganar oro; al abrirla, el enfriamiento sale en **todos** los montones de esa poción, el candado ya no está y el oro del pie es el de ahora. Abre sin tirones.
- [ ] Bolsas abiertas: vender o apilar algo no hace parpadear ni mover los demás objetos; si a la vez se gasta una poción, su enfriamiento sale en todos sus montones.
- [ ] Banco guardado abierto lejos del banquero: coger cosas en las bolsas no lo rehace (no parpadea) y sigue enseñando lo guardado.
- [ ] Buscador: escribir letra a letra va fluido y encuentra lo mismo que antes (también con mayúsculas y espacios delante o detrás).
- [ ] Tooltip de un objeto de las bolsas con el ratón quieto encima: las líneas de cada personaje salen igual; al mover el objeto o guardar otro personaje, los números cambian.
- [ ] Placas en combate: tu %, el % de vida y "» Nombre" se ven igual que antes; la vida baja al momento con cada golpe; al cambiar el mob de objetivo, el nombre cambia en menos de medio segundo.
- [ ] En una banda o un campo de batalla, las placas de jugadores enemigos no nombran a nadie (como antes) y la placa de un mob reciclada para otro sigue mostrando lo de su mob.
- [ ] Marcos de curación: la vida baja y sube al momento; el color de clase sale bien también en quien acaba de entrar al grupo; al morir alguien su barra se pone gris y al revivir vuelve a su color.
- [ ] Con colorMode "según la vida" (pestaña Estilos), el color sigue a la vida en cada golpe.
- [ ] Barra de maná "solo sanadores": la de los sanadores sube y baja con el maná; si alguien pasa a sanador (rol), su barra aparece y se mueve.
- [ ] Tras un combate, las marcas de buffs que faltan y el clic de dispel/buff vuelven en menos de un segundo; en un campo de batalla, igual que antes.
- [ ] Cambios de grupo en banda (alguien entra o sale): cada barra enseña a la persona correcta, con su color y sus buffs.

## 56. Opacidad a vida llena con la vida predicha
- [ ] Estilo con opacidad a vida llena por debajo de 1 (pestaña Estilos): en combate, en mazmorra o banda, la barra de quien recibe un golpe vuelve a opaca al momento, a la vez que baja la vida; nadie con vida perdida (número "-1175") se queda atenuado.
- [ ] Al curar a alguien hasta arriba, su barra se atenúa a la vez que el número desaparece; no queda un "-0" opaco.
- [ ] Placas del tanque: el % de vida baja a la vez que la barra de la placa.

## 57. Tapa del buff que falta sin errores de máscaras
- [ ] Tras varios cambios de grupo, de estilo o de tamaño de los iconos de buffs, `/ars diag` no tiene errores "Containers:InitializeCover: … maximum number of mask textures (3)".
- [ ] En un campo de batalla (marca nativa), el aviso de la Marca sigue saliendo en quien no la lleva y no se ve en quien la lleva, también después de cambiar de estilo o de tamaño de los iconos.

## 58. Línea "Amenaza ahora" en /ars diag
- [ ] En combate en una mazmorra, con placas de enemigo a la vista y un enemigo de objetivo, `/ars diag` tiene la línea "Amenaza ahora (tu % · tu estado · el mob pelea)" con una entrada por placa (como mucho 5) y otra para "target".
- [ ] Comparar con el tooltip del mob: si el tooltip da tu amenaza y la línea dice "nada" en tu %, el cliente no se la da al addon con esa unidad.
- [ ] En banda, con tu % "Justo encima del nivel": tu % sale en las placas de los mobs que te tienen en su lista (encima del nivel o, si ese recuadro no tiene sitio, justo encima del borde derecho de la barra).

## 59. Tu % en mobs que pegan a otro del grupo (mazmorra y banda)
- [ ] En mazmorra, de sanador: los mobs que pegan a otro del grupo (con "» Nombre" debajo) llevan "0%" aunque no les hayas hecho nada; al curar o pegarles, pasa a tu % de verdad.
- [ ] Un mob que va a por ti lleva "100%" aunque aún no te tenga en su lista.
- [ ] Con el nombre apagado (pestaña Aggro), sigue saliendo el "0%" en esos mobs.
- [ ] Un mob que no pelea con nadie del grupo no lleva nada.

## 60. Buffs de otro jugador que no faltan aunque se acaben
- [ ] Con "Avisar si al tuyo le quedan menos de estos minutos" en 1 o 2 (pestaña Buffs): a quien lleva Espinas o la Marca que le puso otro druida no le sale el aviso aunque le quede menos de ese tiempo; solo cuando se le acaba del todo.
- [ ] Caso de la mazmorra: si el juego te dice que ya tiene un hechizo más poderoso al ponerle Espinas, su barra no tiene el aviso de Espinas.
- [ ] Lo que pusiste tú sigue avisando cuando le quedan menos de esos minutos, y el clic lo vuelve a poner.
- [ ] El Don de lo Salvaje de otro druida cuenta como la Marca: sin aviso en quien lo lleva.

## 61. Bolsas: lo nuevo brilla hasta pasar el ratón, y vender al mercader
- [ ] Despojar algo: brilla en las bolsas. Cerrar y abrir las bolsas (B, X o Esc): sigue brillando. Pasar el ratón por encima: se apaga y no vuelve al cerrar y abrir.
- [ ] Con algo brillando sin mirar, `/reload`: al abrir las bolsas sigue brillando. Moverlo a otro hueco o venderlo: ese hueco deja de brillar.
- [ ] Los grises llevan la moneda dorada arriba a la izquierda en la ventana de bolsas (no en la del banco).
- [ ] Botón de la moneda, a la derecha del buscador (tooltip "Modo vender"): al pulsarlo se enciende; un clic (izquierdo o derecho) en un objeto le pone o le quita la moneda, a él y a todos los iguales; con un gris, se la quita para quedárselo. Ningún clic usa ni coge el objeto. Al cerrar las bolsas, el modo se apaga.
- [ ] La piedra de hogar (u otro objeto sin precio) no se marca: el chat dice que los mercaderes no lo compran.
- [ ] Abrir un mercader: se vende solo todo lo que lleva la moneda (por tandas, en uno o dos segundos) y el chat dice "Vendidos N objetos marcados por X". Lo marcado sigue marcado para la próxima vez (también lo que llegue después, del mismo objeto).
- [ ] Cerrar el mercader a mitad: la venta se para y el chat dice lo vendido. Con las bolsas apagadas (`/ars off bags`) no se vende nada.
- [ ] En la pantalla de recompra del mercader se pueden recuperar los objetos vendidos.

## 62. Recursos: tus otras barras debajo del marco de jugador (Arsilus_Power)
- [ ] **Lo primero, que el maná se mueve en forma de gato.** De druida, gasta maná en forma normal (unas curas), pasa a
  gato y escribe `/ars diag` dos veces con unos segundos entre medias: la línea "Barras de recurso del jugador" dice
  "Maná se ve, N / M" y N sube entre una y otra (regeneración). Si N no cambia o sale 0, el cliente no da el maná del
  druida en forma con `UnitPower("player", 0)`: parar aquí y avisar.
- [ ] Forma normal: no sale ninguna barra nueva (el maná ya está en el marco de Blizzard).
- [ ] Gato: una barra azul fina debajo del marco de jugador y debajo de los puntos de combo, sin taparlos, con
  "35% 1884" (tu % y tu maná) que cambia con la regeneración. Oso: la misma barra de maná.
- [ ] En combate, en gato u oso: la barra y el texto siguen cambiando; `/ars diag` sin errores "PowerBars:".
- [ ] Pestaña Recursos (grupo Recursos de `/ars`): marcar Ira en "Siempre" la pone debajo del maná en gato y sola en
  forma normal; Energía en "Siempre" sale también en gato (con la de Blizzard). Desmarcar Maná la quita.
- [ ] El alto de las barras (de 4 a 20) cambia al momento; sin "Texto con el % y el valor" no sale texto.
- [ ] Mover el marco de jugador con el modo de edición: las barras se mueven con él.
- [ ] `/ars off power` las esconde al momento (también en combate) y `/ars on power` las devuelve; el interruptor de la
  pestaña Módulos y el menú del minimapa hacen lo mismo.
- [ ] Con otro personaje sin maná (guerrero o pícaro), el maná en "Siempre" no saca ninguna barra.
- [ ] Con un perfil por especialización, cada especialización guarda sus barras.
- [ ] Barras suaves (de serie, encendido): en gato, con el maná subiendo, la barra se desliza en cada tic en vez de
  saltar; al desmarcar "Barras suaves" vuelve a saltar. Al salir de forma normal a gato, la barra sale ya en su valor
  (no se desliza desde otro).
- [ ] Posición: los deslizadores "Horizontal (X)" y "Vertical (Y)" mueven las barras al momento (también en combate)
  desde su sitio debajo de los puntos de combo; con 0 y 0 vuelven a él. `/reload` las deja donde estaban.

## 63. Nombres rusos (cirílico) en las barras y en las placas
- [ ] Vista previa de un grupo de 5 (`/ars preview` o la pestaña Marcos): el cuarto se llama "Всеслав" y se lee entero, con la fuente de serie del estilo ("Friz Quadrata").
- [ ] Pestaña Aspecto: en la vista de ejemplo, "Всеслав" también se lee; al cambiar la fuente a Arial Narrow, Morpheus y Skurri, se sigue leyendo con cada una, y los nombres con tildes o "ñ" (de la gente del grupo) también.
- [ ] Con un compañero de nombre ruso en el grupo o la banda: su nombre sale entero en su barra (sin cuadros ni huecos), y en mazmorra y banda (nombres secretos) también.
- [ ] Placas del tanque: el "» Nombre" de un compañero ruso al que pega un mob se lee entero.
- [ ] La letra de los nombres de siempre se ve igual que antes (la gemela _CYR es el mismo tipo de letra).
- [ ] Pestaña Estilos: copiar un estilo de nombre largo con "ñ" o letras rusas da un nombre bien escrito (sin letras rotas al final).

## 64. Estilo general: plano y vanilla (pestaña General → Apariencia)
- [ ] Sin tocar nada, todo se ve como antes (estilo "Plano"): ventana de opciones, bolsas, banco, texto de importar y barra de "Mover marcos".
- [ ] General → Apariencia → "Vanilla": al momento, sin `/reload`, la ventana de opciones pasa al marco de diálogo de la vanilla (borde de piedra, fondo negro y la cabecera dorada con "Arsilus" arriba en el centro), con botones rojos, casillas de Blizzard con su visto amarillo, deslizadores de las opciones de la vanilla, desplegables con el marco de la creación de personaje (texto blanco a la derecha y la flecha del chat) y textos dorados y blancos. La colocación es la de siempre.
- [ ] La cabecera dorada no tapa la línea del perfil activo (arriba, a la derecha de la barra lateral) y la barra lateral queda dentro del borde de piedra, sin pisar la tarjeta. Si la cabecera no sale (solo el título dorado encima del borde), anotarlo: Forever no tendría `UI-DialogBox-Header`.
- [ ] Con las bolsas y el banco abiertos, cambiar de estilo: las dos ventanas cambian al momento (marco de diálogo con el título dorado en su sitio, botones rojos, el botón de cerrar rojo de Forever, buscador con el borde de las cajas de texto, casillas de objeto con el hueco oscuro y el marco de los botones de acción, y el marco del color de la calidad solo en lo que no es común o es de misión). Los objetos se pueden coger, mover y usar igual; los de las esquinas no pisan feo el borde de piedra.
- [ ] Pie de las bolsas y del banco en vanilla: las bolsas equipadas y los huecos del banco con el mismo hueco y marco; con el ratón encima (o el hueco que se puede comprar) brillan.
- [ ] En el estilo vanilla, pasar el ratón por un botón lo ilumina y pulsarlo lo hunde (textura de pulsado); un botón elegido de un grupo (los de arriba de algunas pestañas) se ve hundido.
- [ ] Pestaña elegida de la barra lateral: texto blanco con el brillo de la línea elegida; las demás en dorado.
- [ ] `/ars theme` dice el estilo y los que hay; `/ars theme flat` y `/ars theme vanilla` cambian al momento.
- [ ] Tras `/reload` y con otro personaje, sigue el estilo elegido (es de la cuenta).
- [ ] `/ars diag` lleva la línea "Estilo general: … · piezas que pinta: …" y ningún error "Theme:…".
- [ ] Los marcos de curación y las placas no cambian con el estilo general; los estilos de barras ("Healsilus"...) siguen en Curación → Estilos.

## 65. Barra lateral de opciones que cabe, la mochila en el pie de las bolsas y su tooltip al lado
- [ ] Con todos los módulos (Curación, Tanque, Bolsas, Recursos y General con Apariencia), la última pestaña de la barra lateral de `/ars` se ve entera y no pisa la línea de la versión, con el estilo plano y con el vanilla.
- [ ] En el pie de la ventana de bolsas, la primera casilla es la mochila (su icono y "16"); con el ratón encima solo se quedan encendidos sus objetos y el tooltip dice "Mochila".
- [ ] Soltar un objeto en la mochila lo guarda en ella; arrastrarla no la coge y Mayús + clic no enlaza nada.
- [ ] El tooltip de cualquier casilla de bolsa (también las del banco) sale al lado de la ventana, por el lado con más sitio, y no tapa los objetos.

## 66. La cabecera dorada ya no tapa la línea del perfil
- [ ] Con el estilo vanilla, en `/ars` la línea "Perfil activo: … · estilo: …" sale entera debajo de la cabecera dorada "Arsilus", sin que el marco dorado le pise las letras.
- [ ] Editando otro perfil ("Editando: …" con su botón "Volver al que usas") o con cambios pendientes, esa segunda línea y su botón quedan encima de la raya de la cabecera, sin pisarla.
- [ ] El botón "Mover marcos" de arriba a la derecha queda a la altura de la línea del perfil. Con el estilo plano se ve igual de bien.

## 67. Grupos: filtrar Buscar grupo por clase (módulo nuevo `Arsilus_Groups`)
- [ ] Tras cerrar y abrir el juego, `Arsilus_Groups` sale en la lista de addons y en `/ars` hay un grupo "Grupos" con la pestaña "Buscar grupo"; `/ars diag` lleva "Buscar grupo: módulo encendido · filtro apagado · … · ventana aún sin cargar" y, tras abrir Buscar grupo, "ventana enganchada".
- [ ] Abrir Buscar grupo (lista de grupos y jugadores): debajo de la ventana sale una barra con la casilla "Sin", el botón de clase ("Mi clase (Druida)"), Ocultar | Marcar y el recuento. No tapa nada de la ventana de Blizzard ni su tooltip.
- [ ] Marcar "Sin" con Ocultar: los grupos con algún druida y los druidas sueltos desaparecen de la lista al momento, sin volver a buscar; el recuento dice "N ocultos". Desmarcar devuelve la lista entera.
- [ ] Con Marcar: esos grupos siguen en la lista, atenuados y con el icono de druida a la derecha de la fila; el recuento dice "N marcados". Al pasar a Ocultar o desmarcar, las filas vuelven a verse normales (sin icono ni atenuado), también al bajar por la lista.
- [ ] Cambiar la clase desde el botón (por ejemplo Sacerdote) filtra por esa clase al momento; la pestaña "Buscar grupo" de `/ars` muestra lo mismo que la barra y al revés.
- [ ] Tu propia entrada (si te apuntas en la lista) nunca se oculta ni se marca.
- [ ] Apuntarse a un grupo, invitar y el resto de botones de Buscar grupo funcionan con el filtro puesto y sin errores de "acción bloqueada" ni taint de Arsilus_Groups en `/ars diag` (el filtro reescribe la lista de Blizzard: es lo que hay que vigilar).
- [ ] Dentro de una mazmorra o banda, con Buscar grupo abierto: las entradas que no se pueden leer se quedan como están y el recuento dice "N sin leer".
- [ ] `/ars off groups` quita el filtro y la barra al momento; `/ars on groups` los devuelve. Tras `/reload` sigue lo elegido (va en el perfil).

## 68. Recursos: barras como las del marco de jugador
- [ ] En forma de gato u oso, la barra de maná de debajo del marco de jugador tiene la misma textura que las barras de Blizzard (el azul brillante del maná), con un borde negro fino y el fondo oscuro.
- [ ] Su texto va como en el marco de jugador: el % a la izquierda ("100%") y el total a la derecha ("5764"), con la misma letra que los números de las barras de vida y energía.
- [ ] Con la energía o la ira en "Siempre", su barra lleva la textura amarilla o roja de Blizzard y solo el valor, a la derecha.
- [ ] Desmarcar "Texto con el % y el valor" quita los dos textos. En combate (valores secretos) los textos siguen poniéndose al día y `/ars diag` no anota errores "PowerBars:…".

## 69. Recursos: la barra dentro del marco de jugador
- [ ] En forma de gato u oso, el marco de jugador crece por abajo y la barra de maná sale dentro, debajo de la energía o la ira, como una tercera barra de Blizzard: mismo marco dorado, misma forma y alineada con las de arriba.
- [ ] Al volver a forma normal, el marco de jugador queda exactamente como siempre (sin el hueco de abajo).
- [ ] Los puntos de combo bajan lo justo para no pisar el marco más alto, y vuelven a su sitio al salir de gato.
- [ ] En combate, el destello rojo del marco rodea también la parte de abajo.
- [ ] Con energía o ira en "Siempre", salen todas las que tocan: la primera dentro del marco y las demás debajo (ver el apartado 72).
- [ ] La pestaña Recursos ya no tiene alto ni posición; `/ars diag` dice "dentro del marco de jugador, con su marco de tercera barra".

## 70. Textos de las opciones que ya no se pisan (Buffs, Debuffs y recuadros)
- [ ] Curación → Buffs, con el cliente en español y con el estilo vanilla y el plano: "Colorear la barra de quien no tenga un buff (fuera de combate)" sale en dos líneas dentro de la columna de la izquierda, sin llegar a la nota de la derecha; las filas de debajo (el color y los minutos) bajan lo que haga falta.
- [ ] En la misma pestaña, la nota de la derecha ("Fuera de combate, la barra de quien no tenga…") se lee entera y la casilla "Fuera de combate, cualquier clic pone el buff que le falta a la barra" empieza debajo de su última línea; los dos clics ("Clic para el buff que falta" y "Clic para su versión de grupo") van debajo, cada uno con su botón al lado.
- [ ] El texto de los minutos ("Avisar si al tuyo le quedan menos de estos minutos (0 = no)") no pisa el número de la derecha: se parte en dos líneas y la barra del deslizador baja.
- [ ] "Buffs vigilados" y "Añadir hechizo" van en la misma línea, debajo de las dos columnas, y la lista empieza debajo; con muchos buffs vigilados la última fila sigue dentro de la ventana.
- [ ] Curación → Debuffs: "Fuera de combate, cualquier clic quita el debuff que puedas quitar" sale en dos líneas sin meterse debajo de "Colocar iconos en la barra…", y "Cada tipo: color, el hechizo que lo quita y su clic" queda debajo de "Máximo de debuffs".
- [ ] Recursos: "Barras suaves (se deslizan hasta el valor nuevo)" y Bolsas: "Cuántos tienen tus personajes en los tooltips de objeto" se parten dentro de su recuadro en vez de salirse por la derecha; el recuadro crece con ellas.
- [ ] Las demás pestañas (Marcos, Aspecto, Aggro, Perfiles, Módulos) se ven como antes: lo que cabía en una línea sigue en su sitio.

## 71. Curación: el clic selecciona al compañero aunque esté fuera de alcance
Con "Seleccionar al lanzar" marcado en Curación → Clics:
- [ ] Clic con un hechizo sobre la barra de alguien a más de 40 m (barra atenuada): sale "Fuera de alcance" y queda seleccionado (su marco de objetivo arriba).
- [ ] Lo mismo con alguien muy lejos (otra zona o lejos en un campo de batalla): queda seleccionado.
- [ ] Dentro de alcance, el clic sigue curando a quien se pulsa y lo selecciona, como antes.
- [ ] En combate, con alguien que entra o sale del grupo o de la banda (las barras se reordenan): el clic sobre una barra cura y selecciona a quien enseña esa barra, no a quien estaba antes en ella.
- [ ] Los clics "Poner el buff que falta" y "su versión de grupo" también seleccionan, y no dejan el cursor azul si "Evitar el cursor azul" está marcado.
- [ ] Fuera de combate, con alguien muerto, cualquier clic lanza Revivir sobre él y lo selecciona; nunca Renacer.
- [ ] Una macro propia (clic "Macro" con `[@mouseover]`) sigue haciendo exactamente lo que se escribió.
- [ ] Con "Seleccionar al lanzar" desmarcado, curar a alguien no cambia tu objetivo (puedes seguir con el enemigo).
- [ ] Bloques de objetivo y foco: el clic lanza sobre tu objetivo o tu foco.
- [ ] Si un clic deja de curar a quien se pulsa o sale un error de Lua con `_onattributechanged`, anotarlo: el fragmento seguro de cada barra no funcionaría en Forever.

## 72. Recursos: varias barras, una debajo de otra
- [ ] Con maná, energía e ira marcadas en "Siempre", en forma normal salen las tres: el maná dentro del marco de jugador (en el hueco de la tercera barra) y la energía y la ira debajo del marco, una debajo de otra, alineadas con la de dentro y sin pisarse.
- [ ] Las de debajo del marco llevan la textura de su recurso, la misma forma que la de dentro y un fondo oscuro donde la barra está vacía.
- [ ] En forma de gato, los puntos de combo salen debajo de la última barra, sin pisar ninguna; al quitar una barra (desmarcarla o pasar el maná a "Solo si no es mi recurso de ahora") suben lo que ocupaba.
- [ ] Al cambiar de forma (gato, oso, normal) las barras se recolocan solas: la primera que toca va siempre dentro del marco.

## 73. Resucitar a quien ya liberó el espíritu
- [ ] Con "Fuera de combate, cualquier clic sobre alguien muerto lo resucita" (pestaña Clics), un compañero muere y libera el espíritu: su barra sigue diciendo "Muerto" y, fuera de combate, un clic sobre ella lanza Revivir sobre él (cerca de su cadáver), aunque esté de fantasma en el cementerio.
- [ ] Le llega la petición de resurrección; al aceptarla vuelve con vida y la barra recupera sus clics normales.
- [ ] Ponerse ausente o no molestar no cambia nada en las barras ni en sus clics.

## 74. Curación: ver y elegir el rango de cada clic, también según el nivel del objetivo
En Curación → Clics:
- [ ] Cada casilla con un hechizo de varios rangos lleva a la derecha, en dorado, una marca que no se corta: "máx" (el más alto), "R3" (rango fijo) o "auto" (según el nivel del objetivo). Rapidez de la naturaleza y los hechizos de un solo rango no llevan marca.
- [ ] Con el ratón encima de una casilla sale su tooltip: el clic ("Sin modificador + Izquierdo"), el hechizo, cómo elige el rango ("Rango más alto: ahora Rango 9", "Lanza siempre: Rango 3" o "Rango según el nivel del objetivo") y todos los rangos aprendidos con su nivel ("Rango 4 · nivel 20"), con el que lanza en verde.
- [ ] Clic izquierdo → Hechizo → Toque de sanación: el submenú tiene "Rango máximo", "Según el nivel del objetivo" y cada rango con su nivel ("Rango 3 (nivel 14)"). Elegir uno cambia la marca.
- [ ] En el libro de hechizos, con "Ver todos los rangos" en su menú de ajustes, arrastrar un rango bajo a una casilla deja ese rango ("R3"); arrastrar el más alto deja "máx".
- [ ] Con un clic en "auto", fuera de combate, curar a alguien de nivel bajo lanza el rango que tendría alguien de su nivel (en el registro de combate o en la barra de lanzamiento sale el rango); a uno de nivel 60, el más alto.
- [ ] Alguien del grupo sube de nivel: su siguiente cura con ese clic usa el rango nuevo.
- [ ] En combate, si alguien entra o sale del grupo y las barras se reordenan, el clic "auto" sigue curando a quien enseña la barra (quizá con el rango de antes); al acabar el combate cada barra vuelve a su rango.
- [ ] Bloques de objetivo y foco: el clic "auto" usa el nivel de tu objetivo o tu foco de ahora.
- [ ] En Buffs y Debuffs, la lista de clics los nombra con su rango ("Shift + Izquierdo · Recrecimiento (R3)").
## 75. Bolsas: se ve cuándo está encendido el modo vender
- [ ] Estilo vanilla (General → Apariencia): al pulsar el botón de la moneda (a la derecha del buscador), se queda hundido y con brillo mientras dura el modo vender; al pulsarlo otra vez o cerrar la ventana vuelve a verse como los demás botones.
- [ ] Estilo plano: encendido, el botón sale en verde, como antes.
- [ ] En el modo vender, con el ratón encima de un objeto el cursor es la bolsa de monedas del mercader, no la mano, y sigue así aunque se quede quieto encima unos segundos (el tooltip se pone al día). Al salir del objeto vuelve la mano.
- [ ] Fuera del modo vender, el cursor sobre los objetos es el de siempre (la mano; con un mercader abierto, el de vender de Blizzard).
- [ ] Con un hechizo esperando objetivo (p. ej. un encantamiento sobre un objeto), el cursor sigue siendo el del hechizo.
- [ ] Cerrar la ventana (B o Esc) con el ratón encima de un objeto en el modo vender deja la mano.
## 76. Curación: fuera de alcance, el clic no lanza sobre ti
Con "Seleccionar al lanzar" marcado en Curación → Clics:
- [ ] Clic con un hechizo de curación sobre la barra de alguien a más de 40 m (barra atenuada): queda seleccionado, sale "Fuera de alcance" y no se lanza nada (ni sobre ti ni sobre nadie: sin gasto de maná ni enfriamiento).
- [ ] Lo mismo con los clics "Poner el buff que falta" y "su versión de grupo": la Marca o el Don no caen sobre ti.
- [ ] Dentro de alcance, el clic sigue curando a quien se pulsa y lo selecciona.
- [ ] Clic sobre tu propia barra: te cura a ti.
- [ ] Bloques de objetivo y foco: el clic lanza sobre tu objetivo o tu foco.
## 77. Buffs: el de otro rango o de otra versión cuenta como puesto
- [ ] En grupo con otro druida que pone Espinas o la Marca: quien la lleva de él no tiene el aviso de buff que falta ni la barra del color del aviso, aunque sea de otro rango que el tuyo. El clic sobre su barra hace lo normal, no lanza Espinas, y no sale "Ya está activo un hechizo más poderoso".
- [ ] A quien no lleva Espinas ni la Marca le sigue saliendo el aviso, y el clic se la pone.
- [ ] Lo que pusiste tú sigue avisando cuando le quedan menos de los minutos de la pestaña Buffs.
- [ ] `/ars diag`: la línea de APIs de curación dice que existe `C_UnitAuras.GetAuraDataByIndex` y "Última lectura de buffs por barra" cuenta las barras como leídas.
## 78. GearScore: el GS y el nivel de objeto medio
Antes, con el juego cerrado: instalar la carpeta nueva `Arsilus_GearScore` (hay que abrir el juego, no basta `/reload`) y
quitar `Gearscore_Forever` de `AddOns`, si sigue ahí.
- [ ] `/ars` → grupo GearScore → pestaña GearScore: seis casillas (tooltip de jugadores, de objetos, hoja de personaje,
  ventana de inspeccionar, nivel de objeto al lado e inspeccionar solo) marcadas y la nota de la derecha entera.
- [ ] Tu tooltip (pasa el ratón por tu personaje o tu marco): "GearScore N" con su color a la izquierda e "iLvl N" en dorado
  a la derecha. El iLvl es el mismo que da la hoja de personaje de Blizzard.
- [ ] Hoja de personaje (C): "GS N" y "iLvl N" a la izquierda de la casilla del arma, sin pisar ninguna casilla. Cambiar
  una pieza con la hoja abierta los pone al día al momento.
- [ ] Otro jugador fuera de combate: al pasar el ratón por él, la línea sale al momento o un instante después (cuando llega
  su inspección). Volver a pasar en menos de 5 minutos la enseña al momento, sin esperar.
- [ ] Inspeccionarlo (clic derecho → Inspeccionar): en su ventana, "GS …" en gris y enseguida su GS y su iLvl; los mismos
  números que en su tooltip.
- [ ] Un objeto que se equipa (en las bolsas, en un enlace del chat, en el de un mercader): "GearScore N" e "iLvl N". Una
  camisa, un tabardo o algo que no se equipa: sin línea.
- [ ] Comparar con lo que daba Gearscore_Forever para tu personaje y para alguien inspeccionado: el mismo número (la
  fórmula es la de GearScoreLite).
- [ ] En combate: tu tooltip sí sale; con otros solo si ya se recuerdan (no se inspecciona en combate).
- [ ] En una mazmorra o banda: si nadie sale con GS, `/ars diag` → "GearScore" lo dice en "identidad oculta" (el juego
  esconde el GUID). Pasarla aquí.
- [ ] Desmarcar cada casilla quita la línea de su sitio al momento; `/ars off gearscore` lo quita de todos y
  `/ars on gearscore` lo devuelve.
- [ ] `/ars diag` lleva la línea "GearScore: …" con tu GS, cuántos jugadores recuerda y cuántas inspecciones pidió, leyó y
  caducaron, y "hoja de personaje enganchada sí".

## 79. GearScore en el tooltip de las barras de curación
Basta `/reload` tras instalar `Arsilus_GearScore`.
- [ ] Fuera de combate y en grupo: pasar el ratón por la barra de curación de un compañero cercano saca "GearScore N" e
  "iLvl N" en su tooltip, al momento o un instante después (cuando llega su inspección), igual que al pasar por él en el
  mundo. Volver a pasar en menos de 5 minutos lo enseña al momento.
- [ ] Tu propia barra (si la tienes) saca tu GS al momento.
- [ ] Pasar primero por el compañero en el mundo y luego por su barra: en la barra sale ya, sin esperar.
- [ ] La línea "Te falta: …" de los buffs sigue saliendo debajo, como antes.
- [ ] Si en alguna barra no sale: `/ars diag` → línea "GearScore, de dónde sale el jugador de cada tooltip" (del tooltip,
  del marco, del ratón, solo su GUID, nada legible) y la línea "GearScore: …" (inspecciones pedidas, leídas, caducadas).
  Pasarlas aquí.

## 80. GearScore en el tooltip de comparación ("Equipado")
Basta `/reload` tras instalar `Arsilus_GearScore`.
- [ ] Pasar el ratón por una pieza de equipo de las bolsas: el tooltip de al lado, "Equipado: …", lleva su propia línea
  "GearScore N · iLvl N" (la de la pieza que llevas puesta), además de la del objeto de las bolsas.
- [ ] Con un anillo, un abalorio o un arma a una mano (dos piezas que comparar), salen los dos tooltips de comparación y
  cada uno lleva la línea de su pieza.
- [ ] Con un enlace del chat de una pieza de equipo y Mayús pulsada (o con la comparación siempre a la vista): los
  tooltips de comparación del enlace también la llevan.
- [ ] Con "objetos" apagado en la pestaña GearScore, no sale en ninguno. `/ars diag` sin errores "GearScore:ItemTooltip".

## 81. GearScore: menos espera al pasar el ratón por la gente
Basta `/reload` tras instalar `Arsilus_GearScore`.
- [ ] Pasar el ratón por un jugador que no se conoce: la línea sale al momento como "GearScore: cargando…" en gris y,
  sin mover el ratón, se cambia en su sitio por "GearScore N · iLvl N" en cuanto llega su inspección.
- [ ] Pasar el ratón seguido por varios jugadores (o por varias barras de curación): el último en el que te quedas se
  inspecciona solo como mucho 1,5 s después, sin tener que salir y volver a entrar.
- [ ] En grupo o banda, fuera de combate: al rato de entrar (unos 1,5 s por compañero a la vista), pasar el ratón por
  cualquier barra de curación o compañero saca el GS al momento, sin "cargando…".
- [ ] En combate no se inspecciona a nadie; al salir, sigue con los que falten. Con la ventana de inspeccionar de
  Blizzard abierta no se pide nada: la suya enseña bien a quien inspeccionas.
- [ ] Con "Inspeccionar a quien señalas con el ratón" apagado no se inspecciona a nadie (ni al grupo).
- [ ] Alguien que no contesta (lejos, desconectado): "cargando…" pasa a "GearScore: sin datos" a los 3 s.
- [ ] `/ars diag`, línea "GearScore: …": "pedidas N (N tras esperar turno, N del grupo)" sube al pasar el ratón y al
  estar en grupo. Sin errores "GearScore:InspectQueue".
