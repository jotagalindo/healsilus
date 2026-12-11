# Arsilus

[![CI](https://github.com/jotagalindo/arsilus/actions/workflows/ci.yml/badge.svg)](https://github.com/jotagalindo/arsilus/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/jotagalindo/arsilus?include_prereleases)](https://github.com/jotagalindo/arsilus/releases)

Addons para **World of Warcraft: Forever**, hechos desde cero para las restricciones de addons de la arquitectura
Midnight (valores secretos): un núcleo, **Arsilus**, y seis módulos que se activan y desactivan por separado.

| Addon | Qué es |
|---|---|
| `Arsilus` | El núcleo: ventana de opciones, perfiles, minimapa, comandos y diagnóstico. Necesario para los demás. |
| `Arsilus_Healing` | Curación: marcos de grupo y banda con click-casting (estilo HealBot). |
| `Arsilus_Tank` | Tanque: tu % de amenaza, el % de vida y a quién pega cada enemigo, en las placas de nombre. |
| `Arsilus_Bags` | Bolsas: todas en una ventana por apartados, el banco y tus otros personajes. |
| `Arsilus_Power` | Recursos: tus otras barras de recurso debajo del marco de jugador, como el maná del druida en forma de gato u oso. |
| `Arsilus_Groups` | Grupos: en Buscar grupo, oculta o marca los grupos y jugadores que ya llevan una clase (por ejemplo, otro druida). |
| `Arsilus_GearScore` | GearScore: tu GearScore y nivel de objeto medio y los de quien inspeccionas, en los tooltips, la hoja de personaje y la ventana de inspeccionar. |
| `Healsilus` | De transición: trae tu configuración de Healsilus. Déjalo activado hasta que cada módulo que uses se haya cargado una vez con él; después puedes quitarlo. |

Arsilus es la continuación de **Healsilus** (hasta la v0.0.5): tu configuración se traspasa sola.

> **Estado: beta (v0.1.0).** Las pruebas offline pasan, pero falta la verificación en el juego ([checklist](docs/testing/in-game-checklist.md)). Si algo falla, abre un issue con la salida de `/ars diag`.

![Boceto de los marcos](docs/images/frames-mockup.svg)

## Instalación

1. Descarga `Arsilus-X.Y.Z.zip` de la última [release](https://github.com/jotagalindo/arsilus/releases).
2. Si venías de Healsilus 0.0.5 o anterior: con el juego cerrado, borra la carpeta `AddOns\Healsilus` vieja (y
   `AddOns\Healsilus_Bags` si la tienes). Tu configuración no está ahí, sino en `WTF`, y la carpeta `Healsilus`
   del zip la recoge.
3. Descomprime el zip en `World of Warcraft\_forever_\Interface\AddOns`. Quedan ocho carpetas: `Arsilus`,
   `Arsilus_Healing`, `Arsilus_Tank`, `Arsilus_Bags`, `Arsilus_Power`, `Arsilus_Groups`, `Arsilus_GearScore` y `Healsilus`. Los módulos que no quieras puedes
   desactivarlos en la lista de AddOns del juego (o al momento, en la pestaña **Módulos**).
4. Desactiva HealBot para que no compitan por los clics, **cierra y abre el juego** (las carpetas nuevas no se
   cargan con `/reload`) y escribe `/ars`.

## Qué hace

**Núcleo (Arsilus)**
- Ventana de opciones con las pestañas agrupadas por módulo: Curación, Tanque, Bolsas, Recursos y General (Módulos
  y Perfiles). Un módulo que no está cargado no tiene grupo.
- Pestaña **Módulos**: enciende o apaga cada módulo al momento en este personaje, sin `/reload`. También desde el
  clic derecho del botón del minimapa (su tooltip dice cómo está cada módulo) y con
  `/ars on|off healing|tank|bags|power`. En combate, la curación y las bolsas cambian al salir de combate; el tanque y
  los recursos, al momento.
- Perfiles por clase, por personaje y por especialización, con un apartado por módulo. Exportar e importar
  (también los perfiles exportados con Healsilus).

**Curación (Arsilus_Healing)**
- Click-casting: botón del ratón + Alt/Ctrl/Shift → hechizo (con rango opcional), macro, objetivo o menú.
- Barras de grupo y banda (10/20/40), bloque de tanques, mascotas, objetivo y foco amistosos.
- Curación entrante y escudos, rango, aggro, muerto y desconectado.
- Tus HoTs con cuenta atrás, debuffs con el color del tipo de dispel y buffs tuyos que faltan (con su icono). HoTs,
  debuffs y buff que falta se colocan donde quieras: dentro o fuera de la barra, con desplazamiento, tamaño y
  dirección.
- Barra de maná, ira o energía, eligiendo qué recursos se ven. Opacidad fuera de alcance y con la vida llena.
- Plantillas de disposición de la barra: dos propuestas sin solapes ("Sanador" y "Banda compacta") y las tuyas
  guardadas.
- Modo mover: arrastras cada bloque entero y se pega a los demás con guías de alineación (imán), con rejilla
  opcional.
- **Estilos (skins)** compartidos por toda la cuenta: tamaño y disposición, textura (también de LibSharedMedia),
  fondo, colores de la curva de vida, fuente y posición de cada texto, esquinas de los iconos y forma del aviso de
  dispel. Cuatro de serie, y cambio automático según estés solo, en grupo o en banda de 10/20/40. Se exportan e
  importan aparte.
- Perfil de serie para druida.

**Tanque (Arsilus_Tank)**
- Placas de nombre: el % de vida en todas y, en las de los enemigos, tu % de amenaza (con un color que avisa de lo
  cerca que estás de quitarle el aggro al tanque) y, debajo de la barra, a qué compañero pega cada mob. En la
  pestaña **Aggro** activas o desactivas cada texto y lo colocas donde quieras, dentro de la barra (nueve puntos) o
  fuera (encima, debajo, a un lado o justo encima del recuadro del nivel), con desplazamiento, tamaño y un fondo
  oscuro opcional, con una placa de ejemplo que cambia al momento; se guarda en el perfil.

**Bolsas (Arsilus_Bags)**
- Todas tus bolsas en una ventana repartidas en apartados (Equipo, Consumibles, Materiales, Misión, Otros y Basura;
  Alt + clic derecho cambia un objeto de apartado), con buscador, huecos libres y oro, tus bolsas equipadas en el
  pie (suelta una más grande encima para cambiarla), y se mueve arrastrándola a donde quieras (también en combate).
- Los objetos de misión se marcan como en las bolsas de Blizzard: la exclamación en el que empieza una misión que
  aún no tienes y el reborde amarillo en los demás.
- El banco se abre al lado en el banquero, con sus huecos de bolsa en el pie (cambiar la bolsa de cada uno y
  comprar el siguiente), y puedes ver las bolsas y el banco guardados de tus otros personajes. En los tooltips de
  objeto, cuántos tiene cada personaje.
- Sus opciones son de toda la cuenta (pestaña **Bolsas**).

**Recursos (Arsilus_Power)**
- Barras finas debajo del marco de jugador de Blizzard con tus otros recursos y su texto ("35% 1884"): en Forever,
  el marco de jugador solo enseña el recurso de ahora, así que un druida en forma de gato u oso no ve su maná. En la
  pestaña **Recursos** eliges maná, energía e ira, cada una "solo cuando no es mi recurso de ahora" o "siempre", el
  alto, el texto, si se deslizan suaves hasta el valor nuevo y su posición (X e Y); se guarda en el perfil. De serie,
  solo el maná cuando no es el de ahora, y suaves. Van debajo de los puntos de combo y siguen al marco si lo mueves.

**Grupos (Arsilus_Groups)**
- Una barra debajo de la lista de Buscar grupo: "Sin [Druida]", Ocultar | Marcar y cuántos se ocultaron o marcaron.
  Con la casilla marcada, los grupos y jugadores sueltos que ya llevan esa clase desaparecen de la lista o se quedan
  atenuados con el icono de la clase; tu propia entrada nunca se toca. De serie, la clase de tu personaje y apagado.
- Lo mismo en la pestaña **Buscar grupo**; se guarda en el perfil. Dentro de una mazmorra o banda el juego no deja a
  los addons leer las clases de la lista: esas entradas se quedan como están y la barra las cuenta como "sin leer".

**GearScore (Arsilus_GearScore)**
- El GearScore de GearScoreLite (el de los addons de Classic: cada objeto cuenta por su nivel de objeto, su calidad y
  su hueco) y el nivel de objeto medio, con el color de su tramo (de 200 en 200, de gris a naranja): en el tooltip de
  los jugadores (tú y los que se inspeccionan solos al pasar el ratón, fuera de combate), en el de cada objeto que se
  equipa, en la hoja de personaje y en la ventana de inspeccionar.
- En la pestaña **GearScore** eliges dónde se ve, si va el nivel de objeto al lado y si se inspecciona solo; se guarda
  en el perfil. Sustituye a Gearscore_Forever: si lo tienes, desactívalo para no ver las líneas repetidas.

## Normas de Blizzard

Arsilus nunca decide qué hechizo lanzar ni a quién: cada lanzamiento es un clic tuyo sobre una asignación fija.
Los valores secretos solo se pasan a widgets nativos y nada seguro se toca en combate.

## Comandos

`/ars`, `/arsilus` y `/hs` son lo mismo.

| Comando | Qué hace |
|---|---|
| `/ars` | Abre o cierra la configuración |
| `/ars diag` | Diagnóstico del cliente, del núcleo y de cada módulo |
| `/ars on <módulo>` · `/ars off <módulo>` | Enciende o apaga un módulo en este personaje (`healing`, `tank`, `bags`, `power`) |
| `/ars minimap` | Muestra u oculta el botón del minimapa (clic izquierdo: configuración; derecho: módulos) |
| `/ars debug` | Mensajes de depuración |
| `/ars lock` | Curación: bloquea o desbloquea los marcos para moverlos |
| `/ars move` | Curación: modo mover (bloques de ejemplo, imán y rejilla) |
| `/ars toggle` | Curación: la apaga o la enciende en este personaje |
| `/ars preview 5` (10, 20, 40) | Curación: vista previa con miembros falsos (con la curación encendida); `/ars preview` la cierra |
| `/ars bags` | Bolsas: abre o cierra las bolsas |

Los de Curación y Bolsas solo existen con su módulo cargado en la lista de AddOns; sin él, `/ars` responde con la
lista de comandos.

## Instalación (desarrollo)

```powershell
powershell -ExecutionPolicy Bypass -File tools/link-addon.ps1
```

Enlaza las ocho carpetas del repositorio en `AddOns` (junctions: no copia nada). Si alguna ya existe como carpeta
de verdad (una copia instalada), no enlaza ninguna y dice cuáles apartar. Luego cierra y abre el juego la primera
vez y escribe `/ars`.

## Desarrollo

Requisitos: Docker. El contenedor trae LuaJIT (Lua 5.1, la versión del cliente), git, shellcheck, zip y unzip.

```powershell
docker build -t arsilus-dev tools
```

```powershell
docker run --rm -v "${PWD}:/addon" arsilus-dev
```

El segundo comando ejecuta `luajit tools/check.lua` (TOC y ficheros, sintaxis, globales, patrones prohibidos,
traducciones, la misma versión en todas las TOC y que un módulo solo use el núcleo) y `luajit tests/run.lua`
(pruebas offline sobre un cliente simulado, `tests/lib/wow_stubs.lua`). Las pruebas están en `tests/core`,
`tests/healing`, `tests/tank`, `tests/bags`, `tests/power`, `tests/groups` y `tests/gearscore`; `luajit tests/run.lua tests/tank` ejecuta solo las de
una carpeta. Las de punta a punta (`tests/core/test_handover_flow.lua` y `tests/core/test_load_all.lua`) cargan los ocho
addons como el cliente en un mundo que solo tiene lo que existe en Forever (`tests/lib/game_world.lua`).
Sin Docker también funcionan con LuaJIT instalado (`scoop install luajit`).

`tools/check.lua` lee la lista de ficheros de `git ls-files` y falla si git no lista ninguno: dentro de Docker,
desde un worktree de git, el `.git` del worktree apunta a una ruta de Windows que el contenedor no ve; ahí se
ejecuta con el LuaJIT de Windows.

Para generar el zip en local (queda en `dist/`):

```powershell
docker run --rm -v "${PWD}:/addon" arsilus-dev sh tools/package.sh
```

El zip, `Arsilus-<versión>.zip`, lleva las ocho carpetas. El script comprueba, en cada addon, que existen todos
los ficheros que lista su TOC, que no hay ningún `.lua` fuera de él (el juego no lo cargaría) y que todas las TOC
tienen la versión del núcleo. En Windows sin Docker, `tools/package.ps1` hace el mismo zip.

### Cómo se reparte el código

- Cada módulo declara `## Dependencies: Arsilus` y usa el núcleo por la global `Arsilus`.
- Los seis módulos reciben sus servicios con `Arsilus.Share`: su tabla tiene `ns.Events`, `ns.Widgets`,
  `ns.Config`, `ns.Protect`… (`Arsilus.SHARED_NAMES`), `ns.IsEnabled()` (encendido en este personaje) y textos que
  caen en los del núcleo. Curación, Tanque, Recursos, Grupos y GearScore ven en `ns.Profiles.active` solo su apartado del perfil. Bolsas no
  tiene apartado en los perfiles (`Share` con `{ section = false }`): guarda sus datos de la cuenta en
  `ArsilusBagsDB`.
- Un módulo nunca usa otro módulo; `tools/check.lua` lo comprueba en su código y en sus pruebas.
- Lo que un módulo añade al núcleo lo registra: su apartado de los perfiles (`Database.RegisterSection`), su
  interruptor (`Modules.Register`), sus pestañas (`ns.RegisterTab`), sus comandos (`Commands.Register`) y sus
  líneas de `/ars diag` (`Diagnostics.AddLines` con la clave del módulo).

### Integración continua

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) se ejecuta en cada push a `main` y en cada pull request:

- **Lint**: `tools/check.lua`, shellcheck de `tools/package.sh` y actionlint de los workflows.
- **Tests**: `tests/run.lua` y empaquetado; el zip queda como artefacto de la ejecución.

### Publicar una release

1. Cambia `## Version:` en las ocho TOC y `ns.version` en `Arsilus/Core/Init.lua` (por ejemplo a `0.1.1`; los
   módulos toman la del núcleo, y `tools/check.lua` y `tools/package.sh` no aceptan versiones distintas) y escribe
   las notas en `docs/releases/v0.1.1.md`.
2. Llévalo a `main` (merge de la pull request). No hace falta crear la etiqueta.

[`.github/workflows/release.yml`](.github/workflows/release.yml) se ejecuta en cada push a `main`: si la versión de
`Arsilus/Arsilus.toc` aún no tiene release, pasa las comprobaciones y las pruebas, empaqueta, crea la etiqueta
`v0.1.1` sobre ese commit y publica la release con `Arsilus-0.1.1.zip` y las notas de `docs/releases/` (o, si no
hay, las generadas a partir de los commits). Si la versión ya tiene release, no hace nada. Mientras la versión sea
0.x (fase beta, pendiente de probar en el juego) la release se publica como *prerelease*; lo mismo ocurre con
cualquier etiqueta con guion (`v1.1.0-beta1`).

También se puede publicar subiendo la etiqueta a mano (`git tag v0.1.1` y `git push origin v0.1.1`; debe coincidir
con el TOC). Si creas la release desde la web con una etiqueta nueva, el workflow solo le adjunta el zip.

La verificación en el juego está en [docs/testing/in-game-checklist.md](docs/testing/in-game-checklist.md).

| Fichero | Responsabilidad |
|---|---|
| `Arsilus/`, `Arsilus_Healing/`, `Arsilus_Tank/`, `Arsilus_Bags/`, `Arsilus_Power/`, `Arsilus_Groups/`, `Arsilus_GearScore/`, `Healsilus/` | Los ocho addons, cada uno con su TOC |
| `tools/check.lua` | Comprobaciones estáticas |
| `tests/run.lua` | Pruebas offline (lista de ficheros de prueba) |
| `tests/lib/` | Cliente simulado, cargador de addons y mundo de las pruebas de punta a punta |
| `tools/package.sh` | Zip de la release (`tools/package.ps1`: lo mismo en PowerShell) |
| `tools/link-addon.ps1` | Enlaza las ocho carpetas en `AddOns` para desarrollar |
| `tools/Dockerfile` | Entorno de desarrollo y CI |
| `tools/icons/` | Logo e iconos (SVG) y `build.py`, que genera los `.tga` de cada `<addon>/Media/` |
| `.github/workflows/` | CI y release |
