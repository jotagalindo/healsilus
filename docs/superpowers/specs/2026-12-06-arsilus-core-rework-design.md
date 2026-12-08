# Arsilus: núcleo y módulos (curación, tanque, bolsas) — diseño

Fecha: 2026-12-06. Decidido con el usuario en la conversación, por partes.

## Objetivo

Healsilus deja de ser un solo addon y pasa a ser **Arsilus**: un núcleo con lo común y tres módulos.
Cada módulo se apaga y se enciende al momento, en cualquier momento y sin recargar, desde la pestaña
Módulos, desde el clic derecho del botón del minimapa o con `/ars off <módulo>`. Además, cada módulo
es un addon aparte, así que también se puede quitar del todo en la lista de addons del juego:

- **Arsilus_Healing**: los marcos de curación (lo que hoy es Healsilus).
- **Arsilus_Tank**: el aggro en las placas de los enemigos.
- **Arsilus_Bags**: las bolsas (lo que hoy es Healsilus_Bags, PR #11).

El juego tiene que seguir haciendo lo mismo que hoy, con la configuración del usuario intacta.

## Decisiones del usuario

| Pregunta | Elegido |
|---|---|
| PRs abiertos #5–#11 | Se fusionan todos en main **antes** del rework |
| Nombre | **Arsilus** (como sus otros proyectos `arsilus-*`), no "Arsiulus" |
| Nombre de los módulos | `Arsilus_Healing`, `Arsilus_Tank`, `Arsilus_Bags` |
| Comando de chat | `/ars` y `/arsilus` nuevos; `/hs` sigue funcionando |
| Dónde se guardan las opciones | Perfiles en el núcleo (`ArsilusDB`), un apartado por módulo |
| Opciones de las bolsas | De la cuenta, como hoy: todo lo de las bolsas en `ArsilusBagsDB`, fuera de los perfiles |
| Apagar un módulo | Al momento, sin recargar, guardado por personaje (pestaña Módulos, minimapa, `/ars off`) |
| Repos | Uno solo, renombrado a `jotagalindo/arsilus`; ningún repo nuevo |

## Estructura del repo

Cinco carpetas de addon en la raíz, todas con la misma `## Version`:

| Carpeta | Contenido (origen) |
|---|---|
| `Arsilus/` | `Core/Init.lua` (IsSecret, IsSet, ReadableRole, IsTank, CharacterKey, RecordError, Print, Extend), `Core/Events.lua`, `Core/CombatQueue.lua`, `Core/Database.lua` (nuevo: árbol de perfiles y registro de apartados), `Core/Handover.lua` (nuevo: traspaso desde Healsilus), `Core/Modules.lua` (nuevo: apagar y encender módulos), `Core/Profiles.lua`, `Core/Serializer.lua`, `Frames/Media.lua`, `Frames/Curves.lua`, `UI/Widgets.lua`, `UI/Config.lua`, `UI/TabModules.lua` (nueva), `UI/TabProfiles.lua`, `UI/MinimapButton.lua`, `Core/Diagnostics.lua`, `Core/Commands.lua`, `Core/Bootstrap.lua`, `Locales/`, `Media/Logo.tga`, `Media/Icons/profiles.tga`, `Media/Icons/modules.tga` |
| `Arsilus_Healing/` | `Core/Init.lua` y `Core/Extensions.lua` (nuevos), `Core/Database.lua` (el de hoy, sin lo del núcleo ni lo de las placas), `Core/StyleData.lua`, `Core/Styles.lua`, `Core/BarLayouts.lua`, `Data/Spells.lua`, `Data/Druid.lua`, `Data/Dispels.lua`, `Frames/ClickCast.lua`, `Frames/Prediction.lua`, `Frames/UnitButton.lua`, `Frames/Snapping.lua`, `Frames/Headers.lua`, `Frames/Preview.lua`, `Auras/*`, `UI/MoveMode.lua`, pestañas Clics, Marcos, Apariencia, Auras, Debuffs, Buffs y Estilos, `Core/HealingDiagnostics.lua` y `Core/Bootstrap.lua` (nuevos), `Locales/`, sus iconos y `Media/Transparent.tga` |
| `Arsilus_Tank/` | `Core/Init.lua`, `Core/Database.lua` (lo de las placas), `Frames/NamePlateThreat.lua`, `UI/TabPlates.lua`, `Core/TankDiagnostics.lua`, `Core/Bootstrap.lua`, `Locales/`, icono de placas |
| `Arsilus_Bags/` | Todo `Healsilus_Bags/` |
| `Healsilus/` | Addon de transición: solo su TOC (`## SavedVariables: HealsilusDB`) y `Handover.lua` |

Los ficheros se mueven con `git mv` para conservar su historial. Las pruebas siguen la misma
división: `tests/core`, `tests/healing`, `tests/tank`, `tests/bags`; `tests/lib` es compartido.

## Cómo se enganchan los módulos

- Cada TOC de módulo declara `## Dependencies: Arsilus`. El TOC del núcleo declara
  `## OptionalDeps: Healsilus` para que el addon de transición cargue antes.
- El núcleo expone el global `Arsilus` (su tabla de addon). Cada módulo tiene su propia tabla de
  addon y llama a `Arsilus.Share(ns, nombre, clave[, opciones])`, que guarda el núcleo en
  `ns.Core = Arsilus` y copia en su tabla los servicios del núcleo con el mismo nombre (`ns.Events`,
  `ns.CombatQueue`, `ns.Print`, `ns.Protect`…, lista `Arsilus.SHARED_NAMES`), para que el código que
  viene de Healsilus no cambie. También le da `ns.IsEnabled()` y `ns.RegisterTab`. Bolsas, sin
  apartado en los perfiles, pasa `{ section = false }`: no recibe vista de los perfiles ni
  `SectionReady`/`RequireSection`. Lo que un módulo
  añade a una pieza del núcleo (por ejemplo, los controles de estilo a `Widgets`) se une con
  `Arsilus.Extend(pieza, añadidos)`, sin escribir en la tabla del núcleo.
- Cada módulo ve en `ns.Profiles.active` solo su apartado del perfil activo
  (`Arsilus.Profiles:View(nombre)`), puesto al día antes de cada `PROFILE_CHANGED`.
- Un módulo solo usa el núcleo, nunca otro módulo. `tools/check.lua` lo comprueba: en
  `Arsilus_Tank` no puede aparecer nada de `Arsilus_Healing`, y al revés.
- Puntos de registro del núcleo:
  - `Config:RegisterGroup(key, label, order)` y `Config:RegisterTab(key, label, build, refresh,
    icon, group, options)`: la ventana agrupa las pestañas por módulo (Curación, Tanque, Bolsas, General).
    Un módulo que no está cargado no aporta pestañas. Sin perfil activo solo se refrescan las
    pestañas registradas con `options.needsProfile = false` (Módulos y Bolsas: no leen el perfil). `Config:AddHeaderButton` y
    `Config:AddHeaderNote` ponen en la cabecera lo de un módulo (Curación: "Mover marcos" y el
    estilo activo).
  - `Modules.Register(key, { label, order, setEnabled })`: el interruptor del módulo.
  - `Commands.Register(name, handler, help)` y `Diagnostics.AddLines(clave del módulo, provider)`: si
    el provider falla, el error sale en `/ars diag` como `Diagnostics:<clave>`.
  - Eventos de arranque: `LOGIN_STARTED` (antes de elegir el perfil; Curación lee el libro de
    hechizos) y `PROFILES_READY` (después; Curación crea sus marcos).
  - `Database.RegisterSection(name, spec)`, nuevo. `spec` lleva:
    - `version`: versión de los datos del apartado.
    - `profile` (si guarda algo en cada perfil): `defaults()`, `classDefault(classToken)` (o nada;
      Healing devuelve la del druida), `normalize(section, fixes)` y `validate(section)` (estricta,
      para importar).
    - `global` (si guarda algo de la cuenta): `normalize(tabla, fixes)`.
    - `migrations`: `[n] = { profile = función, global = función }`, de la versión `n` a la `n + 1`.
    - `legacy`: `upgrade(copia de HealsilusDB)` (la lleva a la versión 8 de Healsilus en lo que toca
      al módulo) y `global(copia)` (lo de la cuenta que se trae).
- Lo que hoy una parte coge de otra que irá a otro módulo pasa al núcleo. Caso conocido: la pestaña
  de placas usa un ayudante de `UI/TabAppearance.lua`; ese ayudante pasa a `UI/Widgets.lua`.
- El perfil de serie del druida sale de `Arsilus_Healing` por `classDefault`; `Profiles` del núcleo
  ya no conoce `ns.ClassDefaults`.

## Datos guardados

```
ArsilusDB
  version
  classProfiles[CLASE]   = { healing = {...}, tank = {...} }
  characters[PJ]         = { class, own = {...}, specs = {...}, useClassProfile, useSpecProfiles,
                             disabledModules = { tank = true } }
  global                 = { core = { minimap, debug }, healing = { styles, barLayouts, framePositions,
                             moveMode, presetsInstalled } }
  sectionVersions        = { healing = 1, tank = 1 }
  legacyImported         = { healing = true, tank = true }
  migratedFrom           = "HealsilusDB" (solo si hubo traspaso)
ArsilusBagsDB            = lo mismo que hoy HealsilusBagsDB (opciones, categorías a mano, posiciones
                           de las ventanas, inventario y banco de cada personaje)
```

- Apartado `healing`: `bindings`, `clicks`, `frames`, `auras`, `buffs`, `styleRules`.
- Apartado `tank`: `plates`.
- Las bolsas no tienen apartado: sus opciones siguen siendo de la cuenta.
- `sectionVersions[nombre]` guarda la versión de los datos de cada apartado; las cadenas exportadas
  llevan también la versión de cada apartado que contienen.
- Al cargar, el núcleo normaliza su parte y, para cada módulo cargado, llama a sus migraciones y a
  su `normalize` en cada perfil y en `global`. Los apartados de módulos que no están cargados se
  dejan tal cual: ni se validan ni se borran.
- Las 7 migraciones de Healsilus (de la versión 1 a la 8) se quedan como pasos del traspaso: lo que
  toca `plates` (la v7→v8, que creó `plates` a partir de tres casillas de `frames`) va a Tank, el
  resto a Healing. Los apartados empiezan en la versión 1.

## Traspaso desde Healsilus

WoW guarda los datos en un fichero con el nombre de la carpeta del addon, así que `Arsilus` no ve
`HealsilusDB` por sí solo. El addon de transición `Healsilus` declara `HealsilusDB` en su TOC; su
`Handover.lua` no hace nada más que existir.

En el primer arranque, si `ArsilusDB` no existe y `HealsilusDB` sí (`Core/Handover.lua`):

1. El núcleo copia los personajes (clase y opciones de perfil, con un hueco vacío por cada perfil
   propio o de especialización), el botón del minimapa y la depuración. Los personajes con
   Healsilus apagado quedan con el módulo de curación apagado. Se pone
   `migratedFrom = "HealsilusDB"`.
2. Cada módulo, la primera vez que se carga (ese día o más tarde, si se activa después), pone una
   copia de `HealsilusDB` al día con sus pasos antiguos hasta la versión 8, se queda con su parte de
   cada perfil (`bindings`, `clicks`, `frames`, `auras`, `buffs`, `styleRules` → `healing`;
   `plates` → `tank`) y trae lo suyo de la cuenta (estilos, plantillas, posiciones y modo mover →
   `global.healing`). Queda anotado en `legacyImported`.
3. `/ars diag` dice de dónde se traspasó y qué módulos ya lo hicieron. `HealsilusDB` no se borra.

Si `ArsilusDB` ya existía sin traspaso, no se hace nunca. Importar una cadena exportada desde
Healsilus (`HS2:`) reparte el perfil por módulos con la misma tabla del paso 2.

Bolsas nunca se publicó en una release (solo está en la copia del juego del usuario): su fichero
`WTF\Account\*\SavedVariables\Healsilus_Bags.lua` se copia a mano al instalar como
`Arsilus_Bags.lua`, con `HealsilusBagsDB` renombrado a `ArsilusBagsDB`.

## Apagar y encender módulos

- `Arsilus/Core/Modules.lua` guarda por personaje qué módulos están apagados
  (`characters[PJ].disabledModules`) y llama al `setEnabled(enabled)` del módulo al momento.
- Se maneja desde la pestaña **Módulos** (grupo General, un interruptor por módulo), desde el clic
  derecho del botón del minimapa (menú con un interruptor por módulo; el icono sale en gris si todos
  están apagados) y con `/ars on <módulo>` y `/ars off <módulo>` (`healing`, `tank`, `bags`).
  `/ars toggle` sigue apagando y encendiendo la curación.
- Curación apagada: lo de hoy al apagar Healsilus (no se ve ningún bloque y vuelven los marcos de
  Blizzard; en combate se aplica al salir). Tanque apagado: ningún texto en las placas y no se
  repasan. Bolsas apagadas: se cierran sus ventanas, vuelven las bolsas y el banco de Blizzard y no
  se añaden recuentos a los tooltips (el inventario se sigue guardando).
- Las pestañas de un módulo apagado siguen en la ventana: sus opciones se pueden cambiar.

## Comandos

`/ars`, `/arsilus` y `/hs` abren la ventana. El núcleo tiene `diag`, `debug`, `minimap`, `on` y
`off`; Curación registra `move`, `toggle`, `lock` y `preview`, y Bolsas `bags`, con
`Commands.Register`. Todos funcionan con los tres prefijos.

## Pruebas

- `tests/lib/loader.lua` carga varios TOC en orden de dependencias, cada uno con su propia tabla de
  addon, compartiendo el mundo simulado.
- Todas las pruebas actuales siguen pasando en su nueva carpeta.
- Pruebas nuevas:
  - traspaso completo desde un `HealsilusDB` de versión 8 con perfiles de clase, de personaje y de
    especialización, con placas y con un personaje apagado, y desde uno de versión 6 (pasos antiguos);
  - el traspaso no se repite si `ArsilusDB` ya existe y no borra `HealsilusDB`; un módulo que se
    carga más tarde trae su parte entonces;
  - un módulo no cargado conserva su apartado sin cambios tras normalizar;
  - `RegisterSection`: migraciones por apartado y `classDefault`;
  - exportar e importar (`AR1:`) y perfiles de Healsilus (`HS2:`);
  - pestañas agrupadas por módulo y ausentes si el módulo no está;
  - apagar y encender cada módulo (por personaje, al momento, desde pestaña, minimapa y comandos);
  - `/ars`, `/arsilus` y `/hs` llegan al mismo manejador;
  - las 5 TOC tienen la misma versión y cada fichero listado existe;
  - `tools/check.lua`: ningún módulo usa otro módulo.

## Repo, release e instalación

- Renombrar `jotagalindo/healsilus` a `jotagalindo/arsilus` en GitHub (redirige el nombre
  antiguo) y actualizar `origin`. La carpeta local no cambia.
- Versión **0.1.0 beta**. Zip `Arsilus-0.1.0.zip` con las 5 carpetas. Se adaptan
  `tools/package.ps1`, `tools/package.sh`, `tools/link-addon.ps1`, `tools/check.lua`,
  `.github/workflows/ci.yml` y `release.yml`. Se reescriben `README.md` y `CLAUDE.md`, y se añade
  `docs/releases/v0.1.0.md`.
- Instalación en el juego del usuario:
  1. Comparar la copia instalada (mezcla de varias ramas) con main tras las fusiones y llevar al
     repo lo que solo esté en la copia instalada.
  2. Copia de seguridad de `AddOns\Healsilus`, `AddOns\Healsilus_Bags` y de los ficheros
     `WTF\Account\*\SavedVariables\Healsilus*.lua`.
  3. Con el juego cerrado: instalar las 5 carpetas, quitar `AddOns\Healsilus_Bags` y copiar
     `Healsilus_Bags.lua` como `Arsilus_Bags.lua` (con la variable renombrada). Hace falta
     reiniciar el juego del todo.
  4. Nueva sección en `docs/testing/in-game-checklist.md`: el traspaso conserva clics, marcos,
     estilos, placas y bolsas; apagar y encender cada módulo al momento (pestaña, minimapa,
     comandos, también en combate); desactivar Tank o Bags en la lista de addons quita sus pestañas
     y no rompe nada; al volver a activarlos sus opciones siguen ahí.

## Orden de trabajo

1. Fusionar los PRs en main con CI verde, por cadenas: #5 → #7 → #10, #6 → #8, #9 y #11. Tras cada
   fusión, rebasar el siguiente de su cadena sobre main y resolver conflictos (p. ej. `CLAUDE.md`,
   añadido a la vez en #5 y en #6).
2. Desde main: mover ficheros, `RegisterSection`, pestañas por grupo, comandos, traspaso, pruebas,
   herramientas, CI, documentación.
3. PR con CI verde; tras fusionarlo, renombrar el repo.
4. Instalar en el juego como se describe arriba.

## Objetos de misión en las bolsas

Pedido por el usuario el 2026-12-06, durante el rework. Las casillas de `Arsilus_Bags` marcan los
objetos de misión igual que las bolsas de Blizzard:

- Un objeto que empieza una misión que aún no tienes lleva la exclamación de Blizzard
  (`TEXTURE_ITEM_QUEST_BANG`).
- Cualquier otro objeto de misión lleva el reborde amarillo de Blizzard (`TEXTURE_ITEM_QUEST_BORDER`).
- El resto, nada.
- El borde de 1 px de cada casilla lleva el color de la calidad, salvo en los objetos de misión (con
  exclamación o reborde): ahí lleva el dorado de la línea de fuera del reborde de misión, porque en la
  interfaz normal la marca de misión va por encima del borde de calidad.

En las bolsas y el banco en vivo se lee `C_Container.GetContainerItemQuestInfo(bolsa, hueco)`, como
la interfaz normal: con `questID` y sin `isActive` es exclamación; con `questID` o `isQuestItem` es
reborde. Si el cliente da un valor secreto, cuenta como desconocido y no se marca. La marca va en la
`IconQuestTexture` de la plantilla del botón, la misma que usa Blizzard.

De lo guardado (otros personajes, tu banco lejos del banquero) solo se tiene el enlace: se pone el
reborde a los objetos de clase "Misión" (12) y nunca la exclamación, porque saber si una misión ya
la tienes necesita el hueco.

Aceptar, entregar o abandonar una misión (`QUEST_ACCEPTED`, `QUEST_REMOVED`,
`UNIT_QUEST_LOG_CHANGED` del jugador) repinta las casillas de las ventanas abiertas sin moverlas,
también en combate. Las ventanas cerradas se marcan para repintarse al abrirse.

## Lo que no cambia

No se añade ninguna función nueva de curación, tanque o bolsas: el rework reorganiza el código y el
juego tiene que comportarse igual que antes. Las únicas diferencias visibles son las pedidas: el
nombre (Arsilus, `/ars`), las pestañas agrupadas por módulo, la pestaña Módulos y el interruptor de
cada módulo, que sustituye al de "Desactivar Healsilus" (cabecera de la ventana y clic derecho del
minimapa), y las marcas de misión en las bolsas (apartado anterior; el borde de 1 px sigue con el color de la
calidad salvo en los objetos de misión, que llevan el dorado de misión como en la interfaz normal). Los nombres internos de los marcos de curación y de bolsas (`HealsilusPartyHeader`,
`HealsilusBagsFrame`…) y el nombre del estilo de serie "Healsilus" no cambian: el estilo es un dato
guardado y los marcos no se ven por su nombre.
