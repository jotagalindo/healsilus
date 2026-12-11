# Arsilus_GearScore ("GearScore"): GearScore y nivel de objeto medio

Petición (2026-12-11): "¿podríamos meter también módulo de gear score porfa? Sería posible que te diga tanto GS como
item level". El usuario eligió:

- verlo en los cuatro sitios: el tooltip de los jugadores, la hoja de personaje, la ventana de inspeccionar y el
  tooltip de cada objeto;
- que sustituya a `Gearscore_Forever` (instalado en su juego): se aparta su carpeta, sin borrarla;
- nada en las barras de curación (cruzaría módulos): el GS de un compañero se ve en el tooltip de su barra.

## De dónde sale la fórmula

La de **GearScoreLite** (Mirrikat45), la que usan los addons de Classic y TBC Classic (TacoTip), tal como la lleva
`Gearscore_Forever` 1.4.1 (Daeler, `Modules/Score.lua`), que el usuario dio de referencia. El GS de un objeto solo
depende de su nivel de objeto, su calidad y su hueco:

    GS del objeto = floor((iLvl - A) / B × peso del hueco × 1,8618 × escala de calidad)

- Peso del hueco (`INVTYPE_*`): cabeza, pecho, piernas, arma de una mano, mano izquierda, escudo y sostenido 1;
  hombros, cintura, pies y manos 0,75; cuello, muñecas, dedos, abalorios y capa 0,5625; dos manos 2; a distancia,
  arrojadiza, reliquia 0,3164; camisa 0 (no cuenta).
- Calidad: legendaria (5) cuenta como épica con escala 1,3; pobre y común (0 y 1), como poco común con escala 0,005.
- A y B por calidad y tramo de nivel de objeto (tablas de GearScoreLite):
  - épicas por debajo de 100 (todo lo de nivel 60): A 0,25 y B 1,6275;
  - si no, por debajo de 168 (épica), 148 (rara), 138 (poco común) o 120: épica 26 / 1,2, rara 0,75 / 1,8,
    poco común 8 / 2, común 0 / 2,25;
  - por encima: épica 91,45 / 0,65, rara 81,375 / 0,8125, poco común 73 / 1.
- Un resultado negativo cuenta 0.
- Cazador: las armas cuerpo a cuerpo × 0,3164 y la de distancia × 5,3224.
- GS del personaje: la suma de los huecos 1 a 18 sin la camisa (4). La munición (0) y el tabardo (19) no cuentan.

Color (gris, blanco, verde, azul, morado y naranja) con la tabla de GearScoreLite en tramos de 200, la escala de
Classic de nivel 60: lo de Naxxramas da unos 1200 (naranja). Por encima de 1199 se queda en naranja. No se copia la
escala que `Gearscore_Forever` agranda con el mejor GS visto: el color de un número no cambia según a quién hayas
visto. El color del GS de un objeto sale de `floor((iLvl - A) / B × 1,8618) × 11,25`, como en GearScoreLite.

## Lo que da Forever (rama `forever` de wow-ui-source)

- Nivel de objeto: `C_Item.GetDetailedItemLevelInfo(enlace)` (`actualItemLevel`) y, si no, el cuarto valor de
  `C_Item.GetItemInfo`. `GetItemInfo` no da nada de un objeto que el cliente aún no tiene: se pide con
  `C_Item.RequestLoadItemDataByID` y se repite.
- Tu iLvl medio: `GetAverageItemLevel()` (global sin documentar que usa `PaperDollFrame_SetItemLevel` de
  `Camelot/PaperDollFrame.lua`), el valor equipado, sin decimales, como en las estadísticas de la hoja de personaje.
- El de otro: `C_PaperDollInfo.GetInspectItemLevel(unidad)` tras `INSPECT_READY`. Si cualquiera de los dos llega
  secreto o a 0, la media de los objetos que se leen.
- Inspeccionar: `CanInspect(unidad)`, `NotifyInspect(unidad)`, `INSPECT_READY(guid)` y `ClearInspectPlayer()`, como
  `Camelot/Blizzard_InspectUI.lua`. Sin `CheckInteractDistance`: el menú de unidad de Forever tampoco la mira; una
  petición sin respuesta caduca a los 3 s.
- `UnitGUID` lleva `SecretWhenUnitIdentityRestricted`: en mazmorras, bandas y PvP puede llegar secreto. Sin GUID
  legible no se puede recordar a nadie: no se inspecciona y `/ars diag` lo cuenta.
- Tooltips: `TooltipDataProcessor.AddTooltipPostCall` (`Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua`), tipos
  `Item` y `Unit`; la unidad con `GameTooltip:GetUnit()`.
- Hoja de personaje: `CharacterFrame`, `PaperDollItemsFrame` y `CharacterMainHandSlot` (`Camelot/PaperDollFrame.xml`).
  Ventana de inspeccionar (`Blizzard_InspectUI`, a demanda): `InspectFrame` (con `.unit`), `InspectPaperDollItemsFrame`
  e `InspectMainHandSlot` (`Camelot/InspectPaperDollFrame.xml`).

## Módulo

`Arsilus_GearScore`, octavo addon, como `Arsilus_Groups`: `Arsilus.Share(ns, addonName, "gearscore")`, interruptor por
personaje (`/ars on|off gearscore`), al momento también en combate (nada protegido), grupo "GearScore" en la ventana de
opciones (orden 60), su línea en `/ars diag` e icono `gearscore`.

Apartado `gearscore` de los perfiles, versión 1, sin migraciones:

```lua
gear = { players = true, items = true, character = true, inspect = true, itemLevel = true, autoInspect = true }
```

- `players`, `items`, `character`, `inspect`: cada uno de los cuatro sitios.
- `itemLevel`: el iLvl al lado del GS en los cuatro.
- `autoInspect`: inspeccionar solo a quien pasa por el tooltip (fuera de combate).

## Piezas

- `Core/Score.lua`: la fórmula (`ItemScore`, `Color`, `ItemColor`) y `Score.Unit(unidad)` = GS, iLvl medio y si está
  completo (algún objeto sin cargar o secreto lo deja incompleto). Sin estado.
- `Core/Inspect.lua`: lo recordado por GUID en la sesión (5 minutos antes de volver a inspeccionar; mientras, se ve lo
  de antes), la petición pendiente (una cada 1,5 s, ninguna en combate ni con la ventana de inspeccionar abierta) e
  `INSPECT_READY`: lee la unidad, repite hasta 8 veces cada 0,4 s si falta algún objeto, lo guarda, avisa a los
  tooltips y a la ventana, y `ClearInspectPlayer()` si la pidió el módulo y la ventana de Blizzard no está abierta.
  Responde también a las inspecciones de Blizzard (la ventana).
- `Frames/Tooltips.lua`: tooltip de jugador ("GearScore 1234" con su color y "iLvl 85") y de objeto equipable con
  peso ("GearScore 105" e "iLvl 88"); en el de jugador, sin dato aún, pide inspeccionar y añade la línea cuando llega.
  Una sola vez por tooltip (`OnTooltipCleared` la olvida).
- `Frames/PaperDoll.lua`: el bloque GS / iLvl a la izquierda del arma de la hoja de personaje y de la ventana de
  inspeccionar; se pone al día al abrirse, con `PLAYER_EQUIPMENT_CHANGED`, con `GET_ITEM_INFO_RECEIVED` si faltaba algo
  y con cada inspección de esa unidad.
- `UI/TabGearScore.lua`: las seis casillas sobre el perfil editado y una nota.
- `Core/GearScoreDiagnostics.lua`: "GearScore: módulo sí · tu GS 1234 (iLvl 85, completo) · recordados 4 ·
  inspecciones: pedidas 7, recibidas 6, caducadas 1, sin identidad 0 · hoja enganchada sí · inspeccionar enganchada no".

## Pruebas

`tests/gearscore/`: base de datos, fórmula (valores de la tabla de GearScoreLite, cazador, calidades, sin cargar),
inspección (condiciones, caducidad, secretos, reintentos, `ClearInspectPlayer`), tooltips, hoja e inspeccionar, pestaña,
diagnóstico y arranque. El mundo de punta a punta (`tests/lib/game_world.lua`) gana lo de Forever que hace falta
(inventario, `GetAverageItemLevel`, inspeccionar, tooltips de unidad), comprobado en la rama `forever`.

## Instalar

Carpeta nueva: cerrar y abrir el juego. `AddOns\Gearscore_Forever` pasa a `Interface\Gearscore_Forever-aside-2026-12-11`
(sus datos guardados se quedan). Checklist: apartado 78 (el 77 lo usa la PR #35).
