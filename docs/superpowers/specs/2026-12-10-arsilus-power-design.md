# Arsilus_Power: barras de recurso del jugador bajo su marco (diseño)

Fecha: 2026-12-10. Aprobado por el usuario en la conversación (tres preguntas y el diseño entero).

## Para qué

Un amigo del usuario juega druida. En forma de gato o de oso, el marco de jugador de Blizzard en Forever solo enseña
el recurso de esa forma (energía o ira): Forever no carga `AlternatePowerBar` (el TOC de `Blizzard_UnitFrame` solo lo
carga en wrath, cata y mists), así que el maná no se ve en ninguna forma. Quiere ver el maná en gato u oso y, si
quiere, cualquier otro recurso en cualquier forma.

## Decisiones del usuario

- **Dónde:** barras finas pegadas debajo del `PlayerFrame` de Blizzard, cada una con texto "35% 1884".
- **Cuáles y cuándo:** casillas para maná, energía e ira; cada una con "Solo cuando no es mi recurso de ahora" o
  "Siempre". De serie: solo el maná, en "solo cuando no es mi recurso de ahora".
- **Módulo:** uno nuevo, `Arsilus_Power` ("Recursos"), con su interruptor por personaje y su apartado en los perfiles.
  Un feral puede tenerlo con la curación apagada.

## Lo comprobado en la rama `forever` de Gethe/wow-ui-source

- `UnitPower(unidad, tipo)`: `SecretWhenUnitPowerRestricted` (puede llegar secreto en combate).
- `UnitPowerMax(unidad, tipo)`: `SecretWhenUnitPowerMaxRestricted` (solo para unidades que no controla un jugador).
- `UnitPowerPercent(unidad, tipo, sinModificar, curva)`: existe, con curva.
- `UnitPowerType(unidad)`: sin marca de secreto.
- `Enum.PowerType` (`PowerTypeConstantsDocumentation.lua`): Mana 0, Rage 1, Energy 3.
- Eventos: `UNIT_POWER_FREQUENT`, `UNIT_MAXPOWER` y `UNIT_DISPLAYPOWER` (`UnitDocumentation.lua`);
  `UPDATE_SHAPESHIFT_FORM` (`SpellBookDocumentation.lua`).
- `StatusBar:SetValue(valor, interpolación)` (`SimpleStatusBarAPIDocumentation.lua`, acepta valores secretos) y
  `Enum.StatusBarInterpolation` (`SimpleStatusBarConstantsDocumentation.lua`): Immediate 0, ExponentialEaseOut 1.
- Debajo del marco de jugador: `PlayerBottomManagedFrameContainer` (`Mainline/PlayerFrame.xml`, cargado también en
  Forever), anclado con TOP al BOTTOM de `PlayerFrame` (+30, +25). Ahí pone Blizzard los puntos de combo del druida
  en forma de gato (`Camelot/DruidComboPointBar.xml`, `ClassResourceBarTemplate`). Las barras van debajo de ese
  contenedor para no tapar los combos.
- `PowerBarColor` está en `Mainline/PowerBarColorUtil.lua`, que se carga en la familia mainline (Forever incluida: lo
  que Forever no carga lleva `ExcludeLoadGameType camelot`). El código usa sus colores si existe y, si no, los de
  reserva que ya tenía la curación; el maná, siempre el azul más claro de la curación.

## Arquitectura

Carpeta nueva `Arsilus_Power` (sexta del paquete), `## Dependencies: Arsilus`, con la versión de las demás.

| Fichero | Qué hace |
| --- | --- |
| `Core/Init.lua` | `Arsilus.Share(ns, addonName, "power")`. |
| `Locales/enUS.lua`, `Locales/esES.lua` | Sus textos (caen en los del núcleo). |
| `Core/Database.lua` | Apartado `power` de los perfiles: valores de serie, normalización y validación. |
| `Frames/PowerBars.lua` | El marco con las barras, su colocación, sus eventos y el interruptor. |
| `UI/TabPower.lua` | Pestaña "Recursos" con las opciones. |
| `Core/PowerDiagnostics.lua` | Línea de `/ars diag`. |
| `Core/Bootstrap.lua` | Registra el apartado y el interruptor (`order = 40`). |
| `Media/Icons/power.tga` | Icono de la pestaña (SVG en `tools/icons/`). |

Mejora de paso: los colores de reserva por recurso (`UnitButton.POWER_COLORS` y `UnitButton.PowerColor` de la
curación) pasan al núcleo (`Media.POWER_COLORS`, `Media.PowerColor`) y los usan los dos módulos, sin duplicarlos.

### Datos (apartado `power`, versión 1)

```lua
{
  playerBars = {
    mana = { show = true, when = "NOT_CURRENT" },
    energy = { show = false, when = "NOT_CURRENT" },
    rage = { show = false, when = "NOT_CURRENT" },
    height = 10,   -- alto de cada barra, de 4 a 20
    text = true,   -- texto "35% 1884" en cada barra
    smooth = true, -- la barra se desliza hasta el valor nuevo
    offsetX = 0,   -- desplazamiento desde su sitio de serie, de -300 a 300 (a la derecha)
    offsetY = 0,   -- de -300 a 300 (hacia arriba)
  },
}
```

`when` es `NOT_CURRENT` (solo cuando no es el recurso de ahora) o `ALWAYS`. Sin datos de Healsilus que traer (sin
`legacy`). `smooth`, `offsetX` y `offsetY` llegaron después de la primera versión: un perfil guardado sin ellos los
recibe con su valor de serie (`FillDefaults`), sin subir la versión del apartado. La parte que se avisa al cambiar es `playerBars` (`SETTINGS_CHANGED`).

### Qué barra se ve

Una barra se ve si:

1. el módulo está encendido en este personaje y el apartado está listo;
2. su casilla está marcada;
3. el personaje tiene ese recurso: `UnitPowerMax("player", tipo)` es mayor que 0 (si llega secreto, cuenta como que sí);
4. con `NOT_CURRENT`, el recurso de ahora (`UnitPowerType("player")`) no es el suyo (si llega secreto, se ve).

Las que se ven van una debajo de otra (1 px de separación) en el orden maná, energía, ira, con el ancho de la barra de
maná de Blizzard (124 px).

### Valores secretos

`UnitPower` va directo a `StatusBar:SetValue` y `UnitPowerMax` a `SetMinMaxValues`, sin compararlos. El texto se
escribe con `string.format("%.0f%% %.0f", porcentaje, valor)` dentro de `ns.Protect` (el cliente devuelve un texto
secreto que `SetText` acepta), con `FontString:SetFormattedText` de reserva y, si los dos fallan, la barra se queda sin
texto. El porcentaje sale de `UnitPowerPercent("player", tipo, false, ns.Curves:Percent())`; sin curvas, el texto lleva solo
el valor. Cada forma que el cliente rechace se anota una vez en `/ars diag` y no se vuelve a intentar.

### Colocación

El marco de las barras es hijo de `PlayerFrame` (sigue su escala y se esconde con él) y su TOP va al BOTTOM de
`PlayerBottomManagedFrameContainer`; si ese contenedor no existe, al BOTTOM de `PlayerFrame` con el mismo
desplazamiento que Blizzard da al contenedor (+30, +25). Sin `PlayerFrame` no se coloca ni se enseña nada y
`/ars diag` lo dice. `offsetX` y `offsetY` se suman a ese sitio; el marco solo se vuelve a anclar si cambian. Nada de
esto es protegido: se enseña, se esconde y se recoloca también en combate.

### Barras suaves

Con `smooth`, el valor de una barra que ya se veía va con `SetValue(valor, Enum.StatusBarInterpolation.ExponentialEaseOut)`:
el maná y la energía suben a tics y la barra se desliza de uno a otro. Una barra que aparece toma su valor al momento
(si no, se deslizaría desde el que tenía al esconderse). Sin `smooth` o sin `Enum.StatusBarInterpolation`, al
momento.

### Eventos

Un marco propio del módulo:

- `UNIT_POWER_FREQUENT` ("player", `RegisterUnitEvent`): solo el valor y el texto de la barra de ese recurso (segundo
  argumento: "MANA", "ENERGY", "RAGE"). Llega con cada cambio; `UNIT_POWER_UPDATE` es la versión no frecuente.
- `UNIT_MAXPOWER` ("player"): la barra entera (el máximo puede llegar a 0 y cambiar qué se ve).
- `UNIT_DISPLAYPOWER` ("player") y `UPDATE_SHAPESHIFT_FORM`: qué barras se ven.
- `PLAYER_ENTERING_WORLD`: todo.

Del bus del núcleo: `READY`, `PROFILE_CHANGED` y `SETTINGS_CHANGED` con `playerBars`. Con el módulo apagado se
esconden las barras y se quitan los eventos del jugador; al encenderlo vuelven.

### Pestaña "Recursos"

Un recuadro por recurso (Maná, Energía, Ira) con la casilla "Ver la barra" y el desplegable "Cuándo" ("Solo cuando no
es mi recurso de ahora" / "Siempre"). Un recuadro "Aspecto" con el alto y la casilla "Texto con el % y el valor". Una
nota: las barras van debajo del marco de jugador y lo siguen si se mueve.

### `/ars diag`

Una línea: si está encendido, dónde se ancló (debajo del contenedor, del marco de jugador o en ningún sitio), el
recurso de ahora y, por cada barra marcada, si se ve y su valor ahora ("secreto" si llega así). Sirve para comprobar
en el juego que el maná se mueve en forma de gato.

## Lo que cambia fuera del módulo

`tools/check.lua` (la sexta carpeta), `tools/link-addon.ps1`, `tools/package.ps1`, `tools/package.sh`,
`tools/icons/build.py`, `tests/lib/loader.lua`, `tests/lib/game_world.lua` (carpeta, eventos y globales nuevos de
Forever), `tests/lib/saved_data.lua`, las pruebas que listan los addons (`test_package`, `test_load_all`,
`test_handover_flow`, `test_init`), `L.MODULES_NONE` del núcleo, README, checklist y CLAUDE.md.

## Pruebas

En `tests/power/`:

- base de datos: valores de serie, normalización, validación de un apartado importado;
- barras: druida en forma normal, gato y oso (qué se ve), "siempre", guerrero sin maná, valores secretos (llegan a la
  barra sin tocarlos), texto con y sin curvas, texto que el cliente rechaza, anclaje con y sin el contenedor y sin
  `PlayerFrame`, eventos solo del jugador, interruptor y cambio de perfil;
- pestaña: controles y lo que guardan;
- diagnóstico y arranque (TOC entero, icono de la pestaña).

Las de punta a punta cargan los seis addons.
