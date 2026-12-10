# Estilo general de Arsilus: plano y vanilla

Fecha: 2026-12-10. Petición: "poder cambiar el estilo GENERAL del addon; ¿podrías crear uno nuevo que fuese muy estilo
WoW vanilla?", y luego "mucho más fiel, intento replicar exactamente su estilo" y "me refiero a apariencia".

## Qué se decidió con el usuario

- **Alcance:** las ventanas de Arsilus. Son la ventana de opciones (`/ars`), las bolsas y el banco, el texto de
  importar y exportar, la barra de "Mover marcos" y los controles compartidos de `ns.Widgets` (botones, casillas,
  deslizadores, desplegables, pestañas, recuadros y campos de texto). No cambian:
  - los marcos de curación, con sus estilos de barras ("Healsilus" y los demás, que no se renombran);
  - las placas del tanque;
  - el botón del minimapa, que ya es el redondo clásico de Blizzard.
- **Dónde:** de toda la cuenta, en una pestaña nueva **General → Apariencia** con un desplegable. Cambia al momento,
  sin `/reload`.
- **Qué es "vanilla":** la apariencia exacta de la interfaz de la vanilla (la 1.x de Blizzard), copiada pieza a pieza
  de sus plantillas (rama `classic_era` de `Gethe/wow-ui-source`): mismas texturas, mismos recortes, mismos tamaños y
  mismos colores de letra. Es el "diálogo oscuro" de los tres que se enseñaron: borde de `UI-DialogBox`, fondo negro,
  cabecera dorada con el título, botones rojos y textos dorados.
- **Solo la apariencia:** la colocación de las ventanas no cambia. La ventana de opciones sigue con su barra lateral y
  las bolsas siguen en una sola ventana con sus apartados; cada pieza cambia de piel.
- El estilo plano de ahora sigue siendo el de serie, con los mismos colores.

## Arquitectura

### `Arsilus/UI/Theme.lua` (nuevo, núcleo, antes de `UI/Widgets.lua` en el TOC)

- `Theme.Register(clave, { label, colors, skins })` desde `UI/Themes/Flat.lua` y `UI/Themes/Vanilla.lua`;
  `Theme.themes[clave]` y `Theme.order = { "flat", "vanilla" }` (el orden en que se registran).
  - `colors`: la paleta con las mismas claves que el `THEME` de hoy (`window`, `card`, `control`, `border`,
    `accent`, `heading`, `text`, `muted`, `dim`, `badge`, `danger`...).
  - `skins[papel] = { apply = función(marco, opciones), paint = función(marco) }`. `apply` pone la piel del estilo
    (texturas, fondo, borde) y `paint` el estado (ratón encima, elegido, pulsado, variante del botón).
- `Widgets.THEME` sigue siendo **la misma tabla** de siempre: al cambiar de estilo se rellena con los colores del
  nuevo. Lo que lee un color al pintar (`ItemButton.BorderColor`, `BagSlots`) sigue funcionando sin cambios.
- `Theme:Skin(marco, papel, opciones)`:
  - apunta el marco en el registro, una vez, con su papel y sus opciones;
  - esconde las piezas que dejaron los otros estilos;
  - aplica la piel del activo y pinta su estado.

  Lo hace protegido con `ns.Protect("Theme:<papel>", ...)`: si falla, se anota en `/ars diag` y el marco se queda
  como estaba.
- `Theme.Piece(marco, nombre, crear)`: las texturas y marcos de cada estilo se crean la primera vez
  que hacen falta, se guardan en `marco.arsilusSkins[estilo][nombre]` y después solo se esconden o se enseñan. Un
  segundo cambio de estilo no crea nada. `Theme.Existing(marco, nombre)` da la del activo para pintar el estado.
- Los campos del estilo en cada marco (`arsilusSkins`, `arsilusRole`, `arsilusSkinOptions`) se leen con `rawget`.
- `Theme:Paint(marco)`: repinta el estado con el estilo activo. Lo llaman los controles al entrar y salir el ratón, al
  elegirse y al cambiar de variante, en lugar de sus funciones `Paint...` de hoy.
- `Theme:Set(clave)`: guarda la clave, rellena `Widgets.THEME`, vuelve a aplicar la piel a todo lo apuntado y avisa
  `THEME_CHANGED` con `FireProtected`. Una clave desconocida se rechaza.
- `Theme:Load()`: lee la clave guardada al cargar `ArsilusDB` (`Bootstrap`, justo después de
  `Database:Initialize`), antes de construir ninguna ventana.
- La clave se guarda en `ArsilusDB.global.core.theme` (de serie `"flat"`). `NormalizeCore` corrige una clave que no
  existe: vuelve a `"flat"` y sale en "Datos guardados corregidos". Sin `ArsilusDB` vale la de serie y lo que se
  cambie dura solo la sesión, como el botón del minimapa.

### Papeles

| Papel | Lo usa | Plano (hoy) | Vanilla |
| --- | --- | --- | --- |
| `window` | opciones, bolsas, banco, texto, barra de mover | fondo y borde de 1 px, franja verde | diálogo oscuro (`BACKDROP_DARK_DIALOG_32_32`); con cabecera (opciones y texto), `UI-DialogBox-Header` de 256 × 64 arriba en el centro con el título; sin ella (bolsas, banco, barra), el título dorado en su sitio |
| `sidebar` | barra lateral de opciones | fondo propio y línea | recuadro de opciones metido 12 px dentro del borde del diálogo |
| `card` | tarjeta de la pestaña | superficie con borde | recuadro de opciones (borde y fondo de tooltip de 16 px) negro |
| `section` | recuadros de opciones | superficie suave | recuadro de `ChatConfigBoxTemplate`: borde blanco al 50 % y fondo gris 0,27, título dorado en su sitio |
| `button` (normal, primary, danger) | todos los botones | gris, verde y rojo planos | `UI-Panel-Button` de tres trozos: arriba, pulsado (también el elegido de un grupo), apagado y brillo; letra dorada pequeña que se vuelve blanca |
| `checkbox` | casillas | cuadrado y relleno verde | `UI-CheckBox` de 26 px con su visto, pulsado y brillo; texto dorado |
| `slider` | deslizadores | riel y tirador planos | `BACKDROP_SLIDER_8_8` y tirador de 32 px |
| `dropdown` | desplegables | botón con flecha; texto a la izquierda | `CharacterCreate-LabelFrame` de tres trozos, flecha del chat y texto blanco a la derecha (cada estilo coloca el texto) |
| `input` | buscador de las bolsas | caja plana | `Common-Input-Border` de tres trozos |
| `field` | fondo del texto largo | superficie | recuadro negro |
| `sidebarTab` | pestañas de la barra lateral | fondo verde suave y raya | texto dorado; con el ratón y en la elegida, blanco con la franja azul de `UI-QuestLogTitleHighlight` |
| `close` | cerrar de las bolsas | botón "X" | el de cerrar de las ventanas de Forever (atlas `RedButton-Exit`) |
| `line` | separadores | línea del color dado | línea del color de la paleta |
| `label` | textos | color según la plantilla de fuente | el color de cada plantilla en la vanilla (dorado, blanco, gris) |
| `itemSlot` | casillas de objeto | fondo y borde de 1 px | hueco `UI-EmptySlot-Disabled`, marco `UI-Quickslot2` y `WhiteIconFrame` teñido en lo que no es común o es de misión |
| `bagSlot` | bolsas equipadas y huecos del banco | fondo y borde que se enciende | la casilla de objeto con el brillo `ButtonHilight-Square` |
| `pickerBoard`, `pickerCell` y `swatch` | selector de posición y cuadros de color | planos | recuadro negro, celdas grises, blanca con el ratón y dorada la elegida; borde de tooltip fino en el cuadro de color |

Los colores que hoy se ponen a mano a un texto (`SetTextColor(ColorValues(THEME.badge))`) pasan a
`Widgets.Tint(texto, "badge")`, que se apunta y se repinta.

### Ventana de opciones y la pestaña Apariencia

- `Arsilus/UI/TabTheme.lua` (nuevo, grupo General, `needsProfile = false`; clave de pestaña `theme`, porque Curación
  ya usa `appearance` para su "Aspecto"):
  - un recuadro "Estilo general" con un desplegable de los estilos;
  - una nota que dice que los marcos de curación tienen sus propios estilos en Curación → Estilos.
- `/ars theme [flat|vanilla]`: sin nombre, dice el activo y los que hay.
- `/ars diag`: una línea "Estilo general: …".

### Módulos

Los módulos no conocen los estilos: usan `Widgets` como hoy, que ya llega por `Arsilus.Share`. Lo único que cambia
en ellos:

- `BagWindow` usa `Widgets.Window(marco, título, false)`, el papel `input` para el buscador y
  `Widgets.CloseButton` en lugar de `Surface` + `AccentStrip` + un botón "X".
- `ItemButton` pide el papel `itemSlot` (con `borderColor()` y `colored()`, `ItemButton.HasBorderColor`) y `BagSlots`
  el papel `bagSlot`, en lugar de pintar su fondo y su borde a mano.
- La barra de "Mover marcos" de Curación usa `Widgets.Window`.

## Texturas

Todas salen de las plantillas de la vanilla y cada una se comprueba en la rama `forever` antes de usarla: se usa si
el código de Forever la nombra. Dos casos aparte:

- `UI-DialogBox-Header` solo la nombran ficheros de Forever de otras ediciones (`Classic/ColorPickerFrame.xml`). Se
  usa igual: si faltara en el cliente, el título dorado se ve encima del borde, sin la placa.
- El botón de cerrar de la vanilla (`UI-Panel-MinimizeButton-Up` y `-Down`) no lo nombra Forever en ninguna parte: el
  vanilla usa el de las ventanas de Forever (`RedButton-Exit`, como `UIPanelCloseButton`).

Por eso hay detalles que no son de la vanilla: los botones usan la letra pequeña (`GameFontNormalSmall`) para que los
textos quepan en los mismos botones, y el buscador no sobresale 5 px por la izquierda (ya deja 8 px antes del texto). La receta exacta (recortes, tamaños, capas y colores, con el fichero y la línea de la
vanilla de donde sale) está en `docs/superpowers/specs/2026-12-10-vanilla-recipes.md`.

## Fallos

- Una piel que falla se anota (`Theme:<papel>`) y el marco se queda como estaba; las demás piezas se pintan igual.
- Una clave guardada que no existe vuelve a `"flat"`.

## Pruebas

- Cambiar de estilo repinta lo que ya estaba construido (ventana de opciones, botones, casillas, ventana de bolsas,
  casillas de objeto) sin `/reload`. Un segundo cambio no crea ni una textura más.
- `Widgets.THEME` sigue siendo la misma tabla y lleva los colores del estilo activo.
- La clave se guarda en la cuenta, se lee al entrar y una clave mala se corrige.
- Una piel que falla se anota y no corta al resto.
- La pestaña Apariencia y `/ars theme` cambian el estilo.
- Ninguna textura del estilo vanilla sale de fuera de la lista comprobada en Forever.
- Cada estilo coloca el texto del desplegable, y la casilla de objeto vanilla solo pinta el marco de calidad en lo que
  tiene color.
