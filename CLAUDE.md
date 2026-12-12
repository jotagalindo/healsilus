# Arsilus — contexto para Claude

Este fichero lo carga cada conversación de Claude en este proyecto. **Mantenlo al día:** al terminar
cada tarea, añade en "Registro" qué se hizo, en qué rama o PR está y qué queda pendiente, y corrige
"Estado actual".

El usuario escribe en español: responde en español.

## Qué es

Addons para **World of Warcraft: Forever** (modo de época vanilla de Blizzard, nivel 60), hechos desde cero: el
núcleo **Arsilus** (ventana de opciones, perfiles con un apartado por módulo, minimapa, comandos `/ars`, `/arsilus`
y `/hs`, diagnóstico e interruptor de módulos por personaje) y los módulos `Arsilus_Healing` (marcos de curación con
click-casting, estilo HealBot; no es un fork), `Arsilus_Tank` (amenaza y vida en las placas), `Arsilus_Power`
("Recursos": tus otras barras de recurso, como el maná en forma de gato, debajo del marco de jugador), `Arsilus_Groups`
("Grupos": filtra o marca en Buscar grupo los grupos que ya llevan una clase), `Arsilus_GearScore` (GearScore y nivel
de objeto medio en los tooltips, la hoja de personaje y la ventana de inspeccionar) y `Arsilus_Bags` (bolsas, con sus
datos de la cuenta en `ArsilusBagsDB`). `Healsilus` es el addon de transición que solo carga
`HealsilusDB` para el traspaso. Hasta la v0.0.5 todo era un solo addon, Healsilus. Repo: GitHub
`jotagalindo/healsilus`, que se renombrará a `jotagalindo/arsilus` tras fusionar el rework (la documentación ya
usa el nombre nuevo: GitHub redirige el viejo). Versiones publicadas como beta (0.x, prerelease). Diseño del
reparto: `docs/superpowers/specs/2026-12-06-arsilus-core-rework-design.md`.

- Cliente: `C:\Program Files (x86)\World of Warcraft\_forever_\`, TOC `## Interface: 16001`.
- Referencia de la API: GitHub `Gethe/wow-ui-source`, rama `forever`
  (`Interface/AddOns/Blizzard_APIDocumentationGenerated/*.lua`). Se consulta con `gh api`.
- HealBot instalado (`AddOns\HealBot`, ficheros `HealBot_Forever*.lua`) sirve de referencia de técnicas que funcionan.
- Personaje de pruebas: druida sanador.

## Reglas de Forever (restricciones de Midnight)

- En combate muchos valores son **secretos**: no se puede hacer aritmética, comparar ni indexar con
  ellos, solo pasarlos a widgets nativos. Antes de usar un valor: `ns.IsSecret(valor)`.
- Para saber si las auras son secretas: `C_Secrets.ShouldAurasBeSecret()` (+ `InCombatLockdown()`).
  **Nunca** `C_Secrets.HasSecretRestrictions()`: en Forever siempre es cierto.
- Amenaza: `UnitDetailedThreatSituation` puede llegar secreta (`ShouldUnitThreatValuesBeSecret`) y no
  devuelve nada si no estás en la lista del mob.
- `ColorCurve:Evaluate` con un secreto falla en código de addon; para colores con un booleano secreto,
  `C_CurveUtil.EvaluateColorFromBoolean`.
- Nada seguro (atributos, marcos protegidos) se toca en combate: pasa por `ns.CombatQueue`.
- En mazmorras y bandas, comparar una unidad compuesta (`nameplate3target`, `boss1target`) con otra da
  siempre un secreto, y su nombre y su clase también. Para saber a quién va un mob: la amenaza de cada uno
  del grupo con él (`UnitThreatSituation(miembro, placa)`), que no es secreta.
- `PLAYER_REGEN_DISABLED` llega justo **antes** del bloqueo: en ese momento `InCombatLockdown()` aún es falso.
- Antes de usar una función global de Blizzard, comprobar que existe en la rama `forever` (muchas pasaron a
  `C_*`). Ejemplo: `GetCoinTextureString` no existe, es `C_CurrencyInfo.GetCoinTextureString`. El mundo falso
  de las pruebas solo debe tener lo que tiene Forever.
- Los errores de Lua no se ven de serie en el juego: lo importante se anota con `ns.RecordError` y
  sale en `/ars diag`.
- El bus `ns.Events` (`Arsilus/Core/Events.lua`) no protege a los receptores con `Fire`: si uno falla, los
  siguientes del mismo evento no se ejecutan. Los avisos que escuchan varios módulos (`LOGIN_STARTED`,
  `PROFILES_READY`, `READY`, `PROFILE_CHANGED`, `MODULE_TOGGLED`) van con `FireProtected`, que anota el fallo y
  sigue. Lo crítico se escucha en un marco propio o protegido con `ns.Protect`.
- Los receptores del bus van en el orden del TOC: un receptor no puede fiarse de un estado que cambia
  otro módulo en el mismo aviso. "¿En combate?" se lee siempre de `ns.CombatQueue:InCombat()`, que
  cambia antes de avisar `COMBAT_STARTED`/`COMBAT_ENDED`.
- De una unidad que no está a la vista (`UnitIsVisible` falso: lejos en un campo de batalla, otro mapa)
  no hay auras: el cliente no da ninguna aunque lleve el buff. Y en una banda el mismo token
  (`raid3`) es otra persona tras un `GROUP_ROSTER_UPDATE`: nada leído de un token vale tras ese aviso.
  `UnitGUID` puede llegar secreto en PvP (`UnitTokenPvPRestrictedForAddOns`): no sirve de identidad.
- Para saber si alguien lleva un buff se recorren sus auras (`C_UnitAuras.GetAuraDataByIndex(unidad, n, "HELPFUL")`)
  y se compara el nombre, como HealBot. `GetAuraDataBySpellName` no encontraba la Espinas de otro druida con otro ID
  (rango 6, 9910). En esES, un mismo buff puede cambiar de mayúscula entre versiones ("Marca de lo salvaje" /
  "Marca de lo Salvaje").

## Cómo se trabaja

- Comprobaciones (las mismas que el CI): `luajit tools/check.lua` (TOC de los ocho addons, sintaxis, globales,
  abreviaturas prohibidas, traducciones, listas de pruebas, versiones, fronteras entre módulos, `pcall`/`xpcall` solo
  en `Arsilus/Core/Init.lua` y en las funciones de su lista, y contextos de error de Bolsas con "Bags:") y
  `luajit tests/run.lua`. LuaJIT está instalado con scoop. check.lua lee los ficheros de `git ls-files` y falla si
  no lista ninguno: dentro de Docker, desde un worktree, no funciona (el `.git` apunta a una ruta de Windows).
- Pruebas en `tests/core`, `tests/healing`, `tests/tank`, `tests/bags`, `tests/power`, `tests/groups` y `tests/gearscore`
  (cada fichero nuevo se añade a la lista de
  `tests/run.lua`; `luajit tests/run.lua tests/tank` pasa solo una carpeta), ayudas en `tests/lib`. Las de punta a
  punta (`tests/core/test_handover_flow.lua`, `test_load_all.lua`) cargan los ocho addons con
  `tests/lib/game_world.lua`, que solo tiene globales y eventos que existen en Forever: uno nuevo se comprueba en la
  rama `forever` antes de añadirlo.
- Cada addon tiene sus `Locales/enUS.lua` y `Locales/esES.lua` con las mismas claves. Los seis módulos (curación,
  tanque, bolsas, recursos, grupos y GearScore) caen en los textos del núcleo si les falta una clave, y no pueden repetir una del núcleo (lo
  comprueba check.lua).
- Un módulo solo usa el núcleo (`ns.Core`, los servicios de `Arsilus.SHARED_NAMES` que le da `Arsilus.Share`),
  nunca otro módulo; check.lua lo comprueba en el código y en las pruebas. Los seis módulos pasan por `Share`
  (Bolsas con `{ section = false }`: sin apartado en los perfiles). "¿Está encendido mi módulo?" es siempre
  `ns.IsEnabled()`, y toda llamada protegida va con `ns.Protect(contexto, acción, ...)` (o `ns.ProtectOnce` para lo
  que se repite sin parar), que anota el fallo en `/ars diag`: nunca un `pcall` con `RecordError` a mano.
- Prohibido abreviar nombres (`buf`, `len`, `cnt`, `tmp`, `val`, `idx`): lo comprueba check.lua.
- Comentarios del código en español; mensajes de commit en inglés (`fix: …`, `feat: …`).
- Diseño en `docs/superpowers/specs/`, pruebas en el juego en `docs/testing/in-game-checklist.md`
  (un apartado numerado por cambio), notas de release en `docs/releases/vX.Y.Z.md`.
- PR contra `main`: título en español; cuerpo con una línea en inglés y secciones en español
  ("Qué pasaba", "Arreglo", "Pruebas"...). El auto-merge está desactivado: se espera al CI y se hace
  `gh pr merge --squash` **solo cuando el usuario lo pide**.
- Release: al llegar a `main` una versión nueva de `Arsilus/Arsilus.toc` (`## Version:`), el workflow
  `release.yml` crea la etiqueta y la release con `Arsilus-<versión>.zip` (las ocho carpetas, de
  `tools/package.sh`; `tools/package.ps1` hace lo mismo en Windows) y las notas de `docs/releases/v<versión>.md`.
  Subir la versión = las ocho TOC + `Arsilus/Core/Init.lua` + notas (check.lua no acepta versiones distintas).
- Iconos: SVG en `tools/icons/` y `python tools/icons/build.py` escribe los `.tga` en `<addon>/Media/`.
  `build.py` necesita cairo, que no está en Windows: ahí los `.tga` se hacen con PyMuPDF y Pillow.
- Las sesiones en worktrees (`.claude/worktrees/`) no pueden escribir en el checkout principal.

## Instalar en el juego

- **Cada arreglo se instala en el juego en cuanto está hecho**, sin esperar a que el usuario lo pida
  (lo pidió el 2026-12-02), y se le dice si basta `/reload` o hay que reiniciar el juego.
- En `AddOns` van ocho carpetas, **copias** (no enlaces al repo): `Healsilus` (la de transición, solo su TOC y
  `Handover.lua`), `Arsilus`, `Arsilus_Healing`, `Arsilus_Tank`, `Arsilus_Bags`, `Arsilus_Power`, `Arsilus_Groups` y
  `Arsilus_GearScore`. Los cambios del repo no llegan
  solos al juego.
- Para instalar: copia de seguridad de las carpetas instaladas y luego, por cada carpeta del arreglo,
  `robocopy <repo>\<carpeta> "<AddOns>\<carpeta>" /MIR` (o las ocho desde el zip de `tools/package.sh`).
- Con el juego abierto basta `/reload` si no hay ficheros nuevos en ningún TOC; si los hay, o si hay una carpeta
  de addon nueva, cerrar y abrir el juego.
- Datos guardados (`WTF\Account\*\SavedVariables\`): `Arsilus.lua` (`ArsilusDB`: núcleo y perfiles con un apartado
  por módulo), `Arsilus_Bags.lua` (`ArsilusBagsDB`, las bolsas) y `Healsilus.lua` (`HealsilusDB`, lo de antes; solo
  se lee para el traspaso y nunca se cambia).
- Paso de Healsilus a Arsilus (una vez, con el juego cerrado): copia de seguridad de `AddOns\Healsilus`,
  `AddOns\Healsilus_Bags` y de `Healsilus*.lua` de `SavedVariables`; instalar las ocho carpetas (`/MIR` deja
  `Healsilus` solo con lo de transición); borrar `AddOns\Healsilus_Bags`; copiar `Healsilus_Bags.lua` como
  `Arsilus_Bags.lua` cambiando dentro `HealsilusBagsDB` por `ArsilusBagsDB` (las bolsas nunca salieron en una
  release y el traspaso no las cubre). `Healsilus` se deja activado hasta que cada módulo se haya cargado una vez
  con él: un módulo que se carga por primera vez sin `HealsilusDB` empieza con sus valores de serie.
- Volver al enlace con el repo: apartar las copias y `powershell -File tools/link-addon.ps1` (crea las ocho
  junctions; se niega mientras alguna de las ocho sea una carpeta de verdad y avisa si queda
  `AddOns\Healsilus_Bags`).

## Estado actual (2026-12-12)

- Versión publicada: **0.3.0** (beta), PR de la release (rama `claude/release-0.3.0`), fusionada en `main` el 2026-12-11
  porque el usuario pidió la release; `release.yml` publica `Arsilus-0.3.0.zip` (ocho carpetas, con
  `Arsilus_GearScore`) con las notas de `docs/releases/v0.3.0.md`. Lleva las PR #32 a #36, fusionadas en `main` con
  squash el 2026-12-11 porque el usuario pidió juntarlas y hacer la release:
  - #32 el rango de cada clic a la vista y el rango según el nivel del objetivo (checklist 74);
  - #33 se ve cuándo está encendido el modo vender de las bolsas (75);
  - #34 fuera de alcance, el clic de curación ya no lanza sobre ti (76);
  - #35 los buffs de otro rango o de otro jugador cuentan como puestos (77);
  - #36 módulo nuevo `Arsilus_GearScore`: GearScore y nivel de objeto medio (78).
- Antes, la 0.2.2 (PR #31, el 2026-12-10), con la PR #23 (módulo nuevo `Arsilus_Groups`, "Grupos": filtra Buscar grupo
  por clase; checklist 67).
- Antes, la 0.2.1 (PR #30, el 2026-12-10), con las PR #22 y #24 a #29, fusionadas en `main` con squash el 2026-12-10
  (#25 a #29 porque el usuario pidió la release):
  - #22 la cabecera dorada del estilo vanilla ya no tapa la línea del perfil (checklist 66);
  - #24 barras de Recursos como las del marco de jugador (68);
  - #25 la barra de Recursos dentro del marco de jugador, como su tercera barra (69);
  - #26 textos de las opciones que ya no se pisan en Buffs y Debuffs (70);
  - #27 el clic de curación selecciona aunque el compañero esté fuera de alcance (71);
  - #28 el clic de resucitar funciona con quien ya liberó el espíritu (73);
  - #29 varias barras de Recursos, una debajo de otra, y las pruebas sin el JIT (72).
- Antes: 0.1.0 (PR #12, el rework de Healsilus a Arsilus; plan `docs/superpowers/plans/2026-12-06-arsilus-core-rework.md`),
  0.1.1 (PR #13, pasada de rendimiento y arreglos vistos en el juego) y 0.2.0 (PR #21, las PR #14 a #20, con el módulo
  `Arsilus_Power`).
- En el juego: la 0.3.0 de `main` (ocho carpetas copiadas de `main` con `robocopy /MIR`, sin `AddOns\Healsilus_Bags` ni
  `Gearscore_Forever`). Copias de lo instalado antes: `Interface\<carpeta>-backup-2026-12-11-release030` (y las de la
  0.2.2 y la 0.2.1, `-backup-2026-12-10-release022` y `-release021`). `ArsilusBagsDB` se hizo a mano el
  2026-12-07 desde `Healsilus_Bags.lua` (copias para volver a Healsilus: `Interface\Healsilus-backup-2026-12-07-arsilus`,
  `Interface\Healsilus_Bags-backup-2026-12-07-arsilus` y `Healsilus*.lua.backup-2026-12-07-arsilus` en `SavedVariables`).
- Abierta, sin fusionar: PR #38 (rama `claude/gearscore-healing-tooltip`), el GS en el tooltip de las barras de curación
  (checklist 79), en los de comparación, "Equipado" (80), y menos espera al pasar el ratón (81). Instalada en el juego
  (`AddOns\Arsilus_GearScore` de esa rama; copias anteriores `Interface\Arsilus_GearScore-backup-2026-12-12-healingtooltip`,
  `-comparetooltip` y `-inspectspeed`).
- El usuario tiene tu % de amenaza en "encima del nivel" con fondo (perfil activo, `plates.threat`).
- Pendiente de probar en el juego: los apartados 33 a 81 de la checklist; en el 69, sobre todo que el marco
  con tercera barra de Forever encaje con el suyo.
- Pendiente del plan: renombrar el repo a `jotagalindo/arsilus` (tarea 19), cuando el usuario lo pida.

## Registro

### 2026-12-01 — Amenaza solo en 1 de 3 placas (PR #5)

- Síntoma: 3 mobs pegando al usuario a la vez, el % de amenaza solo salía en una placa. `/hs diag`
  después: "placas de enemigo vigiladas: 0", todo a 0, sin errores.
- Primera hipótesis (equivocada, el usuario la corrigió): que no estaba en la lista de amenaza. Se
  añadió y luego se quitó un "0%" en grupo.
- Causa que encaja: una placa solo se pone al día con `UNIT_THREAT_LIST_UPDATE` de su mob o con el
  repaso de cada 0,3 s. La lista de un mob que te pega pero al que no golpeas casi no cambia, así que
  sin repaso solo el mob golpeado mantiene su %. En la copia instalada el repaso arrancaba con
  `COMBAT_STARTED` por el bus, detrás de otros módulos sin protección. Además, el primer aviso de
  amenaza puede llegar antes del bloqueo de combate y ocultaba el %. No está confirmado en el juego.
- El diag daba 0 porque solo contaba placas a la vista, y al morir los mobs se quitan.
- Arreglo: entrada en combate en el marco propio del módulo y protegida; "en combate" =
  `InCombatLockdown()` o `UnitAffectingCombat("player")`; `SafeUpdate` por placa; protección contra el
  REMOVED tardío de una placa reciclada; `Resync` al entrar al mundo y en combate; `/hs diag` cuenta por
  combate (también mobs muertos): legible, secreto, fuera de su lista y **sin repasar**.

### 2026-12-01 — Sin % en los mobs que se suman a una pelea ya empezada (PR #5)

- Síntoma, tras instalar lo anterior: los mobs de antes del combate ya sacan el %, pero los que se suman
  a mitad de pelea no (captura: placa con el 30 % de vida en el centro y nada encima del nivel).
- Causa (vista en el código de Blizzard, rama `forever`, `Blizzard_NamePlates`): el marco interior de
  cada placa (`plate.UnitFrame`, con la barra y el recuadro del nivel) sale de un conjunto compartido con
  cada `NAME_PLATE_UNIT_ADDED` y vuelve con el REMOVED (`NamePlateBaseMixin:AcquireUnitFrame`).
  Healsilus guardaba la barra al crear el indicador y el recuadro del nivel la primera vez; con placas
  recicladas, el % quedaba anclado al recuadro del nivel de otro marco (escondido o en otra placa).
- Arreglo: `NamePlateThreat.FollowUnitFrame` / `Reanchor`: al añadir la placa y en cada repaso o cambio
  de vida, si `plate.UnitFrame` cambió, se cogen su barra y su recuadro y se recoloca. Prueba nueva
  "follows the inner frame Blizzard hands a plate…". Lección: nada de lo que hay dentro de
  `plate.UnitFrame` se puede guardar por placa.

### 2026-12-01 — "A veces" sigue sin salir el % en mobs que se suman (PR #5)

- Síntoma, tras instalar el arreglo del marco interior: a veces los mobs que entran en una pelea ya
  empezada siguen sin su %. Sin `/hs diag` ni captura de esa pelea.
- Revisado sin encontrar la causa exacta: el código de Blizzard (`Blizzard_NamePlates`,
  `CompactUnitFrame`) y todo el camino del módulo. El recuadro del nivel de Forever tiene dos textos:
  `LevelFrame.LevelText` dice "55" a secas (es el que se busca) y `PlayerLevelDiffFrame` lo lleva con
  código de color. El único hueco del código: un mob nuevo solo se vigilaba si llegaba el aviso de su
  placa (`NAME_PLATE_UNIT_ADDED`); el repaso de placas solo se hacía al entrar en combate.
- Arreglo: `Resync` antes de cada repaso de 0,3 s en combate (devuelve cuántas placas corrigió); el reloj
  corre en combate aunque no haya placas vigiladas; fallos de `Resync` anotados una vez cada uno.
- `/hs diag`, línea nueva "Placas que aparecieron a mitad del último combate": cómo llegó tu % en
  ellas, placas recogidas sin aviso (`recovered`) y % sin sitio en pantalla (`GetBottom` nil). Con esa
  línea se sabe si el fallo es de vigilancia, de la API (fuera de su lista) o de colocación.
- Pruebas nuevas: "picks up in the middle of a fight the plate of a mob whose plate notice never
  arrived" (falla sin el repaso) y "counts apart in /hs diag the plates of mobs that join…".
- Si vuelve a fallar: pedir esas dos líneas del diag antes de tocar nada.

### 2026-12-02 — Mobs que pelean sin % (PR #7, sobre el PR #5)

- Síntoma (captura): en grupo, nueve "Cresa de baba" iguales; cuatro llevaban tu % (0 %, 0 %, 5 %, 0 %)
  y otras cuatro, nada. Sin `/hs diag`: el usuario pidió arreglarlo sin más pruebas ("haz lo que tengas
  que hacer, pero que funcione").
- Lo que encaja: con el repaso de 0,3 s y el `Resync`, una placa de enemigo en combate sin % solo puede
  ser que `UnitDetailedThreatSituation` no devuelve nada (no estás en la lista de ese mob: no le has
  pegado ni él a ti). Los 0 % de la captura son mobs que sí te tienen en su lista. Visto en el código
  de Blizzard (`forever`): `plate:GetUnit()` existe, así que el repaso no se salta placas.
- Arreglo: `NamePlateThreat.OffListPercent`. Sin dato del cliente: "100%" si el mob va a por ti
  (`UnitIsUnit(placa.."target", "player")`), "0%" si pelea (`UnitAffectingCombat(placa)`, que no es
  secreto según la documentación de la API) y nada si no pelea o llega secreto. `/hs diag` las sigue
  contando como "fuera de su lista".
- Prueba nueva: "shows 0% on a fighting mob that has you off its list and 100% on one that goes for you".
- En el juego se instaló el mismo cambio a mano sobre la copia combinada (copia de seguridad en
  `Interface\Healsilus-backup-2026-12-02`).

### 2026-12-03 — El druida gastaba Renacer con cualquier clic (PR #9)

- Queja del usuario: fuera de combate, cualquier clic sobre un muerto lanzaba **Renacer** (opción
  "cualquier clic sobre alguien muerto lo resucita", de v0.0.5). En Forever el druida tiene además
  **Revivir** (resurrección de fuera de combate); Renacer lo elige él en combate con su clic.
- Arreglo (rama `claude/no-rebirth-click`, contra `main`, PR #9): `DispelOverride.RESURRECT_SPELLS` es una
  lista de IDs por clase y el druida usa Revivir (437138, el de HealBot para Forever; 50769 de reserva).
  Renacer no está nunca. `/hs diag` solo avisa si no reconoce ninguno de los IDs. Checklist apartado 38.
- Instalado (5 ficheros; las dos líneas de traducción, a mano), basta `/reload`. Copia anterior:
  `Interface\Healsilus-backup-2026-12-03-revive`. Sin probar en el juego: si Revivir no sale, buscar su ID
  (`/hs diag`, línea de IDs que no existen).

### 2026-12-03 — En mazmorra no salía a quién pega el mob (PR #10)

- Síntoma: en mazmorra el % de amenaza salía bien en todas las placas, pero nunca el "» Nombre" de a quién
  pega el mob, y el usuario confirmó que los mobs pegaban a jugadores que no eran el tanque.
- Causa (documentación de Forever, `SecretPredicatesDocumentation`): en mapas restringidos (mazmorras y
  bandas), `UnitIsUnit("nameplateNtarget", "player")` es siempre secreto (`SecretWhenUnitComparisonRestricted`),
  y `UnitName`/`UnitClass` del objetivo de un mob también (`SecretWhenUnitIdentityRestricted`).
  `LooseTarget` veía el secreto y se callaba.
- Arreglo (rama `claude/target-in-dungeon`, PR #10 contra la rama del PR #7): `NamePlateThreat.AttackedMember`
  busca quién del grupo tiene al mob (`UnitThreatSituation(miembro, placa)` 2 o 3): primero tú y luego
  `party1..4` o `raid1..40`. Nombre y clase de esa unidad del grupo. Pruebas nuevas en mazmorra y en banda.
  Checklist apartado 39.
- Instalado (solo `Frames/NamePlateThreat.lua`, portado a mano a la versión de la pasada de rendimiento),
  basta `/reload`. Copia anterior: `Interface\Healsilus-backup-2026-12-03-dungeontarget`. Sin probar en el juego.

### 2026-12-03 — Módulo de bolsas Healsilus_Bags (PR #11)

- Petición: hacer de Healsilus un "super addon" con módulos, empezando por unas bolsas como Bagnon pero a
  nuestro estilo. Diseño aprobado: `docs/superpowers/specs/2026-12-03-healsilus-bags-design.md`. Plan:
  `docs/superpowers/plans/2026-12-03-healsilus-bags.md`.
- Es un addon aparte (`Healsilus_Bags/` dentro del repo, `## Dependencies: Healsilus`), que usa el núcleo por
  la global `Healsilus`. Incluye:
  - todas las bolsas en una ventana;
  - apartados apilados automáticos (Alt + clic derecho los cambia a mano, para todos los personajes);
  - buscador;
  - el banco al lado de las bolsas;
  - bolsas y banco guardados de otros personajes;
  - recuentos en los tooltips;
  - pestaña Bolsas en `/hs`, `/hs bags` y una línea en `/hs diag`.
- Ganchos nuevos en el núcleo para módulos: `Config:RegisterTab` (pestañas aunque la ventana ya exista),
  `Commands.Register` y `Diagnostics.AddLines`.
- Botones de objeto como Bagnon, sacado de `AddOns\BagBrother`:
  - `CreateFrame("ItemButton", …, "ContainerFrameItemButtonTemplate")`;
  - cuelgan de un marco por bolsa con `SetID(bolsa)`, y el ID del botón es el hueco;
  - sin `OnEvent`/`OnShow`;
  - campos `hasItem`/`readable`;
  - `SetItemButtonTexture`/`Count`/`Desaturated` y `CooldownFrame_Set`.

  Si el enfriamiento es secreto, va directo a `cooldown:SetCooldown`.
- Las ventanas de Blizzard siguen abiertas fuera de la vista:
  - `ContainerFrame*` van a un marco oculto;
  - `BankFrame` va a uno de escala 0,001, sin su `OnHide`.

  La nuestra copia su estado abierto con `hooksecurefunc`. En combate no se crea ni se recoloca nada: se
  repinta en su sitio y se reordena al salir.
- El zip de la release llevaba entonces `Healsilus/` y `Healsilus_Bags/`, y `tools/link-addon.ps1` y
  `tools/check.lua` trataban esos dos addons (con Arsilus son cinco: ver el registro del 2026-12-07). 465 pruebas OK.
- Instalado:
  - `Healsilus_Bags` copiado a `AddOns\Healsilus_Bags`;
  - los cambios del núcleo, aplicados con `patch` a la copia combinada (`UI/Config.lua`,
    `Core/Commands.lua`, `Core/Diagnostics.lua`).

  Sobre la copia combinada, las pruebas de la rama no dan ningún fallo nuevo: los 14 que salen ya
  estaban antes, porque son de otras ramas. Hay que **cerrar y abrir el juego**. Copia anterior:
  `Interface\Healsilus-backup-2026-12-03-bags`.
- Sin probar en el juego: checklist apartado 40. A vigilar las bolsas combinadas de Blizzard: Bagnon las manda
  a un marco diminuto y nosotros a uno oculto.

### 2026-12-03 — Bolsas que se mueven a gusto y menos trabajo por evento (PR #11)

- Petición: que la ventana de bolsas se pueda mover por toda la pantalla, sin quedarse bloqueada, y
  optimizar el código.
- Mover:
  - las dos ventanas se arrastran por cualquier parte que no sea un objeto, un botón o el buscador, con
    el cursor de mover encima;
  - también en combate: `ContainerFrameItemButtonTemplate` no es protegida (visto en
    `ContainerFrame.xml` de la rama `forever`);
  - cerrada a mitad de arrastre, se suelta donde esté;
  - la posición solo la guarda el módulo (`SetDontSavePosition`);
  - "Recolocar las ventanas" en la pestaña Bolsas.
- Rendimiento:
  - una sola lectura de bolsas por cambio, para guardar y pintar;
  - `ITEM_LOCK_CHANGED` repinta solo su hueco; `BAG_UPDATE_COOLDOWN` solo los enfriamientos;
    `PLAYER_MONEY` solo el pie y el oro guardado;
  - las ventanas cerradas solo se marcan (`dirty`) y se rehacen al abrirse o con `PLAYER_REGEN_DISABLED`
    (antes del bloqueo), para abrirse ya hechas en combate;
  - el índice de recuentos de los tooltips solo se rehace si cambian los huecos guardados;
  - sin búsqueda no se sacan nombres.
- 474 pruebas OK. Instalado (7 ficheros de `Healsilus_Bags`), basta `/reload`. Copia anterior:
  `Interface\Healsilus_Bags-backup-2026-12-03-move`. Checklist apartado 40 (primera línea nueva).

### 2026-12-05 — Error en BagWindow.lua:554 en cada actualización (PR #11)

- Síntoma (capturas del usuario): "error en Bags:Window:Show" y "Bags:Update: BagWindow.lua:554: attempt to call a
  nil value", repetido decenas de veces en `/hs diag`.
- Causa: el pie de la ventana usaba la global `GetCoinTextureString`, que en Forever no existe (está en
  `C_CurrencyInfo`). Cada repintado se cortaba en el pie. Las pruebas no lo vieron porque el mundo falso sí la
  tenía.
- Arreglo: `BagWindow.MoneyText` usa `C_CurrencyInfo.GetCoinTextureString`, si no la global, si no el número.
  El mundo falso ya no tiene la global. Revisadas contra la rama `forever` todas las demás globales y funciones
  `C_*` del módulo: existen. 475 pruebas OK.
- Instalado (solo `Frames/BagWindow.lua`), basta `/reload`. Copia anterior:
  `Interface\Healsilus_Bags-backup-2026-12-05-money`.

### 2026-12-05 — Ver y cambiar las bolsas equipadas (PR #11)

- Petición: ver las bolsas para cambiar una por otra de más casillas.
- `Frames/BagSlots.lua` (nuevo): en el pie de la ventana de bolsas, una casilla por bolsa equipada (sin la
  mochila), como Bagnon y la barra de bolsas de Blizzard: icono (o el de hueco vacío), número de casillas y
  tooltip (`SetInventoryItem` y una línea de ayuda).
  - Soltar una bolsa encima o hacer clic con ella en el cursor: `PutItemInBag(hueco de inventario)`; la vieja va
    a tus bolsas. Arrastrar: `PickupBagFromSlot`. Mayús + clic la enlaza.
  - El hueco de inventario sale de `C_Container.ContainerIDToInventoryID(bolsa)` (como
    `Blizzard_MainMenuBarBagButtons` en Forever).
  - Con el ratón encima, solo se encienden los objetos de esa bolsa (`Window:FocusBag`).
  - En combate no hace nada. Con las bolsas guardadas de otro personaje no se ven. El banco no tiene (en Forever
    son pestañas de banco: `C_Bank`, `BankItemButtonBagTemplate`).
- Un `ITEM_LOCK_CHANGED` sin hueco (es un hueco de inventario) solo repinta estas casillas.
- El pie pasa a 34 px y el ancho mínimo a 300.
- 481 pruebas OK. Instalado (6 ficheros, uno nuevo en el TOC): **hay que cerrar y abrir el juego**, `/reload` no
  basta. Copia anterior: `Interface\Healsilus_Bags-backup-2026-12-05-bagslots`. Checklist apartado 40 (línea
  nueva del pie).

### 2026-12-05 — Huecos de bolsa del banco: ver, cambiar y comprar (PR #11)

- Petición: lo mismo que las bolsas equipadas, para el banco (ver y comprar sus huecos).
- En Forever (`Blizzard_UIPanels_Game/Camelot/BankFrame.lua`) se llaman pestañas: la 1 es el banco de serie y cada
  una de las demás lleva una bolsa en `(Enum.BagIndex.Characterbanktab, pestaña)`; sus objetos están en la bolsa
  `CharacterBankTab_1 + pestaña - 1`. Cambiar la bolsa es `C_Container.PickupContainerItem` con ese sitio.
- `BagSlots` es ahora una fila con fuente (`BagSlots.EQUIPPED` o la del banco). `Frames/BankSlots.lua` (nuevo): fila
  del pie de la ventana del banco, solo en el banquero:
  - comprados: su bolsa y casillas, se cambian como las equipadas;
  - el siguiente sin comprar: borde de color, precio en el tooltip (rojo si no llega) y clic para comprar;
  - los demás: candado.
- Comprar (`C_Bank.PurchaseBankTab`) es acción restringida: un botón seguro invisible
  (`SecureActionButtonTemplate`, type "click", `HealsilusBankPurchaseButton`) encima del hueco hace clic en el botón
  de comprar de Blizzard (`BankFrame.BankPanel.PurchaseButton`, su banco sigue abierto escondido), que pide
  confirmar. Solo se coloca fuera de combate: se quita con `PLAYER_REGEN_DISABLED` y al cerrar, vuelve con
  `PLAYER_REGEN_ENABLED` y al abrir (si no, la ventana no se podría mover ni cerrar en combate).
- `BANK_TABS_CHANGED` rehace todo; el oro repinta los huecos.
- 487 pruebas OK. Instalado (7 ficheros, uno nuevo en el TOC): **hay que cerrar y abrir el juego**. Copia anterior:
  `Interface\Healsilus_Bags-backup-2026-12-05-banktabs`. Checklist apartado 40 (línea nueva del banco). Sin probar en
  el juego: que el clic del botón seguro llegue al de Blizzard y la compra no salga bloqueada.

### 2026-12-01 — Buffs que faltan mal en un campo de batalla (PR #6)

- Síntoma, en un campo de batalla con banda de 10: no se veía a quién le faltaba tu buff, y una persona
  que sí lo llevaba salía como que le faltaba.
- Causas (las tres en `main` y en la copia instalada; los cambios sin commit no tocan esta lógica):
  1. Al salir de combate, `MissingBuffs` (antes en el TOC) repintaba con `RefreshAll` cuando
     `UnitButton.inCombat` aún era cierto (lo apagaba `UnitButton` después, en el mismo aviso): las
     marcas se pintaban ocultas y no volvían hasta que a esa unidad le cambiaba alguna aura. En un campo
     de batalla, tras la primera pelea, casi nadie tenía marca. Reproducido con una prueba que carga
     `MissingBuffs` y `UnitButton` en el orden del TOC.
  2. Un compañero lejos (fuera de la vista) no tiene auras en el cliente: `GetAuraDataBySpellName`
     devuelve nil y Healsilus decía "le falta" aunque llevara la Marca.
  3. El resultado era de la barra, no de la persona: si no se podía leer (combate, auras secretas) tras
     un cambio de banda o de token, la barra seguía enseñando lo que le faltaba a quien estaba antes.
- Arreglo: `CombatQueue.inCombat` / `CombatQueue:InCombat()` como único estado de combate (cambia antes
  de avisar; se quita `UnitButton.inCombat`). `MissingBuffs.IsVisible` (`UnitIsVisible`, secreto = no):
  sin vista no se lee. `KeepOrForget`: lo guardado solo vale para el mismo token y la misma
  `rosterVersion` (sube con `GROUP_ROSTER_UPDATE` y `PLAYER_ENTERING_WORLD`); si no, la barra queda sin
  aviso. `UNIT_IN_RANGE_UPDATE` vuelve a mirar los buffs al acercarse. Checklist apartado 34.
- Captura posterior del usuario (copia instalada, sin el arreglo): banda de 12 en un campo de batalla y
  solo sus dos botones (él, druida en forma de gato) con marca; nadie más. Encaja con la causa 1: sus
  auras cambian sin parar (formas), así que solo sus botones se volvían a evaluar tras el combate. Todos
  llevaban el icono de rol DPS (círculo rojo arriba a la izquierda): el rol de los demás sí se lee.
- Sin confirmar en el juego: que el juego no devuelva secretas en PvP las auras de los demás (eso daría la
  misma captura). Para distinguirlo, `/hs diag` tiene una línea nueva, "Última lectura de buffs por
  barra" (`Diagnostics.AuraReadsLine`, `button.healsilusBuffRead`: leídas, lejos, auras secretas, sin
  poder leer), además de "Auras legibles ahora". Pendiente que el usuario las pase desde un campo de batalla.
- 2026-12-02, con el PR #6 instalado: "sigen sin verse en bgs los bufos". En la documentación de Blizzard
  (rama `forever`, `SecretPredicatesDocumentation.lua`), las auras se vuelven secretas también con la
  restricción de partida PvP (`Enum.AddOnRestrictionType.PvPMatch` = 3, "partida PvP activa e
  incompleta"), no solo en combate. `GetAuraDataBySpellName` lleva `RequiresNonSecretAura`: con un aura
  secreta devuelve nil, así que no se distingue "lo lleva" de "no lo lleva". Si `ShouldAurasBeSecret()`
  es cierto toda la partida, `CanRead` es falso y no sale ninguna marca en todo el campo de batalla. La
  única salida posible: que el juego marque esos buffs como nunca secretos
  (`C_Secrets.ShouldSpellAuraBeSecret`). HealBot tampoco lee buffs en "pvp"/"arena" (usa sus marcos
  nativos). Pedido al usuario un `/run` que imprime las tres cosas dentro de un campo de batalla.
- Arreglo (PR #6, sin confirmar en el juego): `MissingBuffs:ReadableWatched()`. Si las auras se pueden
  leer, se vigilan todos los buffs; con las auras secretas fuera de combate, solo los buffs cuyas
  versiones (Marca y Don) son todas nunca secretas (`SpellNeverSecret`, con `pcall` y `RecordError`);
  en combate, ninguno. Si el juego marca la Marca como secreta, en una partida PvP no sale ninguna marca
  y no hay manera de arreglarlo. Línea nueva en `/hs diag`: "Buffs legibles aunque las auras sean
  secretas (partida PvP)" (`Diagnostics.NeverSecretBuffsLine`). Checklist apartado 36.
- Instalado el 2026-12-02 sobre la copia combinada (cambios sin commit + PR #5, #6 y #7): solo
  `Auras/MissingBuffs.lua`, `Core/Diagnostics.lua` y `Locales/enUS.lua`/`esES.lua`, basta `/reload`.
  Copia de seguridad anterior: `Interface\Healsilus-backup-2026-12-02-pvp`. Sobre esa copia fallan 7
  pruebas de placas, igual que sin el arreglo (son las pruebas de `main`, no las de los PR #5 y #7).
- El usuario pasó `/hs diag` desde el campo de batalla: "Auras legibles ahora: no" y "Marca de lo Salvaje:
  no · Espinas: no". La Marca no es nunca secreta: no se puede leer en la partida. Captura: nadie con
  aviso, tampoco él (las barras naranjas son el color de clase de druida, no el aviso). HealBot tampoco
  avisa ahí (`HealBot_Aura_CheckGeneralBuff` no mira nada con la lectura incompleta).
- Salida (commit 8ed2ca7, sin probar en el juego): **marca nativa**. Los contenedores nativos sí pueden
  filtrar buffs por ID en miembros del grupo aunque sean secretos (`Blizzard_AuraContainerUtil.lua`,
  `CanApplyIdentityCandidateFilters`). `MissingBuffs:NativeMode()` (auras secretas, fuera de combate,
  contenedores, un buff vigilado para todos): la marca sale en todas las barras a la vista y el
  contenedor `buffCover` (Auras/Containers.lua; `includeSpellIDs` = rangos de Marca y Don, mismo sitio y
  tamaño que el aviso, nivel +10) pinta encima un cuadrado oscuro con un visto en quien la lleva. Sin
  color de barra, tooltip ni clic de buff (`healsilusMissingNative`, no `healsilusMissing`). Se vuelve a
  mirar con `ADDON_RESTRICTION_STATE_CHANGED`. Del contenedor no se puede leer nada (su recuento de marcos
  va en tandas de 10 y los botones se cierran al código del addon). Checklist apartado 36. Instalado (5
  ficheros, basta `/reload`); copia anterior: `Interface\Healsilus-backup-2026-12-02-native`.

### 2026-12-03 — Clic para la versión de grupo del buff (rama `claude/buff-group-click`, encima del PR #6)

- Petición: en la pestaña Buffs, elegir clics: el normal pone la Marca y Shift + clic el Regalo (Don).
- Antes: el clic "Poner el buff que falta" y el override de buff solo lanzaban la versión normal; la
  versión de grupo (`groupSpellID`) solo servía para contar como "lo lleva".
- Hecho: tipo de clic nuevo `buffGroup` ("Poner la versión de grupo del buff que falta"):
  `MissingBuffs.GroupSpellFor` / `GroupBuffMacro` (versión de grupo del primer buff que falta, o el
  normal si no tiene); `ClickCast:SetBuffMacro(button, macro, groupMacro)` y
  `SetDispelOverride(button, castString, groupCastString)`: con el override de buff, los clics `buffGroup`
  lanzan el Don y el resto la Marca (`healsilusOverrideGroup`). Pestaña Buffs: dos selectores de clic
  (`TabBuffs.KeyFor` / `SetKey`: un clic por tipo, sustituye lo que hubiera). Checklist apartado 37.
  PR #8 (base: la rama del PR #6).
- Instalado el 2026-12-03 sobre la copia combinada (8 ficheros, basta `/reload`). En esa copia,
  `ClickCast.lua` es el de la pasada de rendimiento (huellas y `healsilusBuffMacro`): ahí la caché de
  `SetBuffMacro` guarda las dos macros juntas. Copia anterior: `Interface\Healsilus-backup-2026-12-03-groupclick`.
  Sin probar en el juego.
- Captura del usuario en BG (marca nativa): el aviso sale bien (visto en quien la lleva), pero sin color de
  barra y el clic no ponía la Marca. Es lo que hacía el modo nativo: Healsilus no sabe a quién le falta,
  así que ni color ni override (cualquier clic pondría la Marca a todos y no se podría curar). Color: no
  hay forma (solo el contenedor nativo sabe quién la lleva). Clic (commit ed5552b): con la marca nativa,
  los clics propios `buff` / `buffGroup` lanzan la Marca / el Don en cualquier barra con la marca
  (`MissingBuffs.NativeMacros`, `cover.groupLabel`). Instalado (`Auras/MissingBuffs.lua`, basta
  `/reload`); copia anterior: `Interface\Healsilus-backup-2026-12-03-nativeclicks`.
- Al usuario no le gustan los vistos: quiere ver el icono del buff en quien lo lleva. Commit 90f5c97: la
  tapa (`MakeCoverInitializer`) pinta el icono del aura con `SetIcon` (Marca o Don, lo pone el juego)
  sobre el cuadrado opaco. Quitar el aviso del todo en quien lo lleva no se puede: algo nativo tiene que
  taparlo. Instalado (`Auras/Containers.lua`); copia anterior: `Interface\Healsilus-backup-2026-12-03-covericon`.
- Intento de que en quien lleva el buff no salga **nada** (commit 4b477a7, **revertido** en 617d494): la
  tapa copiaba la barra (fondo y relleno recortados con una máscara al sitio del aviso) y Healsilus la
  repintaba con cada cambio de color u opacidad. En el juego, spam de errores: "UnitButton:FullHealthFade:
  calling 'SetVertexColor' on bad self (Attempt to access forbidden object from code tainted by an
  AddOn)". **Lección:** lo que se crea en el inicializador de un botón de aura (`initializeFrame` de un
  `AuraContainer`) queda prohibido para el addon después: solo se puede configurar dentro del
  inicializador, nunca tocarlo más tarde. Se devolvió al juego la versión anterior (copia
  `Interface\Healsilus-backup-2026-12-03-coverwindow`). Una tapa que imite la barra solo podría llevar los
  colores del momento en que se crea (no seguiría la atenuación por distancia ni los cambios de unidad).
- Segundo intento (sin tocar nada del botón después de crearlo): el aviso de la marca nativa va en su
  propio marco (`visual.nativeFrame` / `nativeMark` / `nativeBorder`, `ShowMissing(..., native)`), y el
  inicializador de la tapa solo crea una **máscara** (`CreateMaskTexture`, `Media/Transparent.tga`,
  `CLAMPTOWHITE`) del tamaño del aviso y se la añade a esas dos texturas. El juego solo enseña el botón
  en quien lleva el buff: ahí el aviso queda agujereado. Sin probar si una máscara de un botón escondido
  deja de agujerear (si no, el aviso no saldría en nadie que la haya llevado). Fichero nuevo: hay que
  reiniciar el juego.

### 2026-12-07 — Healsilus pasa a ser Arsilus: núcleo y tres módulos (rama `claude/arsiulus-core-rework-4daa8a`)

- Petición (2026-12-06): un "super addon" con un núcleo y módulos que se apagan por separado. Spec
  `docs/superpowers/specs/2026-12-06-arsilus-core-rework-design.md`, plan
  `docs/superpowers/plans/2026-12-06-arsilus-core-rework.md`. Antes se fusionaron en `main` los PR #5–#11 y se
  llevó a la rama la pasada de rendimiento que solo estaba instalada en el juego.
- Qué: el núcleo `Arsilus` y los módulos `Arsilus_Healing`, `Arsilus_Tank` y `Arsilus_Bags`, más `Healsilus`
  como addon de transición. Perfiles en `ArsilusDB` con un apartado por módulo (`Database.RegisterSection`:
  `healing` y `tank`, cada uno con su versión y sus migraciones); bolsas en `ArsilusBagsDB`, de la cuenta y sin
  apartado. `Arsilus.Share(ns, nombre, apartado)` da a Curación y Tanque los servicios del núcleo con los nombres de
  siempre y una vista de los perfiles con solo su apartado, así que el código movido casi no cambió; Bolsas usa
  `ns.Core`. Ventana agrupada por módulo (General = Módulos y Perfiles). `/ars`, `/arsilus` y `/hs`. Release
  0.1.0: `Arsilus-0.1.0.zip` con las cinco carpetas.
- Interruptor por personaje (`characters[PJ].disabledModules`), al momento: pestaña Módulos, clic derecho del
  minimapa (menú; el tooltip da la línea de cada módulo), `/ars on|off <módulo>` y `/ars toggle` (curación).
  Curación y Bolsas, en combate, al salir; Tanque al momento y apagado de verdad (sin repaso ni placas montadas).
  Sustituye al "Desactivar Healsilus" (quien lo tenía apagado queda con la curación apagada).
- Traspaso: la primera vez, el núcleo copia personajes, minimapa y depuración de `HealsilusDB`; cada módulo trae su
  parte la primera vez que se carga (aunque sea otro día), tras pasar una copia por sus pasos antiguos (versiones 1
  a 8 de Healsilus). `HealsilusDB` nunca se cambia. `/ars diag` dice de dónde vino y qué módulos ya lo hicieron.
  Los textos `HS2:` se siguen importando (repartidos por apartados); los nuevos son `AR1:`. Probado de punta a punta
  con cuentas de las versiones 1, 6, 7 y 8 (`tests/core/test_handover_flow.lua`).
- Bolsas: exclamación y reborde amarillo de Blizzard en los objetos de misión (`GetContainerItemQuestInfo`; de lo
  guardado, solo el reborde) y el borde de 1 px en dorado en ellos. Checklist apartado 40.
- Pruebas por carpeta (`tests/core|healing|tank|bags`) y de punta a punta con los cinco addons
  (`tests/lib/game_world.lua`). check.lua revisa los cinco addons, la versión común y que un módulo no use otro.
  803 pruebas OK.
- Lecciones:
  - un receptor que falla en un aviso que escuchan varios módulos corta a los demás: `PROFILE_CHANGED`, los avisos
    del arranque y `MODULE_TOGGLED` van con `FireProtected`;
  - si el apartado de un módulo está listo se decide una vez, en `Share` (`SectionReady`/`RequireSection`): sin él,
    las pestañas solo enseñan una nota, los comandos avisan y `/ars diag` dice que no funciona en esta sesión;
  - las bolsas solo arrancan con `READY` (cuando ya se sabe quién es el personaje y su interruptor): antes
    sustituían las de Blizzard aunque estuvieran apagadas;
  - el mundo falso de las pruebas solo tiene lo que existe en Forever: `GetMinimapShape`, `GetCoinTextureString`,
    `GetActiveSpecGroup` y `GetActiveTalentGroup` sueltas no existen (el grupo de especialización es
    `C_SpecializationInfo.GetActiveSpecGroup`).
- Instalado el 2026-12-07 con el juego cerrado (las cinco carpetas del zip de `tools/package.ps1`; `Healsilus_Bags.lua`
  de `WTF` copiado como `Arsilus_Bags.lua` con `ArsilusBagsDB` dentro, porque las bolsas nunca salieron en una
  release; `AddOns\Healsilus_Bags` borrado). Copias en "Estado actual". Hay que abrir el juego (no basta `/reload`).
- PR #12. Pendiente: fusionarla cuando el usuario lo pida, renombrar el repo (tarea 19) y el apartado 42 de la
  checklist en el juego.

### 2026-12-07 — Repaso final del rework (misma rama)

- Una sola protección en el núcleo: `ns.Protect(contexto, acción, ...)` (devuelve true y lo de la acción, o false y
  el mensaje, que anota en `/ars diag`) y `ns.ProtectOnce` (cada fallo distinto una vez: repaso de las placas). Todos
  los `pcall` + `RecordError` del núcleo, Curación, Tanque y Bolsas pasan por ahí con su contexto de siempre; solo
  quedan tres `pcall` en `NamePlateThreat` (`IsSmallBox`, `MarkSeen`, `HasNoSpot`) que preguntan al cliente y toman
  el fallo como respuesta, sin anotarlo (check.lua rechaza cualquier otro fuera de `Arsilus/Core/Init.lua`).
  `Diagnostics.AddLines(clave, provider)`: un provider que falla sale como `Diagnostics:<clave>`.
- Bolsas pasa por `Arsilus.Share(ns, addonName, "bags", { section = false })`: sin vista de los perfiles ni
  `SectionReady`/`RequireSection`; sus textos caen en los del núcleo (check.lua lo comprueba); sus errores siguen con
  "Bags:" en el contexto. `Share` da a los tres módulos `ns.IsEnabled()` (sustituye a `Headers.IsEnabled` y a los
  `Modules.IsEnabled("tank")` sueltos) y `ns.RegisterTab` acepta un icono propio (Bolsas usa `Media/Bags`).
- Con la curación apagada, `/ars preview` y los botones de vista previa de la pestaña Marcos avisan
  (`L.PREVIEW_DISABLED`) y no enseñan nada; `/ars lock` sigue funcionando. Checklist apartado 42.
- Segunda tanda de arreglos: comprobaciones de API de curación en `HealingDiagnostics` (`Diagnostics.CheckLines`),
  `Database.CheckFields`/`TEXT_RANGES` y `Widgets.SectionControls` compartidos en el núcleo, correcciones de las
  bolsas en "Datos guardados corregidos", `setEnabled` de Bolsas aplica el estado que recibe, la ventana refresca sin
  perfil las pestañas que no lo necesitan (`needsProfile = false`), check.lua revisa los contextos "Bags:" y los
  `pcall`, fuera las comprobaciones de tablas que el TOC siempre carga y `Containers:Detach`, y pruebas de sesión con
  el núcleo solo y con los tres módulos apagados al entrar. Tras la revisión: sin ArsilusDB la pestaña Módulos ya no
  falla (el minimapa guarda sus valores solo en la sesión y un interruptor de módulo dice que no se puede guardar),
  las líneas de APIs de la curación van en su propio proveedor de `/ars diag` y un color de barra importado que no
  vale se nombra otra vez `buffs.barColor`. 834 pruebas OK.

### 2026-12-08 — Monedas, subasta y llavero en las bolsas (misma rama, PR #12)

- Monedas (commit 884f388): las marcadas en "Mostrar en la mochila" salen en una fila encima del pie de la ventana de
  bolsas (`Frames/CurrencyRow.lua`, `C_CurrencyInfo.GetBackpackCurrencyInfo`), con su tooltip
  (`GameTooltip:SetBackpackToken`) y Mayús + clic para enlazar. Se repintan con `CURRENCY_DISPLAY_UPDATE` y al marcar o
  desmarcar una, que no lanza aviso: `hooksecurefunc(C_CurrencyInfo, "SetCurrencyBackpack"/"…ByID")`. Checklist 43.
- Subasta abierta (commit c76f2a0): las bolsas daban tirones y los objetos cambiaban de sitio.
  - `GET_ITEM_INFO_RECEIVED` llega por cada objeto que carga el cliente (cientos por búsqueda) y cada uno leía,
    guardaba y recolocaba todo. Ahora solo cuenta para un objeto nuestro que se leyó sin calidad, icono o clase
    (`Inventory.waiting` / `Inventory.Received`).
  - Los montones de un objeto se ordenaban por cantidad: vender o partir uno los cambiaba de sitio. Ahora van por
    calidad, número de objeto y hueco.
  - Checklist 44.
- Llavero: opción `showKeyring` (de serie, encendida; "Ver el llavero en las bolsas" en la pestaña Bolsas). Como las
  bolsas de Blizzard de Forever: `KEYRING_CONTAINER` (-1), solo si `C_ActionBar.ShouldShowKeyring()` y `HasKey()`, y su
  tamaño con `GetKeyRingSize()` (no está en la documentación, pero lo usa `Mainline/ContainerFrame.lua`). Sus huecos
  vacíos no cuentan como sitio libre. Apartado nuevo "Llaves" (clase 13) entre Misión y Otros. Al cambiar la opción se
  guarda al momento lo que se ve. Checklist 45.
- Buscador: en Forever `ItemButtonMixin:SetAlpha` (`Blizzard_ItemButton/Shared/ItemButtonTemplate.lua`) tapa el del
  marco y solo cambia icon, IconBorder, IconOverlay, Stock y Count: al buscar, nuestro fondo, borde y marca de misión
  seguían encendidos, y el `IconBorder` escondido volvía a tener alfa. `ItemButton.SetMatched` usa el del marco
  (`UIParent.SetAlpha(botón, alfa)`). El botón falso de las pruebas imita el mixin. Checklist 46.

### 2026-12-08 — Tanque: elegir a quién se nombra cuando el mob pega (misma rama, PR #12)

- Petición: en el texto "» Nombre" de las placas, elegir si se ve cuando el mob pega al tanque, a otro o a ti.
- `plates.target` gana `onTank`, `onOthers` y `onMe` (de serie false, true, false: lo de antes). Los perfiles
  guardados se rellenan solos (FillDefaults) y los textos importados sin ellas valen (CheckFields solo mira lo que
  traen). `NamePlateThreat.NamesMember`: tú (aunque lleves rol de tanque) es `onMe`, quien tiene rol de tanque o de
  tanque principal es `onTank`, cualquier otro `onOthers`. `ShowsTarget`: sin ninguna de las tres no se busca a
  quién pega.
- Fuera `GroupHasTank` y su caché (`CachedGroupHasTank`, `ForgetGroupHasTank` y sus avisos de grupo y roles): sin
  nadie con rol de tanque, `ns.IsTank` del que recibe ya es falso, así que solo recorría el grupo para nada.
- Pestaña Aggro: fila de tres casillas ("Tanque", "Otros", "Mí") en el recuadro de a quién pega. Para que quepa, la
  placa de ejemplo baja 26 px y el área de contenido de la ventana de opciones pasa de 780 × 480 a 780 × 506.
  Checklist 47.

### 2026-12-08 — Bolsas: los objetos nuevos brillan (hecho en `claude/bags-new-items-9a35e9`, ya en el PR #12)

- Queja: una pieza de equipo recién despojada se mezcla con todo el equipo y cuesta encontrarla. Se propusieron un
  apartado "Nuevos" o solo el brillo; el usuario eligió **solo el brillo**, en el sitio de siempre.
- Como las bolsas de Blizzard de Forever (`Mainline/ContainerFrame.lua`, `ContainerFrameItemButtonMixin:UpdateNewItem`):
  `C_NewItems.IsNewItem(bolsa, hueco)` y el `NewItemTexture` de `ContainerFrameItemButtonTemplate` con el atlas de su
  calidad (`ColorManager.GetAtlasDataForNewItemQuality`; blanco si no se sabe), destello (`flash`/`flashAnim`) y
  parpadeo (`newitemglowAnim`). Brillo y destello van del tamaño del botón (la plantilla les da el del atlas).
  `ItemButton.IsNew` / `PaintNew` / `UpdateNew` / `ForgetNew`; `UpdateLive` lo pinta con lo demás (también en
  combate, en su sitio). Los botones de solo lectura no tienen brillo.
- Pasar el ratón: lo hace la plantilla (su `OnEnter` llama a `OnUpdate`, que hace `RemoveNewItem` y apaga el
  brillo). `BAG_NEW_ITEMS_UPDATED` es trabajo ligero `newItems`: repinta solo el brillo de las ventanas abiertas
  (`Window:RepaintNewItems`), sin leer ni recolocar; las cerradas no se marcan, porque al abrirse sin nada que rehacer
  se repinta el brillo (`Window:Reopen`).
- Cerrar la ventana (B, X, Esc o el cierre de Blizzard) olvida lo nuevo a la vista (`Window:ForgetNewItems`, como
  `UpdateNewItemList` de Blizzard), también con la sustitución de Blizzard quitada. Lo de un botón escondido
  (enseñaba otro personaje) solo se apaga y sigue nuevo.
- Pruebas: el mundo falso tiene `C_NewItems`, `ColorManager` y `BAG_NEW_ITEMS_UPDATED` (en `FOREVER_EVENTS`); el botón
  falso de la plantilla tiene `flash`, las dos animaciones y el `OnEnter` del mixin. 861 pruebas OK. Checklist 48.
- Instalado (solo `AddOns\Arsilus_Bags`, sin ficheros nuevos en el TOC: basta `/reload`). Copia anterior:
  `Interface\Arsilus_Bags-backup-2026-12-08-newitems`. Sin probar en el juego.
- Más brillo (petición del usuario): el parpadeo de la plantilla (`newitemglowAnim`, `ContainerFrame.xml` de Forever)
  baja al 20 % cada medio segundo. Encima va una capa fija del mismo atlas que suma luz (`healsilusNewBoost`, ADD,
  OVERLAY 2, del tamaño del botón): nunca baja de ese mínimo y en lo más alto brilla el doble. El `OnEnter` de la
  plantilla solo apaga su brillo; un gancho de `OnEnter` (`UpdateNew`) apaga la capa fija al momento. Instalado (solo
  `AddOns\Arsilus_Bags`), basta `/reload`. Copia anterior: `Interface\Arsilus_Bags-backup-2026-12-08-brightglow`.

### 2026-12-08 — Tanque: valores de serie de las placas y placa de ejemplo (misma rama, PR #12)

- Petición, con captura de la pestaña Aggro: que lo de serie sea lo que tiene el usuario. `DefaultPlates`: vida en el
  centro sin fondo; tu % `ABOVE_LEVEL`, y 3, con fondo; el nombre `BELOW`, y −4, con fondo, solo "Otros". Solo
  cambia los perfiles nuevos y lo que restablece "Restablecer posiciones y tamaños" (FillDefaults solo rellena lo que
  falta). Pruebas que miraban otras posiciones ponen ahora la suya con y = 0. Checklist 49.
- Placa de ejemplo: con desplazamiento, el nombre se montaba sobre la nota de abajo. La nota y el botón de restablecer
  van en una columna a la izquierda (230 px) y la barra en un marco a la derecha, de arriba abajo del recuadro, que
  recorta lo que se sale (`SetClipsChildren`, existe en Forever): un desplazamiento llega a 60 px (120 al doble).
- El usuario retiró la petición de plantillas de placas: los perfiles ya cubren el tanque.
- Instalado (`AddOns\Arsilus_Tank`), basta `/reload`. Copia anterior:
  `Interface\Arsilus_Tank-backup-2026-12-08-platedefaults`.

### 2026-12-08 — Perfiles guardados por clase (misma rama, PR #12)

- Pregunta del usuario: con dos especializaciones, ¿qué perfil coge? `Profiles.Resolve`: con "Perfil distinto por
  especialización", el de la especialización activa si existe; si no (o sin la casilla), el propio si "Usar el
  perfil compartido de la clase" está desmarcada; si no, el de la clase (compartido por todos los personajes de esa
  clase). Al marcar la casilla solo se crea el de la especialización activa: la otra usa el de clase hasta que tenga
  uno, y lo que se cambie ahí cambia el de clase. En la cuenta del usuario, "Arsilus-" tiene las dos casillas y solo
  la especialización 1; el perfil de clase del druida usa "Mi estilo" en las cinco situaciones de curación.
- Pidió un desplegable de clases para ver los perfiles guardados: recuadro "Perfiles guardados" en la pestaña
  Perfiles (`TabProfiles.ClassOptions` / `RefreshSaved`, `Profiles:SavedClasses` / `ListSaved`, que con
  `ListCopySources` recorren los perfiles con `EachSaved`). Cada fila: de qué es, "(en uso)" y "Copiar" (confirma y
  copia en el activo). 14 filas como mucho y una línea con las que faltan. `Config.ClassName` público. Checklist 50.
- Instalado (`AddOns\Arsilus`), basta `/reload`. Copia anterior: `Interface\Arsilus-backup-2026-12-08-savedprofiles`.

### 2026-12-08 — Bolsas: con la subasta abierta, el ratón les quitaba los bordes (misma rama, PR #12)

- Síntoma (dos capturas): con la casa de subastas abierta, al pasar el ratón por las bolsas, todos los objetos
  salían con el borde gris, sin el dorado ni la marca de misión y en otro orden (el de sin calidad); luego volvían.
- Lo que encaja (sin confirmar en el juego): una lectura completa en la que el cliente da los objetos sin calidad
  (vacía o secreta) y `GetContainerItemQuestInfo` sin datos de misión, a la vez para todos. La documentación de
  Forever no marca esas funciones como secretas: lo más probable es que el cliente olvide los datos de tus objetos
  al cargar los cientos de la subasta y la lectura llegue antes de que los vuelva a cargar.
- Arreglo: `Inventory.known["bolsa:hueco"]` guarda calidad, icono y marca de misión de cada objeto leído entero; una
  lectura sin calidad del mismo objeto en el mismo hueco toma de ahí lo que falta (`Remember`) y no se queda
  esperando su `GET_ITEM_INFO_RECEIVED`. Otro objeto en el hueco no hereda nada.
- Herramienta para el juego (lo pidió el usuario): `/ars diag` lleva "Bolsas, últimas lecturas completas": si la
  subasta está abierta (`AUCTION_HOUSE_SHOW`/`CLOSED`, en la documentación de Forever), cuántos objetos se esperan y
  las 6 últimas lecturas (`Bags.trace`): qué avisos las pidieron, si la subasta estaba abierta, y cuántos objetos
  llegaron sin calidad, como secreto, se completaron y llevan marca de misión (`Inventory.Stats`). Pedirle esas líneas
  justo después de reproducirlo para confirmar la causa.
- Pruebas: el mundo falso tiene `world.forgotten[itemID]` (true: sin calidad ni misión; "secret": calidad secreta) y
  los dos avisos de la subasta en `FOREVER_EVENTS`. Las dos pruebas nuevas fallan sin el arreglo. 869 pruebas OK.
  Checklist 44 (dos líneas nuevas).
- Instalado (`AddOns\Arsilus_Bags`), basta `/reload`. Copia anterior:
  `Interface\Arsilus_Bags-backup-2026-12-08-auctionhover`.

### 2026-12-08 — Bolsas: bolsas de profesión aparte, botón Limpiar y apartados compactos (misma rama, PR #12)

- Petición: que las bolsas sepan de las de profesión (se puso una de hierbas) y un botón para meter ahí las hierbas
  y dejar sitio, como el de Blizzard. Queja: con 0 huecos libres, la ventana decía 1. El usuario eligió el botón
  Limpiar y los libres separados. Después pidió compactar los apartados (los pequeños ocupaban una fila cada uno).
- Causa del "1 libre": `Inventory.Read` sumaba los huecos de las bolsas de profesión y, con las normales llenas, ponía
  como hueco de Libres el de la de hierbas. Blizzard (`CalculateTotalNumberOfFreeBagSlots`) solo cuenta las de tipo 0.
- `Inventory.Read`: `total`, `freeCount` y `firstFree` solo de las bolsas normales; `special` = una entrada por bolsa
  de profesión `{ bag, family, total, freeCount, firstFree }` (tipo: segundo valor de `GetContainerNumFreeSlots`; si
  llega secreto, cuenta como normal). `Inventory.FamilyKey` da el nombre por el primer bit (carcaj 1 ... minería 1024).
- Ventana: `BagWindow.FreeSection` arma Libres: recuento "38 · Hierbas 3/12" y una casilla por sitio con hueco (la de
  las normales y una por bolsa de profesión con sitio, con el icono de la bolsa medio transparente si está equipada;
  las del banco van sin icono). Las capas de número son un conjunto (`window.freeOverlays`).
- Limpiar: botón en la cabecera de la ventana de bolsas (no en la del banco), solo con lo de ahora. Como el
  `BagItemAutoSortButton` de Forever: `PlaySound(SOUNDKIT.UI_BAG_SORTING_01)` y `C_Container.SortBags()`; en combate
  solo avisa en el chat. El banco de Forever ordena con `C_Container.SortBank(tipo)`, por pestañas compradas y con
  su confirmación: no se ha hecho.
- Compactar (opción `compactSections`, de serie encendida, en la pestaña Bolsas): `BagWindow.ComputeLayout(sections,
  free, options)` pone los apartados como bloques uno detrás de otro en la fila mientras quepan, cada uno del ancho de
  sus casillas o de su título (medido con dos textos escondidos, `Window:TitleWidth`); el recuento de cada título va
  a la derecha de su bloque. Sin compactar, como antes. El ancho de la ventana ya sale de `ComputeLayout` (mínimo 300).
- Pruebas: el mundo falso tiene `C_Container.SortBags` (anota `{ "sort" }` en `world.bagActions`). Las pruebas de
  colocación de siempre apagan la opción; las nuevas la encienden. 878 pruebas OK. Checklist 51.

### 2026-12-08 — Curación: "Healsilus" de serie en todas las situaciones (misma rama, PR #12)

- Petición (con captura de la pestaña Estilos, las cinco reglas en "Healsilus"): que una instalación limpia use el
  estilo "Healsilus". El usuario **no** quiere que el estilo cambie de nombre (se empezó a preparar un cambio a
  "Arsilus" y lo paró antes de tocar nada).
- `Database.DefaultStyleRules`: las cinco situaciones con `L.STYLE_DEFAULT_NAME`; antes las bandas de 20 y 40 usaban
  "Compacto banda", que sigue instalado. Solo perfiles nuevos: FillDefaults no cambia reglas guardadas, y el paso
  antiguo de la 6 a la 7 (traspaso de Healsilus) sigue poniendo "Compacto banda" en las bandas de 20 como entonces.
- Las dos pruebas de cambio de estilo al entrar en banda ponen ellas la regla de 40 en "Compact raid". Checklist 52.

### 2026-12-08 — Perfiles: la especialización sin perfil estrena uno copiado (misma rama, PR #12)

- El usuario tenía "Perfil distinto por especialización" con perfil solo en la especialización 1; en la 2 usaba el
  perfil de clase (compartido por todos sus druidas). Eligió que la 2 estrene el suyo, copiado del de la 1.
- `Profiles.EnsureSpecProfile` (desde `Profiles:Refresh`, al entrar y al cambiar de especialización): con la casilla
  marcada, una especialización sin perfil recibe una copia del de otra especialización del personaje (la de número
  más bajo) o, si no hay ninguna, del que usaría sin la casilla. `SetUseSpecProfiles` solo cambia la casilla y refresca.
  `Profiles.Resolve` sigue sin crear nada de especialización. 880 pruebas OK. Checklist 53.
- En su cuenta: al entrar en la especialización 2 se le crea el perfil copiado de la 1; lo que hubiera cambiado en la 2
  sobre el perfil de clase sigue en el de clase (se puede copiar con "Perfiles guardados").

### 2026-12-08 — Perfiles: nombre de cada especialización y editar otro perfil (misma rama, PR #12)

- Petición (captura de la pestaña Perfiles): poner el nombre de la especialización según dónde tienes más talentos, y
  poder ver y cambiar el perfil de feral o equilibrio estando en la de sanador. El usuario eligió perfiles por
  especialización (los dos grupos de talentos), no por rama.
- Nombre: como las cabeceras de las ramas de la ventana de talentos de Forever (`Blizzard_PlayerSpells/Camelot/
  ClassTalents`): `C_SpecializationInfo.GetCombatConfigIDForSpecGroup(grupo)` → `C_Traits.GetConfigInfo` (árbol) →
  `GetGroupDisplayInfoByTreeID` (una rama por grupo de nodos, con su nombre) → `GetGroupCurrencyInfo`
  (`currencyInfos[1].spent`). `Profiles.ReadSpecName` da el nombre, false sin puntos o nil si el cliente no lo dice;
  `UpdateSpecNames` (en `Refresh` y con `PLAYER_TALENT_UPDATE`) lo guarda en `characters[PJ].specNames[grupo]`, así
  sale también el del grupo que no usas y el de otros personajes. `GetNumSpecGroups` es global en Forever.
- Editar otro perfil: `Profiles.edited` / `Editing()` / `Edit(perfil)` / `EditSpec(n)` (estrena la especialización sin
  perfil, como al cambiar a ella). Cada vista de módulo tiene `.editing` además de `.active`; las pestañas, los
  controles de apartado (`Widgets.SectionControls`) y los de estilo (`Styles:Editing`: el estilo que usaría ese perfil
  en la situación de ahora) leen el editado. Copiar, restablecer e importar van al editado (`ReplaceEditing`,
  `ResetEditing`; `EntryOf`/`Store` sobre `EachSaved`). `Config:Changed` solo avisa `SETTINGS_CHANGED` si se edita el
  activo (los estilos, de la cuenta, siempre): los marcos y placas no rehacen nada por otro perfil. Cabecera:
  "Editando: …" y "Volver al que usas"; aviso `EDITING_CHANGED`. Perfiles guardados: "Editar" en los de tu clase,
  "(editando)", y tus especializaciones sin perfil "(aún sin perfil)". Al pasar a ser el activo (o desmarcar los
  perfiles por especialización) se deja de editar.
- 894 pruebas OK. Checklist 54. Notas de la 0.1.0 al día.

### 2026-12-08 — Pasada de rendimiento de los caminos calientes (rama `claude/hot-path-optimizations`)

- Petición: "haz las optimizaciones" tras repasar lo que más se repite en bolsas, placas y marcos de curación. Nada
  cambia a la vista; cada cambio tiene su prueba, que falla con el código anterior. 912 pruebas OK. Checklist 55.
- Bolsas:
  - una ventana cerrada ya no se rehace por enfriamientos, oro, candados, misiones o monedas: lo apunta
    (`Window:MarkStale`, `window.stale`) y lo pinta al abrirse (`ApplyStale`); `dirty` es solo para objetos que se
    movieron;
  - rehacer la ventana no vuelve a anclar botones que no se movieron (`Place`) ni repinta objetos iguales
    (`ItemButton.SamePaint`). Por eso, si en el mismo fotograma llega `BAG_UPDATE_COOLDOWN`, `Bags:Update` pone los
    enfriamientos aparte;
  - en combate se repinta con la lectura ya hecha (`RepaintInPlace(items)`), sin leer cada hueco otra vez;
  - un cambio de las bolsas no rehace la ventana del banco guardado (`Bags.Affects`);
  - `GET_ITEM_INFO_RECEIVED` sin objetos esperados no entra al módulo;
  - el diario de misiones solo repinta marcas (`RepaintQuestMarks`);
  - el buscador guarda el nombre de cada objeto (`searchName`) y no hace nada si el texto no cambia.
- Tooltips: las líneas se reutilizan mientras no cambia nada guardado (`TooltipCounts.Lines`, `CharacterStore.version`,
  que ahora también sube si cambia la clase). Los recuentos van por lista de huecos guardada (`countsBySlots`), sin
  índice global. `Save` compara antes de construir.
- Placas:
  - vida, amenaza y objetivo llegan al marco de cada placa solo para su unidad (`RegisterUnitEvent`,
    `PLATE_EVENTS`), no por el bus para cada miembro de la banda;
  - el repaso de 0,3 s no rehace la vida (tiene su aviso), no reescribe un % legible igual (`percentValue`) ni el mismo
    nombre;
  - `AttackedMember` pregunta primero a quien tenía el mob (`lastAttacked`) y nunca por la placa de un jugador;
  - `Tick` solo mira el combate al tocar repaso;
  - `Settings()` se lee una vez por repaso;
  - una placa ya contada como sin sitio no se vuelve a mirar;
  - el recuadro del nivel se busca sin crear tablas.
- Curación:
  - la cabecera dando la misma unidad no vuelve a apuntar avisos (`SetUnit`); `RefreshRoster` (`GROUP_ROSTER_UPDATE`,
    `PLAYER_ENTERING_WORLD`) rehace a quien hay detrás de cada token;
  - `UNIT_HEALTH` solo repinta el color con colorMode `HEALTH` o un cambio de estado;
  - `UNIT_FLAGS`/`UNIT_CONNECTION` sin cambio de estado no hacen nada;
  - `UNIT_NAME_UPDATE` repinta el color de clase;
  - `UNIT_AURA` en combate no hace nada;
  - maná y energía solo se escuchan en barras que enseñan su barra de recurso (`SetPowerEvents`);
  - sin atenuar a vida llena, `UpdateFade` no pasa por `Protect`;
  - el texto de vida solo recupera su color si el déficit lo tiñó (`healthTextTinted`);
  - en una partida PvP, los buffs nunca secretos se preguntan una vez por lista y por cambio de restricciones
    (`MissingBuffs:NeverSecretWatched`).
- Núcleo: `Media.ClassColor` guarda el color de cada clase.
- Pruebas: el mundo falso entrega los avisos de `RegisterUnitEvent` solo a su unidad (`wow_stubs`, `fake_frames`). Las
  placas de mobs no son jugadores en `UnitIsPlayer`.

### 2026-12-08 — Opacidad a vida llena irregular en combate (rama `claude/hot-path-optimizations`, PR #13)

- Síntoma (captura en mazmorra, todos a la vista): barras atenuadas como si estuvieran a tope con la vida perdida
  ("-1175") y otras opacas con "-0".
- Causa: con la vida secreta, la curva de la opacidad (`UnitButton.FullHealthFade`) y la que esconde el "-0"
  (`PaintDeficitFade`) pedían `UnitHealthPercent(unidad, false, curva)`, la vida real; la barra, el número y
  `UNIT_HEALTH` van con la predicha (en Forever `usePredicted` es true de serie en `UnitHealth`, `UnitHealthMissing` y
  `UnitHealthPercent`). El aviso llega con el cambio predicho y la real se pone al día después sin aviso: la curva se
  evaluaba con un valor viejo. Viene de 1ee4859a (2026-11-27), no de la pasada de rendimiento. Lo mismo en el % de
  vida de las placas del tanque.
- Arreglo: las tres curvas con `usePredicted = true`. Prueba nueva "fades a secret health with the predicted health
  the bar shows…", que falla con el código anterior. 913 pruebas OK. Checklist 56.

### 2026-12-08 — Errores de máscaras en la tapa del buff que falta (rama `claude/hot-path-optimizations`, PR #13)

- Síntoma (captura de `/ars diag`): decenas de "Containers:InitializeCover: Texture:AddMaskTexture(): Texture already
  has the maximum number of mask textures (3)", con "Lua Taint: Arsilus_Healing".
- Causa: cada contenedor nuevo de la tapa (`buffCover`, se crea otro cada vez que cambia su huella: tamaño del icono,
  hechizos vigilados...) añadía su máscara a las mismas dos texturas del aviso de la marca nativa (`nativeMark`,
  `nativeBorder`). Una textura admite 3 y la de una tapa vieja no se puede quitar (es del botón de aura, prohibido para
  el addon). Además, si fallaba, el botón no quedaba marcado como preparado y el fallo se repetía cada vez que el juego
  volvía a usarlo.
- Arreglo: `UnitButton.NewNativeMark` estrena un aviso (marco, icono y borde) para cada tapa nueva, con el estado, el
  icono y el sitio del anterior, que se esconde para siempre; la tapa (`spec.cover`) agujerea solo el suyo
  (`MakeCoverInitializer(size, mark, border)`). Cada botón de aura se prepara una vez, aunque falle. Tres pruebas
  nuevas (fallan con el código anterior). 916 pruebas OK. Checklist 57.
- Instalado, los errores seguían tras `/reload` (84 en una mazmorra, sin rehacer ninguna tapa): el juego prepara varios
  botones por contenedor aunque solo enseñe uno (`maxFrameCount` 1), y cada uno añadía su máscara al mismo aviso.
  Ahora solo los primeros `Containers.COVER_MAX_HOLES` (3) de cada tapa agujerean; los demás solo se preparan. Si el
  juego enseñara uno de esos otros, en quien lleva la Marca se vería el aviso (solo en partidas PvP). Prueba nueva
  con diez botones en una tapa. 917 pruebas OK.

### 2026-12-08 — Tu % de amenaza no sale en mazmorra ni en banda (rama `claude/hot-path-optimizations`, PR #13)

- Síntoma (capturas en Cumbre de Roca Negra, el usuario de sanador): ni un % de amenaza en las placas; la vida en % y
  "» Dont" sí salen. El tooltip del mob da "2 % amenaza" y "5 % amenaza".
- `/ars diag` tras el combate: 36 placas de enemigo, tu % legible en 0, secreto en 1, **fuera de su lista en 35**;
  34 aparecieron a mitad del combate, todas fuera de su lista; recuadro del nivel encontrado en 0 de 5; sin errores.
  O sea: `UnitDetailedThreatSituation("player", placa)` no devuelve nada en casi todas, y `OffListPercent` tampoco
  sabe (el objetivo del mob es secreto en mazmorra y, por lo visto, `UnitAffectingCombat` de la placa no da cierto).
  El código que lee el % es el mismo que antes del rework (comparado con 9d4eae5) y la documentación de Forever
  no ha cambiado desde noviembre: la pasada de rendimiento no lo explica.
- Herramienta: línea nueva de `/ars diag`, "Amenaza ahora (tu % · tu estado · el mob pelea)"
  (`NamePlateThreat:ThreatNow`, `TankDiagnostics.ThreatNowLine`): por cada placa de enemigo a la vista (5 como mucho)
  y por tu objetivo, el 3.er valor de `UnitDetailedThreatSituation`, `UnitThreatSituation("player", …)` y
  `UnitAffectingCombat`, sin comparar secretos. Pedir esa línea en combate, con un mob de objetivo cuyo tooltip dé
  amenaza, antes de tocar nada. Checklist 58. 918 pruebas OK.
- En banda de 10, con esa línea: último combate 6 placas, tu % secreto en 2 y fuera de su lista en 4; **tu % sin sitio
  en pantalla en 2** (las dos donde se escribió); recuadro del nivel encontrado en 1 de 1; "Amenaza ahora":
  `nameplate6: secreto · 0 · no` (estás en su lista, tu % llega secreto y `UnitAffectingCombat` de la placa da falso).
  En la mazmorra, sin recuadro (sitio aproximado de la barra), el % secreto sí tenía sitio. Causa que encaja: el
  recuadro del nivel que se encuentra no tiene posición válida y el % pegado encima no se ve.
- Arreglo: `CheckSpot` (tras cada % escrito): si no tiene sitio y va encima del recuadro del nivel, ese recuadro deja
  de usarse en la placa (`indicator.levelUnplaced`, hasta que Blizzard le dé otro marco interior) y el % se recoloca
  en el sitio aproximado de la barra. Prueba nueva (falla con el código anterior). 919 pruebas OK. Checklist 58.
- Queda: los mobs "fuera de su lista" (no le has hecho nada ni te tiene) siguen sin %: el cliente no da nada y en
  mazmorra no se sabe si van a por ti; `UnitAffectingCombat` de la placa llega falso aunque peleen. Arreglado el
  2026-12-09 (ver la entrada siguiente).

### 2026-12-09 — Tu % en mobs que pegan a otro del grupo (rama `claude/offlist-threat-group`)

- Petición: "resuélvelo" (los mobs fuera de tu lista, sin % en mazmorra). Con los diags de antes: en mazmorra y banda
  `UnitIsUnit("nameplateNtarget", "player")` llega secreto y `UnitAffectingCombat(placa)` da falso aunque el mob pelee
  ("nameplate6: secreto · 0 · no"), así que `OffListPercent` nunca daba nada. Lo único legible es la amenaza de cada uno
  del grupo con el mob (`UnitThreatSituation`), lo mismo que pone el "» Nombre".
- Arreglo: `NamePlateThreat.PlateAttacks(unit, last)` (las salidas baratas de antes de `LooseTarget` + `AttackedMember`)
  y `OffListPercent(unit, attacked)`: 100 % si el mob va a por ti, 0 % si va a otro del grupo; si no, lo de antes.
  `Update` pone el nombre antes que tu %: si el nombre ya buscó a quién va el mob en ese repaso
  (`indicator.lastAttacked`), tu % no pregunta otra vez al grupo; si el nombre está apagado, pregunta tu % (primero a
  quien tenía el mob). `CountCalls` de las pruebas pasa a nivel de fichero. Prueba nueva, que falla con el código
  anterior. 920 pruebas OK. Checklist 59.
- PR #14, fusionada en `main` con squash el 2026-12-09 porque el usuario lo pidió. Instalada (`AddOns\Arsilus_Tank`),
  basta `/reload`. Copia anterior: `Interface\Arsilus_Tank-backup-2026-12-09-offlist`.

### 2026-12-10 — Barra lateral que cabe y la mochila en el pie de las bolsas (rama `claude/sidebar-fit`)

- Quejas tras instalar juntas las PR #15 a #19 (capturas): en `/ars` la última pestaña (Apariencia) salía cortada
  encima de la versión (cinco grupos y trece pestañas no caben); en las bolsas faltaba la mochila en la fila del pie y
  el tooltip de una casilla de bolsa tapaba la ventana.
- Barra lateral: `Config.SidebarOffsets` encoge las pestañas lo justo para acabar encima de la versión (nunca por
  debajo de 22 px) y devuelve su alto y lo que falte; `LayoutSidebar` les pone ese alto y, si ni así caben, la ventana
  crece por abajo.
- Bolsas: `BagSlots.EQUIPPED` empieza por la mochila (icono `INV_Misc_Bag_08`, sus casillas, enciende sus objetos);
  como el botón de Blizzard de Forever, soltar un objeto la usa con `PutItemInBackpack` y no se coge ni se enlaza.
  `BagSlots.ShowTooltip` pone el tooltip al lado de la ventana, abajo, por el lado de la pantalla con más sitio (también
  en el banco). El botón falso tiene `GetCenter`/`GetEffectiveScale` y el mundo falso `PutItemInBackpack`.
- 924 pruebas OK (1001 con las PR #15 a #19). Checklist 65.
### 2026-12-10 — Estilo general de las ventanas: plano y vanilla (rama `claude/musing-gauss-42189d`, PR #19)

- Petición: poder cambiar el estilo general del addon y uno nuevo "muy estilo WoW vanilla", "mucho más fiel,
  replicar exactamente su estilo", y solo la apariencia (la colocación no cambia). El usuario eligió: las ventanas de
  Arsilus (opciones, bolsas y banco, texto de importar y barra de mover; no los marcos de curación, las placas ni el
  minimapa), de toda la cuenta en una pestaña nueva, y el "diálogo oscuro". Diseño:
  `docs/superpowers/specs/2026-12-10-arsilus-themes-design.md`; recetas con fichero y línea de la vanilla:
  `docs/superpowers/specs/2026-12-10-vanilla-recipes.md`.
- `Arsilus/UI/Theme.lua`: cada pieza de `Widgets` se apunta con un papel (`Theme:Skin`) y cada estilo
  (`UI/Themes/Flat.lua`, `UI/Themes/Vanilla.lua`, `Theme.Register`) da `apply` (la piel) y `paint` (el estado). Las
  piezas de cada estilo se crean la primera vez (`Theme.Piece`) y luego solo se esconden o enseñan. `Theme:Set` guarda
  `ArsilusDB.global.core.theme`, rellena la paleta (`Widgets.THEME`, la misma tabla) y repinta todo; avisa
  `THEME_CHANGED` con `FireProtected`. Pestaña General → Apariencia (`TabTheme.lua`, clave `theme`: Curación ya tiene
  `appearance`), `/ars theme` y línea en `/ars diag`.
- Vanilla: diálogo oscuro con `UI-DialogBox-Header`, `UI-Panel-Button`, `UI-CheckBox`, `BACKDROP_SLIDER_8_8`,
  `CharacterCreate-LabelFrame`, `Common-Input-Border`, recuadros de tooltip, `UI-QuestLogTitleHighlight` en las
  pestañas y casillas de objeto con `UI-EmptySlot-Disabled`, `UI-Quickslot2` y `WhiteIconFrame` de calidad. Solo
  texturas que nombra la interfaz de Forever: la cabecera solo sale en sus ficheros de otras ediciones (si faltara, se
  ve el título sin placa) y el botón de cerrar de la vanilla no existe en Forever (se usa su `RedButton-Exit`). Una
  prueba comprueba la lista.
- **Lección:** los marcos falsos de `wow_stubs` responden a cualquier clave con una función: los campos propios que se
  guardan en marcos ajenos (`arsilusSkins`...) se leen con `rawget`.
- El icono `theme.tga` se hizo con PyMuPDF: `tools/icons/build.py` necesita cairo, que no está en Windows.
- 934 pruebas OK. Checklist 64.
### 2026-12-10 — Nombres rusos en las barras de curación (rama `claude/cyrillic-names`, PR #18)

- Petición: "añade el UTF" para ver los nombres de los compañeros rusos en el módulo de curación.
- Causa, vista en el código: no es un recorte por bytes. Ningún nombre de jugador se corta: el texto lo corta el
  cliente con "…" por su ancho.
  - El texto del nombre nace con `GameFontHighlightSmall`, una familia de Blizzard que sí trae cirílico, pero
    `PlaceText` le pone con `SetFont` la fuente del estilo.
  - `Fonts\FRIZQT__.TTF` (la de serie), `MORPHEUS.TTF` y `SKURRI.TTF` no traen cirílico en un cliente que no es
    ruso. Las familias de `Blizzard_Fonts_Shared` (rama `forever`) usan para el alfabeto "russian" sus gemelas
    `FRIZQT___CYR.TTF`, `MORPHEUS_CYR.TTF` y `SKURRI_CYR.TTF`, y `ARIALN.TTF`. La tabla de LibSharedMedia de
    `AddOns\DBM-Core` dice que las cuatro traen también el latín.
  - El "» Nombre" de las placas (`Media.DEFAULT_FONT`) igual.
  - Las fuentes no están sueltas en `_forever_\Fonts` (solo hay `.slug`): van dentro de los datos del juego.
- Arreglo en el núcleo (`Frames/Media.lua`):
  - `DEFAULT_FONT` y las cuatro fuentes propias pasan a ser las que traen cirílico. Mismas claves, así que los
    estilos guardados no cambian.
  - `Media.CYRILLIC_TWINS`: una fuente de LibSharedMedia que apunta a una sin cirílico ("Friz Quadrata TT" da
    `FRIZQT__` en un cliente que no es ruso) pasa a su gemela. Las fuentes de otros addons se quedan como son: si
    no traen cirílico, el nombre ruso no se verá con ellas.
  - Las barras de recursos (PR #17) usan `DEFAULT_FONT` y quedan cubiertas.
- Se descartó `CreateFontFamily` (existe en Forever, documentación `FontDocumentation.lua`): habría que poner el
  objeto de fuente con `SetFontObject`, que puede cambiar el color y la sombra del texto, y no se puede probar fuera
  del juego. Las gemelas bastan para el cirílico.
- `ns.Utf8Length` y `ns.Utf8Prefix` (núcleo, en `SHARED_NAMES`) miden y cortan por letras UTF-8.
  - `Styles:UniqueName` cortaba el nombre de un estilo a 36 bytes y podía partir una "ñ" o una letra rusa.
  - `StyleData.IsValidName` cuenta 40 letras, no 40 bytes.
  - Nunca se usan con un secreto.
- Vista previa: el cuarto miembro se llama "Всеслав" (grupo de 5 y pestaña Aspecto), para verlo en el juego.
- Pruebas: el mundo falso sabe qué letras trae cada fuente de Forever (`Stubs.FONT_ALPHABETS`,
  `Stubs.FontShows`), y su `SetFont` da falso con un fichero que no existe. 8 pruebas nuevas que fallan con el código
  anterior. 928 pruebas OK. Checklist 63 (el 60 es de la PR #15, el 61 de la #16 y el 62 de la #17).
- Instalada con el juego abierto. Por la PR #17, `Arsilus` y `Frames/UnitButton.lua` de la curación instalados no son
  los de `main`, así que no se hizo `/MIR`: se aplicó el diff de los cinco ficheros con `patch`:
  - `Arsilus/Core/Init.lua` y `Frames/Media.lua`;
  - `Arsilus_Healing/Core/StyleData.lua`, `Core/Styles.lua` y `Frames/Preview.lua`.

  Basta `/reload`. Copias anteriores: `Interface\Arsilus-backup-2026-12-10-cyrillic` y
  `Interface\Arsilus_Healing-backup-2026-12-10-cyrillic`.
### 2026-12-10 — Recursos: el maná del druida en forma de gato y oso (rama `claude/arsilus-power`, PR #17)

- Petición: enseñar las otras barras de recurso del jugador (el maná en gato u oso; en cualquier forma, las que se
  elijan). Diseño acordado con el usuario: `docs/superpowers/specs/2026-12-10-arsilus-power-design.md`. Eligió las
  barras debajo del marco de jugador, una casilla y un modo por barra, y un módulo nuevo.
- `Arsilus_Power` (sexto addon, "Recursos" en español, "Power" en inglés). Apartado `power` en los perfiles
  (`playerBars`: `mana`/`energy`/`rage` con `show` y `when` = `NOT_CURRENT` o `ALWAYS`, `height` de 4 a 20 y `text`).
  De serie solo el maná, "solo si no es mi recurso de ahora", alto 10 y con texto.
- `Frames/PowerBars.lua`: un contenedor hijo de `PlayerFrame`, anclado debajo de `PlayerBottomManagedFrameContainer`
  (donde Blizzard pone los puntos de combo del druida en Forever; si no existe, al pie de `PlayerFrame`). Las barras
  visibles se apilan en orden maná, energía, ira. No es un marco protegido: se recoloca también en combate.
- Valores secretos: `UnitPower`/`UnitPowerMax` van directos a la `StatusBar`; el texto "35% 1884" sale de
  `UnitPowerPercent` con la curva del núcleo y `string.format` (`SetFormattedText` de reserva; si los dos fallan, la
  barra queda sin texto). Un máximo secreto cuenta como que hay barra; `UnitPowerType` se mira antes con
  `ns.IsSecret`.
- Avisos: `UNIT_POWER_UPDATE` y `UNIT_MAXPOWER` del jugador con `RegisterUnitEvent` (uno de un tipo legible solo
  repinta su barra), `UNIT_DISPLAYPOWER` y `UPDATE_SHAPESHIFT_FORM`; solo se escuchan con alguna barra a la vista.
  Errores con `ns.ProtectOnce("PowerBars:<aviso>")`.
- Pestaña Recursos (casilla y modo por barra, alto y texto), interruptor por personaje (`/ars on|off power`) y línea
  en `/ars diag` ("Barras de recurso del jugador").
- El color de los recursos (`Media.MANA_COLOR`, `POWER_COLORS`, `PowerColor`) pasa de `Arsilus_Healing` al núcleo
  para que lo usen los dos módulos.
- Las listas de seis carpetas: check.lua, `tests/lib/loader.lua` y `game_world.lua` (con `PlayerFrame`,
  `PlayerBottomManagedFrameContainer`, `PowerBarColor` y las funciones de recurso de Forever), los scripts de
  empaquetado y enlace, `build.py` (icono `power`), el README y el workflow de release. 956 pruebas OK. Checklist 62
  (el 60 es del PR #15).
- Después, a petición del usuario ("más fluidas" y mover X e Y):
  - barras suaves (`smooth`, de serie encendido): las que ya se veían van con
    `SetValue(valor, Enum.StatusBarInterpolation.ExponentialEaseOut)` (existe en Forever y acepta secretos); una barra
    que aparece, al momento. El aviso pasa a `UNIT_POWER_FREQUENT` (con cada cambio). El maná y la energía suben a tics:
    lo que suaviza es la interpolación. El marco de jugador de Blizzard no usa ningún aviso: lee en cada fotograma;
  - `offsetX`/`offsetY` (de −300 a 300, de serie 0) se suman al sitio de serie (`PowerBars:PlaceHolder`, que solo
    vuelve a anclar si cambian), con un recuadro Posición en la pestaña. Los perfiles guardados los reciben de serie
    (`FillDefaults`), sin subir la versión del apartado;
  - 961 pruebas OK; checklist 62, dos líneas nuevas.
### 2026-12-09 — Bolsas: lo nuevo hasta pasar el ratón y vender al mercader (rama `claude/bags-junk-and-new`)

- Peticiones: "si pillo uno nuevo y abro y cierro la bolsa ya no me lo marca: quiero que lo siga marcando hasta que pase
  el ratón por encima", y marcar objetos para venderlos la próxima vez que se vea un mercader. El usuario eligió: un
  botón de modo vender en la ventana, marcar todos los iguales (por número de objeto, para siempre), los grises
  incluidos solos (el mismo clic los desmarca para quedárselos) y vender solo al abrir el mercader, sin botón.
- Lo nuevo: se apagaba por dos sitios. Nuestro `Window:ForgetNewItems` al cerrar (quitado) y las bolsas de Blizzard,
  escondidas pero abiertas y cerradas con las nuestras: al cerrarse llaman a `UpdateNewItemList`, que hace
  `C_NewItems.RemoveNewItem` en cada hueco (`Mainline/ContainerFrame.lua` de Forever). Por eso no basta con no
  olvidarlo: `ItemButton.RememberedNew` guarda `{ ["bolsa:hueco"] = itemID }` en `ArsilusBagsDB.characters[PJ].newItems`
  (o en `sessionNew` hasta que hay personaje). Un hueco brilla si el cliente lo marca (y se recuerda) o si se recuerda
  ese mismo objeto ahí; otro objeto o el hueco vacío lo olvida; un número secreto no cambia nada. `ItemButton.Seen`
  (gancho de `OnEnter`) lo olvida y lo quita al cliente.
- Vender: `Core/Junk.lua` (nuevo en el TOC). `ArsilusBagsDB.junk[itemID]` (marcados) y `keep[itemID]` (grises que se
  quedan). `Junk.IsMarked`, `Toggle` (nil si el objeto no tiene valor: `hasNoValue`, que `Inventory.ReadSlot` da como
  `noValue`), `WillSell` (marcado, con valor, fuera del llavero) y la venta con `MERCHANT_SHOW`: tandas de 10 cada 0,3 s
  con `C_Container.UseContainerItem` (no protegida en Forever), cada hueco leído otra vez antes (mismo objeto, sin
  candado, aún marcado); se para con `MERCHANT_CLOSED` o en combate; nunca con el módulo apagado. El chat dice cuántos
  y el oro (`sellPrice` de `C_Item.GetItemInfo` por la cantidad).
- Ventana de bolsas: botón con el atlas `bags-junkcoin` a la derecha del buscador (el buscador se acorta);
  encendido, variante "primary"; cada botón de objeto lleva una capa (`ItemButton.AddMarker`) que en el modo vender se
  queda los clics y reenvía el tooltip. La moneda de la plantilla (`JunkIcon`) sale en lo que se venderá, solo en la
  ventana de bolsas. Se apaga al cerrar.
- 932 pruebas OK (`tests/bags/test_junk.lua` nuevo; MERCHANT_SHOW/CLOSED en `FOREVER_EVENTS`). Checklist 61.
- PR #16. Instalada (`AddOns\Arsilus_Bags`); `Core\Junk.lua` es nuevo en el TOC: hay que cerrar y abrir el juego.
  Copia anterior: `Interface\Arsilus_Bags-backup-2026-12-09-junk`.
### 2026-12-09 — Buffs de otro jugador que salían como que faltaban (rama `claude/other-caster-buffs`)

- Síntoma, en una mazmorra: el druida no podía ponerle Espinas a un tanque ("ya tiene un hechizo más poderoso": otro
  druida le había puesto un rango más alto) y Arsilus seguía avisando de que le faltaba Espinas.
- Cómo decide `MissingBuffs` si alguien lo lleva: `C_UnitAuras.GetAuraDataBySpellName(unidad, nombre, "HELPFUL")`
  con el nombre del buff y el de su versión de grupo. Todos los rangos se llaman igual, así que ya valía cualquier
  rango de cualquiera. Lo que fallaba era "Avisar también si quedan menos de estos minutos" (`refreshBelow`, en el
  perfil del usuario 1 y 2 minutos): con poco tiempo, el buff de otro druida contaba como que faltaba, aunque fuera
  de un rango que el tuyo no puede sustituir.
- Arreglo: `MissingBuffs.IsOwnAura` (`aura.isFromPlayerOrPlayerPet`, campo de `AuraData` que usa `AuraUtil.lua` de
  la rama `forever`; secreto = de otro). El tiempo que queda solo cuenta para lo que pusiste tú; lo de otro no falta
  mientras lo lleve. Es lo que hace HealBot en vanilla (`HealBot_Aura_CheckUnitGeneralBuff`: el temporizador solo con
  `sourceUnitIsPlayer`). HealBot no conoce otro efecto incompatible con Espinas; el de la Marca es el Don, que ya
  contaba. La marca nativa (partidas PvP) no pasa por aquí. Texto del deslizador: "Avisar si al tuyo le quedan menos
  de estos minutos". Dos pruebas nuevas (fallan con el código anterior). 922 pruebas OK. Checklist 60.
- Instalado (`AddOns\Arsilus_Healing`), basta `/reload`. Copia anterior:
  `Interface\Arsilus_Healing-backup-2026-12-09-otherbuffs`.

### 2026-12-10 — Release 0.2.0 (rama `claude/release-0.2.0`)

- El usuario pidió la release tras instalar juntas las PR #15 a #20. Se fusionaron en `main` una a una (squash), cada
  una con `main` fusionado antes y su CI en verde: solo chocaban CLAUDE.md, la checklist (apartados renumerados del 60
  al 65, uno por PR), `ns.SHARED_NAMES` de `Arsilus/Core/Init.lua`, la lista de pestañas de
  `tests/core/test_load_all.lua` y `Arsilus_Bags/Frames/BagSlots.lua` (la #20 sobre los colores del estilo general).
- La PR #20 se fusionó con un fallo en el CI de las pruebas de Recursos que no sale en local (30 pasadas) y que pasó al
  repetir el trabajo; el CI de `main` con ese código salió bien. Queda anotado en "Estado actual".
- Versión 0.2.0 en las seis TOC y en `Arsilus/Core/Init.lua`, notas en `docs/releases/v0.2.0.md`.

### 2026-12-10 — La cabecera dorada tapaba la línea del perfil (rama `claude/config-header-clear`)

- Síntoma (captura, estilo vanilla): en `/ars`, la cabecera dorada "Arsilus" (`UI-DialogBox-Header`, 64 px desde 12 px
  por encima del borde, en el centro de la ventana) pisaba la línea "Perfil activo: … · estilo: Healsilus", que empezaba
  a 18 px del borde de arriba. La misma captura llevaba "v0.1.1": el juego aún no había hecho `/reload` tras instalar la 0.2.0.
- Arreglo: la línea del perfil empieza a 32 px (`HEADER_LINE_TOP`: donde empieza su contenido `ColorPickerFrame` de
  Classic, debajo de la misma cabecera); la cabecera pasa de 60 a 74 px (raya a 70, la tarjeta 14 px más abajo y la
  ventana de 646 a 660) para que quepan la línea del perfil editado o de pendientes y su botón; los botones de los
  módulos bajan a 26 px, centrados en la línea. Igual en los dos estilos. Con más alto, las pestañas de la barra lateral
  con todos los módulos miden 31 px. Prueba nueva (falla con el código anterior). 1002 pruebas OK. Checklist 66.

### 2026-12-10 — Recursos: barras como las del marco de jugador (rama `claude/power-bars-original`)

- Petición (captura del marco de jugador con la barra de maná de Recursos debajo): que las barras sean más fieles a las
  originales, con el % en un extremo y el total en el otro, como la vida y la energía del marco de jugador.
- Como lo hace Forever (rama `forever`): el relleno es la textura de la barra de ese recurso en el marco de jugador
  (`UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana`, `-Energy`, `-Rage`: `UnitFrameManaBar_UpdateType` de
  `Mainline/UnitFrame.lua` con `PowerBarColor[token].atlasElementName`), sin teñir; los textos, `LeftText` y `RightText`
  con la fuente `TextStatusBarText` a 2 px de cada extremo (`AlternatePowerBarBase.xml`); y, como el texto de estado
  "ambos" de `TextStatusBar.lua`, el % solo en el maná (energía e ira: solo el valor). Fondo negro y un borde negro de
  1 px. Si el cliente no tiene la textura (`C_Texture.GetAtlasInfo`), la barra lisa teñida de antes.
- `PowerBars.TYPES` gana `atlasElement` y `percent`; `bar.text` pasa a `bar.leftText` (el %) y `bar.rightText` (el
  valor); `WriteText(texto, parts, argumento)` escribe cada uno con el mismo paso de `string.format` a
  `SetFormattedText`. El mundo falso tiene `C_Texture.GetAtlasInfo` con esas tres texturas, y los textos falsos
  recuerdan su plantilla de fuente. Seis pruebas nuevas o cambiadas (fallan con el código anterior). 1004 pruebas OK.
  Checklist 68.

### 2026-12-10 — Recursos: la barra dentro del marco de jugador (rama `claude/power-bars-border`, PR #25)

- Primero (mismo día): un marco dorado de colores medidos en una captura en vez del borde negro de 1 px de la PR #24
  ("ese shadow negro"). Al usuario no le gustó: lo quería "como una continuación del original", sin que pareciera de un
  addon.
- Ahora se hace como Blizzard hace su tercera barra (`AlternatePowerBar`, que en Forever no sale nunca: solo la piden
  recursos que vanilla no tiene), sin usarla (tocar su tabla o llamar a su código desde un addon contaminaría el marco
  de jugador, que es seguro). Mientras se ve la barra: `FrameTexture` escondida y `AlternatePowerFrameTexture`
  (`UI-HUD-UnitFrame-Player-PortraitOn-ClassResource`) a la vista, el destello de combate con su versión
  `-ClassResource-InCombat` (`Camelot/PlayerFrame.lua`), la máscara de la barra de recurso en `Unit_BarMask` y
  `PlayerBottomManagedFrameContainer` 10 px más abajo (+15 en vez de +25). Al esconderse, todo como lo deja Blizzard; un
  gancho de `PlayerFrame_ToPlayerArt` lo vuelve a cambiar si Blizzard rehace su marco. Lo de Blizzard no se toca nunca
  mientras la barra no se ve. Son texturas y un marco sin protección: también en combate.
- La barra va en el hueco de la tercera barra: 124 × 9 en x 87, y −73 (Blizzard la pone en 85 con su barra de recurso en
  85; Forever lleva esa barra a 87), con la máscara `UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask` a −2, +3, sin
  fondo propio (lo trae el marco). Sin alguna pieza o sin la textura del marco con tercera barra, la barra va igual en
  su sitio con un fondo oscuro y no se toca nada de Blizzard (`/ars diag` lo dice).
- Solo cabe una barra: sale la primera que toca (maná, energía, ira). Fuera el alto y la posición (X e Y) de la pestaña:
  el apartado `power` pasa a la versión 2, con una migración que los quita de los perfiles guardados.
- `tests/lib/player_frame.lua` (nuevo): el marco de jugador de Forever con esas piezas, para las pruebas de Recursos y el
  mundo falso. Los marcos falsos tienen máscaras y recuerdan si una textura toma el tamaño de su atlas. 1005 pruebas OK.
  Checklist 69.

### 2026-12-10 — Grupos: filtrar Buscar grupo por clase (rama `claude/group-finder-filter`, PR #23)

- Petición: "intento ser el único druida en los grupos y tengo que buscar cuáles no tienen druida". El usuario eligió:
  ocultar o marcar, a elegir; los controles en la ventana de Buscar grupo y también en `/ars`; grupos y jugadores
  sueltos (nunca tu propia entrada); un módulo nuevo. Diseño: `docs/superpowers/specs/2026-12-10-arsilus-groups-design.md`.
- Forever (tipo de juego `camelot`) carga `Blizzard_GroupFinder_VanillaStyle` (LoadOnDemand), no `Blizzard_GroupFinder`.
  `LFGBrowseFrame:UpdateResultList()` pide `C_LFGList.GetFilteredSearchResults()`, la ordena con la global
  `LFGBrowseUtil_SortSearchResults(resultados)` y pinta cada fila con `LFGBrowseSearchEntry_Update(fila)`.
  `GetSearchResultInfo` (`numMembers`, `hasSelf`) y `GetSearchResultPlayerInfo` (`classFilename`) llevan
  `SecretInChatMessagingLockdown`: en mazmorras, bandas, encuentros y partidas PvP llegan secretas.
- `Arsilus_Groups` (séptimo addon, "Grupos"): apartado `groups` en los perfiles (`finder`: `filter`, `class` = `PLAYER`
  o una de las nueve clases, `mode` = `HIDE`/`MARK`; de serie apagado, tu clase y ocultar).
  - `Frames/GroupFinder.lua`: con `ADDON_LOADED` del de Blizzard (o en `READY` si ya está), `hooksecurefunc` de las dos
    globales con `ns.ProtectOnce`. Ocultar quita de la tabla de Blizzard, en su sitio, las entradas con la clase
    (como PremadeGroupsFilter); marcar atenúa la fila (0,45) y le pone el icono de la clase
    (`groupfinder-icon-class-<clase>`). Una entrada secreta se queda como está y se cuenta como sin leer.
  - `UI/FinderBar.lua`: barra debajo de `LFGBrowseFrame` ("Sin [clase]", Ocultar | Marcar y el recuento);
    `UI/TabGroups.lua`: pestaña "Buscar grupo"; línea en `/ars diag`.
- Núcleo: `Database.RemoveUnknownFields` (antes solo en `Arsilus_Power`) quita las claves que no están en los valores
  de serie; lo usan Recursos y Grupos.
- Las listas de siete carpetas: check.lua, `tests/lib/loader.lua`, `saved_data.lua` y `game_world.lua` (con
  `tests/lib/group_finder_world.lua`: `C_AddOns`, `C_LFGList` y la ventana de Blizzard que se carga a mitad de sesión),
  los scripts de empaquetado y enlace, `build.py` (icono `groups`), el README y el workflow de release.
- Con el grupo Grupos (seis grupos y catorce pestañas), las pestañas de la barra lateral de `/ars` miden 27 px.
- Sin probar en el juego: que reescribir la lista de Blizzard no deje taint al apuntarse o invitar. Checklist 67.
- Instalada con el juego abierto (`Arsilus`, `Arsilus_Power` y `Arsilus_Groups` nuevo): hay que cerrar y abrir el juego. Copias
  anteriores: `Interface\Arsilus-backup-2026-12-10-groups` e `Interface\Arsilus_Power-backup-2026-12-10-groups`.
- Tras fusionar `main` con las PR #24 y #25 (otras sesiones instalaron después su `Arsilus_Power` y un `Widgets.lua` de la
  rama `claude/buffs-tab-layout`), solo se volvió a copiar `Arsilus_Power/Core/Database.lua` de esta rama. Copia anterior:
  `Interface\Arsilus_Power-Database.lua.backup-2026-12-10-groups2`.

### 2026-12-10 — Textos de las opciones que se pisaban (rama `claude/buffs-tab-layout`)

- Queja (captura de Curación → Buffs en español): "Colorear la barra de quien no tenga un buff (fuera de combate)" se
  montaba sobre la nota de la derecha, y la casilla "Fuera de combate, cualquier clic pone el buff…" sobre la última
  línea de la nota.
- Causas: la etiqueta de una casilla no tenía ancho (sale entera en una línea, pase por donde pase); y la nota estaba
  anclada por dos puntos (`TOPLEFT` y `RIGHT` del panel), así que su alto no era el de sus líneas y lo anclado a su
  borde de abajo quedaba encima del texto. Lo mismo en Debuffs (la casilla de quitar debuffs debajo de la columna de
  la derecha, en x = 300) y en recuadros de 240 px (Recursos: "Barras suaves…"; Bolsas: dos casillas que se salían).
- Arreglo en el núcleo (`UI/Widgets.lua`):
  - `Widgets.Note(padre, texto, ancho)`: nota con ancho propio y un solo punto; su alto es el de sus líneas.
  - Las casillas tienen `FitWidth(ancho)` (parten su texto) y `RowHeight(mínimo)`; los deslizadores parten su texto
    antes del número (`SLIDER_VALUE_SPACE`). `Widgets.Stack(…, ancho)` y `Section` ajustan las casillas a su ancho y
    bajan lo que ocupen sus líneas de más (`ExtraLinesHeight`, con `GetNumLines`, que existe en Forever): lo que cabe
    en una línea queda donde estaba. Los campos propios se leen con `rawget`.
- Buffs: dos columnas (`Widgets.Stack` con ancho: 310 a la izquierda, la derecha desde x = 330 hasta el borde), la
  nota mide su alto y empuja lo de debajo, y la lista empieza debajo de la columna más larga (título y "Añadir" en la
  misma línea, filas de 25 px: las 12 caben). Debuffs: columna de 290 px y los tipos debajo de ella. Clics: su nota
  también con `Widgets.Note`. Ningún texto cambia (otras sesiones tocan los de Buffs).
- Pruebas: los textos falsos miden líneas y alto con su ancho (`GetNumLines`/`GetStringHeight` en `fake_frames`, unos
  6,6 px por letra a 12 px y 5,2 a 10). `tests/healing/test_tab_layout.lua` abre Buffs y Debuffs en el mundo de punta a
  punta en inglés y en español y comprueba anchos, que cada fila empiece debajo de la anterior y que la lista quepa;
  falla con el código anterior. 1007 pruebas OK. Checklist 70.
- Fuera de esto: en el mundo de punta a punta, la pestaña Aspecto falla al construirse (`Preview.lua:108`,
  `AbbreviateLargeNumbers` no está en el mundo falso); la prueba nueva solo mira los fallos de su pestaña.

### 2026-12-10 — Recursos: varias barras, una debajo de otra (rama `claude/power-bars-stack`)

- Queja del usuario con la PR #25 instalada (captura de la pestaña Recursos con las tres en "Siempre"): en forma normal
  solo salía el maná (repetido debajo del suyo) y ni la energía ni la ira; quiere que salgan "una debajo de otra".
- La primera barra que toca sigue dentro del marco, en el hueco de la tercera barra. Las demás van debajo del marco, en
  el X de la tercera barra: la primera 1 px por debajo de donde Blizzard pone los puntos de combo con tercera barra
  (+15 respecto al pie de `PlayerFrame`, donde acaba el marco) y cada una 1 px debajo de la anterior, con el hueco oscuro
  propio (ahí no hay marco que lo traiga). Los puntos de combo bajan debajo de la última (`PowerBars.ComboY`), también
  tras `PlayerFrame_ToPlayerArt`. Cada barra recuerda su sitio (`bar.slot`) y solo se vuelve a anclar si cambia.
- `PowerBars.Pick` devuelve la lista de las que se ven; `shown[clave]` es su sitio. Prueba nueva (falla con el código
  anterior) y tres que vuelven a esperar varias barras. Checklist 72; la nota de la pestaña ya no dice que solo cabe una.
- Con el maná en "Siempre" en forma normal, el maná sale también como tercera barra, repetido: es lo que pide esa opción.
- Las pruebas de Recursos que fallaban a ratos en el CI (PR #20 y #27, en local nunca): era el compilador JIT del
  LuaJIT 2.1.0-beta3 de Debian (la imagen de `tools/Dockerfile`). Reproducido en esa imagen: 10 de 80 pasadas fallaban,
  siempre un aviso de "player" que no llegaba al marco apuntado para "player" (`Wants` del mundo falso daba falso), y
  ninguna con `-joff`. `tests/run.lua` apaga el JIT (`jit.off()`), como el Lua del cliente, que no lo tiene: 0 de 40
  con todas las pruebas.

### 2026-12-10 — Curación: el clic selecciona aunque el compañero esté fuera de alcance (rama `claude/target-out-of-range`, PR #27)

- Petición: "si hago click en un pj me lo haga target aunque no esté a mi rango". El usuario tiene "Seleccionar al
  lanzar" y "Evitar el cursor azul" en sus tres perfiles; confirmó que dentro de alcance el clic sí selecciona y fuera
  no, y que quiere el "Fuera de alcance" y además que lo seleccione.
- Cómo era: con esas opciones, cada clic de hechizo es la macro `/target [@mouseover]` + `/cast [@mouseover] …`
  (+ `/stopspelltarget`). El `/target` de Forever (`SlashCommands.lua`) es `TargetUnit(unidad)` sin mirar el alcance,
  así que lo que falla fuera de alcance es la unidad `mouseover` de la barra (sin confirmar en el juego por qué).
  Los clics de buff (`MissingBuffs.BuffMacro`) ni siquiera llevaban `/target`.
- Arreglo, el patrón de HealBot para Forever (`HealBot_Action.lua:5970`: `/target party1` y `/cast [@party1]`, con el
  token de la barra, sin ratón):
  - `ClickCast` guarda las macros apuntando a `[@mouseover]` (lo que copia la cabecera) y cada barra las lleva con su
    unidad (`ClickCast.ForUnit`, al escribirlas fuera de combate). El atributo `arsilus-unit-macros` dice cuáles son
    del módulo: la macro propia del jugador (clic "Macro") no se toca.
  - La cabecera cambia la unidad de una barra también en combate: cada barra lleva `SecureHandlerAttributeTemplate`
    y el fragmento seguro `ClickCast.UNIT_SNIPPET` en `_onattributechanged`, que con cada `unit` nuevo reescribe esas
    macros (`gmatch`/`gsub`, del entorno restringido de Forever). El código restringido de `initialConfigFunction`
    no puede poner atributos con "_": se los copia la cabecera con `_initialAttributeNames` /
    `_initialAttribute-_onattributechanged` (`SecureGroupHeaders.lua` de Forever), antes de darles unidad. Objetivo
    y foco lo llevan desde `Headers:CreateSingle`. Si el fragmento fallara en el juego, las macros se quedan con
    `[@mouseover]` (como antes).
  - Clics de buff: `MissingBuffs` da hechizos (`BuffSpellFor`, `GroupSpellFor`, `NativeSpells`) y
    `ClickCast:SetBuffSpells` arma la macro con las opciones de clic (seleccionan y evitan el cursor azul como los
    demás). `DispelOverride.BuffFor` se quita: el override de buff usa `MissingBuffs.BuffSpellFor`.
- Pruebas: `Stubs.RunRestricted` ejecuta un fragmento seguro con solo las funciones del entorno restringido y un asa
  que no toca atributos con "_"; los marcos falsos con `SecureHandlerAttributeTemplate` lo ejecutan con cada atributo
  y las cabeceras falsas copian `_initialAttributeNames`. Pruebas nuevas en `test_click_cast.lua` y una de punta a
  punta en `test_load_all.lua` (fallan con el código anterior). 1011 pruebas OK. Checklist 71 (67, 69 y 70 son de
  las PR #23, #25 y #26).

### 2026-12-10 — Resucitar a quien ya liberó el espíritu (rama `claude/ghost-resurrect`)

- Queja: con HealBot, un clic sobre la barra de un compañero que había liberado el espíritu lo resucitaba; con
  Arsilus, el clic de resucitar ("cualquier clic sobre alguien muerto lo resucita", el druida con Revivir) no salía.
- Lo que encaja (sin confirmar en el juego): `UnitIsDeadOrGhost` ya cuenta a los fantasmas, no es secreta en Forever, y
  el override de clics solo mira `healsilusState == "DEAD"`. Pero ser fantasma es una **bandera de jugador**: al
  liberar, la vida del compañero llega antes que ella (`UNIT_HEALTH` lo lee vivo un momento y el override se quita) y
  la bandera llega con `PLAYER_FLAGS_CHANGED`, que la barra no escuchaba: se quedaba "viva" y sin el clic de resucitar
  hasta otro aviso. Los marcos de banda de Blizzard de Forever releen su texto de muerto justo con ese aviso
  (`CompactUnitFrame.lua`, `RegisterUnitEvent("PLAYER_FLAGS_CHANGED", …)`); el marco de grupo y HealBot lo miran en un
  repaso continuo (HealBot, cada 0,5–2 s, y decide el clic en su PreClick). El juego deja resucitar a un fantasma desde
  su marco (el `ResurrectableIndicator` del marco de grupo sale con muerto o fantasma).
- Arreglo: `PLAYER_FLAGS_CHANGED` entre los avisos de cada barra (`RegisterUnitEvent` con su unidad) y con el mismo
  manejo que `UNIT_FLAGS` (`UpdateStatusEvent`: solo hace algo si cambia el estado, así que ausente o no molestar no
  cuestan nada). Al volver a estar muerta, la barra pide el override (`DispelOverride:MarkDirty`) y recupera el clic de
  resucitar. El mundo falso de las pruebas conoce el aviso (`FOREVER_EVENTS`). Prueba nueva, que falla sin el cambio.
  1016 pruebas OK (con `main` fusionado). Checklist 73.
- No choca con la PR #27 (macros con el token de la barra): esa no toca `UnitButton.lua`.
- PR #28. Instalada (solo `Arsilus_Healing/Frames/UnitButton.lua`: la copia instalada lleva ficheros de las PR #26 y
  #27), basta `/reload`. Copia anterior: `Interface\Arsilus_Healing-backup-2026-12-10-ghost`.

### 2026-12-10 — Release 0.2.1 (rama `claude/release-0.2.1`)

- El usuario pidió una release "con todo esto". Se fusionaron en `main` (squash) la #25, la #26, la #29, la #27 y la
  #28, cada una con `main` dentro y su CI en verde; solo chocaban CLAUDE.md y la checklist. La #23 (Grupos) no entra.
- Versión 0.2.1 en las seis TOC y en `Arsilus/Core/Init.lua`, notas en `docs/releases/v0.2.1.md`. Ningún TOC tiene
  ficheros nuevos desde la 0.2.0: con el juego abierto basta `/reload`.

### 2026-12-10 — Release 0.2.2 (rama `claude/release-0.2.2`)

- Tras publicar la 0.2.1, el usuario pidió meter la PR #23 (Grupos) en una release. Al instalar la 0.2.1 se había
  apartado `AddOns\Arsilus_Groups` (a `Interface\Arsilus_Groups-aside-2026-12-10-release021`): llamaba a
  `Database.RemoveUnknownFields`, que solo tenía el núcleo de su rama.
- La #23 con `main` dentro (choques en CLAUDE.md y en la versión de `Arsilus/Core/Init.lua`), CI en verde y fusionada
  con squash. Versión 0.2.2 en las siete TOC y en `Arsilus/Core/Init.lua`, notas en `docs/releases/v0.2.2.md`. Hay una
  carpeta nueva: hay que cerrar y abrir el juego.

### 2026-12-10 — Clics: ver el rango y elegirlo según el nivel del objetivo (rama `claude/click-ranks`)

- Petición (captura de Curación → Clics): "necesito saber qué rango tengo, que voy a curar a low levels". Y luego:
  que el hechizo se lance según el nivel del objetivo. El usuario eligió una marca y un tooltip en cada casilla, el
  rango por nivel como opción de cada hechizo y la regla "el rango de alguien de su nivel".
- Cómo era: el menú de la casilla ya tenía un submenú de rangos (`binding.rank`, `/cast Nombre(Rango 3)`), pero la
  casilla corta el texto ("Recrecimiento…") y no decía qué rango lanza. Además arrastrar un rango concreto desde el
  libro (Forever tiene "Ver todos los rangos") guardaba solo su ID y lanzaba el más alto.
- Pestaña: `TabClicks.RankBadge` ("máx", "R3", "auto") en una marca dorada a la derecha de la casilla, que no se
  corta; tooltip (`TabClicks.TooltipLines`) con cómo elige el rango y cada rango con su nivel; el submenú de cada
  hechizo gana "Según el nivel del objetivo" y el nivel de cada rango; arrastrar un rango que no es el más alto lo
  deja fijo. Buffs y Debuffs nombran el clic con su rango (`TabClicks.Label`). Fuera `L.BINDING_RANK`.
- Rango por nivel (`binding.byLevel`, no junto a `rank`): `Spells` guarda el nivel de cada rango
  (`C_Spell.GetSpellLevelLearned`) y `RankForLevel` da el más alto que se aprende a ese nivel o antes (el más alto se
  lanza por el nombre; sin nivel, secreto o sin el nivel de algún rango, también). `ClickCast`: la lista de atributos
  lleva el más alto (lo que copia la cabecera) y cada barra escribe el de su unidad (`ApplyToButton`/`WriteRanks`,
  `healsilusRankValues`: solo lo que cambia); `UpdateRanks` al cambiar la barra de unidad o de persona (`RefreshUnit`,
  objetivo y foco) y `UNIT_LEVEL`, por `ns.CombatQueue`. En combate el fragmento seguro solo cambia la unidad (el
  entorno restringido de Forever no tiene `UnitLevel`): una barra que pasa a otra persona sigue con su rango hasta
  salir. La huella de la lista marca los clics por nivel. El mundo falso tiene `UnitLevel`,
  `C_Spell.GetSpellLevelLearned` y `UNIT_LEVEL`. Checklist 74.
- PR #32. Instalada (`AddOns\Arsilus_Healing` con `robocopy /MIR`; lo instalado era lo de `main`), sin ficheros nuevos
  en el TOC: basta `/reload`. Copia anterior: `Interface\Arsilus_Healing-backup-2026-12-10-clickranks`. Sin probar en
  el juego.

### 2026-12-10 — Bolsas: se ve cuándo está encendido el modo vender (rama `claude/sell-mode-visible`)

- Queja (captura con el estilo vanilla): con el botón del modo vender pulsado no se sabe si el modo está encendido; el
  cursor sigue siendo la mano.
- Causas: el botón encendido se pintaba con la variante `primary`, que el estilo vanilla no distingue de la normal (su
  `PaintButton` solo mira pulsado y elegido); y la capa de cada objeto (`ItemButton.AddMarker`) no cambiaba el cursor.
  Además, la plantilla de Blizzard deja el cursor de serie al entrar y cada vez que GameTooltip pone al día su tooltip
  (`UpdateTooltip` = `ContainerFrameItemButtonMixin:OnUpdate`, `ResetCursor` si no hay mercader ni hechizo esperando).
- Arreglo: el botón encendido va con `SetSelected` (plano: verde como antes; vanilla: `UI-Panel-Button-Down` y brillo
  fijo). Con el ratón en la capa, el cursor de comprar y vender del mercader (`SetCursor("BUY_CURSOR")`, el que usa
  `MerchantFrame` de Forever; `ItemButton.SELL_CURSOR`), también detrás de cada `UpdateTooltip` (`hooksecurefunc` del
  botón); con un hechizo esperando objetivo (`SpellIsTargeting`), el del hechizo. Apagar el modo con el ratón encima
  deja el cursor de serie.
- Pruebas: el mundo de las bolsas tiene `SetCursor`, `ResetCursor` y `SpellIsTargeting` (`world.cursor`,
  `world.spellTargeting`), y el botón falso de la plantilla, su `UpdateTooltip` y su `OnLeave`, que dejan el cursor de
  serie como en Forever. Dos pruebas nuevas en `tests/bags/test_junk.lua` (fallan con el código anterior). 1049 pruebas
  OK. Checklist 75 (el 74 es de la PR #32).

### 2026-12-11 — Curación: fuera de alcance, el clic no lanza sobre ti (rama `claude/no-self-cast-out-of-range`, PR #34)

- Síntoma, con la PR #27 (0.2.2) y "Seleccionar al lanzar": el clic sobre alguien fuera de alcance lo selecciona, pero
  el hechizo cae sobre el propio jugador. El usuario quiere "Fuera de alcance" y que no se lance nada.
- La macro era `/target [@party3]` + `/cast [@party3] hechizo` (+ `/stopspelltarget`). El `/cast` de Forever
  (`SlashCommands.lua`) es `CastSpellByName(hechizo, unidad)`; con la unidad escrita y fuera de alcance, el juego la
  cambia por ti (lanzamiento automático sobre uno mismo, `autoSelfCast`, de serie encendido; el usuario no lo tiene
  en `Config.wtf`). Visto por lo que pasa en el juego, no hay documentación de ese paso. HealBot para Forever
  (`HealBot_Action.lua:5964`) escribe `[@unidad,help]`, que fuera de alcance sigue valiendo y no lo evitaría.
- Arreglo: `ClickCast.SpellMacro` con "Seleccionar al lanzar" escribe `/cast hechizo` sin unidad, detrás del `/target`:
  lanza sobre el objetivo que acaba de seleccionar, como un botón de la barra de acción con un aliado fuera de alcance
  ("Fuera de alcance"). Vale para los clics de hechizo, los de buff y el override. `UNIT_SNIPPET` y `ForUnit` solo
  reescriben el `/target`. Sin "Seleccionar al lanzar" el `/cast` sigue con la unidad (no se puede lanzar sobre el
  objetivo sin cambiarlo).
- Prueba nueva "selects someone out of range and says out of range instead of casting on you" (`RunClick` imita lo
  que hace el juego con cada línea; falla con el código anterior). 1048 pruebas OK. Checklist 76.
- Instalada sin `/MIR` (ver "Estado actual"), basta `/reload`.
### 2026-12-11 — Buffs de otro rango que salían como que faltaban (rama `claude/buff-more-powerful`)

- Queja: "lo del hechizo más poderoso no está arreglado" (la PR #15 solo cubría el tiempo que queda). En la captura, en
  mazmorra, las barras de "Mala" salían del color del aviso con el icono de Espinas. El usuario vigila Espinas para todos
  y tiene el override de buff, así que el clic lanzaba Espinas y el juego decía "Ya está activo un hechizo más poderoso".
- Datos: en la base de datos de Forever (wago.tools, producto `wowf`), todas las Thorns se llaman "Espinas" en esES. El
  `/run` del usuario con el objetivo listó "Espinas 9910 party2": la llevaba, de rango 6 y de otro druida. Arsilus la
  buscaba con `GetAuraDataBySpellName(unidad, "Espinas")`, y lo que encaja es que esa búsqueda solo da con el aura del
  hechizo que tú conoces con ese nombre (no quedó confirmado: falta la salida del segundo `/run`).
- Arreglo: `MissingBuffs.ReadPresent` recorre los buffs de la unidad (`GetAuraDataByIndex`, "HELPFUL") y los apunta por
  nombre en minúsculas (`NameKey`), como HealBot (`Healbot_Aura.lua`, `PlayerBuffs[nombre]`). Vale cualquier rango o
  versión, sea de quien sea. El tiempo que queda solo cuenta para lo tuyo (`Counts`, lo de la PR #15). Las minúsculas
  son porque la Marca tiene en esES "Marca de lo salvaje" (1126…9885) y "Marca de lo Salvaje" (1291335 y 1310503, de
  Forever). Si el nombre de un aura es secreto, se salta; si el aura entera es secreta, queda lo de antes (SECRET).
  `CanRead`, `ReadableWatched` y la línea de APIs de `/ars diag` miran ahora `GetAuraDataByIndex`.
- Pruebas: en el juego falso, `GetAuraDataBySpellName` solo encuentra el ID que conoces (así fallan con el código
  anterior la nueva y la de la PR #15) y `GetAuraDataByIndex` da los buffs en orden. Tres pruebas nuevas: otro rango,
  mayúsculas y nombre secreto. 1050 pruebas OK. Checklist 77 (74 a 76 son de las PR #32 a #34).

### 2026-12-11 — GearScore y nivel de objeto medio: módulo nuevo Arsilus_GearScore (rama `claude/arsilus-gearscore`)

- Petición: "¿podríamos meter también módulo de gear score? Sería posible que te diga tanto GS como item level". El
  usuario eligió verlo en los cuatro sitios (tooltip de jugadores y de objetos, hoja de personaje y ventana de
  inspeccionar), que Arsilus sustituya a `Gearscore_Forever` y nada en las barras de curación. Diseño:
  `docs/superpowers/specs/2026-12-11-arsilus-gearscore-design.md` (fórmula, de dónde sale y APIs de Forever).
- Fórmula de GearScoreLite, la misma que `Gearscore_Forever` 1.4.1 (`Modules/Score.lua`, comparada objeto a objeto: 26
  iguales): `floor((ilvl - A) / B × peso del hueco × 1,8618 × escala de calidad)`, legendario y artefacto como épico
  ×1,3, reliquia como raro, pobre y común como poco común ×0,005; tablas por debajo de 100, "medias" y altas; el
  cazador ×0,3164 en armas cuerpo a cuerpo y ×5,3224 en la de distancia; sin camisa ni tabardo. Colores de 200 en 200
  (gris, blanco, verde, azul, morado, naranja), naranja desde 1200 (sin el rosa de Gearscore_Forever).
- `Arsilus_GearScore` (octavo addon): apartado `gearscore` (`gear`: `players`, `items`, `character`, `inspect`,
  `itemLevel`, `autoInspect`, todo encendido de serie).
  - `Core/Score.lua`: GS de un objeto y de una unidad (`complete` falso si falta algún objeto por cargar: se pide con
    `C_Item.RequestLoadItemDataByID`); iLvl medio del cliente (`GetAverageItemLevel` para ti,
    `C_PaperDollInfo.GetInspectItemLevel` para el inspeccionado) o, si no da nada, la media de lo equipado.
  - `Core/Inspect.lua`: `NotifyInspect` a quien pasa por el tooltip (fuera de combate, una cada 1,5 s, nunca con la
    ventana de inspeccionar de Blizzard abierta, caduca a los 3 s), `INSPECT_READY` (también las de Blizzard), relee
    cada 0,4 s hasta 8 veces si falta algún objeto, `ClearInspectPlayer` solo si la ventana de Blizzard no lo usa.
    Recuerda por GUID 5 minutos. Con el GUID secreto (mazmorras, bandas, PvP) no se recuerda ni se pide nada.
  - `Frames/Tooltips.lua`: `TooltipDataProcessor.AddTooltipPostCall` de unidad y de objeto; la línea de otro jugador se
    añade al tooltip abierto cuando llega su inspección, una vez (`OnTooltipCleared`).
  - `Frames/PaperDoll.lua`: "GS N" e "iLvl N" a la izquierda de la casilla del arma en `CharacterFrame` y en
    `InspectFrame` (`Blizzard_InspectUI`, a demanda: con `ADDON_LOADED` o en `READY` si ya estaba).
  - Pestaña GearScore, interruptor por personaje (al momento, también en combate), línea en `/ars diag`.
- Las listas de ocho carpetas: check.lua, `tests/lib/loader.lua`, `saved_data.lua` y `game_world.lua` (con
  `tests/lib/gearscore_world.lua`), los scripts de empaquetado y enlace, `build.py` (icono `gearscore`), el README y el
  workflow de release. Con el grupo GearScore (siete grupos y quince pestañas), las pestañas de `/ars` miden 23 px.
- 1111 pruebas OK. Checklist 78 (del 74 al 77 son de otras PR).

### 2026-12-11 — Release 0.3.0 (rama `claude/release-0.3.0`)

- El usuario pidió "junta todas las ramas, haz release". Se fusionaron en `main` una a una (squash) las PR #32 a #36,
  cada una con `main` dentro y su CI en verde. Solo chocaban CLAUDE.md y la checklist (se juntan los dos lados, primero
  lo de `main`), salvo una prueba de la #32 ("puts the rank inside the macro aimed at the bar's unit"), que esperaba
  `/cast [@party3] …` con "Seleccionar al lanzar": desde la #34 ese `/cast` va sin unidad, y la prueba espera ahora eso.
- Versión 0.3.0 (lleva un módulo nuevo) en las ocho TOC y en `Arsilus/Core/Init.lua`, notas en `docs/releases/v0.3.0.md`.
  Hay una carpeta nueva: hay que cerrar y abrir el juego.

### 2026-12-12 — GearScore en el tooltip de las barras de curación (rama `claude/gearscore-healing-tooltip`, PR #38)

- Fallo en el juego con la 0.3.0: "si paso el ratón por encima de alguien en el módulo de healing no veo el GS, pero si
  paso el ratón encima de un PJ sí me sale".
- La barra pone su tooltip con `GameTooltip_SetDefaultAnchor(GameTooltip, barra)` + `GameTooltip:SetUnit(unidad)`
  (`UnitButton:ShowTooltip`), que sí pasa por `TooltipDataProcessor`. Pero en Forever `GameTooltip:GetUnit()` es
  `TooltipUtil.GetDisplayedUnit`: `UnitTokenFromGUID(tooltipData.guid)`, no la unidad que se le dio. GearScore solo
  miraba eso y, sin unidad, no hacía nada (ni lo recordado de ese jugador). Lo que encaja, sin confirmar en el juego:
  ahí `UnitTokenFromGUID` no da unidad. Otros addons (RaiderIO) hacen lo mismo que el arreglo: la unidad del marco
  dueño del tooltip y después "mouseover".
- Arreglo, todo en `Arsilus_GearScore` (ningún módulo usa otro):
  - `Tooltips.UnitOf(tooltip, guid)`: la de `GetUnit`; si no, la del marco dueño (`GetOwner`, su atributo "unit" o su
    campo `unit`: las barras de curación y los marcos de grupo) y después "mouseover", las dos solo si su GUID es el del
    aviso (`data.guid`, `Tooltips.GuidOf`). Sin unidad, lo recordado de ese GUID sale igual (sin inspeccionar).
  - `Inspect.UNITS` gana `party1..4` y `raid1..40`: una inspección que llega con la petición ya caducada se lee igual.
  - `/ars diag`, línea nueva "GearScore, de dónde sale el jugador de cada tooltip" (`Tooltips.counts`: del tooltip, del
    marco, del ratón, solo su GUID, nada legible). Si vuelve a fallar, pedir esa línea antes de tocar nada.
- Pruebas: el `GetUnit` falso da nombre, unidad y GUID como el de Forever, con `world.tokenless` sin unidad; el mundo
  tiene `GetOwner`, `SetUnit` y `GameTooltip_SetDefaultAnchor` (`Blizzard_SharedXML/SharedTooltipTemplates.lua`).
  Pruebas nuevas en `test_tooltips`, `test_inspect`, `test_gearscore_diagnostics` y una de punta a punta en
  `test_load_all` que pasa el ratón por la barra `HealsilusUnit_target`; fallan sin el arreglo. 1142 pruebas OK.
  Checklist 79.

### 2026-12-12 — GearScore en el tooltip de comparación, "Equipado" (misma rama, PR #38)

- Petición (captura): el tooltip del objeto de las bolsas llevaba "GearScore 45 · iLvl 59", pero el de al lado,
  "Equipado: …", nada.
- Causa (rama `forever`): `TooltipComparisonManager:SetItemTooltip` rellena `ShoppingTooltip1/2`
  (`Mainline/GameTooltip.xml`; con un enlace del chat, `ItemRefShoppingTooltip1/2` de `Mainline/ItemRef.xml`) con
  `ProcessInfo`, que sí pasa por las llamadas de después de `TooltipDataProcessor`. Las cortaba `Tooltips:OnItem`, que solo
  aceptaba `GameTooltip` e `ItemRefTooltip`. Además, esos tooltips (`ShoppingTooltipTemplate`) solo llevan
  `TooltipDataHandlerMixin`: no tienen `GetItem` (es de `GameTooltipDataMixin`), y llamarlo fallaría.
- Arreglo: `Tooltips.ITEM_TOOLTIPS` (los seis, por su nombre global) y `Tooltips.ShowsItems`. `Tooltips.ItemOf` usa
  `GetItem` solo si el tooltip lo lleva (`rawget`: el mixin va copiado en el tooltip) y, si no, lo que trae el aviso como
  `TooltipUtil.GetDisplayedItem`: el enlace de su GUID (`C_Item.GetItemLinkByGUID`), su `hyperlink` y por último su número.
- Pruebas: el mundo falso tiene los cuatro tooltips de comparación sin `GetItem` ni `GetUnit`, `C_Item.GetItemLinkByGUID`
  y `world:CompareItem` (datos con número y GUID, como `C_TooltipInfo.GetItemByGUID`). Dos pruebas nuevas en
  `test_tooltips` (fallan sin el arreglo). 1144 pruebas OK. Checklist 80.

### 2026-12-12 — GearScore: menos espera al pasar el ratón por la gente (misma rama, PR #38)

- Petición: el GS tarda en salir al pasar el ratón por encima de la gente.
- De dónde salía la espera (en el código, no medido en el juego):
  - una petición que llegaba con la cola ocupada (otra hace menos de 1,5 s, o otra esperando su `INSPECT_READY` o sus
    objetos) se descartaba sin más: pasando de uno a otro, el siguiente no se inspeccionaba nunca hasta salir y volver
    a entrar con el ratón;
  - con objetos sin cargar, la petición seguía ocupando la cola y se releía a saltos de 0,4 s (hasta 8 veces), aunque
    el objeto llegara antes;
  - la ida y vuelta `NotifyInspect` → `INSPECT_READY` (lo que tarde el servidor) y el límite de 1,5 s entre peticiones,
    que se deja como está;
  - repintar el tooltip abierto ya era al momento (`Tooltips:Inspected` + `Show`).
- Arreglo (`Core/Inspect.lua` y `Frames/Tooltips.lua`):
  - cola: con la cola ocupada, el último señalado (`Inspect.wanted`) se pide en cuanto quede libre (`Inspect:Pump`,
    con un reloj `Schedule`; también al acabar una lectura y al caducar una petición), nunca en combate ni con la ventana
    de Blizzard abierta;
  - objetos: mientras falta alguno, `GET_ITEM_INFO_RECEIVED` (escuchado solo entonces: con la subasta abierta llegan
    cientos) relee en el fotograma siguiente, una vez aunque lleguen muchos; los 0,4 s quedan de reserva y el límite
    pasa de 8 lecturas a 3,2 s (`MAX_WAIT_SECONDS`);
  - grupo: con la cola libre, fuera de combate y "inspeccionar solo" encendido, se va pidiendo a los del grupo o la
    banda a la vista y conectados de los que no se sabe nada reciente (`Inspect:Next`), al ritmo de 1,5 s, con
    `GROUP_ROSTER_UPDATE`, `READY`, `COMBAT_ENDED` y `SETTINGS_CHANGED`; a quien no contesta no se le vuelve a pedir en
    un minuto (`Inspect.failed`);
  - tooltip: mientras se espera, "GearScore: cargando…" en gris; al llegar, esa misma línea se reescribe
    (`Tooltips.WriteLine`, con `<tooltip>TextLeftN`/`TextRightN` de `SharedTooltipTemplates.xml`); sin respuesta, "sin
    datos";
  - `/ars diag`: "pedidas N (N tras esperar turno, N del grupo)".
- Pruebas: el mundo falso tiene `NumLines` y los textos de cada línea, `IsInRaid`/`IsInGroup` (`world.group`) y
  `UnitIsVisible`/`UnitIsConnected`. Pruebas nuevas en `test_inspect` (cola, objetos que llegan, grupo) y
  `test_tooltips` ("cargando…", el siguiente sin volver a pasar el ratón, "sin datos"); fallan sin el cambio. 1151
  pruebas OK. Checklist 81.
