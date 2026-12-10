# Arsilus_Groups ("Grupos"): filtro por clase en Buscar grupo

Petición (2026-12-10): "intento ser el único druida en los grupos y tengo que buscar cuáles no tienen druida". El
usuario eligió:

- ocultar o marcar los grupos con esa clase, a elegir;
- los controles en la propia ventana de Buscar grupo, además de una pestaña en `/ars`;
- que valga para grupos y para jugadores sueltos (tu propia entrada nunca se toca);
- un módulo nuevo.

## La ventana de Forever

Forever (tipo de juego `camelot`) no carga `Blizzard_GroupFinder` (`ExcludeLoadGameType: camelot`), sino
`Blizzard_GroupFinder_VanillaStyle` (`AllowLoadGameType: classic, camelot`, `LoadOnDemand: 1`), que se carga la
primera vez que se abre la ventana (`GroupFinderVanillaStyle_LoadUI`). Lo que se usa, de `Blizzard_LFGVanilla_Browse.lua`
y de su XML (`Mainline/Blizzard_LFGVanilla_Browse.xml`):

- `LFGBrowseFrame` (hijo de `LFGParentFrame`, `LFGBrowseMixin`). `UpdateResultList` pide la lista
  (`C_LFGList.GetFilteredSearchResults`), la ordena con la global `LFGBrowseUtil_SortSearchResults(self.results)` y la
  pinta (`UpdateResults`). Se llama con cada búsqueda (`LFG_LIST_SEARCH_RESULTS_RECEIVED`) y al abrir la ventana.
- `LFGBrowseSearchEntry_Update(self)` (global) pinta cada fila con `self.resultID`; las filas se reciclan.
- Clase de cada miembro: `C_LFGList.GetSearchResultInfo(id).numMembers` (y `hasSelf`, tu propia entrada) y
  `C_LFGList.GetSearchResultPlayerInfo(id, i).classFilename` (`LFGListInfoDocumentation.lua`). Las dos llevan
  `SecretInChatMessagingLockdown`: dentro de una mazmorra o banda (o en un encuentro o partida PvP) llegan secretas.

## Módulo

`Arsilus_Groups`, séptimo addon, como `Arsilus_Power`: `Arsilus.Share(ns, addonName, "groups")`, interruptor por
personaje (`/ars on|off groups`), al momento también en combate (nada protegido), grupo "Grupos" en la ventana de
opciones (orden 50), su línea en `/ars diag`.

Apartado `groups` de los perfiles, versión 1, sin migraciones:

```lua
finder = { filter = false, class = "PLAYER", mode = "HIDE" }
```

- `filter`: el filtro encendido (de serie, apagado).
- `class`: `PLAYER` (la de tu personaje, de serie) o una de las nueve de vanilla (`WARRIOR`, `PALADIN`, `HUNTER`,
  `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID`).
- `mode`: `HIDE` (se quitan de la lista) o `MARK` (se quedan, atenuadas y con el icono de la clase).

## Cómo filtra (`Frames/GroupFinder.lua`)

- Se instala con `ADDON_LOADED` de `Blizzard_GroupFinder_VanillaStyle` o, si ya estaba cargado al llegar `READY`, en
  ese momento (`C_AddOns.IsAddOnLoaded`). Una vez: `hooksecurefunc` de las dos globales y la barra de controles.
- `GroupFinder.Classify(id, classFile)`: `self` (tu entrada), `has` (alguien de esa clase), `clear` (nadie) o
  `unknown` (algo llegó secreto o vacío y nadie de los que se leyeron es de esa clase). Un secreto no se compara.
- Gancho de `LFGBrowseUtil_SortSearchResults(results)`: con el filtro encendido, cuenta cada entrada; en `HIDE` quita
  de `results` (la misma tabla, que Blizzard pinta después) las `has`. Solo reescribe la tabla si quita algo.
- Gancho de `LFGBrowseSearchEntry_Update(entry)`: en `MARK`, una `has` queda con alfa 0,45 y el icono
  `groupfinder-icon-class-<clase>` (el atlas que usa Blizzard en esa ventana) delante de sus iconos de rol; si no,
  alfa 1 y sin icono (las filas se reciclan).
- Al cambiar un ajuste, el interruptor o el perfil, con la ventana abierta: `LFGBrowseFrame:UpdateResultList()`, que
  vuelve a pedir la lista al cliente y pasa por los ganchos.
- Riesgo: la lista que quita entradas queda escrita por un addon (como hace PremadeGroupsFilter en la versión
  moderna). Los botones de la ventana (susurrar, invitar, denunciar) no son protegidos; se prueba en el juego.

## Controles

- Barra debajo de `LFGBrowseFrame` (hija suya, piel `section` del estilo general): casilla "Sin", botón con la clase
  (menú con "Mi clase (Druida)" y las nueve), botones unidos Ocultar | Marcar y el recuento ("3 ocultos", "3
  marcados", "· 2 sin leer"). Edita el perfil activo y avisa `SETTINGS_CHANGED` "finder".
- Pestaña Grupos (`UI/TabGroups.lua`): los mismos tres ajustes sobre el perfil editado y una nota.

## /ars diag

"Buscar grupo: filtro sí/no · clase · modo · ventana cargada sí/no · última lista: N entradas, X con la clase,
Y ocultas, Z sin poder leer".

## Pruebas

`tests/groups/`: base de datos, filtro (clasificar, ocultar, marcar, secretos, módulo apagado, recarga al cambiar),
barra, pestaña, diagnóstico y arranque. El mundo de punta a punta (`tests/lib/game_world.lua`) gana `C_AddOns`,
`C_LFGList` y la ventana, cargada a mitad de partida con su `ADDON_LOADED`, todo comprobado en la rama `forever`.
