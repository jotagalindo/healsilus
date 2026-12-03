# Healsilus — contexto para Claude

Este fichero lo carga cada conversación de Claude en este proyecto. **Mantenlo al día:** al terminar
cada tarea, añade en "Registro" qué se hizo, en qué rama o PR está y qué queda pendiente, y corrige
"Estado actual".

El usuario escribe en español: responde en español.

## Qué es

Addon de marcos de curación con click-casting, estilo HealBot, para **World of Warcraft: Forever**
(modo de época vanilla de Blizzard, nivel 60). Hecho desde cero, no es un fork de HealBot.
Repo: GitHub `jotagalindo/healsilus`. Versiones publicadas como beta (0.0.x, prerelease).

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
  sale en `/hs diag`.
- El bus `ns.Events` (Core/Events.lua) no protege a los receptores: si uno falla, los siguientes del
  mismo evento no se ejecutan. Lo crítico se escucha en un marco propio o protegido con `pcall`.
- Los receptores del bus van en el orden del TOC: un receptor no puede fiarse de un estado que cambia
  otro módulo en el mismo aviso. "¿En combate?" se lee siempre de `ns.CombatQueue:InCombat()`, que
  cambia antes de avisar `COMBAT_STARTED`/`COMBAT_ENDED`.
- De una unidad que no está a la vista (`UnitIsVisible` falso: lejos en un campo de batalla, otro mapa)
  no hay auras: `GetAuraDataBySpellName` devuelve nil aunque lleve el buff. Y en una banda el mismo token
  (`raid3`) es otra persona tras un `GROUP_ROSTER_UPDATE`: nada leído de un token vale tras ese aviso.
  `UnitGUID` puede llegar secreto en PvP (`UnitTokenPvPRestrictedForAddOns`): no sirve de identidad.

## Cómo se trabaja

- Comprobaciones (las mismas que el CI): `luajit tools/check.lua` (TOC, sintaxis, globales,
  abreviaturas prohibidas, traducciones) y `luajit tests/run.lua`. LuaJIT está instalado con scoop.
- Cada clave de `Locales/enUS.lua` tiene que estar en `Locales/esES.lua` y al revés.
- Prohibido abreviar nombres (`buf`, `len`, `cnt`, `tmp`, `val`, `idx`): lo comprueba check.lua.
- Comentarios del código en español; mensajes de commit en inglés (`fix: …`, `feat: …`).
- Diseño en `docs/superpowers/specs/`, pruebas en el juego en `docs/testing/in-game-checklist.md`
  (un apartado numerado por cambio), notas de release en `docs/releases/vX.Y.Z.md`.
- PR contra `main`: título en español; cuerpo con una línea en inglés y secciones en español
  ("Qué pasaba", "Arreglo", "Pruebas"...). El auto-merge está desactivado: se espera al CI y se hace
  `gh pr merge --squash` **solo cuando el usuario lo pide**.
- Release: al llegar a `main` una versión nueva del TOC (`## Version:`), el workflow `release.yml`
  crea la etiqueta y la release con el zip. Subir la versión = TOC + `Core/Init.lua` + notas.
- Las sesiones en worktrees (`.claude/worktrees/`) no pueden escribir en el checkout principal.

## Instalar en el juego

- **Cada arreglo se instala en el juego en cuanto está hecho**, sin esperar a que el usuario lo pida
  (lo pidió el 2026-12-02), y se le dice si basta `/reload` o hay que reiniciar el juego.
- `AddOns\Healsilus` es una **copia**, no el enlace (junction) al repo: los cambios del repo no llegan
  solos al juego. Suele ser una copia combinada (checkout principal + varios PR): se parchean solo los
  ficheros del arreglo, sin `/MIR` de una sola rama encima.
- Para instalar: copiar `Healsilus.toc` y las carpetas `Core Data Frames Auras UI Locales Media` con
  `robocopy <origen> "<AddOns>\Healsilus" /MIR`. Antes, copia de seguridad de la carpeta instalada.
- Con el juego abierto basta `/reload` si no hay ficheros nuevos en el TOC; si los hay, cerrar y abrir el juego.
- `AddOns\Healsilus_Bags` (módulo de bolsas) es otra carpeta copiada aparte, desde `Healsilus_Bags/` del repo
  (su TOC y `Core Frames UI Locales Media`). Una carpeta de addon nueva siempre pide cerrar y abrir el juego.
- Volver al enlace con el repo: borrar la copia y
  `cmd /c mklink /J "<AddOns>\Healsilus" "C:\Users\Jonás\Documents\Personal\repos\healsilus"`.

## Estado actual (2026-12-02)

- `main` = v0.0.5 (PR #4: pestaña Aggro, resucitar con un clic, maná más claro).
- Checkout principal en la rama `feat/click-resurrect` con **cambios sin commit** en 20 ficheros
  (pasada de rendimiento y arreglos: `Frames/NamePlateThreat.lua`, `UnitButton.lua`, `Curves.lua`,
  `ClickCast.lua`, `Auras/*`...). No los toques sin preguntar: son trabajo pendiente del usuario.
- **PR #5 abierto** (rama `claude/vibrant-pare-c61fa8`): amenaza en todas las placas de enemigo y
  `/hs diag` que las cuenta. Va contra `main` y chocará con los cambios sin commit de
  `Frames/NamePlateThreat.lua`. Al juntarlos, el reloj de la pasada de rendimiento (`SetTicking`) debe
  encenderse desde `OnCombatStarted` del módulo (marco propio), no desde el bus, y el `Tick` de esa
  pasada debe llevar el `Resync` de cada repaso (sin cortar cuando no hay placas vigiladas).
- **PR #6 abierto** (rama `claude/zealous-payne-d2ca96`, otra sesión): buffs que faltan en grupos de BG.
- **PR #10 abierto** (rama `claude/target-in-dungeon`, contra la rama del PR #7): "» Nombre" de a quién pega
  el mob también en mazmorras. Instalado en el juego.
- **PR #11 abierto** (rama `claude/bags-module`, contra `main`): módulo de bolsas `Healsilus_Bags`, addon
  aparte que depende de Healsilus. Instalado en el juego (`AddOns\Healsilus_Bags`). Ver el registro del 2026-12-03.
- **En el juego está instalada una copia combinada**: el checkout principal con sus cambios sin commit
  + todo el PR #5 (también el repaso de placas en cada vuelta del reloj y la línea nueva de `/hs diag`)
  + el PR #6. 399 pruebas OK. El usuario pidió borrar todas las copias de seguridad
  (`Interface\Healsilus-backup-*`, mandadas a la papelera de Windows): ahora solo existe la instalada.
- El usuario tiene tu % de amenaza en "encima del nivel" con fondo (perfil activo, `plates.threat`).
- **PR #7** (rama `claude/amenaza-mobs-sin-porcentaje`, sobre el PR #5): 0 % / 100 % en los mobs que
  pelean sin tenerte en su lista. Instalado en el juego encima de la copia combinada. Checklist apartado 35.
- Pendiente: que el usuario pruebe el apartado 33 de la checklist (3+ mobs pegándole y mobs que se suman
  a una pelea ya empezada: el % en todas las placas) y, si a algún mob nuevo le falta el %, pase las
  líneas "último combate" y "Placas que aparecieron a mitad del último combate" de `/hs diag`.
- **Arreglo de buffs que faltan en campos de batalla** (**PR #6**, rama `claude/zealous-payne-d2ca96`, contra
  `main`): ver Registro. Aplica limpio sobre los cambios sin commit salvo el final de
  `tests/test_missing_buffs.lua` y de la checklist (las dos tandas añaden cosas al final).
- **En el juego está instalada una copia combinada**: el checkout principal con sus cambios sin commit
  + todo el PR #5, incluido el arreglo del marco interior de las placas (conflictos resueltos, 397
  pruebas OK), **+ el código del PR #6** (aplicado limpio sobre esa copia; mismos ficheros, basta
  `/reload`). Copias de seguridad: sin el PR #6,
  `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\Healsilus-backup-2026-12-01-buffs`;
  la anterior a todo, `...\Interface\Healsilus-backup-2026-12-01`.
- El usuario tiene tu % de amenaza en "encima del nivel" con fondo (perfil activo, `plates.threat`).
- Pendiente: que el usuario pruebe el apartado 33 de la checklist (3+ mobs pegándole y mobs que se suman
  a una pelea ya empezada: el % en todas las placas) y pase la línea de placas de `/hs diag`.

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
- El zip de la release lleva `Healsilus/` y `Healsilus_Bags/`; los dos TOC deben tener la misma versión.
  `tools/link-addon.ps1` enlaza las dos carpetas. `tools/check.lua` revisa los dos addons. 465 pruebas OK.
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
