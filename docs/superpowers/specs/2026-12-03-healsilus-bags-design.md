# Healsilus Bags — diseño

Fecha: 2026-12-03. Aprobado por el usuario en la conversación (cada parte por separado).

## Qué es

Un módulo de bolsas para Healsilus, al estilo de Bagnon pero con el aspecto de Healsilus: una sola
ventana con todos los objetos de tus bolsas repartidos en apartados, el banco en otra igual, y las
bolsas y el banco de tus otros personajes. Es el primer módulo de Healsilus como "super addon".

Decisiones del usuario:

- **Addon aparte** (`Healsilus_Bags`), que usa el núcleo de Healsilus. Se activa o desactiva en la
  lista de AddOns del juego; si falla, no arrastra a las barras de curación.
- Primera versión con las cuatro cosas: **todas las bolsas juntas** (calidad, buscador, oro),
  **banco**, **por categorías** y **otros personajes** (también cuántos tienes en los tooltips).
- Aspecto **A: apartados apilados**. Todo a la vista, cada categoría con su título y su rejilla.
- Categorías **automáticas por tipo de objeto, y se pueden cambiar a mano** (Alt + clic derecho).
- Hecho **sobre los botones de objeto de Blizzard** (`ContainerFrameItemButtonTemplate`, lo que usa
  Bagnon en Forever), sin depender de Bagnon.

## Estructura

Carpeta nueva `Healsilus_Bags/` en la raíz del repo, junto a la de Healsilus:

```
Healsilus_Bags/
  Healsilus_Bags.toc     ## Dependencies: Healsilus · ## SavedVariables: HealsilusBagsDB
  Locales/enUS.lua, esES.lua
  Core/Init.lua          ns del módulo, acceso al núcleo (global Healsilus), base de datos
  Core/Inventory.lua     lee bolsas y banco → lista de objetos
  Core/Categories.lua    a qué apartado va cada objeto
  Core/CharacterStore.lua  lo que tiene cada personaje (guardado)
  Core/Search.lua        qué objetos coinciden con el buscador
  Frames/ItemButton.lua  botón de objeto (Blizzard) con nuestro estilo, y el de solo lectura
  Frames/BagWindow.lua   ventana: cabecera, apartados, pie (bolsas y banco)
  Frames/BlizzardBags.lua  sustituye las bolsas y el banco de Blizzard
  Frames/TooltipCounts.lua líneas de cuántos tienes en los tooltips
  UI/TabBags.lua         pestaña "Bolsas" en las opciones de Healsilus
  Core/Bootstrap.lua     arranque, comando y línea de /hs diag
```

Cada fichero de `Core/` es lógica sin marcos y se prueba fuera del juego. Los de `Frames/` y `UI/`
usan los marcos del cliente y se prueban con los stubs de `tests/lib`.

### Núcleo de Healsilus que se comparte

El módulo tiene su propia tabla `ns` (cada addon tiene la suya) y usa el núcleo a través del global
`Healsilus` (ya existe: `Core/Init.lua`, `Healsilus = ns`): `IsSecret`, `RecordError`, `Print`,
`Events`, `CombatQueue`, `Widgets` (tema y controles) y `Config`. Healsilus gana tres puntos de
enganche pequeños, para que un módulo no tenga que tocar su código:

- `Config:RegisterTab` también funciona con la ventana ya construida: la pestaña se crea al momento.
- `ns.Commands.Register(nombre, función, ayuda)`: `/hs <nombre>` llama a la función y la ayuda sale
  en `/hs` sin argumentos válidos. El módulo registra `/hs bags`.
- `ns.Diagnostics.AddLines(función)`: `/hs diag` imprime lo que devuelva la función (una lista de
  líneas), protegido con `pcall` y anotando el fallo.

### Repo, comprobaciones y release

- `tools/check.lua` revisa también `Healsilus_Bags` (su TOC, sintaxis, globales, abreviaturas y que
  cada clave de sus traducciones esté en los dos idiomas).
- `tests/run.lua` incluye las pruebas del módulo (`tests/bags/test_*.lua`). El cargador de pruebas
  admite ficheros de otra carpeta de addon.
- `release.yml` mete las dos carpetas en el zip. `Healsilus_Bags.toc` lleva la misma versión que
  `Healsilus.toc` (lo comprueba una prueba).

## Ventana de bolsas

Sustituye a las bolsas de Blizzard (opción, activada de serie): la tecla B, "abrir todas las
bolsas" y el clic en la mochila abren y cierran la nuestra. Se engancha a las funciones de Blizzard
con `hooksecurefunc` (sin reemplazarlas, para no contaminar nada) y cierra sus ventanas de bolsa.

- **Cabecera:** título ("Bolsas" o "Banco"), buscador por nombre, botón de personaje y cerrar. Se
  arrastra para moverla y recuerda dónde se dejó (una posición para las bolsas y otra para el banco).
- **Apartados**, en este orden: Equipo, Consumibles, Materiales, Misión, Otros, Basura. Cada uno con
  su título en el verde de Healsilus y el número de objetos a la derecha. Los vacíos no salen.
  Dentro de cada apartado, de más a menos calidad y luego por número de objeto: un orden estable que
  no cambia cuando el cliente termina de cargar los nombres.
- **Libres:** último apartado, con un solo hueco que dice cuántos quedan. Soltar un objeto ahí lo
  deja en el primer hueco libre de las bolsas.
- **Pie:** huecos libres / totales y el oro del personaje.
- **Objetos por fila** y **tamaño** de los objetos, de las opciones. El ancho de la ventana sale de
  los objetos por fila; el alto, de los apartados.
- **Buscador:** los objetos cuyo nombre no contiene el texto (sin distinguir mayúsculas) se apagan
  (transparencia 0,25). Los apartados no cambian de sitio mientras se busca. Esc borra la búsqueda.

### Categorías

Por el tipo de objeto (`C_Item.GetItemInfoInstant`: clase) y su calidad:

| Apartado    | Regla                                                          |
| ----------- | -------------------------------------------------------------- |
| Basura      | calidad pobre (gris), sea del tipo que sea                     |
| Equipo      | armas y armaduras                                              |
| Consumibles | consumibles                                                    |
| Materiales  | objetos comerciables, componentes y recetas                    |
| Misión      | objetos de misión                                              |
| Otros       | todo lo demás, y lo que el cliente aún no sabe clasificar      |

**Mover a mano:** Alt + clic derecho sobre un objeto abre un menú (`MenuUtil`) con los apartados y
"Automático". Se guarda por número de objeto en `HealsilusBagsDB.overrides` y vale para todos los
personajes y también en el banco. "Automático" quita el cambio.

### Botones de objeto

- Cada objeto de tus bolsas es un botón de `ContainerFrameItemButtonTemplate`, con lo de siempre:
  usar, arrastrar, vender, equipar, partir montones, enfriamiento, número del montón y tooltip.
- Cada botón cuelga de un marco por bolsa con el número de la bolsa como ID, y lleva el hueco como
  su propio ID (como Bagnon: así la plantilla sabe a qué hueco apunta).
- Nuestro estilo encima: borde de 1 px del color de la calidad (gris oscuro del tema si es común o
  pobre), fondo del tema en los huecos y sin el marco dorado de Blizzard.
- Los botones se crean todos fuera de combate al cargar (como las barras de curación), para el
  máximo de huecos de las bolsas que llevas. Si cambia una bolsa en combate, se rehace al salir.
- **En combate** los objetos se usan igual, pero la ventana no se reordena: un objeto nuevo ocupa
  el botón de su hueco donde esté y todo se reordena al salir de combate (`CombatQueue`). Así no se
  mueve nada protegido en combate.
- **Solo lectura** (otros personajes, o tu banco lejos del banquero): botones normales con icono,
  borde de calidad, número y tooltip del enlace guardado. No se pueden usar ni arrastrar.

## Banco

Al hablar con el banquero (`BANKFRAME_OPENED`) se abre a la izquierda de la de bolsas una ventana
igual con el banco (el hueco principal y sus bolsas), con sus apartados y su pie. Se cierra con
`BANKFRAME_CLOSED`. La ventana de banco de Blizzard se esconde sin cerrarla: si se cerrara, el juego
terminaría la visita al banco. Al cerrar la nuestra se cierra la visita (`C_Bank.CloseBankFrame`).

## Otros personajes

- Lo que tiene cada personaje se guarda en `HealsilusBagsDB.characters["Reino-Nombre"]`, compartido
  por la cuenta: clase, oro, y por bolsas y banco la lista de huecos ocupados (enlace y cantidad).
  Las bolsas se guardan cada vez que cambian (agrupado, una vez por fotograma como mucho) y el banco
  cada vez que se visita o cambia estando en él.
- El botón de personaje de la cabecera abre un menú con tus personajes (nombre con el color de su
  clase). Elegir otro muestra sus bolsas o su banco guardados, en solo lectura; el título dice de
  quién son. Tu banco también se puede ver así lejos del banquero (botón "Banco" en la cabecera).
- En el mismo menú, "Borrar personaje…" quita uno guardado (con confirmación). El personaje actual no
  se puede borrar.

## Tooltips

- En cualquier tooltip de objeto (bolsas, banco, tienda, enlaces del chat, botín) se añaden al final
  líneas con cuántos tienen tus personajes: "Arsilus: 12 (bolsas 10, banco 2)", con el nombre del
  color de su clase, y "Total: 14" si son dos o más.
- El personaje actual se cuenta con lo que lleva ahora mismo; los demás, con lo guardado. Si nadie
  tiene el objeto, no se añade nada.
- Se engancha con `TooltipDataProcessor.AddTooltipPostCall` para objetos. Si el objeto llega secreto
  o sin número de objeto, no se añade nada y no hay error.
- Opción para apagarlo.

## Opciones

Pestaña "Bolsas" en la ventana de opciones de Healsilus (la añade el módulo). Son de la cuenta, no
del perfil de curación, en `HealsilusBagsDB.settings`:

- Usar estas bolsas en vez de las de Blizzard (activado). Apagado: la B abre las de Blizzard y las
  nuestras solo con `/hs bags`.
- Objetos por fila (de 6 a 20; de serie 10).
- Tamaño de los objetos (de 28 a 44 px; de serie 36).
- Cuántos tienes en los tooltips (activado).

`/hs bags` abre y cierra la ventana de bolsas.

## Errores y diagnóstico

- Los fallos se anotan con `RecordError` del núcleo (salen en `/hs diag`), cada uno una vez.
- Línea de `/hs diag` del módulo: si las bolsas de Blizzard están reemplazadas, personajes guardados,
  objetos en "Otros" porque el cliente no los clasificó y huecos con botón de los que hay.
- Datos guardados con versión (`HealsilusBagsDB.version`) y normalizados al cargar: lo que falte se
  rellena con los valores de serie y lo que no se entienda se descarta.

## Pruebas

Fuera del juego (`tests/bags/`):

- Categorías: cada tipo a su apartado, la basura antes que el tipo, los cambios a mano y "Automático".
- Inventario: lectura de bolsas y banco con huecos vacíos, el orden dentro de cada apartado.
- Personajes: guardado de bolsas y banco, recuento por objeto, borrar un personaje.
- Buscador: coincidencias sin distinguir mayúsculas y nombres aún sin cargar.
- Tooltips: las líneas por personaje y el total, y nada con un objeto secreto.
- Ventana: que se reparte en apartados con los objetos por fila, el pie y que en combate no se
  reordena hasta salir.
- Núcleo: pestaña registrada con la ventana ya hecha, comando de módulo y líneas de diagnóstico.

En el juego: apartado nuevo en `docs/testing/in-game-checklist.md`.

## Instalación

Es una carpeta nueva en `AddOns`: la primera vez hay que cerrar y abrir el juego. Los cambios en
Healsilus (los tres puntos de enganche) se instalan en la copia combinada como siempre, solo los
ficheros tocados y con copia de seguridad antes.
