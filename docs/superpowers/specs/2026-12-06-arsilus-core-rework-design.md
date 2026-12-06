# Arsilus: núcleo y módulos (curación, tanque, bolsas) — diseño

Fecha: 2026-12-06. Decidido con el usuario en la conversación, por partes.

## Objetivo

Healsilus deja de ser un solo addon y pasa a ser **Arsilus**: un núcleo con lo común y tres módulos
que se pueden activar o desactivar por separado en la lista de addons del juego:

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
| Repos | Uno solo, renombrado a `jotagalindo/arsilus`; ningún repo nuevo |

## Estructura del repo

Cinco carpetas de addon en la raíz, todas con la misma `## Version`:

| Carpeta | Contenido (origen) |
|---|---|
| `Arsilus/` | `Core/Init.lua` (IsSecret, IsSet, ReadableRole, IsTank, CharacterKey, RecordError, Print), `Core/Events.lua`, `Core/CombatQueue.lua`, `Core/Serializer.lua`, `Core/Database.lua` (árbol de perfiles y registro de apartados), `Core/Profiles.lua`, `Frames/Media.lua`, `Frames/Curves.lua`, `UI/Widgets.lua`, `UI/Config.lua`, `UI/TabProfiles.lua`, `UI/MinimapButton.lua`, `Core/Diagnostics.lua`, `Core/Commands.lua`, `Core/Bootstrap.lua`, `Locales/`, `Media/Logo.tga`, `Media/Icons/profiles.tga` |
| `Arsilus_Healing/` | `Core/StyleData.lua`, `Core/Styles.lua`, `Core/BarLayouts.lua`, `Data/Spells.lua`, `Data/Druid.lua`, `Data/Dispels.lua`, `Frames/ClickCast.lua`, `Frames/Prediction.lua`, `Frames/UnitButton.lua`, `Frames/Snapping.lua`, `Frames/Headers.lua`, `Frames/Preview.lua`, `Auras/*`, `UI/MoveMode.lua`, pestañas Clics, Marcos, Apariencia, Auras, Debuffs, Buffs y Estilos, `Locales/`, sus iconos |
| `Arsilus_Tank/` | `Frames/NamePlateThreat.lua`, `UI/TabPlates.lua`, `Locales/`, icono de placas |
| `Arsilus_Bags/` | Todo `Healsilus_Bags/` |
| `Healsilus/` | Addon de transición: solo su TOC (`## SavedVariables: HealsilusDB`) y `Handover.lua` |

Los ficheros se mueven con `git mv` para conservar su historial. Las pruebas siguen la misma
división: `tests/core`, `tests/healing`, `tests/tank`, `tests/bags`; `tests/lib` es compartido.

## Cómo se enganchan los módulos

- Cada TOC de módulo declara `## Dependencies: Arsilus`. El TOC del núcleo declara
  `## OptionalDeps: Healsilus` para que el addon de transición cargue antes.
- El núcleo expone el global `Arsilus` (su tabla de addon). Cada módulo tiene su propia tabla de
  addon y guarda el núcleo en `ns.Core = Arsilus`, como ya hace Bags.
- Un módulo solo usa el núcleo, nunca otro módulo. `tools/check.lua` lo comprueba: en
  `Arsilus_Tank` no puede aparecer nada de `Arsilus_Healing`, y al revés.
- Puntos de registro del núcleo:
  - `Config:RegisterTab(key, label, build, refresh, group)`: `group` es `"core"`, `"healing"`,
    `"tank"` o `"bags"`. La ventana agrupa las pestañas por módulo (General, Curación, Tanque,
    Bolsas). Un módulo que no está cargado no aporta pestañas.
  - `Commands.Register(name, handler)` y `Diagnostics.AddLines(provider)`, que ya existen.
  - `Database.RegisterSection(name, spec)`, nuevo. `spec` lleva:
    - `scope`: `"profile"` (va en cada perfil) o `"global"` (una sola vez para la cuenta).
    - `version`: versión del apartado.
    - `defaults()`: tabla de serie.
    - `classDefault(classToken)`: tabla de serie para esa clase, o `nil` (Healing devuelve la del
      druida).
    - `normalize(section, fixes)`: rellena lo que falta y descarta lo que no entiende, anotando
      cada corrección en `fixes`.
    - `migrations`: lista `[n] = function(section)` que lleva el apartado de la versión `n - 1` a la `n`.
- Lo que hoy una parte coge de otra que irá a otro módulo pasa al núcleo. Caso conocido: la pestaña
  de placas usa un ayudante de `UI/TabAppearance.lua`; ese ayudante pasa a `UI/Widgets.lua`.
- El perfil de serie del druida sale de `Arsilus_Healing` por `classDefault`; `Profiles` del núcleo
  ya no conoce `ns.ClassDefaults`.

## Datos guardados

```
ArsilusDB
  version
  classProfiles[CLASE]   = { healing = {...}, tank = {...}, bags = {...}, sectionVersions = {...} }
  characters[PJ]         = { own = {...}, specs = {...}, useClassProfile, useSpecProfiles }
  global                 = { core = { minimap, ventana }, healing = { styles }, bags = { posiciones },
                             sectionVersions = {...} }
  migratedFrom           = "HealsilusDB" (solo si hubo traspaso)
ArsilusBagsDB            = { characters = inventario y banco de cada personaje }
```

- Apartado `healing`: `clicks`, `frames`, `auras`, `buffs`, `styleRules`.
- Apartado `tank`: `plates`.
- Apartado `bags`: `replaceBlizzard`, `columns`, `itemSize`, `tooltipCounts`.
- `sectionVersions[nombre]` guarda la versión de cada apartado, en cada perfil y en `global`.
- Al cargar, el núcleo normaliza su parte y, para cada módulo cargado, llama a sus migraciones y a
  su `normalize` en cada perfil. Los apartados de módulos que no están cargados se dejan tal cual:
  ni se validan ni se borran.
- Las 8 migraciones actuales de `Core/Database.lua` se reparten: lo que toca `plates` (incluida la
  v7→v8, que creó `plates` a partir de tres casillas de `frames`) va a Tank, el resto a Healing.

## Traspaso desde Healsilus

WoW guarda los datos en un fichero con el nombre de la carpeta del addon, así que `Arsilus` no ve
`HealsilusDB` por sí solo. El addon de transición `Healsilus` declara `HealsilusDB` y
`HealsilusBagsDB` en su TOC; su `Handover.lua` no hace nada más que existir.

En el primer arranque, si `ArsilusDB` no existe y `HealsilusDB` sí:

1. Cada perfil antiguo (de clase, propio del personaje y por especialización) se convierte:
   `clicks`, `frames`, `auras`, `buffs`, `styleRules` → `healing`; `plates` → `tank`. Antes se le
   aplican las migraciones antiguas hasta la versión 8, para que el reparto parta siempre de la
   misma forma.
2. Las opciones de `HealsilusBagsDB` → apartado `bags` de cada perfil; sus posiciones de ventana →
   `global.bags`; su inventario por personaje → `ArsilusBagsDB.characters`.
3. Los estilos de la cuenta → `global.healing`; minimapa y ventana → `global.core`.
4. Se pone `migratedFrom = "HealsilusDB"` y se escribe una línea en `/ars diag`. `HealsilusDB` y
   `HealsilusBagsDB` no se borran.

Si `ArsilusDB` ya existe, el traspaso no vuelve a hacerse. Importar una cadena exportada desde
Healsilus pasa por la misma conversión del paso 1.

## Comandos

`/ars`, `/arsilus` y `/hs` abren la ventana. Los subcomandos (`diag`, los de bolsas…) se registran
por módulo con `Commands.Register` y funcionan con los tres prefijos.

## Pruebas

- `tests/lib/loader.lua` carga varios TOC en orden de dependencias, cada uno con su propia tabla de
  addon, compartiendo el mundo simulado.
- Todas las pruebas actuales siguen pasando en su nueva carpeta.
- Pruebas nuevas:
  - traspaso completo desde un `HealsilusDB` de versión 8 con perfiles de clase, de personaje y de
    especialización, con placas y con bolsas;
  - el traspaso no se repite si `ArsilusDB` ya existe y no borra `HealsilusDB`;
  - un módulo no cargado conserva su apartado sin cambios tras normalizar;
  - `RegisterSection`: migraciones por apartado y `classDefault`;
  - pestañas agrupadas por módulo y ausentes si el módulo no está;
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
  3. Instalar las 5 carpetas y quitar `AddOns\Healsilus_Bags`. Hace falta reiniciar el juego del
     todo.
  4. Nueva sección en `docs/testing/in-game-checklist.md`: el traspaso conserva clics, marcos,
     estilos, placas y bolsas; desactivar Tank o Bags quita sus pestañas y no rompe nada; al
     volver a activarlos sus opciones siguen ahí.

## Orden de trabajo

1. Fusionar los PRs en main con CI verde, por cadenas: #5 → #7 → #10, #6 → #8, #9 y #11. Tras cada
   fusión, rebasar el siguiente de su cadena sobre main y resolver conflictos (p. ej. `CLAUDE.md`,
   añadido a la vez en #5 y en #6).
2. Desde main: mover ficheros, `RegisterSection`, pestañas por grupo, comandos, traspaso, pruebas,
   herramientas, CI, documentación.
3. PR con CI verde; tras fusionarlo, renombrar el repo.
4. Instalar en el juego como se describe arriba.

## Lo que no cambia

No se añade ninguna función nueva de curación, tanque o bolsas: el rework solo reorganiza el código,
y el juego tiene que comportarse igual que antes.
