# Arsilus: núcleo y módulos — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Convertir Healsilus en Arsilus: un núcleo (`Arsilus`) con perfiles, ventana, minimapa y comandos, y tres
módulos (`Arsilus_Healing`, `Arsilus_Tank`, `Arsilus_Bags`) que se apagan y encienden al momento, con la
configuración de Healsilus traspasada sin pérdidas, y publicarlo como 0.1.0 beta.

**Architecture:** El núcleo expone el global `Arsilus`. Cada módulo de curación o tanque llama a
`Arsilus.Share(ns, addonName, sección)`, que copia en su `ns` los servicios del núcleo con el mismo nombre y le
da una vista de los perfiles con solo su apartado, de modo que el código movido casi no cambia. Los datos viven en
`ArsilusDB` (perfiles con un apartado por módulo, registrados con `Database.RegisterSection`), las bolsas siguen
en su propia variable de la cuenta (`ArsilusBagsDB`) y un addon de transición `Healsilus` carga `HealsilusDB`
para el traspaso.

**Tech Stack:** Lua 5.1 (cliente WoW Forever, Interface 16001), LuaJIT para las pruebas offline
(`luajit tests/run.lua`) y las comprobaciones (`luajit tools/check.lua`), Python 3 para dos scripts de una sola
vez, sh/zip y PowerShell para empaquetar, GitHub Actions y `gh`.

**Spec:** `docs/superpowers/specs/2026-12-06-arsilus-core-rework-design.md`.

---

## Normas para todas las tareas

- **Flujo obligatorio del usuario** (CLAUDE.md global): leer entero cada fichero antes de editarlo (por partes si
  pasa de 200 líneas), buscar con Grep todos los usos de lo que se cambia, leer al menos dos ficheros
  relacionados, y editar con Edit (nunca reescribir un fichero entero con Write si Edit sirve). Antes de cada
  edición: qué ficheros se han leído, qué se va a cambiar y por qué.
- **Calidad pedida el 2026-12-06:** código óptimo y que no falle; cada tarea trae sus pruebas; ninguna lógica
  repetida (lo común vive una sola vez en el núcleo: `FillDefaults`, `Share`, `Extend`, `UpgradeSection`,
  `Encode`/`Decode`, `Diagnostics.Status`, `Handover.EachLegacyProfile`); nada de abstracciones sin uso.
- Sin abreviaturas (`buf`, `len`, `cnt`, `tmp`, `val`, `idx`), sin marcadores ni código a medias, y ningún error
  se traga: lo que se protege con `pcall` se anota con `RecordError`.
- Comentarios del código en español, como el resto del repositorio; nombres de las pruebas en inglés.
- Comandos desde la raíz del worktree
  (`C:\Users\Jonás\Documents\Personal\repos\healsilus\.claude\worktrees\arsiulus-core-rework-4daa8a`). LuaJIT
  está en el PATH de Git Bash; si no, la imagen de `tools/Dockerfile`.
- **Estado de las pruebas:** las tareas 3 y 4 mueven ficheros y dejan rotas las pruebas hasta que cada parte se
  adapta. Desde la tarea 5, cada tarea deja en verde su carpeta (`luajit tests/run.lua tests/core`, `tests/healing`,
  `tests/tank`, `tests/bags`); desde la tarea 13 la suite entera debe pasar, y desde la 15 también
  `luajit tools/check.lua`. Los commits intermedios son de la rama de trabajo; la PR solo se abre en verde.
- Commits: mensaje en español, terminado en `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. PR: cuerpo
  terminado en `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. El repositorio no tiene
  auto-merge: se espera a CI y se fusiona con `gh pr merge --squash`.

## Mapa de ficheros

| Fichero | Origen | Responsabilidad |
| --- | --- | --- |
| `Arsilus/Arsilus.toc` | nuevo (de `Healsilus.toc`) | TOC del núcleo |
| `Arsilus/Core/Init.lua` | `Core/Init.lua` | utilidades, `Extend`, `Share`, `SHARED_NAMES` |
| `Arsilus/Core/Events.lua`, `CombatQueue.lua` | movidos | sin cambios |
| `Arsilus/Core/Handover.lua` | nuevo | traspaso desde `HealsilusDB` |
| `Arsilus/Core/Database.lua` | nuevo | `ArsilusDB`, apartados, `FillDefaults` |
| `Arsilus/Core/Modules.lua` | nuevo | interruptor de cada módulo |
| `Arsilus/Core/Profiles.lua` | movido | perfiles con apartados y vistas |
| `Arsilus/Core/Serializer.lua` | movido | Base64, `Encode`/`Decode`, perfiles `AR1:` y `HS2:` |
| `Arsilus/Frames/Media.lua`, `Curves.lua` | movidos | sin `DispelColorMap` |
| `Arsilus/UI/Widgets.lua` | movido | sin los controles de curación; `POINT_OPTIONS`, `POSITION_OPTIONS` |
| `Arsilus/UI/Config.lua` | movido | grupos, filas de la barra lateral, botones y notas de cabecera |
| `Arsilus/UI/TabModules.lua` | nuevo | pestaña Módulos |
| `Arsilus/UI/TabProfiles.lua` | movido | importa con `ImportSections` |
| `Arsilus/UI/MinimapButton.lua` | movido | menú de módulos con el clic derecho |
| `Arsilus/Core/Diagnostics.lua`, `Commands.lua`, `Bootstrap.lua` | movidos | solo lo del núcleo |
| `Arsilus/Locales/*.lua` | `Locales/*.lua` | textos del núcleo |
| `Arsilus/Media/Logo.tga`, `Icons/profiles.tga`, `Icons/modules.tga` | movidos / nuevo | |
| `Arsilus_Healing/Arsilus_Healing.toc` | nuevo | TOC de curación |
| `Arsilus_Healing/Core/Init.lua` | nuevo | `Share` + prefijos y botones de ratón |
| `Arsilus_Healing/Core/Extensions.lua` | nuevo | lo que la curación añade a `Widgets`, `Media` y `Serializer`; su grupo |
| `Arsilus_Healing/Core/Database.lua` | `Core/Database.lua` | apartado `healing` y su parte de la cuenta |
| `Arsilus_Healing/Core/HealingDiagnostics.lua` | nuevo (de `Core/Diagnostics.lua`) | líneas de `/ars diag` |
| `Arsilus_Healing/Core/Bootstrap.lua` | nuevo (de `Core/Bootstrap.lua` y `Core/Commands.lua`) | arranque, comandos, interruptor |
| `Arsilus_Healing/{Core,Data,Frames,Auras,UI}/…` | movidos | el resto de la curación |
| `Arsilus_Healing/Locales/*.lua` | nuevos (reparto) | textos de curación |
| `Arsilus_Healing/Media/Icons/*.tga`, `Media/Transparent.tga` | movidos | |
| `Arsilus_Tank/Arsilus_Tank.toc` | nuevo | TOC de tanque |
| `Arsilus_Tank/Core/Init.lua`, `Database.lua`, `TankDiagnostics.lua`, `Bootstrap.lua` | nuevos | |
| `Arsilus_Tank/Frames/NamePlateThreat.lua`, `UI/TabPlates.lua` | movidos | |
| `Arsilus_Tank/Locales/*.lua`, `Media/Icons/plates.tga` | reparto / movido | |
| `Arsilus_Bags/…` | `Healsilus_Bags/…` | `ArsilusBagsDB`, interruptor |
| `Healsilus/Healsilus.toc`, `Healsilus/Handover.lua` | nuevos | addon de transición |
| `tests/lib/loader.lua` | modificado | `LoadAddons` |
| `tests/lib/saved_data.lua` | nuevo | arranque de `ArsilusDB` en las pruebas |
| `tests/{core,healing,tank,bags}/test_*.lua` | movidos y nuevos | |
| `tools/check.lua`, `package.sh`, `package.ps1`, `link-addon.ps1`, `icons/build.py`, `icons/modules.svg` | modificados / nuevo | |
| `.github/workflows/ci.yml`, `release.yml` | modificados | |
| `README.md`, `CLAUDE.md`, `docs/releases/v0.1.0.md`, `docs/testing/in-game-checklist.md` | modificados / nuevo | |

---

### Task 1: Fusionar las PRs abiertas (#5–#11)

Las PRs forman dos cadenas: #5 (`claude/vibrant-pare-c61fa8`) → #7 (`claude/amenaza-mobs-sin-porcentaje`) → #10
(`claude/target-in-dungeon`) y #6 (`claude/zealous-payne-d2ca96`) → #8 (`claude/buff-group-click`); #9
(`claude/no-rebirth-click`) y #11 (`claude/bags-module`) van sobre `main`. Ninguna cambia la versión, así que
fusionarlas no publica release.

**Files:** ninguno en esta rama (las fusiones van a `main` en GitHub).

- [ ] **Step 1: Anotar las puntas de las ramas base**

El spec y este plan ya están en un commit de esta rama (`git status --short` sale vacío).

```bash
git status --short
git fetch origin
gh pr list --state open --json number,headRefName,baseRefName
git rev-parse origin/claude/vibrant-pare-c61fa8 origin/claude/amenaza-mobs-sin-porcentaje origin/claude/zealous-payne-d2ca96
```

Expected: las 7 PRs con las bases de arriba y tres hashes. Apuntar los hashes como `TIP5`, `TIP7` y `TIP6`.

- [ ] **Step 2: Fusionar #5, #6, #9 y #11 (van sobre main)**

Para cada número N en 5, 6, 9, 11, en este orden:

```bash
gh pr checks N --watch
gh pr merge N --squash
```

Expected: checks en verde y "Squashed and merged". Sin `--delete-branch`: #7 y #8 salen de las ramas de #5 y #6.
Si GitHub dice que N tiene conflictos con `main` (tras fusionar la anterior), resolverlos igual que en el Step 3.

- [ ] **Step 3: Rebasar #7 sobre main y fusionarla**

```bash
gh pr edit 7 --base main
git fetch origin
git switch -c rebase-pr-7 origin/claude/amenaza-mobs-sin-porcentaje
git rebase --onto origin/main TIP5
```

Si hay conflictos: en `CLAUDE.md` y `docs/testing/in-game-checklist.md` quedarse con las líneas de los dos lados
(`git merge-file --union` sobre las tres versiones, o a mano) y revisar que no se repite ninguna; en código, leer
los dos lados y combinarlos. Después:

```bash
luajit tools/check.lua
luajit tests/run.lua
git push --force-with-lease origin HEAD:claude/amenaza-mobs-sin-porcentaje
gh pr checks 7 --watch
gh pr merge 7 --squash
```

Expected: `check: OK`, todas las pruebas pasan, CI en verde, PR fusionada.

- [ ] **Step 4: Igual con #10 (base: #7, punta TIP7) y con #8 (base: #6, punta TIP6)**

Los mismos comandos del Step 3 con `rebase-pr-10`, `origin/claude/target-in-dungeon`, `TIP7` y la PR 10, y luego
con `rebase-pr-8`, `origin/claude/buff-group-click`, `TIP6` y la PR 8.

- [ ] **Step 5: Comprobar main y limpiar**

```bash
git switch claude/arsiulus-core-rework-4daa8a
git branch -D rebase-pr-7 rebase-pr-10 rebase-pr-8
git fetch origin --prune
gh pr list --state open
git log --oneline -8 origin/main
```

Expected: ninguna PR abierta y los 7 squash en `origin/main`. Borrar en GitHub las ramas ya fusionadas:
`git push origin --delete claude/vibrant-pare-c61fa8 claude/amenaza-mobs-sin-porcentaje claude/target-in-dungeon claude/zealous-payne-d2ca96 claude/buff-group-click claude/no-rebirth-click claude/bags-module`.

### Task 2: Llevar esta rama encima de main

**Files:** ninguno.

- [ ] **Step 1: Rebasar**

```bash
git rebase origin/main
```

Expected: sin conflictos (esta rama solo añade `docs/superpowers`).

- [ ] **Step 2: Comprobar que se parte de verde**

```bash
luajit tools/check.lua
luajit tests/run.lua
```

Expected: `check: OK (...)` y el resumen del harness sin fallos. Si algo falla, es de `main` tras las fusiones:
arreglarlo aquí antes de seguir (con su prueba) y anotarlo en el commit.

- [ ] **Step 3: Traer lo que solo está en la copia instalada**

La copia del juego es `main` tras las fusiones más una pasada de rendimiento que solo existe sin commit en el
checkout principal (`C:\Users\Jonás\Documents\Personal\repos\healsilus`, rama `feat/click-resurrect`): 10 ficheros de
código (`Auras/Containers.lua`, `Auras/DispelOverride.lua`, `Auras/MissingBuffs.lua`, `Core/Bootstrap.lua`,
`Data/Spells.lua`, `Frames/ClickCast.lua`, `Frames/Curves.lua`, `Frames/NamePlateThreat.lua`,
`Frames/UnitButton.lua`, `UI/TabPlates.lua`), sus 8 pruebas, la checklist y el spec de las placas. Comprobado el
2026-12-06: esos son los únicos ficheros en los que la copia instalada se aparta de la mezcla de las PRs #5–#11. Se
trae aquí antes de mover nada, para que el rework parta de lo que de verdad se juega.

```bash
MAIN_CHECKOUT="C:/Users/Jonás/Documents/Personal/repos/healsilus"
git -C "$MAIN_CHECKOUT" diff --binary > ../perf-pass.patch
git apply --3way ../perf-pass.patch
git status --short
```

Expected: los 20 ficheros modificados. Si `--3way` deja conflictos (las PRs fusionadas tocan algunos de esos
ficheros), resolver cada uno conservando las dos partes: lo de la PR y lo de la pasada. No quedarse con un lado
entero sin leer el otro.

```bash
luajit tools/check.lua
luajit tests/run.lua
A="C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"
for file in $(git ls-files Auras Core Data Frames Locales Media UI Healsilus.toc); do
  diff -q --strip-trailing-cr "$file" "$A/Healsilus/$file" > /dev/null || echo "DIFFERS $file"
done
for file in $(git ls-files Healsilus_Bags); do
  diff -q --strip-trailing-cr "$file" "$A/$file" > /dev/null || echo "DIFFERS $file"
done
```

Expected: todo en verde y ningún `DIFFERS`: la rama tiene ahora lo mismo que el juego. Un `DIFFERS` que quede es
otro cambio solo instalado: `git diff --no-index` contra la copia del juego, traerlo igual (con su prueba si no la
tiene) y repetir.

```bash
rm ../perf-pass.patch
git add -A Auras Core Data Frames UI tests docs/testing/in-game-checklist.md docs/superpowers/specs/2026-11-30-nameplate-threat-design.md
git commit -m "Pasada de rendimiento que estaba instalada en el juego y sin commit

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

El checkout principal se deja como está (son cambios del usuario sin commit); al cerrar, decirle que ya están en
esta rama y que puede descartarlos allí cuando quiera.

### Task 3: Repartir los ficheros en cinco carpetas

Solo mueve ficheros (con `git mv`, para conservar la historia) y escribe los TOC. El código aún no se toca.

**Files:**
- Create: `C:\Users\JONS~1\AppData\Local\Temp\claude\s\311016271771\scratchpad\restructure.py` (script de una vez, fuera del repositorio)
- Create: `Arsilus/Arsilus.toc`, `Arsilus_Healing/Arsilus_Healing.toc`, `Arsilus_Tank/Arsilus_Tank.toc`, `Healsilus/Healsilus.toc`, `Healsilus/Handover.lua`
- Move: todo lo de la tabla de `MOVES` y las pruebas de `TEST_AREAS`

- [ ] **Step 1: Escribir el script de reparto**

```python
"""Reparte Healsilus en Arsilus, Arsilus_Healing, Arsilus_Tank y Arsilus_Bags con git mv, mueve las pruebas a
tests/<parte>/ y cambia en ellas y en tests/run.lua las rutas de los ficheros movidos.
Uso (desde la raíz del repositorio): python <ruta>/restructure.py"""
import pathlib
import re
import subprocess

CORE = "Arsilus/"
HEALING = "Arsilus_Healing/"
TANK = "Arsilus_Tank/"

MOVES = {
    "Healsilus.toc": CORE + "Arsilus.toc",
    "Core/Init.lua": CORE + "Core/Init.lua",
    "Core/Events.lua": CORE + "Core/Events.lua",
    "Core/CombatQueue.lua": CORE + "Core/CombatQueue.lua",
    "Core/Profiles.lua": CORE + "Core/Profiles.lua",
    "Core/Serializer.lua": CORE + "Core/Serializer.lua",
    "Core/Diagnostics.lua": CORE + "Core/Diagnostics.lua",
    "Core/Commands.lua": CORE + "Core/Commands.lua",
    "Core/Bootstrap.lua": CORE + "Core/Bootstrap.lua",
    "Frames/Media.lua": CORE + "Frames/Media.lua",
    "Frames/Curves.lua": CORE + "Frames/Curves.lua",
    "UI/Widgets.lua": CORE + "UI/Widgets.lua",
    "UI/Config.lua": CORE + "UI/Config.lua",
    "UI/TabProfiles.lua": CORE + "UI/TabProfiles.lua",
    "UI/MinimapButton.lua": CORE + "UI/MinimapButton.lua",
    "Locales/enUS.lua": CORE + "Locales/enUS.lua",
    "Locales/esES.lua": CORE + "Locales/esES.lua",
    "Media/Logo.tga": CORE + "Media/Logo.tga",
    "Media/Icons/profiles.tga": CORE + "Media/Icons/profiles.tga",
    "Core/Database.lua": HEALING + "Core/Database.lua",
    "Core/StyleData.lua": HEALING + "Core/StyleData.lua",
    "Core/Styles.lua": HEALING + "Core/Styles.lua",
    "Core/BarLayouts.lua": HEALING + "Core/BarLayouts.lua",
    "Data/Spells.lua": HEALING + "Data/Spells.lua",
    "Data/Druid.lua": HEALING + "Data/Druid.lua",
    "Data/Dispels.lua": HEALING + "Data/Dispels.lua",
    "Frames/ClickCast.lua": HEALING + "Frames/ClickCast.lua",
    "Frames/Prediction.lua": HEALING + "Frames/Prediction.lua",
    "Frames/UnitButton.lua": HEALING + "Frames/UnitButton.lua",
    "Frames/Snapping.lua": HEALING + "Frames/Snapping.lua",
    "Frames/Headers.lua": HEALING + "Frames/Headers.lua",
    "Frames/Preview.lua": HEALING + "Frames/Preview.lua",
    "Auras/Containers.lua": HEALING + "Auras/Containers.lua",
    "Auras/MissingBuffs.lua": HEALING + "Auras/MissingBuffs.lua",
    "Auras/DispelOverride.lua": HEALING + "Auras/DispelOverride.lua",
    "UI/MoveMode.lua": HEALING + "UI/MoveMode.lua",
    "UI/TabClicks.lua": HEALING + "UI/TabClicks.lua",
    "UI/TabFrames.lua": HEALING + "UI/TabFrames.lua",
    "UI/TabAppearance.lua": HEALING + "UI/TabAppearance.lua",
    "UI/TabAuras.lua": HEALING + "UI/TabAuras.lua",
    "UI/TabDebuffs.lua": HEALING + "UI/TabDebuffs.lua",
    "UI/TabBuffs.lua": HEALING + "UI/TabBuffs.lua",
    "UI/TabStyles.lua": HEALING + "UI/TabStyles.lua",
    "Media/Transparent.tga": HEALING + "Media/Transparent.tga",
    "Frames/NamePlateThreat.lua": TANK + "Frames/NamePlateThreat.lua",
    "UI/TabPlates.lua": TANK + "UI/TabPlates.lua",
    "Media/Icons/plates.tga": TANK + "Media/Icons/plates.tga",
}
for icon in ("appearance", "auras", "buffs", "clicks", "debuffs", "frames", "styles"):
    MOVES[f"Media/Icons/{icon}.tga"] = HEALING + f"Media/Icons/{icon}.tga"

TEST_AREAS = {
    "core": ["init", "events", "combat_queue", "profiles", "serializer", "media_curves", "config", "widgets",
             "diagnostics_commands", "bootstrap", "load_all", "minimap_button", "package"],
    "healing": ["database", "spells", "druid", "click_cast", "prediction", "containers", "missing_buffs",
                "unit_button", "headers", "preview", "tab_clicks", "tab_frames", "tab_lists", "dispels",
                "tab_debuffs", "style_data", "styles", "style_tabs", "snapping", "dispel_override",
                "move_mode", "bar_layouts"],
    "tank": ["nameplate_threat", "tab_plates"],
}


def git(*arguments):
    subprocess.run(["git", *arguments], check=True)


def move(source, target):
    pathlib.Path(target).parent.mkdir(parents=True, exist_ok=True)
    git("mv", source, target)


def main():
    for source, target in MOVES.items():
        move(source, target)
    for source in sorted(pathlib.Path("Healsilus_Bags").rglob("*"), reverse=True):
        if source.is_file():
            relative = source.relative_to("Healsilus_Bags").as_posix()
            relative = "Arsilus_Bags.toc" if relative == "Healsilus_Bags.toc" else relative
            move(source.as_posix(), "Arsilus_Bags/" + relative)
    test_moves = {}
    for area, names in TEST_AREAS.items():
        for name in names:
            test_moves[f"tests/test_{name}.lua"] = f"tests/{area}/test_{name}.lua"
    for source, target in test_moves.items():
        move(source, target)
    replacements = dict(MOVES)
    replacements.update(test_moves)
    pattern = re.compile(r'"(' + "|".join(re.escape(path) for path in sorted(replacements, key=len, reverse=True)) + r')"')
    for path in list(pathlib.Path("tests").rglob("*.lua")):
        text = path.read_text(encoding="utf-8")
        updated = pattern.sub(lambda match: '"' + replacements[match.group(1)] + '"', text)
        updated = updated.replace('"Healsilus_Bags/Healsilus_Bags.toc"', '"Arsilus_Bags/Arsilus_Bags.toc"')
        updated = updated.replace('"Healsilus_Bags/', '"Arsilus_Bags/')
        if updated != text:
            path.write_text(updated, encoding="utf-8", newline="")


main()
```

- [ ] **Step 2: Ejecutarlo y revisar el resultado**

```bash
python "C:/Users/JONS~1/AppData/Local/Temp/claude/s/311016271771/scratchpad/restructure.py"
git status --short | grep -v "^R " | head -20
ls Core Data Frames Auras UI Locales Media Healsilus_Bags 2>&1
```

Expected: todo sale como renombrado (`R`), salvo las pruebas con rutas cambiadas (`RM`); las carpetas viejas ya
no existen (`ls` dice "No such file or directory" para cada una).

- [ ] **Step 3: Escribir los TOC**

`Arsilus/Arsilus.toc` (sustituye el contenido del antiguo `Healsilus.toc` movido):

```
## Interface: 16001
## Title: Arsilus |cffff9900beta|r
## Notes: Arsilus core: settings window, profiles and an on/off switch for each module (healing, tank, bags).
## Notes-esES: Núcleo de Arsilus: ventana de opciones, perfiles y un interruptor para cada módulo (curación, tanque, bolsas).
## Notes-esMX: Núcleo de Arsilus: ventana de opciones, perfiles y un interruptor para cada módulo (curación, tanque, bolsas).
## Author: jotagalindo
## Version: 0.1.0
## SavedVariables: ArsilusDB
## OptionalDeps: Healsilus
## IconTexture: Interface\AddOns\Arsilus\Media\Logo
## AddonCompartmentFunc: Arsilus_OnAddonCompartmentClick
## AddonCompartmentFuncOnEnter: Arsilus_OnAddonCompartmentEnter
## AddonCompartmentFuncOnLeave: Arsilus_OnAddonCompartmentLeave

Core\Init.lua
Locales\enUS.lua
Locales\esES.lua
Core\Events.lua
Core\CombatQueue.lua
Core\Handover.lua
Core\Database.lua
Core\Modules.lua
Core\Profiles.lua
Core\Serializer.lua
Frames\Media.lua
Frames\Curves.lua
UI\Widgets.lua
UI\Config.lua
UI\TabModules.lua
UI\TabProfiles.lua
UI\MinimapButton.lua
Core\Diagnostics.lua
Core\Commands.lua
Core\Bootstrap.lua
```

`OptionalDeps: Healsilus` hace que el addon de transición (y con él `HealsilusDB`) se cargue antes que el núcleo.

`Arsilus_Healing/Arsilus_Healing.toc`:

```
## Interface: 16001
## Title: Arsilus |cffff9900Healing|r
## Notes: Click-casting healing frames built for WoW Forever's addon restrictions.
## Notes-esES: Marcos de curación con click-casting hechos para las restricciones de addons de WoW Forever.
## Notes-esMX: Marcos de curación con click-casting hechos para las restricciones de addons de WoW Forever.
## Author: jotagalindo
## Version: 0.1.0
## Dependencies: Arsilus
## IconTexture: Interface\AddOns\Arsilus\Media\Logo

Core\Init.lua
Locales\enUS.lua
Locales\esES.lua
Core\Extensions.lua
Core\Database.lua
Core\StyleData.lua
Data\Spells.lua
Data\Druid.lua
Data\Dispels.lua
Core\Styles.lua
Core\BarLayouts.lua
Frames\ClickCast.lua
Frames\Prediction.lua
Auras\Containers.lua
Auras\MissingBuffs.lua
Auras\DispelOverride.lua
Frames\UnitButton.lua
Frames\Snapping.lua
Frames\Headers.lua
Frames\Preview.lua
UI\TabClicks.lua
UI\TabFrames.lua
UI\TabAppearance.lua
UI\TabAuras.lua
UI\TabDebuffs.lua
UI\TabBuffs.lua
UI\TabStyles.lua
UI\MoveMode.lua
Core\HealingDiagnostics.lua
Core\Bootstrap.lua
```

`Arsilus_Tank/Arsilus_Tank.toc`:

```
## Interface: 16001
## Title: Arsilus |cffff9900Tank|r
## Notes: Your threat %, health % and who each enemy is hitting, on the enemy nameplates.
## Notes-esES: Tu % de amenaza, el % de vida y a quién pega cada enemigo, en las placas de los enemigos.
## Notes-esMX: Tu % de amenaza, el % de vida y a quién pega cada enemigo, en las placas de los enemigos.
## Author: jotagalindo
## Version: 0.1.0
## Dependencies: Arsilus
## IconTexture: Interface\AddOns\Arsilus\Media\Logo

Core\Init.lua
Locales\enUS.lua
Locales\esES.lua
Core\Database.lua
Frames\NamePlateThreat.lua
UI\TabPlates.lua
Core\TankDiagnostics.lua
Core\Bootstrap.lua
```

`Arsilus_Bags/Arsilus_Bags.toc`: editar las líneas de cabecera del TOC movido (la lista de ficheros no cambia):

```
## Interface: 16001
## Title: Arsilus |cffff9900Bags|r
## Notes: Every bag in one window by sections, the bank, your other characters and item counts in tooltips.
## Notes-esES: Todas las bolsas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.
## Notes-esMX: Todas las bolsas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.
## Author: jotagalindo
## Version: 0.1.0
## Dependencies: Arsilus
## SavedVariables: ArsilusBagsDB
## IconTexture: Interface\AddOns\Arsilus_Bags\Media\Bags
```

`Healsilus/Healsilus.toc`:

```
## Interface: 16001
## Title: Healsilus |cff999999(Arsilus)|r
## Notes: Hands your Healsilus settings over to Arsilus. Keep it enabled until every Arsilus module you use has loaded once with it; then you can remove it.
## Notes-esES: Pasa tu configuración de Healsilus a Arsilus. Déjalo activado hasta que cada módulo de Arsilus que uses se haya cargado una vez con él; después puedes quitarlo.
## Notes-esMX: Pasa tu configuración de Healsilus a Arsilus. Déjalo activado hasta que cada módulo de Arsilus que uses se haya cargado una vez con él; después puedes quitarlo.
## Author: jotagalindo
## Version: 0.1.0
## SavedVariables: HealsilusDB
## IconTexture: Interface\AddOns\Arsilus\Media\Logo

Handover.lua
```

`Healsilus/Handover.lua`:

```lua
-- Addon de transición de Healsilus a Arsilus. Solo existe para que el cliente cargue HealsilusDB: los datos
-- guardados van en un fichero con el nombre de la carpeta del addon, así que Arsilus no los vería sin él.
-- El núcleo (Arsilus/Core/Handover.lua) los lee la primera vez que arranca y nunca los cambia ni los borra.
```

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "Arsilus: reparto de Healsilus en núcleo, curación, tanque, bolsas y addon de transición

Solo mueve ficheros y escribe los TOC; el código se adapta en los commits siguientes.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 4: Infraestructura de pruebas y reparto de las traducciones

**Files:**
- Modify: `tests/lib/loader.lua` (entero: 38 líneas)
- Create: `tests/lib/saved_data.lua`
- Modify: `tests/run.lua`, `tests/lib/wow_stubs.lua`
- Create: `tests/core/test_loader.lua`
- Create: `Arsilus_Healing/Locales/enUS.lua`, `Arsilus_Healing/Locales/esES.lua`, `Arsilus_Tank/Locales/enUS.lua`, `Arsilus_Tank/Locales/esES.lua` (con el script de reparto)
- Modify: `Arsilus/Locales/enUS.lua`, `Arsilus/Locales/esES.lua`

- [ ] **Step 1: Escribir la prueba del cargador**

`tests/core/test_loader.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

describe("Loader.LoadAddons", function()
  it("loads only the core prelude when only core files are listed", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua" })
    assertEquals(addons.core.name, "Arsilus")
    assertTrue(addons.core.Events ~= nil)
    assertTrue(addons.core.Database == nil)
    assertTrue(addons.healing == nil)
  end)

  it("loads the whole core except its bootstrap before a module, in a strict environment", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" })
    for _, service in ipairs({ "Events", "Database", "Modules", "Profiles", "Widgets", "Config", "Commands" }) do
      assertTrue(addons.core[service] ~= nil, service)
    end
    assertEquals(addons.tank.name, "Arsilus_Tank")
    assertTrue(addons.tank.Core == addons.core)
    assertTrue(environment.Arsilus == addons.core)
  end)

  it("keeps loading into the same tables when called again with the same environment", function()
    local environment = Stubs.NewEnvironment()
    local first = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua" })
    local second = Loader.LoadAddons(environment, { "Arsilus/Core/CombatQueue.lua" })
    assertTrue(first.core == second.core)
    assertTrue(second.core.CombatQueue ~= nil)
  end)

  it("refuses a file outside the addon folders", function()
    local ok, failure = pcall(Loader.LoadAddons, Stubs.NewEnvironment(), { "Core/Init.lua" })
    assertEquals(ok, false)
    assertTrue(string.find(tostring(failure), "not an addon file", 1, true) ~= nil, tostring(failure))
  end)
end)
```

Esta prueba usa `Arsilus_Tank/Core/Database.lua`, que se crea en la tarea 12: hasta entonces su segundo caso
falla con "cannot open". Es esperado; el resto debe pasar ya en el Step 5.

- [ ] **Step 2: Sustituir `tests/lib/loader.lua`**

El fichero entero cambia de forma (la función `Load` conserva su firma pero ya no tiene valores por defecto
escondidos), así que se escribe completo:

```lua
-- Carga ficheros de los addons en un entorno falso, pasando (nombre del addon, ns) como hace el cliente.
local Loader = {}

-- Carpeta de cada addon del repositorio en orden de carga (el núcleo antes que sus módulos) y la clave con
-- la que LoadAddons devuelve su tabla.
Loader.ADDONS = { "Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags" }
Loader.KEYS = {
  Healsilus = "stub", Arsilus = "core", Arsilus_Healing = "healing", Arsilus_Tank = "tank", Arsilus_Bags = "bags",
}
-- Ficheros que cada módulo carga siempre antes que los demás (los primeros de su TOC).
Loader.PRELUDES = {
  Arsilus_Healing = { "Arsilus_Healing/Core/Init.lua", "Arsilus_Healing/Locales/enUS.lua", "Arsilus_Healing/Core/Extensions.lua" },
  Arsilus_Tank = { "Arsilus_Tank/Core/Init.lua", "Arsilus_Tank/Locales/enUS.lua" },
  Arsilus_Bags = { "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua" },
}

-- Ejecuta cada fichero en el entorno con (addonName, ns), como el cliente. Devuelve ns.
function Loader.Load(environment, files, ns, addonName)
  for _, path in ipairs(files) do
    local chunk, loadError = loadfile(path)
    if not chunk then
      error(loadError, 2)
    end
    setfenv(chunk, environment)
    chunk(addonName, ns)
  end
  return ns
end

-- Lista de ficheros del TOC con barras normales, en orden de carga y con la carpeta del TOC delante.
function Loader.TocFiles(tocPath)
  local folder = string.match(tocPath, "^(.*/)") or ""
  local handle = assert(io.open(tocPath, "rb"))
  local content = handle:read("*a")
  handle:close()
  local files = {}
  for line in string.gmatch(content, "[^\r\n]+") do
    local trimmed = string.match(line, "^%s*(.-)%s*$")
    if trimmed ~= "" and string.sub(trimmed, 1, 1) ~= "#" then
      files[#files + 1] = folder .. (string.gsub(trimmed, "\\", "/"))
    end
  end
  return files
end

-- Lo que el núcleo carga antes de lo pedido: si se cargan módulos, todo su TOC salvo el arranque (como en el
-- juego, donde el núcleo está entero antes que ellos); si no, solo Init y los textos en inglés.
local function CorePrelude(withModules)
  if not withModules then
    return { "Arsilus/Core/Init.lua", "Arsilus/Locales/enUS.lua" }
  end
  local files = {}
  for _, path in ipairs(Loader.TocFiles("Arsilus/Arsilus.toc")) do
    if path ~= "Arsilus/Core/Bootstrap.lua" then
      files[#files + 1] = path
    end
  end
  return files
end

-- Carga ficheros de varios addons: los reparte por su carpeta, carga el núcleo antes que los módulos y, la
-- primera vez que carga un addon, sus ficheros de arranque (sin repetir los que ya estén en la lista). Con
-- el mismo entorno, otra llamada sigue con las mismas tablas. Devuelve { stub, core, healing, tank, bags }
-- con las tablas de los addons cargados hasta ahora.
function Loader.LoadAddons(environment, files)
  local loaded = rawget(environment, "__addons") or {}
  environment.__addons = loaded
  local byFolder = {}
  local withModules = false
  for _, path in ipairs(files) do
    local folder = string.match(path, "^([^/]+)/")
    if not Loader.KEYS[folder] then
      error("not an addon file: " .. tostring(path), 2)
    end
    byFolder[folder] = byFolder[folder] or {}
    table.insert(byFolder[folder], path)
    withModules = withModules or (folder ~= "Arsilus" and folder ~= "Healsilus")
  end
  if withModules and not byFolder.Arsilus then
    byFolder.Arsilus = {}
  end
  for _, folder in ipairs(Loader.ADDONS) do
    local listed = byFolder[folder]
    if listed then
      local queue, queued = {}, {}
      local ns = loaded[folder]
      if not ns then
        ns = {}
        loaded[folder] = ns
        local prelude = folder == "Arsilus" and CorePrelude(withModules) or Loader.PRELUDES[folder] or {}
        for _, path in ipairs(prelude) do
          queue[#queue + 1] = path
          queued[path] = true
        end
      end
      for _, path in ipairs(listed) do
        if not queued[path] then
          queue[#queue + 1] = path
          queued[path] = true
        end
      end
      Loader.Load(environment, queue, ns, folder)
    end
  end
  local addons = {}
  for folder, ns in pairs(loaded) do
    addons[Loader.KEYS[folder]] = ns
  end
  return addons
end

return Loader
```

- [ ] **Step 3: Escribir `tests/lib/saved_data.lua`**

```lua
-- Datos guardados en las pruebas: pone ArsilusDB y HealsilusDB (para el traspaso) en el entorno, registra los
-- apartados de los módulos cargados que aún no lo estén (en el juego lo hace su Bootstrap) y arranca la base de
-- datos del núcleo como en ADDON_LOADED. false en vez de nil: en un entorno permisivo un global ausente
-- devuelve un objeto falso.
local SavedData = {}

-- saved: { arsilus = tabla de ArsilusDB, healsilus = tabla de HealsilusDB }, ambas opcionales.
-- Devuelve ArsilusDB ya normalizado.
function SavedData.Start(environment, addons, saved)
  saved = saved or {}
  environment.ArsilusDB = saved.arsilus or false
  environment.HealsilusDB = saved.healsilus or false
  local Database = addons.core.Database
  for _, key in ipairs({ "healing", "tank" }) do
    local module = addons[key]
    if module and module.Database and module.Database.Register and not Database.sections[key] then
      module.Database.Register()
    end
  end
  return Database:Initialize()
end

return SavedData
```

- [ ] **Step 4: Filtro y listas de `tests/run.lua`**

Editar la cabecera y el bucle (la lista `TEST_FILES` ya tiene las rutas nuevas tras el script de la tarea 3; se
añade `tests/core/test_loader.lua` justo después de `tests/core/test_init.lua`):

```lua
-- Ejecuta las pruebas offline: luajit tests/run.lua [filtro] (desde la raíz del repositorio). Con filtro, solo
-- los ficheros cuya ruta lo contiene: luajit tests/run.lua tests/core
package.path = "./tests/lib/?.lua;" .. package.path
local Harness = require("harness")
local filter = arg and arg[1]
```

```lua
for _, path in ipairs(TEST_FILES) do
  if not filter or string.find(path, filter, 1, true) then
    local chunk, loadError = loadfile(path)
    if not chunk then
      Harness.failed = Harness.failed + 1
      Harness.failures[#Harness.failures + 1] = path .. "\n" .. tostring(loadError)
    else
      Harness.describe(path, chunk)
    end
  end
end
```

- [ ] **Step 5: Ejecutar la prueba del cargador y completar los stubs**

Run: `luajit tests/run.lua tests/core/test_loader`
Expected: falla el segundo caso. Hasta la tarea 12 falla por `Arsilus_Tank/Core/Database.lua`; antes de eso,
cargar el núcleo entero en un entorno estricto falla por globales que `Stubs.NewEnvironment` no trae. Añadir a
`Stubs.NewEnvironment` (en `tests/lib/wow_stubs.lua`, junto a `environment.UIParent`) exactamente los que pida
el error, que según el código del núcleo son:

```lua
  -- Lo que el núcleo toca al cargarse (diálogos, ventanas que cierra Esc, comandos y textos de botones).
  environment.StaticPopupDialogs = {}
  environment.UISpecialFrames = {}
  environment.SlashCmdList = {}
  environment.YES = "Yes"
  environment.NO = "No"
```

Repetir hasta que el único fallo sea el fichero de tanque que aún no existe. Los cuatro casos pasan en la tarea 12.

- [ ] **Step 6: Escribir el script de reparto de traducciones**

`C:\Users\JONS~1\AppData\Local\Temp\claude\s\311016271771\scratchpad\split_locales.py`:

```python
"""Reparte las claves de Arsilus/Locales entre el núcleo, la curación y el tanque según qué ficheros las usan
(L.CLAVE). Una clave que usa el núcleo, o la curación y el tanque a la vez, se queda en el núcleo; FORCE fija
las que cambian de sitio con el rework. Uso (desde la raíz): python <ruta>/split_locales.py"""
import pathlib
import re

AREAS = {"core": "Arsilus", "healing": "Arsilus_Healing", "tank": "Arsilus_Tank"}
FORCE = {
    "core": ["POINT_TOPLEFT", "POINT_TOP", "POINT_TOPRIGHT", "POINT_LEFT", "POINT_CENTER", "POINT_RIGHT",
             "POINT_BOTTOMLEFT", "POINT_BOTTOM", "POINT_BOTTOMRIGHT", "AURA_POSITION_ABOVE", "AURA_POSITION_BELOW",
             "AURA_POSITION_OUTSIDE_LEFT", "AURA_POSITION_OUTSIDE_RIGHT", "MINIMAP_SHOW"],
    "healing": ["DIAG_AURA_CONTAINER", "DIAG_ALPHA_BOOLEAN", "DIAG_AURAS", "DIAG_AURA_READS",
                "DIAG_NEVER_SECRET_BUFFS", "DIAG_THREAT", "DIAG_SPELLS_OK", "DIAG_SPELLS_MISSING",
                "DIAG_HEADER_BUTTONS", "DIAG_STYLE", "LOCKED", "UNLOCKED", "CONFIG_MOVE_FRAMES", "CONFIG_STYLE"],
    "tank": ["DIAG_PLATES", "DIAG_PLATES_JOINED", "DIAG_PLATE_LEVEL"],
}
HEADERS = {
    "enUS": "-- Textos en inglés del módulo de {name}: se cargan siempre y sirven de respaldo para cualquier idioma.\n"
            "-- Lo que no está aquí sale de los textos del núcleo (Arsilus/Locales).\n"
            "local _, ns = ...\nlocal L = ns.L\n",
    "esES": "-- Textos en español del módulo de {name} (clientes esES y esMX).\n"
            "local _, ns = ...\n\nlocal locale = GetLocale()\n"
            "if locale ~= \"esES\" and locale ~= \"esMX\" then\n  return\nend\n\nlocal L = ns.L\n",
}
NAMES = {"healing": "curación", "tank": "tanque"}
KEY_LINE = re.compile(r"^L\.([A-Za-z_][A-Za-z0-9_]*)\s*=")
USE = re.compile(r"(?<![A-Za-z0-9_])L\.([A-Za-z_][A-Za-z0-9_]*)")


def usages():
    used = {area: set() for area in AREAS}
    for area, folder in AREAS.items():
        for path in pathlib.Path(folder).rglob("*.lua"):
            if "Locales" not in path.parts:
                used[area].update(USE.findall(path.read_text(encoding="utf-8")))
    return used


def destination(key, used):
    for area, keys in FORCE.items():
        if key in keys:
            return area
    if key in used["core"] or (key in used["healing"] and key in used["tank"]):
        return "core"
    if key in used["healing"]:
        return "healing"
    if key in used["tank"]:
        return "tank"
    return "core"


def split(locale, used):
    source = pathlib.Path(f"Arsilus/Locales/{locale}.lua")
    lines = source.read_text(encoding="utf-8").split("\n")
    kept, moved, pending_comments, seen_key = [], {"healing": [], "tank": []}, [], False
    for line in lines:
        match = KEY_LINE.match(line)
        if line.startswith("--") and seen_key:
            pending_comments.append(line)
            continue
        if match:
            seen_key = True
            area = destination(match.group(1), used)
            target = kept if area == "core" else moved[area]
            target.extend(pending_comments)
            target.append(line)
        else:
            kept.extend(pending_comments)
            kept.append(line)
        pending_comments = []
    kept.extend(pending_comments)
    source.write_text("\n".join(kept), encoding="utf-8", newline="")
    for area, entries in moved.items():
        target = pathlib.Path(f"{AREAS[area]}/Locales/{locale}.lua")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(HEADERS[locale].format(name=NAMES[area]) + "\n" + "\n".join(entries) + "\n",
                          encoding="utf-8", newline="")


used = usages()
for locale in ("enUS", "esES"):
    split(locale, used)
```

Los comentarios que preceden a una clave se van con ella; los de la cabecera del fichero (antes de la primera
clave) se quedan en el núcleo.

- [ ] **Step 7: Ejecutarlo y revisar**

```bash
python "C:/Users/JONS~1/AppData/Local/Temp/claude/s/311016271771/scratchpad/split_locales.py"
for file in Arsilus*/Locales/*.lua; do printf '%s ' "$file"; grep -c '^L\.' "$file"; done
git diff --stat
```

Expected: `enUS` y `esES` de cada carpeta con el mismo número de claves; la suma de las tres carpetas = 365 por
idioma. Leer los cuatro ficheros nuevos enteros: ningún comentario huérfano (un título de sección sin claves
debajo se borra) y ninguna clave de bolsas (las bolsas tienen sus propios textos).

- [ ] **Step 8: Commit**

```bash
git add -A
git commit -m "Pruebas: cargador por addons, datos guardados de prueba y textos repartidos por módulo

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 5: Núcleo — Init (`Share`, `Extend`, nombre y versión)

**Files:**
- Modify: `Arsilus/Core/Init.lua`
- Modify: `tests/core/test_init.lua`

- [ ] **Step 1: Adaptar y ampliar las pruebas de Init**

En `tests/core/test_init.lua`:
- Cada `Loader.Load(environment, X)` pasa a `Loader.LoadAddons(environment, X).core`.
- El caso "exposes the namespace as the Healsilus global" pasa a llamarse "exposes the namespace as the Arsilus
  global" y comprueba `environment.Arsilus == ns`.
- El caso "lists every modifier prefix and mouse button" se borra aquí (lo recoge la tarea 11 en
  `tests/healing/test_healing_init.lua`).
- El caso de la versión lee `Arsilus/Arsilus.toc`.
- Añadir estos casos dentro del mismo `describe("Init", …)`:

```lua
  it("prints with the Arsilus prefix and shows debug lines only when debug is on", function()
    local environment = Stubs.NewEnvironment()
    local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" }).core
    ns.Print("hello")
    assertEquals(environment.__state.printed[1], "|cff33ff99Arsilus:|r hello")
    ns.Debug("hidden")
    assertEquals(#environment.__state.printed, 1)
    ns.Database = { db = { global = { core = { debug = true } } } }
    ns.Debug("shown")
    assertEquals(environment.__state.printed[2], "|cff33ff99Arsilus:|r [debug] shown")
  end)

  it("reads additions first and calls the base functions with the base as self", function()
    local ns = LoadInit()
    local base = { count = 0, label = "base" }
    function base:Add(amount)
      self.count = self.count + amount
      return self
    end
    function base.Twice(value)
      return value * 2
    end
    local union = ns.Extend(base, { label = "union" })
    assertEquals(union.label, "union")
    assertTrue(union:Add(3) == base)
    assertEquals(base.count, 3)
    assertEquals(rawget(union, "count"), nil)
    assertEquals(union.Twice(4), 8)
    assertTrue(union.Add == union.Add, "the wrapper is reused")
  end)

  it("shares the core services with a module, with its own translations over the core ones", function()
    local environment = Stubs.NewEnvironment()
    local core = Loader.LoadAddons(environment, {
      "Arsilus/Core/Init.lua", "Arsilus/Core/Events.lua", "Arsilus/Core/Profiles.lua",
    }).core
    local module = core.Share({}, "Arsilus_Tank", "tank")
    assertEquals(module.name, "Arsilus_Tank")
    assertEquals(module.version, core.version)
    assertEquals(module.MEDIA_PATH, "Interface\\AddOns\\Arsilus_Tank\\Media\\")
    assertTrue(module.Core == core)
    for _, name in ipairs({ "Events", "Print", "RecordError", "IsSecret", "Extend" }) do
      assertTrue(module[name] == core[name], name)
    end
    core.L.SHARED_EXAMPLE = "core text"
    assertEquals(module.L.SHARED_EXAMPLE, "core text")
    module.L.SHARED_EXAMPLE = "module text"
    assertEquals(core.L.SHARED_EXAMPLE, "core text")
    assertEquals(module.Profiles.active, false)
  end)

  it("gives a module a tab helper that uses its icon folder and its group", function()
    local environment = Stubs.NewEnvironment()
    local core = Loader.LoadAddons(environment, { "Arsilus/Core/Init.lua" }).core
    local registered
    core.Config = {
      RegisterTab = function(_, ...)
        registered = { ... }
      end,
    }
    local module = core.Share({}, "Arsilus_Healing", "healing")
    local build, refresh = function() end, function() end
    module.RegisterTab("clicks", "Clicks", build, refresh)
    assertEquals(registered, { "clicks", "Clicks", build, refresh, "Interface\\AddOns\\Arsilus_Healing\\Media\\Icons\\clicks", "healing" })
  end)

  it("matches the version of every TOC", function()
    local ns = LoadInit()
    for _, toc in ipairs({ "Arsilus/Arsilus.toc", "Arsilus_Healing/Arsilus_Healing.toc", "Arsilus_Tank/Arsilus_Tank.toc",
      "Arsilus_Bags/Arsilus_Bags.toc", "Healsilus/Healsilus.toc" }) do
      local handle = assert(io.open(toc, "rb"))
      local version = string.match(handle:read("*a"), "## Version:%s*([^%s]+)")
      handle:close()
      assertEquals(version, ns.version, toc)
    end
  end)
```

- [ ] **Step 2: Ejecutarlas y verlas fallar**

Run: `luajit tests/run.lua tests/core/test_init`
Expected: FAIL en el prefijo ("Healsilus:"), `Extend`, `Share` (nil), el global y la versión ("0.0.5").

- [ ] **Step 3: Cambiar `Arsilus/Core/Init.lua`**

Cabecera, versión y global (sustituye las líneas 1–20 actuales: comentario, `ns.name`, `ns.version`,
`ns.MEDIA_PATH`, el global `Healsilus` y los prefijos/botones de ratón, que pasan a la curación en la tarea 11):

```lua
-- Arsilus: tabla del núcleo y utilidades seguras ante valores secretos. Los módulos (Arsilus_Healing,
-- Arsilus_Tank, Arsilus_Bags) la leen en el global Arsilus.
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

ns.name = addonName
-- Debe coincidir con "## Version" de las cinco TOC (tests/core/test_init.lua y tools/check.lua).
ns.version = "0.1.0"
-- Carpeta de las texturas propias (logo e iconos de la ventana), con el nombre real de la carpeta.
ns.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName) .. "\\Media\\"

-- Global del núcleo: lo leen los módulos al cargarse y sirve para /run. Los otros globales son ArsilusDB,
-- los SLASH_ARSILUS* y las funciones del desplegable de addons (UI/MinimapButton.lua).
Arsilus = ns
```

`Print` y `Debug`:

```lua
function ns.Print(message)
  print("|cff33ff99Arsilus:|r " .. tostring(message))
end

-- La casilla de depuración vive en ArsilusDB.global.core (/ars debug).
function ns.Debug(message)
  local db = ns.Database and ns.Database.db
  if db and db.global.core.debug then
    ns.Print("[debug] " .. tostring(message))
  end
end
```

Al final del fichero, después de `ns.IsEventValid`:

```lua
-- Une a una pieza del núcleo lo que le añade un módulo sin escribir en la tabla del núcleo: se lee primero lo
-- añadido y, si no está, lo de base. Las funciones de base llamadas con ":" sobre la unión reciben base como
-- self, así que lo que guardan se queda en la pieza del núcleo (que es la que ven los demás módulos).
function ns.Extend(base, additions)
  local wrappers = {}
  return setmetatable(additions, {
    __index = function(union, key)
      local value = base[key]
      if type(value) ~= "function" then
        return value
      end
      local wrapper = wrappers[value]
      if not wrapper then
        wrapper = function(first, ...)
          if first == union then
            return value(base, ...)
          end
          return value(first, ...)
        end
        wrappers[value] = wrapper
      end
      return wrapper
    end,
  })
end

-- Servicios del núcleo que los módulos usan con el mismo nombre (ns.Events, ns.Print…): así el código que
-- viene de Healsilus no cambia. Profiles no está: cada módulo recibe una vista con solo su apartado.
ns.SHARED_NAMES = {
  "IsSecret", "IsSet", "ReadableRole", "IsTank", "CanReadAuras", "DeepCopy", "Print", "Debug", "RecordError",
  "CharacterKey", "IsEventValid", "Extend", "Diagnostics", "Events", "CombatQueue", "Modules", "Media", "Curves",
  "Widgets", "Config", "Commands", "MinimapButton", "Serializer",
}

-- Prepara la tabla de un módulo: nombre, versión, carpeta de sus texturas, el núcleo (Core), los servicios
-- compartidos, traducciones propias que caen en las del núcleo, la vista de su apartado de los perfiles
-- (section) y RegisterTab, que pone sus pestañas en su grupo con su icono (Media/Icons/<clave>).
function ns.Share(moduleNs, moduleName, section)
  moduleNs.name = moduleName
  moduleNs.version = ns.version
  moduleNs.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(moduleName) .. "\\Media\\"
  moduleNs.Core = ns
  moduleNs.L = setmetatable({}, { __index = ns.L })
  for _, name in ipairs(ns.SHARED_NAMES) do
    moduleNs[name] = ns[name]
  end
  moduleNs.Profiles = ns.Profiles:View(section)
  function moduleNs.RegisterTab(key, label, build, refresh)
    ns.Config:RegisterTab(key, label, build, refresh, moduleNs.MEDIA_PATH .. "Icons\\" .. key, section)
  end
  return moduleNs
end
```

`ns.Profiles:View` se escribe en la tarea 7; el caso de `Share` sigue fallando hasta entonces.

- [ ] **Step 4: Ejecutar**

Run: `luajit tests/run.lua tests/core/test_init`
Expected: todo pasa salvo "shares the core services…" (falta `Profiles:View`, tarea 7) y "matches the version
of every TOC" si alguna TOC aún dice 0.0.5 (las de la tarea 3 ya dicen 0.1.0).

- [ ] **Step 5: Commit**

```bash
git add Arsilus/Core/Init.lua tests/core/test_init.lua
git commit -m "Núcleo: global Arsilus, Share y Extend para los módulos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 6: Núcleo — base de datos y traspaso

**Files:**
- Create: `Arsilus/Core/Database.lua`, `Arsilus/Core/Handover.lua`
- Test: `tests/core/test_database.lua` (nuevo; el antiguo ya está en `tests/healing/`), `tests/core/test_handover.lua`
- Modify: `tests/run.lua` (añadir los dos ficheros tras `tests/core/test_combat_queue.lua`)

- [ ] **Step 1: Escribir las pruebas de la base de datos**

`tests/core/test_database.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua" }
local EXAMPLE_DEFAULTS = { size = 10, mode = "A" }

-- Apartado de ejemplo: un tamaño entre 1 y 20 y un modo A o B; la clase MAGE trae otros valores de serie.
local function ExampleSpec(Database, overrides)
  local rules = {
    enumFor = function(key)
      if key == "mode" then
        return { A = true, B = true }
      end
      return nil
    end,
    ranges = { size = { 1, 20 } },
  }
  local spec = {
    version = 1,
    profile = {
      defaults = function()
        return { size = 10, mode = "A" }
      end,
      classDefault = function(classToken)
        if classToken == "MAGE" then
          return { size = 15, mode = "B" }
        end
        return nil
      end,
      normalize = function(section, fixes)
        Database.FillDefaults(section, EXAMPLE_DEFAULTS, "example", fixes, rules)
        return section
      end,
      validate = function()
        return true
      end,
    },
    migrations = {},
  }
  for key, value in pairs(overrides or {}) do
    spec[key] = value
  end
  return spec
end

local function Load(saved)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved
  return core, environment
end

local function Sorted(list)
  local copy = {}
  for position, value in ipairs(list) do
    copy[position] = value
  end
  table.sort(copy)
  return copy
end

describe("Database (core)", function()
  it("creates ArsilusDB with the core defaults the first time", function()
    local core, environment = Load(nil)
    local db = core.Database:Initialize()
    assertTrue(environment.ArsilusDB == db)
    assertEquals(db.version, 1)
    assertEquals(db.global.core, { minimap = { angle = 225, hide = false }, debug = false })
    assertEquals(db.classProfiles, {})
    assertEquals(db.characters, {})
    assertEquals(db.sectionVersions, {})
    assertEquals(db.migratedFrom, nil)
  end)

  it("repairs characters and keeps only the modules really switched off", function()
    local core = Load({
      version = 1,
      classProfiles = { DRUID = {}, BAD = 1 },
      characters = {
        ["Arsilus-Bah"] = {
          class = 5, useClassProfile = "yes", own = 7, specs = { [1] = {}, [0] = {}, x = 3 },
          disabledModules = { tank = true, bags = "no" },
        },
        broken = 4,
      },
    })
    local db = core.Database:Initialize()
    assertEquals(db.characters["Arsilus-Bah"], {
      useClassProfile = true, useSpecProfiles = false, specs = { [1] = {} }, disabledModules = { tank = true },
    })
    assertEquals(db.characters.broken, nil)
    assertEquals(db.classProfiles.BAD, nil)
    assertEquals(Sorted(core.Database.fixes), Sorted({
      "characters.own", "characters.specs.0", "characters.specs.x", "characters.broken", "classProfiles.BAD",
    }))
  end)

  it("fills a section registered before loading in every stored profile, with the class default if any", function()
    local core = Load({
      classProfiles = { MAGE = {}, DRUID = { example = { size = 99, mode = "Z" } } },
      characters = { ["Arsilus-Bah"] = { class = "MAGE", own = {}, specs = { [2] = {} } } },
    })
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(db.classProfiles.MAGE.example, { size = 15, mode = "B" })
    assertEquals(db.classProfiles.DRUID.example, { size = 20, mode = "A" })
    assertEquals(db.characters["Arsilus-Bah"].own.example, { size = 15, mode = "B" })
    assertEquals(db.characters["Arsilus-Bah"].specs[2].example, { size = 15, mode = "B" })
    assertEquals(db.sectionVersions.example, 1)
    assertEquals(Sorted(core.Database.fixes), { "example.mode", "example.size" })
  end)

  it("prepares a section registered after loading at once", function()
    local core = Load({ classProfiles = { DRUID = {} } })
    local db = core.Database:Initialize()
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    assertEquals(db.classProfiles.DRUID.example, { size = 10, mode = "A" })
  end)

  it("leaves the sections of modules that are not loaded untouched", function()
    local core = Load({ classProfiles = { DRUID = { other = { anything = "kept" } } }, sectionVersions = { other = 4 } })
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(db.classProfiles.DRUID.other, { anything = "kept" })
    assertEquals(db.sectionVersions.other, 4)
  end)

  it("runs the section migrations from the stored version and saves the new one", function()
    local core = Load({
      sectionVersions = { example = 1 },
      classProfiles = { DRUID = { example = { size = 4, mode = "A" } } },
      global = { example = { count = 0 } },
    })
    core.Database.RegisterSection("example", ExampleSpec(core.Database, {
      version = 3,
      global = {
        normalize = function(global)
          return global
        end,
      },
      migrations = {
        [1] = {
          profile = function(section)
            section.size = section.size + 1
          end,
          global = function(global)
            global.count = global.count + 1
          end,
        },
        [2] = {
          profile = function(section)
            section.size = section.size * 2
          end,
        },
      },
    }))
    local db = core.Database:Initialize()
    assertEquals(db.classProfiles.DRUID.example.size, 10)
    assertEquals(db.global.example.count, 1)
    assertEquals(db.sectionVersions.example, 3)
  end)

  it("records a section saved by a newer version", function()
    local core = Load({ sectionVersions = { example = 5 } })
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(db.sectionVersions.example, 5)
    assertEquals(core.Database.fixes, { "section example version 5 is newer than this addon" })
  end)

  it("records a failing section and still prepares the others", function()
    local core = Load({ classProfiles = { DRUID = {} } })
    core.Database.RegisterSection("broken", ExampleSpec(core.Database, {
      profile = {
        defaults = function()
          error("broken defaults")
        end,
      },
    }))
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    local db = core.Database:Initialize()
    assertEquals(core.Diagnostics.errors[1].context, "Database:broken")
    assertEquals(db.classProfiles.DRUID.example, { size = 10, mode = "A" })
  end)

  it("refuses a section registered twice or without a version", function()
    local core = Load(nil)
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    assertEquals(pcall(core.Database.RegisterSection, "example", ExampleSpec(core.Database)), false)
    assertEquals(pcall(core.Database.RegisterSection, "other", ExampleSpec(core.Database, { version = 0 })), false)
  end)

  it("builds new profiles and fills only the sections a profile lacks", function()
    local core = Load(nil)
    core.Database.RegisterSection("example", ExampleSpec(core.Database))
    core.Database:Initialize()
    assertEquals(core.Database.NewProfile("MAGE"), { example = { size = 15, mode = "B" } })
    local profile = { example = { size = 3, mode = "B" }, other = 1 }
    assertTrue(core.Database.EnsureSections(profile, "DRUID") == profile)
    assertEquals(profile, { example = { size = 3, mode = "B" }, other = 1 })
    assertEquals(core.Database.EnsureSections({}, "DRUID"), { example = { size = 10, mode = "A" } })
  end)

  it("fills defaults without mixing opaque tables, and fixes enums and ranges", function()
    local core = Load(nil)
    local fixes = {}
    local target = { list = { 7 }, size = 50, mode = "Z", nested = { flag = "x" } }
    core.Database.FillDefaults(target, { list = { 1 }, size = 10, mode = "A", nested = { flag = true }, extra = { 1 } },
      "", fixes, {
        opaque = { list = true },
        enumFor = function(key)
          return key == "mode" and { A = true } or nil
        end,
        ranges = { size = { 1, 20 } },
      })
    assertEquals(target, { list = { 7 }, size = 20, mode = "A", nested = { flag = true }, extra = { 1 } })
    assertEquals(Sorted(fixes), { "mode", "nested.flag", "size" })
  end)
end)
```

- [ ] **Step 2: Escribir las pruebas del traspaso**

`tests/core/test_handover.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua" }

local function Legacy()
  return {
    version = 8, debug = true, minimap = { angle = 90, hide = true },
    classProfiles = { DRUID = { frames = { showPets = true }, plates = { threat = { show = false } } } },
    characters = {
      ["Arsilus-Bah"] = {
        class = "DRUID", useClassProfile = false, useSpecProfiles = true,
        own = { plates = { health = { show = false } } }, specs = { [2] = { plates = {} } },
      },
    },
    disabledCharacters = { ["Arsilus-Bah"] = true, ["Gone-Bah"] = true, ["Other-Bah"] = false },
    styles = { Mine = {}, Yours = {} },
  }
end

-- Apartado "tank" de prueba: guarda en la cuenta cuántos estilos había y marca lo que pasa por sus pasos.
local function TankSpec(version)
  return {
    version = version or 1,
    profile = {
      defaults = function()
        return {}
      end,
      normalize = function(section)
        return section
      end,
      validate = function()
        return true
      end,
    },
    global = {
      normalize = function(global)
        return global
      end,
    },
    migrations = {
      [1] = {
        profile = function(section)
          section.migrated = true
        end,
      },
    },
    legacy = {
      upgrade = function(copy)
        copy.upgraded = true
      end,
      global = function(copy)
        local count = 0
        for _ in pairs(copy.styles) do
          count = count + 1
        end
        return { styles = count, upgraded = copy.upgraded }
      end,
    },
  }
end

local function Start(saved, legacy, register)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved
  environment.HealsilusDB = legacy
  if register then
    core.Database.RegisterSection("tank", register)
  end
  return core.Database:Initialize(), core, environment
end

describe("Handover", function()
  it("does nothing without HealsilusDB", function()
    local db = Start(nil, nil, TankSpec())
    assertEquals(db.migratedFrom, nil)
    assertEquals(db.legacyImported, {})
  end)

  it("copies characters, empty profile slots, switched-off characters, minimap and debug", function()
    local db = Start(nil, Legacy())
    assertEquals(db.migratedFrom, "HealsilusDB")
    assertEquals(db.classProfiles, { DRUID = {} })
    assertEquals(db.characters["Arsilus-Bah"], {
      class = "DRUID", useClassProfile = false, useSpecProfiles = true, own = {}, specs = { [2] = {} },
      disabledModules = { healing = true },
    })
    assertEquals(db.characters["Gone-Bah"].disabledModules, { healing = true })
    assertEquals(db.characters["Other-Bah"], nil)
    assertEquals(db.global.core, { minimap = { angle = 90, hide = true }, debug = true })
  end)

  it("brings each module's part of every profile the first time it loads, then migrates it", function()
    local db = Start(nil, Legacy(), TankSpec(2))
    assertEquals(db.classProfiles.DRUID.tank, { plates = { threat = { show = false } }, migrated = true })
    assertEquals(db.classProfiles.DRUID.healing, nil)
    assertEquals(db.characters["Arsilus-Bah"].own.tank, { plates = { health = { show = false } }, migrated = true })
    assertEquals(db.characters["Arsilus-Bah"].specs[2].tank, { plates = {}, migrated = true })
    assertEquals(db.global.tank, { styles = 2, upgraded = true })
    assertEquals(db.sectionVersions.tank, 2)
    assertEquals(db.legacyImported, { tank = true })
  end)

  it("never changes HealsilusDB", function()
    local legacy = Legacy()
    local _, core = Start(nil, legacy, TankSpec())
    local expected = Legacy()
    assertEquals(legacy, expected)
    assertTrue(core.Handover.Legacy() == legacy)
  end)

  it("does not import again once the section exists", function()
    local first = Start(nil, Legacy(), TankSpec())
    local changed = Legacy()
    changed.classProfiles.DRUID.plates.threat.show = true
    local db = Start(first, changed, TankSpec())
    assertEquals(db.classProfiles.DRUID.tank.plates.threat.show, false)
  end)

  it("imports a module that loads in a later session", function()
    local first = Start(nil, Legacy())
    assertEquals(first.classProfiles.DRUID.tank, nil)
    local db = Start(first, Legacy(), TankSpec())
    assertEquals(db.classProfiles.DRUID.tank.plates, { threat = { show = false } })
    assertEquals(db.legacyImported, { tank = true })
  end)

  it("splits a Healsilus profile into sections and names a field it does not know", function()
    local _, core = Start(nil, nil)
    local sections = core.Handover.SplitProfile({ bindings = {}, frames = { locked = true }, plates = {} })
    assertEquals(sections, { healing = { bindings = {}, frames = { locked = true } }, tank = { plates = {} } })
    local missing, field = core.Handover.SplitProfile({ bindings = {}, strange = 1 })
    assertEquals(missing, nil)
    assertEquals(field, "strange")
  end)
end)
```

- [ ] **Step 3: Ejecutarlas y verlas fallar**

Run: `luajit tests/run.lua tests/core/test_database` y `luajit tests/run.lua tests/core/test_handover`
Expected: FAIL al cargar: `cannot open Arsilus/Core/Handover.lua`.

- [ ] **Step 4: Escribir `Arsilus/Core/Handover.lua`**

```lua
-- Traspaso desde Healsilus. La primera vez que se crea ArsilusDB, si existe HealsilusDB (lo carga el addon de
-- transición Healsilus), el núcleo copia personajes, minimapa y depuración (ImportCore). Cada módulo, la
-- primera vez que se carga (ese día o en otra sesión), trae su parte (ImportSection). HealsilusDB nunca se
-- cambia ni se borra.
local _, ns = ...

-- LEGACY_SECTION_VERSION: versión del apartado de un módulo recién traído de Healsilus; sus migraciones lo
-- llevan desde ahí a la actual.
local Handover = { SOURCE = "HealsilusDB", LEGACY_SECTION_VERSION = 1 }
ns.Handover = Handover

-- De qué apartado es cada campo de un perfil de Healsilus.
Handover.PROFILE_OWNERS = {
  bindings = "healing", clicks = "healing", frames = "healing", auras = "healing", buffs = "healing",
  styleRules = "healing", plates = "tank",
}

local function TableOr(value)
  return type(value) == "table" and value or {}
end

-- HealsilusDB si el cliente lo ha cargado; nil si no.
function Handover.Legacy()
  if type(HealsilusDB) == "table" then
    return HealsilusDB
  end
  return nil
end

-- visit(perfil) por cada perfil de HealsilusDB (de clase, propio y por especialización) que es una tabla. Lo
-- usan los pasos antiguos de cada módulo (UpgradeLegacy) sobre su copia.
function Handover.EachLegacyProfile(legacy, visit)
  for _, profile in pairs(TableOr(legacy.classProfiles)) do
    if type(profile) == "table" then
      visit(profile)
    end
  end
  for _, character in pairs(TableOr(legacy.characters)) do
    if type(character) == "table" then
      if type(character.own) == "table" then
        visit(character.own)
      end
      for _, profile in pairs(TableOr(character.specs)) do
        if type(profile) == "table" then
          visit(profile)
        end
      end
    end
  end
end

-- Al crear ArsilusDB: los personajes (clase, opciones de perfil y un hueco vacío por cada perfil propio o de
-- especialización), los que tenían Healsilus apagado (su curación queda apagada), el minimapa y la depuración.
-- Lo demás lo normaliza Database:Initialize. Devuelve true si había algo que traspasar.
function Handover.ImportCore(db)
  local legacy = Handover.Legacy()
  if not legacy then
    return false
  end
  db.classProfiles, db.characters = {}, {}
  for classToken, profile in pairs(TableOr(legacy.classProfiles)) do
    if type(classToken) == "string" and type(profile) == "table" then
      db.classProfiles[classToken] = {}
    end
  end
  for characterKey, character in pairs(TableOr(legacy.characters)) do
    if type(characterKey) == "string" and type(character) == "table" then
      local copy = {
        class = character.class, useClassProfile = character.useClassProfile,
        useSpecProfiles = character.useSpecProfiles, specs = {}, disabledModules = {},
      }
      if type(character.own) == "table" then
        copy.own = {}
      end
      for specIndex, profile in pairs(TableOr(character.specs)) do
        if type(profile) == "table" then
          copy.specs[specIndex] = {}
        end
      end
      db.characters[characterKey] = copy
    end
  end
  for characterKey, disabled in pairs(TableOr(legacy.disabledCharacters)) do
    if type(characterKey) == "string" and disabled == true then
      local character = db.characters[characterKey] or { specs = {}, disabledModules = {} }
      character.disabledModules.healing = true
      db.characters[characterKey] = character
    end
  end
  local minimap = TableOr(legacy.minimap)
  db.global = { core = { minimap = { angle = minimap.angle, hide = minimap.hide }, debug = legacy.debug } }
  db.migratedFrom = Handover.SOURCE
  return true
end

-- La parte de un perfil de Healsilus que es del apartado name.
function Handover.PartOf(flat, name)
  local part = {}
  for key, value in pairs(flat) do
    if Handover.PROFILE_OWNERS[key] == name then
      part[key] = value
    end
  end
  return part
end

-- Primera carga del módulo name tras un traspaso: pone al día una copia de HealsilusDB con sus pasos antiguos
-- (spec.legacy.upgrade), deja su parte en cada hueco de perfil que preparó ImportCore y su parte de la cuenta
-- (spec.legacy.global). Devuelve false si HealsilusDB ya no está (el addon de transición se quitó).
function Handover.ImportSection(db, name, spec)
  local legacy = Handover.Legacy()
  if not legacy then
    return false
  end
  local copy = ns.DeepCopy(legacy)
  spec.legacy.upgrade(copy)
  local function Place(target, source)
    if type(target) == "table" and type(source) == "table" then
      target[name] = Handover.PartOf(source, name)
    end
  end
  for classToken, profile in pairs(TableOr(copy.classProfiles)) do
    Place(db.classProfiles[classToken], profile)
  end
  for characterKey, character in pairs(TableOr(copy.characters)) do
    local target = db.characters[characterKey]
    if type(target) == "table" and type(character) == "table" then
      Place(target.own, character.own)
      for specIndex, profile in pairs(TableOr(character.specs)) do
        Place(target.specs[specIndex], profile)
      end
    end
  end
  if spec.global and spec.legacy.global then
    db.global[name] = spec.legacy.global(copy)
  end
  db.sectionVersions[name] = Handover.LEGACY_SECTION_VERSION
  db.legacyImported[name] = true
  return true
end

-- Perfil de Healsilus (texto HS2:) repartido por apartados: { healing = {...}, tank = {...} }. nil y el
-- nombre del campo si alguno no es de ningún apartado.
function Handover.SplitProfile(flat)
  local sections = {}
  for key, value in pairs(flat) do
    local owner = Handover.PROFILE_OWNERS[key]
    if not owner then
      return nil, tostring(key)
    end
    sections[owner] = sections[owner] or {}
    sections[owner][key] = value
  end
  return sections
end
```

- [ ] **Step 5: Escribir `Arsilus/Core/Database.lua`**

```lua
-- Datos guardados del núcleo (ArsilusDB): perfiles por clase, personaje y especialización, cada uno con un
-- apartado por módulo (Database.RegisterSection), y lo común de la cuenta (botón del minimapa y depuración).
-- Sin APIs de WoW: todo se prueba fuera del juego.
local _, ns = ...

local Database = { CURRENT_VERSION = 1, sections = {}, sectionOrder = {}, fixes = {}, db = nil }
ns.Database = Database

Database.DEFAULT_MINIMAP_ANGLE = 225

-- Los nueve puntos de un marco y, para lo que se coloca fuera de él (iconos de auras, textos de las placas),
-- sus cuatro lados.
Database.ANCHOR_POINTS = {
  TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
  RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
Database.POSITIONS = { ABOVE = true, BELOW = true, OUTSIDE_LEFT = true, OUTSIDE_RIGHT = true }
for point in pairs(Database.ANCHOR_POINTS) do
  Database.POSITIONS[point] = true
end

function Database.IsPositiveInteger(value)
  return type(value) == "number" and value > 0 and value % 1 == 0
end

-- Completa target con defaults sin tocar lo que el usuario ya tiene bien, y anota en fixes la ruta de cada
-- campo corregido ("frames.showTanks"). rules: opaque (claves cuyo contenido decide el usuario y nunca se
-- mezcla), enumFor(clave, ruta) (valores permitidos o nil) y ranges[clave] = { mínimo, máximo }.
function Database.FillDefaults(target, defaults, path, fixes, rules)
  for key, defaultValue in pairs(defaults) do
    local current = target[key]
    local fieldPath = path == "" and key or (path .. "." .. key)
    if current == nil then
      target[key] = ns.DeepCopy(defaultValue)
    elseif type(current) ~= type(defaultValue) then
      target[key] = ns.DeepCopy(defaultValue)
      fixes[#fixes + 1] = fieldPath
    elseif type(defaultValue) == "table" then
      if not (rules.opaque and rules.opaque[key]) then
        Database.FillDefaults(current, defaultValue, fieldPath, fixes, rules)
      end
    else
      local allowed = rules.enumFor and rules.enumFor(key, fieldPath)
      local range = rules.ranges and rules.ranges[key]
      if allowed and not allowed[current] then
        target[key] = defaultValue
        fixes[#fixes + 1] = fieldPath
      elseif range then
        local clamped = math.min(range[2], math.max(range[1], current))
        if clamped ~= current then
          target[key] = clamped
          fixes[#fixes + 1] = fieldPath
        end
      end
    end
  end
end

-- visit(perfil, clase) por cada perfil guardado: los de clase y los propios y por especialización de cada
-- personaje (con la clase del personaje). Solo tras normalizar los personajes (Initialize).
function Database.EachProfile(db, visit)
  for classToken, profile in pairs(db.classProfiles) do
    visit(profile, classToken)
  end
  for _, character in pairs(db.characters) do
    if character.own then
      visit(character.own, character.class)
    end
    for _, profile in pairs(character.specs) do
      visit(profile, character.class)
    end
  end
end

-- Apartado de un módulo. spec: version, profile = { defaults, classDefault, normalize, validate },
-- global = { normalize }, migrations[n] = { profile, global } (de la versión n a la n + 1) y legacy =
-- { upgrade, global } (traspaso desde Healsilus). Si ArsilusDB ya está cargado se prepara al momento.
function Database.RegisterSection(name, spec)
  if Database.sections[name] then
    error("Arsilus: section " .. tostring(name) .. " registered twice")
  end
  if not Database.IsPositiveInteger(spec.version) then
    error("Arsilus: section " .. tostring(name) .. " needs a positive integer version")
  end
  Database.sections[name] = spec
  Database.sectionOrder[#Database.sectionOrder + 1] = name
  if Database.db then
    Database:InitializeSection(name)
  end
end

-- Apartado name de serie para un perfil de esa clase (la de la clase si el módulo tiene una), normalizado.
function Database.NewSection(name, classToken)
  local profileSpec = Database.sections[name].profile
  local section = (profileSpec.classDefault and profileSpec.classDefault(classToken)) or profileSpec.defaults()
  return profileSpec.normalize(section, {})
end

-- Perfil nuevo con todos los apartados registrados.
function Database.NewProfile(classToken)
  local profile = {}
  for _, name in ipairs(Database.sectionOrder) do
    if Database.sections[name].profile then
      profile[name] = Database.NewSection(name, classToken)
    end
  end
  return profile
end

-- Pone de serie los apartados registrados que le falten a un perfil. Devuelve el mismo perfil.
function Database.EnsureSections(profile, classToken)
  for _, name in ipairs(Database.sectionOrder) do
    if Database.sections[name].profile and type(profile[name]) ~= "table" then
      profile[name] = Database.NewSection(name, classToken)
    end
  end
  return profile
end

-- Lleva datos del apartado name (kind: "profile" o "global") de la versión from a la actual con sus
-- migraciones. Una versión sin migración es un error.
function Database.UpgradeSection(name, kind, data, from)
  local spec = Database.sections[name]
  for version = from, spec.version - 1 do
    local step = spec.migrations and spec.migrations[version]
    if not step then
      error("Arsilus: section " .. tostring(name) .. " has no migration from version " .. version)
    end
    if step[kind] then
      step[kind](data)
    end
  end
end

-- Prepara el apartado name: lo trae de Healsilus si es su primera carga tras un traspaso, lo lleva a su
-- versión, normaliza su parte de la cuenta y la de cada perfil (de serie donde falte).
function Database:PrepareSection(name)
  local spec, db, fixes = self.sections[name], self.db, self.fixes
  local versions = db.sectionVersions
  if versions[name] == nil and db.migratedFrom == ns.Handover.SOURCE and spec.legacy then
    ns.Handover.ImportSection(db, name, spec)
  end
  local stored = versions[name] or spec.version
  if stored > spec.version then
    fixes[#fixes + 1] = string.format("section %s version %d is newer than this addon", name, stored)
  elseif stored < spec.version then
    if spec.global and type(db.global[name]) == "table" then
      Database.UpgradeSection(name, "global", db.global[name], stored)
    end
    if spec.profile then
      Database.EachProfile(db, function(profile)
        if type(profile[name]) == "table" then
          Database.UpgradeSection(name, "profile", profile[name], stored)
        end
      end)
    end
    stored = spec.version
  end
  versions[name] = stored
  if spec.global then
    if type(db.global[name]) ~= "table" then
      db.global[name] = {}
    end
    spec.global.normalize(db.global[name], fixes)
  end
  if spec.profile then
    Database.EachProfile(db, function(profile, classToken)
      if type(profile[name]) == "table" then
        spec.profile.normalize(profile[name], fixes)
      else
        profile[name] = Database.NewSection(name, classToken)
      end
    end)
  end
end

-- PrepareSection protegido: un módulo roto se anota en /ars diag y no impide preparar los demás.
function Database:InitializeSection(name)
  local ok, failure = pcall(self.PrepareSection, self, name)
  if not ok then
    ns.RecordError("Database:" .. tostring(name), failure)
  end
  return ok
end

-- disabledModules: módulos apagados en este personaje (Core/Modules.lua), clave → true.
function Database.NormalizeCharacter(character, fixes)
  if type(character.class) ~= "string" then
    character.class = nil
  end
  if type(character.useClassProfile) ~= "boolean" then
    character.useClassProfile = true
  end
  if type(character.useSpecProfiles) ~= "boolean" then
    character.useSpecProfiles = false
  end
  if character.own ~= nil and type(character.own) ~= "table" then
    character.own = nil
    fixes[#fixes + 1] = "characters.own"
  end
  if type(character.specs) ~= "table" then
    character.specs = {}
  end
  for specIndex, profile in pairs(character.specs) do
    if not Database.IsPositiveInteger(specIndex) or type(profile) ~= "table" then
      character.specs[specIndex] = nil
      fixes[#fixes + 1] = "characters.specs." .. tostring(specIndex)
    end
  end
  if type(character.disabledModules) ~= "table" then
    character.disabledModules = {}
  end
  for key, disabled in pairs(character.disabledModules) do
    if type(key) ~= "string" or disabled ~= true then
      character.disabledModules[key] = nil
    end
  end
end

-- Lo del núcleo en la cuenta: el botón del minimapa (ángulo y si está oculto) y la depuración.
local function NormalizeCore(global)
  if type(global.core) ~= "table" then
    global.core = {}
  end
  local core = global.core
  if type(core.minimap) ~= "table" then
    core.minimap = {}
  end
  if type(core.minimap.angle) ~= "number" then
    core.minimap.angle = Database.DEFAULT_MINIMAP_ANGLE
  end
  if type(core.minimap.hide) ~= "boolean" then
    core.minimap.hide = false
  end
  if type(core.debug) ~= "boolean" then
    core.debug = false
  end
end

-- ADDON_LOADED: el cliente ya ha cargado ArsilusDB (y HealsilusDB, si el addon de transición está).
function Database:Initialize()
  if type(ArsilusDB) ~= "table" then
    ArsilusDB = { version = Database.CURRENT_VERSION }
    ns.Handover.ImportCore(ArsilusDB)
  end
  local db, fixes = ArsilusDB, self.fixes
  if type(db.version) ~= "number" then
    db.version = Database.CURRENT_VERSION
  elseif db.version > Database.CURRENT_VERSION then
    fixes[#fixes + 1] = "version " .. db.version .. " is newer than this addon"
  end
  for _, key in ipairs({ "classProfiles", "characters", "global", "sectionVersions", "legacyImported" }) do
    if type(db[key]) ~= "table" then
      db[key] = {}
    end
  end
  for classToken, profile in pairs(db.classProfiles) do
    if type(profile) ~= "table" then
      db.classProfiles[classToken] = nil
      fixes[#fixes + 1] = "classProfiles." .. tostring(classToken)
    end
  end
  for characterKey, character in pairs(db.characters) do
    if type(character) == "table" then
      Database.NormalizeCharacter(character, fixes)
    else
      db.characters[characterKey] = nil
      fixes[#fixes + 1] = "characters." .. tostring(characterKey)
    end
  end
  for name, version in pairs(db.sectionVersions) do
    if not Database.IsPositiveInteger(version) then
      db.sectionVersions[name] = nil
      fixes[#fixes + 1] = "sectionVersions." .. tostring(name)
    end
  end
  NormalizeCore(db.global)
  self.db = db
  for _, name in ipairs(self.sectionOrder) do
    self:InitializeSection(name)
  end
  return db
end
```

- [ ] **Step 6: Ejecutar las pruebas**

Run: `luajit tests/run.lua tests/core/test_database` y `luajit tests/run.lua tests/core/test_handover`
Expected: PASS. Si "records a failing section" falla porque `RecordError` no encuentra `L.ERROR_RECORDED`, es
que falta `Arsilus/Locales/enUS.lua` en el arranque del cargador (debe estar en `CorePrelude`).

- [ ] **Step 7: Commit**

```bash
git add Arsilus/Core/Database.lua Arsilus/Core/Handover.lua tests/core/test_database.lua tests/core/test_handover.lua tests/run.lua
git commit -m "Núcleo: ArsilusDB con un apartado por módulo y traspaso desde HealsilusDB

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 7: Núcleo — perfiles con apartados y vistas de los módulos

**Files:**
- Modify: `Arsilus/Core/Profiles.lua`
- Test: `tests/core/test_profile_views.lua` (nuevo; `tests/core/test_profiles.lua` usa la curación y se adapta en la tarea 11)
- Modify: `tests/run.lua` (añadir el fichero tras `tests/core/test_profiles.lua`)

- [ ] **Step 1: Escribir las pruebas**

`tests/core/test_profile_views.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua", "Arsilus/Core/Profiles.lua" }

local function Section(defaults)
  return {
    version = 1,
    profile = {
      defaults = function()
        local copy = {}
        for key, value in pairs(defaults) do
          copy[key] = value
        end
        return copy
      end,
      normalize = function(section)
        return section
      end,
      validate = function()
        return true
      end,
    },
  }
end

local function Start(saved)
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = saved
  core.Database.RegisterSection("first", Section({ value = 1 }))
  core.Database.RegisterSection("second", Section({ value = 2 }))
  core.Database:Initialize()
  return core, environment
end

describe("Profile views", function()
  it("shows each module only its section, false before a profile is chosen", function()
    local core = Start(nil)
    local view = core.Profiles:View("first")
    assertEquals(view.active, false)
    core.Profiles:Initialize()
    assertTrue(view.active == core.Profiles.active.first)
    assertEquals(view.active, { value = 1 })
    assertEquals(view.source, "class")
    assertTrue(core.Profiles:View("first") == view)
  end)

  it("updates the views before announcing a new profile", function()
    local core = Start(nil)
    local view = core.Profiles:View("second")
    core.Profiles:Initialize()
    local seen
    core.Events:Register("PROFILE_CHANGED", function()
      seen = view.active
    end)
    core.Profiles:ReplaceActive({ second = { value = 9 } })
    assertEquals(seen, { value = 9 })
  end)

  it("gives the active profile the registered sections it lacks", function()
    local core = Start({ classProfiles = { DRUID = { first = { value = 5 } } } })
    core.Profiles:Initialize()
    core.Profiles:ReplaceActive({ first = { value = 7 } })
    assertEquals(core.Profiles.active, { first = { value = 7 }, second = { value = 2 } })
  end)

  it("imports sections over a copy of the active profile and keeps the others", function()
    local core = Start({ classProfiles = { DRUID = { first = { value = 5 }, unloaded = { kept = true } } } })
    core.Profiles:Initialize()
    local before = core.Profiles.active
    core.Profiles:ImportSections({ first = { value = 8 } })
    assertTrue(core.Profiles.active ~= before)
    assertEquals(core.Profiles.active, { first = { value = 8 }, second = { value = 2 }, unloaded = { kept = true } })
    assertEquals(before.first, { value = 5 })
  end)

  it("creates the character record with its module switches", function()
    local core = Start(nil)
    core.Profiles:Initialize()
    assertEquals(core.Database.db.characters["Arsilus-Bah"], {
      class = "DRUID", useClassProfile = true, useSpecProfiles = false, specs = {}, disabledModules = {},
    })
  end)

  it("resets to a new profile with every registered section", function()
    local core = Start(nil)
    core.Profiles:Initialize()
    core.Profiles:ReplaceActive({ first = { value = 3 }, second = { value = 4 } })
    core.Profiles:ResetActive()
    assertEquals(core.Profiles.active, { first = { value = 1 }, second = { value = 2 } })
  end)
end)
```

- [ ] **Step 2: Verlas fallar**

Run: `luajit tests/run.lua tests/core/test_profile_views`
Expected: FAIL: `attempt to call method 'View' (a nil value)`.

- [ ] **Step 3: Cambiar `Arsilus/Core/Profiles.lua`**

Cabecera y tabla:

```lua
-- Perfiles: elige el activo (especialización → PJ → clase → serie) y gestiona copiar, restablecer, sustituir
-- e importar. Un perfil es una tabla de ArsilusDB con un apartado por módulo; cada módulo lo ve a través de
-- su vista (View), cuyo .active es solo su apartado. La configuración edita esas tablas directamente.
local _, ns = ...

local Profiles = { active = nil, source = nil, characterKey = nil, classToken = nil, views = {} }
ns.Profiles = Profiles
```

`CreateClassDefault`:

```lua
function Profiles.CreateClassDefault(classToken)
  return ns.Database.NewProfile(classToken)
end
```

En `Profiles:Initialize`, el registro nuevo del personaje:

```lua
    character = { class = classToken, useClassProfile = true, useSpecProfiles = false, specs = {}, disabledModules = {} }
```

`Profiles:Refresh`:

```lua
function Profiles:Refresh(force)
  local profile, source = Profiles.Resolve(ns.Database.db, self.characterKey, self.classToken, Profiles.ActiveSpecGroup())
  ns.Database.EnsureSections(profile, self.classToken)
  if force or profile ~= self.active or source ~= self.source then
    self.active, self.source = profile, source
    self:UpdateViews()
    ns.Events:Fire("PROFILE_CHANGED", profile, source)
  end
  return profile, source
end
```

Después de `Profiles:CopyFrom`:

```lua
-- Apartados importados (Serializer.Import) sobre una copia del perfil activo: los apartados de módulos que
-- no venían en el texto, o que no están cargados, se quedan como estaban.
function Profiles:ImportSections(sections)
  local merged = ns.DeepCopy(self.active)
  for name, section in pairs(sections) do
    merged[name] = section
  end
  self:ReplaceActive(merged)
end

-- Vista de un módulo: .active es su apartado del perfil activo (false hasta elegir perfil) y lo demás
-- (source, Character, ActiveSpecGroup, ReplaceActive…) es lo de Profiles.
function Profiles:View(name)
  local view = self.views[name]
  if not view then
    view = ns.Extend(Profiles, { section = name, active = false })
    self.views[name] = view
    view.active = self.active and self.active[name] or false
  end
  return view
end

function Profiles:UpdateViews()
  for name, view in pairs(self.views) do
    view.active = self.active and self.active[name] or false
  end
end
```

- [ ] **Step 4: Ejecutar**

Run: `luajit tests/run.lua tests/core/test_profile_views` y `luajit tests/run.lua tests/core/test_init`
Expected: PASS las dos (el caso de `Share` de la tarea 5 ya pasa).

- [ ] **Step 5: Commit**

```bash
git add Arsilus/Core/Profiles.lua tests/core/test_profile_views.lua tests/run.lua
git commit -m "Núcleo: perfiles con un apartado por módulo, vistas e importación por apartados

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 8: Núcleo — exportar e importar perfiles (`AR1:` y `HS2:`)

**Files:**
- Modify: `Arsilus/Core/Serializer.lua`, `Arsilus/UI/TabProfiles.lua`
- Modify: `tests/core/test_serializer.lua` (se queda con Base64 y los perfiles con apartados de prueba; los casos del perfil del druida y de los estilos pasan a `tests/healing/test_healing_serializer.lua` en la tarea 11)

- [ ] **Step 1: Reescribir los casos de perfiles de `tests/core/test_serializer.lua`**

Los tres casos de Base64 se quedan (con `Loader.LoadAddons(environment, X).core` y la lista de ficheros
`{ "Arsilus/Core/Serializer.lua" }`). El `describe("Serializer profiles", …)` se sustituye por este (los casos del
druida y de los estilos se copian antes a un fichero aparte para la tarea 11:
`tests/healing/test_healing_serializer.lua`, sin cambiarlos aún):

```lua
local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Profiles.lua", "Arsilus/Core/Serializer.lua" }

-- Apartado "tank" de prueba (version 2): { plates = { show = booleano } }; la migración 1 → 2 pasa
-- plates.visible a plates.show.
local function TankSpec()
  return {
    version = 2,
    profile = {
      defaults = function()
        return { plates = { show = true } }
      end,
      normalize = function(section)
        if type(section.plates) ~= "table" then
          section.plates = {}
        end
        if type(section.plates.show) ~= "boolean" then
          section.plates.show = true
        end
        return section
      end,
      validate = function(section)
        for key, value in pairs(section) do
          if key ~= "plates" or type(value) ~= "table" then
            return false, tostring(key)
          end
          for field, setting in pairs(value) do
            if field ~= "show" or type(setting) ~= "boolean" then
              return false, "plates." .. tostring(field)
            end
          end
        end
        return true
      end,
    },
    migrations = {
      [1] = {
        profile = function(section)
          if type(section.plates) == "table" then
            section.plates.show, section.plates.visible = section.plates.visible, nil
          end
        end,
      },
    },
  }
end

local function StartProfiles()
  local environment = Stubs.NewEnvironment()
  local core = Loader.LoadAddons(environment, FILES).core
  environment.ArsilusDB = false
  core.Database.RegisterSection("tank", TankSpec())
  core.Database:Initialize()
  core.Profiles:Initialize()
  return core
end

describe("Serializer profiles", function()
  it("round-trips the sections of the active profile with their versions", function()
    local core = StartProfiles()
    core.Profiles.active.tank.plates.show = false
    local text = core.Serializer.Export(core.Profiles.active)
    assertEquals(string.sub(text, 1, 4), "AR1:")
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
    assertEquals(core.Serializer.Export(core.Profiles.active), core.Serializer.Export(core.DeepCopy(core.Profiles.active)))
  end)

  it("migrates a section exported by an older version", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("AR1:", {
      versions = { tank = 1 }, sections = { tank = { plates = { visible = false } } },
    })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
  end)

  it("refuses a section from a newer version or with a bad version", function()
    local core = StartProfiles()
    local newer = core.Serializer.Encode("AR1:", { versions = { tank = 3 }, sections = { tank = {} } })
    assertEquals(select(2, core.Serializer.Import(newer)), "profile from a newer version")
    local bad = core.Serializer.Encode("AR1:", { versions = { tank = "x" }, sections = { tank = {} } })
    assertEquals(select(2, core.Serializer.Import(bad)), "invalid field: versions.tank")
  end)

  it("ignores sections of modules that are not loaded and says when nothing is left", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("AR1:", {
      versions = { tank = 2, bank = 1 }, sections = { tank = { plates = { show = true } }, bank = { x = 1 } },
    })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = true } } })
    local only = core.Serializer.Encode("AR1:", { versions = { bank = 1 }, sections = { bank = {} } })
    assertEquals(select(2, core.Serializer.Import(only)), "nothing for the loaded modules")
  end)

  it("imports a Healsilus profile by splitting it into sections", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("HS2:", { plates = { visible = false } })
    assertEquals(core.Serializer.Import(text), { tank = { plates = { show = false } } })
    local unknown = core.Serializer.Encode("HS2:", { strange = {} })
    assertEquals(select(2, core.Serializer.Import(unknown)), "invalid field: strange")
  end)

  it("names the offending field of an invalid section", function()
    local core = StartProfiles()
    local text = core.Serializer.Encode("AR1:", {
      versions = { tank = 2 }, sections = { tank = { plates = { show = "yes" } } },
    })
    assertEquals(select(2, core.Serializer.Import(text)), "invalid field: plates.show")
  end)

  it("explains that a profile from the first beta cannot be imported", function()
    local core = StartProfiles()
    assertEquals(select(2, core.Serializer.Import("HS1:" .. core.Serializer.EncodeBase64("{}"))), "profile from an older version")
  end)

  it("ignores whitespace and line breaks pasted with the text", function()
    local core = StartProfiles()
    local text = core.Serializer.Export(core.Profiles.active)
    local spaced = string.sub(text, 1, 10) .. "\n  " .. string.sub(text, 11)
    assertTrue(core.Serializer.Import(spaced) ~= nil)
  end)

  it("rejects text that is not an Arsilus profile", function()
    local core = StartProfiles()
    for _, case in ipairs({
      { "", "empty" },
      { "hello", "not an Arsilus profile" },
      { "AR1:" .. core.Serializer.EncodeBase64("s5:ab"), "corrupted data" },
      { "AR1:" .. core.Serializer.EncodeBase64("{}t"), "trailing data" },
      { "AR1:" .. core.Serializer.EncodeBase64("{}"), "invalid field: profile" },
    }) do
      local sections, failure = core.Serializer.Import(case[1])
      assertEquals(sections, nil, case[1])
      assertTrue(string.find(failure, case[2], 1, true) ~= nil, case[2] .. " / " .. tostring(failure))
    end
  end)

  it("refuses values it cannot represent and limits nesting depth on import", function()
    local core = StartProfiles()
    assertEquals(pcall(core.Serializer.Encode, "AR1:", { callback = function() end }), false)
    assertEquals(pcall(core.Serializer.Encode, "AR1:", { value = math.huge }), false)
    local deep = "{}"
    for _ = 1, 30 do
      deep = "{s1:a" .. deep .. "}"
    end
    local sections, failure = core.Serializer.Import("AR1:" .. core.Serializer.EncodeBase64(deep))
    assertEquals(sections, nil)
    assertTrue(string.find(failure, "too deep", 1, true) ~= nil, failure)
  end)
end)
```

Antes de dar por buenos los dos últimos casos, comprobar en los casos antiguos (copiados a
`tests/healing/test_healing_serializer.lua`) cómo se construían el texto "demasiado profundo" y los valores
irrepresentables, y usar la misma construcción (el formato de `SerializeValue`/`ParseValue` manda; el de arriba
sigue el de `ParseValue`: `{`, clave, valor, `}` y cadenas `s<longitud>:<texto>`).

- [ ] **Step 2: Verlas fallar**

Run: `luajit tests/run.lua tests/core/test_serializer`
Expected: FAIL: `Encode` es local (nil), el prefijo es `HS2:`.

- [ ] **Step 3: Cambiar `Arsilus/Core/Serializer.lua`**

Prefijos (sustituyen las líneas 8–11 actuales; el de estilos pasa a la curación):

```lua
-- AR1: perfiles de Arsilus, { versions, sections } (un apartado por módulo con su versión de datos).
-- HS2: perfiles de Healsilus 0.0.2–0.0.5, que se reparten por apartados al importarlos.
-- HS1: perfiles de la v0.0.1, que ya no se pueden importar.
local PROFILE_PREFIX = "AR1:"
local HEALSILUS_PROFILE_PREFIX = "HS2:"
local FIRST_BETA_PROFILE_PREFIX = "HS1:"
```

`Encode` y `Decode` pasan a ser públicas (los estilos de la curación las usan): `local function Encode(prefix,
value)` → `function Serializer.Encode(prefix, value)` y `local function Decode(text, prefix)` →
`function Serializer.Decode(text, prefix)`, sin cambiar sus cuerpos. Sustituir `Serializer.Export`,
`Serializer.Import`, `Serializer.ExportStyle` y `Serializer.ImportStyle` por:

```lua
local function StartsWith(text, prefix)
  return type(text) == "string" and string.sub((string.gsub(text, "%s", "")), 1, #prefix) == prefix
end

-- Exporta los apartados del perfil que tienen versión guardada (los de módulos que se han cargado alguna vez).
function Serializer.Export(profile)
  local stored = ns.Database.db.sectionVersions
  local versions, sections = {}, {}
  for name, section in pairs(profile) do
    if stored[name] and type(section) == "table" then
      versions[name] = stored[name]
      sections[name] = section
    end
  end
  return Serializer.Encode(PROFILE_PREFIX, { versions = versions, sections = sections })
end

-- Comprueba, pone al día y normaliza los apartados de los módulos cargados (los demás se ignoran).
-- Devuelve { nombre = apartado }, o nil y un motivo legible.
function Serializer.CheckSections(sections, versions)
  local Database = ns.Database
  local result = {}
  for name, section in pairs(sections) do
    local spec = Database.sections[name]
    if spec and spec.profile and not Database.IsReady(name) then
      -- Su apartado no se pudo preparar en esta sesión (el error está en /ars diag): importarlo crearía datos a la
      -- versión actual que la sesión siguiente volvería a migrar.
      return nil, "section not available: " .. tostring(name)
    end
    if spec and spec.profile then
      local version = versions[name]
      if not Database.IsPositiveInteger(version) then
        return nil, "invalid field: versions." .. tostring(name)
      end
      if version > spec.version then
        return nil, "profile from a newer version"
      end
      if type(section) ~= "table" then
        return nil, "invalid field: " .. tostring(name)
      end
      -- Los pasos de perfil reciben la parte de la cuenta ya al día (contrato de RegisterSection); una copia, para
      -- que importar nunca cambie los datos de la cuenta.
      local global = ns.DeepCopy(Database.db.global[name] or {})
      local upgraded, failure = pcall(Database.UpgradeSection, name, "profile", section, version, global)
      if not upgraded then
        return nil, "invalid field: " .. tostring(name) .. " (" .. tostring(failure) .. ")"
      end
      local valid, field = spec.profile.validate(section)
      if not valid then
        return nil, "invalid field: " .. tostring(field)
      end
      result[name] = spec.profile.normalize(section, {})
    end
  end
  if next(result) == nil then
    return nil, "nothing for the loaded modules"
  end
  return result
end

-- Perfil de Healsilus: se reparte por apartados, que valen como su primera versión.
local function ImportHealsilus(text)
  local flat, failure = Serializer.Decode(text, HEALSILUS_PROFILE_PREFIX)
  if flat == nil then
    return nil, failure
  end
  if type(flat) ~= "table" then
    return nil, "invalid field: profile"
  end
  local sections, field = ns.Handover.SplitProfile(flat)
  if not sections then
    return nil, "invalid field: " .. field
  end
  local versions = {}
  for name in pairs(sections) do
    versions[name] = ns.Handover.LEGACY_SECTION_VERSION
  end
  return Serializer.CheckSections(sections, versions)
end

-- Devuelve los apartados importados ({ healing = …, tank = … }), o nil y un motivo legible.
function Serializer.Import(text)
  if StartsWith(text, FIRST_BETA_PROFILE_PREFIX) then
    return nil, "profile from an older version"
  end
  if StartsWith(text, HEALSILUS_PROFILE_PREFIX) then
    return ImportHealsilus(text)
  end
  local payload, failure = Serializer.Decode(text, PROFILE_PREFIX)
  if failure == "wrong kind" then
    return nil, "not an Arsilus profile"
  end
  if payload == nil then
    return nil, failure
  end
  if type(payload) ~= "table" or type(payload.sections) ~= "table" or type(payload.versions) ~= "table" then
    return nil, "invalid field: profile"
  end
  return Serializer.CheckSections(payload.sections, payload.versions)
end
```

Comentario de cabecera (líneas 1–2): "Exportar/importar perfiles como texto: formato propio con claves ordenadas +
Base64. El texto importado nunca se ejecuta: se analiza a mano y cada apartado lo valida su módulo."

- [ ] **Step 4: `Arsilus/UI/TabProfiles.lua` importa por apartados**

```lua
local function ImportText(text)
  local sections, failure = ns.Serializer.Import(text)
  if not sections then
    ns.Print(string.format(L.IMPORT_FAILED, failure))
    return
  end
  Widgets.Confirm(L.IMPORT_CONFIRM, function()
    ns.Profiles:ImportSections(sections)
  end)
end
```

Y al final, la pestaña en el grupo General con su icono del núcleo:

```lua
ns.Config:RegisterTab("profiles", L.TAB_PROFILES, TabProfiles.Build, TabProfiles.Refresh, nil, "core")
```

- [ ] **Step 5: Ejecutar**

Run: `luajit tests/run.lua tests/core/test_serializer`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add Arsilus/Core/Serializer.lua Arsilus/UI/TabProfiles.lua tests/core/test_serializer.lua tests/healing/test_healing_serializer.lua
git commit -m "Núcleo: perfiles AR1 por apartados con versión e importación de perfiles de Healsilus

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 9: Núcleo — interruptor de módulos, comandos, diagnóstico y arranque

**Files:**
- Create: `Arsilus/Core/Modules.lua`, `tests/core/test_modules.lua`
- Modify: `Arsilus/Core/Events.lua` (`FireProtected`), `Arsilus/Core/Commands.lua`, `Arsilus/Core/Diagnostics.lua`, `Arsilus/Core/Bootstrap.lua`, `Arsilus/Locales/enUS.lua`, `Arsilus/Locales/esES.lua`
- Modify: `tests/core/test_events.lua`, `tests/core/test_diagnostics_commands.lua`, `tests/core/test_bootstrap.lua`, `tests/run.lua`
- Create: `tests/healing/test_healing_diagnostics.lua`, `tests/tank/test_tank_diagnostics.lua` (casos copiados sin cambios; se adaptan en las tareas 11 y 12)

`Modules.Register` también registra el grupo de la ventana del módulo (`Config:RegisterGroup` con la misma clave,
nombre y orden): así el nombre y el orden de un módulo se dan una sola vez. La ventana coloca las filas al
construirse (tarea 10), de modo que da igual que las pestañas de un módulo se registren antes que su interruptor.

- [ ] **Step 1: Apartar los casos de curación y de tanque del diagnóstico**

Leer `tests/core/test_diagnostics_commands.lua` entero. Copiar a `tests/healing/test_healing_diagnostics.lua` la
cabecera (`require`, `FILES`, `KNOWN`, `LoadTools`) y los casos "lists spell IDs used by the profile…", "also
checks the resurrection spell…", "says whether auras can be read now…", "counts how the last buff read…", "lists
which watched buffs can be read…", "says whether threat can be read now" y "prints the client header first and the
error summary last", dentro de `describe("Healing diagnostics", …)`. Copiar a
`tests/tank/test_tank_diagnostics.lua` la misma cabecera y el caso "says whether nameplate aggro is on…", dentro
de `describe("Tank diagnostics", …)`. Ninguno de los dos ficheros entra aún en `tests/run.lua` (lo hacen las
tareas 11 y 12).

- [ ] **Step 2: Pruebas del interruptor**

`tests/core/test_modules.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua" }

-- Núcleo con ArsilusDB cargado y el personaje ya conocido (como tras PLAYER_LOGIN). groups recoge los grupos que
-- registra cada módulo en la ventana.
local function Start(saved, login)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local core = addons.core
  local groups = {}
  core.Config = {
    RegisterGroup = function(_, key, label, order)
      groups[#groups + 1] = { key, label, order }
    end,
  }
  SavedData.Start(environment, addons, { arsilus = saved })
  if login ~= false then
    core.Profiles:Initialize()
  end
  return core, environment, groups
end

local function Recorder(calls, key)
  return function(enabled)
    calls[#calls + 1] = key .. ":" .. tostring(enabled)
  end
end

local function Printed(environment, text)
  for _, line in ipairs(environment.__state.printed) do
    if string.find(line, text, 1, true) then
      return true
    end
  end
  return false
end

describe("Modules", function()
  it("lists modules by their order and registers their settings group", function()
    local core, _, groups = Start(nil)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    assertEquals(core.Modules.KeyList(), { "healing", "tank" })
    assertEquals(core.Modules.Label("tank"), "Tank")
    assertEquals(groups, { { "tank", "Tank", 20 }, { "healing", "Healing", 10 } })
  end)

  it("refuses a module registered twice or without setEnabled", function()
    local core = Start(nil)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    assertFalse(pcall(core.Modules.Register, "tank", { label = "Tank", order = 20, setEnabled = function() end }))
    assertFalse(pcall(core.Modules.Register, "bags", { label = "Bags", order = 30 }))
  end)

  it("is on by default and switches at once for this character only", function()
    local core, environment = Start({ characters = { ["Other-Bah"] = { disabledModules = { tank = true } } } })
    local calls = {}
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = Recorder(calls, "tank") })
    assertTrue(core.Modules.IsEnabled("tank"))
    assertTrue(core.Modules.SetEnabled("tank", false))
    assertFalse(core.Modules.IsEnabled("tank"))
    assertEquals(core.Database.db.characters["Arsilus-Bah"].disabledModules, { tank = true })
    assertTrue(Printed(environment, "Module Tank: off for this character."))
    assertTrue(core.Modules.SetEnabled("tank", true))
    assertEquals(core.Database.db.characters["Arsilus-Bah"].disabledModules, {})
    assertEquals(core.Database.db.characters["Other-Bah"].disabledModules, { tank = true })
    assertEquals(calls, { "tank:false", "tank:true" })
    assertTrue(Printed(environment, "Module Tank: on."))
  end)

  it("reads the saved switch of this character from the first login", function()
    local core = Start({ characters = { ["Arsilus-Bah"] = { class = "DRUID", disabledModules = { bags = true } } } })
    assertFalse(core.Modules.IsEnabled("bags"))
    assertTrue(core.Modules.IsEnabled("tank"))
  end)

  it("announces each switch and toggles the current state", function()
    local core = Start(nil)
    local announced = {}
    core.Events:Register("MODULE_TOGGLED", function(key, enabled)
      announced[#announced + 1] = key .. ":" .. tostring(enabled)
    end)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Toggle("tank")
    core.Modules.Toggle("tank")
    assertEquals(announced, { "tank:false", "tank:true" })
  end)

  it("says it applies after combat only for the modules that wait for it", function()
    local core, environment = Start(nil)
    core.Modules.Register("healing", { label = "Healing", order = 10, deferredInCombat = true, setEnabled = function() end })
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    environment.__state.inCombat = true
    core.Modules.SetEnabled("tank", false)
    assertFalse(Printed(environment, "It will apply when combat ends."))
    core.Modules.SetEnabled("healing", false)
    assertTrue(Printed(environment, "It will apply when combat ends."))
  end)

  it("records a module that fails to switch and keeps the saved choice", function()
    local core = Start(nil)
    local announced = 0
    core.Events:Register("MODULE_TOGGLED", function()
      announced = announced + 1
    end)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function()
      error("broken")
    end })
    assertFalse(core.Modules.SetEnabled("tank", false))
    assertFalse(core.Modules.IsEnabled("tank"))
    assertEquals(core.Diagnostics.errors[1].context, "Module:tank")
    assertEquals(announced, 1)
  end)

  it("names the modules when the key is unknown", function()
    local core, environment = Start(nil)
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    assertFalse(core.Modules.SetEnabled("bank", false))
    assertTrue(Printed(environment, "Unknown module. Modules: healing, tank"))
  end)

  it("knows when every module is off", function()
    local core = Start(nil)
    assertFalse(core.Modules.AllDisabled())
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    core.Modules.Register("bags", { label = "Bags", order = 30, setEnabled = function() end })
    core.Modules.SetEnabled("tank", false)
    assertFalse(core.Modules.AllDisabled())
    core.Modules.SetEnabled("bags", false)
    assertTrue(core.Modules.AllDisabled())
  end)

  it("cannot switch a module before the character is known", function()
    local core = Start(nil, false)
    local calls = {}
    core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = Recorder(calls, "tank") })
    assertTrue(core.Modules.IsEnabled("tank"))
    assertFalse(pcall(core.Modules.SetEnabled, "tank", false))
    assertEquals(calls, {})
  end)
end)
```

- [ ] **Step 3: Caso nuevo de `Events` y pruebas del núcleo de comandos, diagnóstico y arranque**

En `tests/core/test_events.lua`, dentro de `describe("Events", …)` (el `LoadEvents` ya usa
`Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua" }).core` tras la tarea 5):

```lua
  it("runs every protected callback and records the ones that fail", function()
    local ns = LoadEvents()
    local received = {}
    ns.Events:Register("READY", function()
      error("broken module")
    end)
    ns.Events:Register("READY", function(value)
      received[#received + 1] = value
    end)
    ns.Events:FireProtected("READY", "go")
    assertEquals(received, { "go" })
    assertEquals(ns.Diagnostics.errors[1].context, "Event:READY")
  end)
```

`tests/core/test_diagnostics_commands.lua` entero (los casos de curación y de tanque ya están apartados):

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/Core/Diagnostics.lua", "Arsilus/Core/Commands.lua",
}

local function LoadTools(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  local calls = {}
  ns.Config = {
    RegisterGroup = function() end,
    Toggle = function()
      calls[#calls + 1] = "toggle"
    end,
  }
  SavedData.Start(environment, addons, { arsilus = saved })
  ns.Profiles:Initialize()
  return ns, environment, calls
end

local function Printed(environment, text)
  for _, line in ipairs(environment.__state.printed) do
    if string.find(line, text, 1, true) then
      return true
    end
  end
  return false
end

describe("Diagnostics", function()
  it("prints the client header first, each module's state and the error summary last", function()
    local ns, environment = LoadTools()
    environment.GetBuildInfo = function()
      return "1.60.1", "71139", "Nov 2026", 16001
    end
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    ns.Modules.SetEnabled("tank", false)
    environment.__state.printed = {}
    ns.Diagnostics:Run()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Arsilus 0.1.0", 1, true) ~= nil, printed[1])
    assertTrue(string.find(printed[1], "Interface 16001", 1, true) ~= nil, printed[1])
    assertTrue(Printed(environment, "Module Healing: on"))
    assertTrue(Printed(environment, "Module Tank: off"))
    assertTrue(string.find(printed[#printed], "No errors recorded.", 1, true) ~= nil)
  end)

  it("names where the settings came from and which modules brought theirs", function()
    local ns = LoadTools({ migratedFrom = "HealsilusDB", legacyImported = { tank = true, healing = true } })
    assertEquals(ns.Diagnostics.HandoverLine(), "Settings brought over from HealsilusDB · modules done: healing, tank")
    local fresh = LoadTools()
    assertEquals(fresh.Diagnostics.HandoverLine(), nil)
  end)

  it("uses the same status words everywhere", function()
    local ns = LoadTools()
    assertEquals(ns.Diagnostics.Status(true), "OK")
    assertEquals(ns.Diagnostics.Status(false), "MISSING")
  end)

  it("prints the lines of module diagnostics and records a module that fails", function()
    local ns, environment = LoadTools()
    environment.__state.printed = {}
    ns.Diagnostics.AddLines(function()
      return { "Bags: line one", "Bags: line two" }
    end)
    ns.Diagnostics.AddLines(function()
      error("broken")
    end)
    ns.Diagnostics:RunProviders()
    local printed = environment.__state.printed
    assertTrue(string.find(printed[1], "Bags: line one", 1, true) ~= nil)
    assertTrue(string.find(printed[2], "Bags: line two", 1, true) ~= nil)
    assertEquals(ns.Diagnostics.errors[1].context, "Diagnostics:module")
  end)
end)

describe("Commands", function()
  it("answers /ars, /arsilus and /hs with the same handler", function()
    local _, environment = LoadTools()
    assertEquals(environment.SLASH_ARSILUS1, "/ars")
    assertEquals(environment.SLASH_ARSILUS2, "/arsilus")
    assertEquals(environment.SLASH_ARSILUS3, "/hs")
    assertTrue(type(environment.SlashCmdList.ARSILUS) == "function")
  end)

  it("opens the settings with no argument and runs diag", function()
    local ns, environment, calls = LoadTools()
    local ran = false
    ns.Diagnostics.Run = function()
      ran = true
    end
    environment.SlashCmdList.ARSILUS("")
    environment.SlashCmdList.ARSILUS("  CONFIG ")
    environment.SlashCmdList.ARSILUS("diag")
    assertEquals(calls, { "toggle", "toggle" })
    assertTrue(ran)
  end)

  it("keeps the debug switch in the account settings", function()
    local ns, environment = LoadTools()
    environment.SlashCmdList.ARSILUS("debug")
    assertTrue(ns.Database.db.global.core.debug)
    assertTrue(Printed(environment, "Debug messages on."))
    environment.SlashCmdList.ARSILUS("debug")
    assertFalse(ns.Database.db.global.core.debug)
  end)

  it("toggles the minimap button", function()
    local ns, environment = LoadTools()
    local hidden, requested = false, {}
    ns.MinimapButton = {
      IsHidden = function()
        return hidden
      end,
      SetHidden = function(_, value)
        requested[#requested + 1] = value
        hidden = value
      end,
    }
    environment.SlashCmdList.ARSILUS("minimap")
    environment.SlashCmdList.ARSILUS("minimap")
    assertEquals(requested, { true, false })
  end)

  it("switches modules on and off by name in any case", function()
    local ns, environment = LoadTools()
    local calls = {}
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function(enabled)
      calls[#calls + 1] = enabled
    end })
    environment.SlashCmdList.ARSILUS("off TANK")
    environment.SlashCmdList.ARSILUS("on tank")
    environment.SlashCmdList.ARSILUS("off")
    assertEquals(calls, { false, true })
    assertTrue(Printed(environment, "Unknown module. Modules: tank"))
  end)

  it("prints the help for unknown commands", function()
    local _, environment = LoadTools()
    environment.__state.printed = {}
    environment.SlashCmdList.ARSILUS("bogus")
    assertTrue(string.find(environment.__state.printed[1], "/ars diag", 1, true) ~= nil)
  end)

  it("runs commands registered by modules and lists their help after the core help", function()
    local ns, environment = LoadTools()
    local received = {}
    ns.Commands.Register("bags", function(argument)
      received[#received + 1] = argument
    end, "/ars bags (open or close the bags)")
    environment.SlashCmdList.ARSILUS("bags")
    environment.SlashCmdList.ARSILUS("BAGS bank")
    assertEquals(received, { "", "bank" })
    environment.SlashCmdList.ARSILUS("nothing")
    local printed = environment.__state.printed
    assertTrue(string.find(printed[#printed - 1], "/ars diag", 1, true) ~= nil)
    assertTrue(string.find(printed[#printed], "/ars bags (open or close the bags)", 1, true) ~= nil)
  end)

  it("records a failing command instead of breaking the others", function()
    local ns, environment = LoadTools()
    ns.Commands.Register("bags", function()
      error("broken")
    end, "help")
    environment.SlashCmdList.ARSILUS("bags")
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "Command:bags")
    environment.SlashCmdList.ARSILUS("debug")
    assertTrue(ns.Database.db.global.core.debug)
  end)

  it("refuses a module command with the name of a core command", function()
    local ns = LoadTools()
    assertFalse(pcall(ns.Commands.Register, "DIAG", function() end, "help"))
  end)
end)
```

`tests/core/test_bootstrap.lua` entero (lo de Curación — libro de hechizos y sus marcos — pasa a
`tests/healing/test_healing_bootstrap.lua` en la tarea 11):

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals = Harness.assertEquals

local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, { "Arsilus/Core/Events.lua", "Arsilus/Core/Bootstrap.lua" }).core
  local calls = {}
  local function Spy(name)
    return function()
      calls[#calls + 1] = name
    end
  end
  ns.Database = { Initialize = Spy("Database:Initialize") }
  ns.Profiles = { Initialize = Spy("Profiles:Initialize"), Refresh = Spy("Profiles:Refresh") }
  ns.Config = { RegisterSettingsCategory = Spy("Config:RegisterSettingsCategory") }
  ns.MinimapButton = { Initialize = Spy("MinimapButton:Initialize") }
  for _, event in ipairs({ "LOGIN_STARTED", "PROFILES_READY", "READY" }) do
    ns.Events:Register(event, Spy(event))
  end
  return ns, environment, calls
end

describe("Bootstrap", function()
  it("initializes the saved data only for the core, then logs in in the order the modules rely on", function()
    local _, environment, calls = LoadBootstrap()
    environment.__fireEvent("ADDON_LOADED", "Arsilus_Healing")
    environment.__fireEvent("ADDON_LOADED", "Arsilus")
    environment.__fireEvent("PLAYER_LOGIN")
    assertEquals(calls, {
      "Database:Initialize", "LOGIN_STARTED", "Profiles:Initialize", "PROFILES_READY",
      "Config:RegisterSettingsCategory", "MinimapButton:Initialize", "READY",
    })
  end)

  it("finishes the login even if a module fails while the profiles get ready", function()
    local ns, environment, calls = LoadBootstrap()
    ns.Events:Register("PROFILES_READY", function()
      error("broken module")
    end)
    environment.__fireEvent("PLAYER_LOGIN")
    assertEquals(calls[#calls], "READY")
    assertEquals(ns.Diagnostics.errors[1].context, "Event:PROFILES_READY")
  end)

  it("refreshes the profile when the player's specialization changes", function()
    local ns, environment, calls = LoadBootstrap()
    ns.Profiles.active = {}
    environment.__fireEvent("PLAYER_SPECIALIZATION_CHANGED", "party1")
    environment.__fireEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    environment.__fireEvent("ACTIVE_TALENT_GROUP_CHANGED")
    assertEquals(calls, { "Profiles:Refresh", "Profiles:Refresh" })
  end)

  it("does not refresh a profile before login", function()
    local _, environment, calls = LoadBootstrap()
    environment.__fireEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    assertEquals(calls, {})
  end)
end)
```

En `tests/run.lua`, añadir `"tests/core/test_modules.lua",` justo después de `"tests/core/test_handover.lua",`.

- [ ] **Step 4: Verlas fallar**

Run: `luajit tests/run.lua tests/core/test_modules` · `luajit tests/run.lua tests/core/test_events` ·
`luajit tests/run.lua tests/core/test_diagnostics_commands` · `luajit tests/run.lua tests/core/test_bootstrap`
Expected: FAIL: `cannot open Arsilus/Core/Modules.lua`, `FireProtected` nil, `SLASH_ARSILUS1` nil y la lista de
llamadas del arranque con `Spells`.

- [ ] **Step 5: `Arsilus/Core/Events.lua`: avisos protegidos**

Después de `Events:Fire`:

```lua
-- Como Fire, pero cada receptor va protegido: el que falla se anota (/ars diag) y los demás siguen. Para los
-- avisos que escuchan los módulos al arrancar (LOGIN_STARTED, PROFILES_READY, READY): un módulo roto no deja
-- al núcleo ni a los otros módulos a medio arrancar.
function Events:FireProtected(name, ...)
  local list = self.callbacks[name]
  if not list then
    return
  end
  for _, callback in ipairs(list) do
    local ok, failure = pcall(callback, ...)
    if not ok then
      ns.RecordError("Event:" .. name, failure)
    end
  end
end
```

- [ ] **Step 6: Escribir `Arsilus/Core/Modules.lua`**

```lua
-- Interruptor de cada módulo (Curación, Tanque, Bolsas): se enciende y se apaga al momento, sin recargar, y se
-- guarda por personaje en ArsilusDB.characters[PJ].disabledModules. Lo usan la pestaña Módulos, el menú del
-- botón del minimapa y /ars on|off.
local _, ns = ...
local L = ns.L

local Modules = { registered = {}, order = {} }
ns.Modules = Modules

local function ByOrder(left, right)
  local first, second = Modules.registered[left], Modules.registered[right]
  if first.order ~= second.order then
    return first.order < second.order
  end
  return left < right
end

-- options: label (nombre que se ve), order (puesto en las listas y en la ventana), deferredInCombat (el módulo
-- aplica el cambio al salir de combate: se avisa) y setEnabled(enabled), que aplica el estado al momento.
-- Registra también el grupo del módulo en la ventana, con la misma clave, nombre y orden.
function Modules.Register(key, options)
  if type(key) ~= "string" or Modules.registered[key] then
    error("Arsilus: module " .. tostring(key) .. " registered twice or without a key")
  end
  if type(options.setEnabled) ~= "function" then
    error("Arsilus: module " .. key .. " needs setEnabled")
  end
  Modules.registered[key] = {
    label = options.label, order = options.order, deferredInCombat = options.deferredInCombat == true,
    setEnabled = options.setEnabled,
  }
  Modules.order[#Modules.order + 1] = key
  table.sort(Modules.order, ByOrder)
  ns.Config:RegisterGroup(key, options.label, options.order)
end

-- Claves de los módulos cargados en su orden (copia: quien la recibe puede cambiarla).
function Modules.KeyList()
  local keys = {}
  for position, key in ipairs(Modules.order) do
    keys[position] = key
  end
  return keys
end

function Modules.Label(key)
  return Modules.registered[key].label
end

-- Módulos apagados de este personaje, o nil antes de saber quién es (antes de PLAYER_LOGIN).
local function DisabledModules()
  if not ns.Database.db or not ns.Profiles.characterKey then
    return nil
  end
  local character = ns.Profiles:Character()
  return character and character.disabledModules
end

-- Encendido salvo que este personaje lo apagara. Antes de saber quién es el personaje, encendido.
function Modules.IsEnabled(key)
  local disabled = DisabledModules()
  return not (disabled and disabled[key])
end

-- Hay módulos y todos están apagados (el botón del minimapa sale en gris).
function Modules.AllDisabled()
  if #Modules.order == 0 then
    return false
  end
  for _, key in ipairs(Modules.order) do
    if Modules.IsEnabled(key) then
      return false
    end
  end
  return true
end

-- Guarda la elección, la aplica al momento y lo dice en el chat. Si el módulo falla al aplicarla, se anota y la
-- elección se queda guardada (se aplicará al volver a entrar). Devuelve true si se aplicó sin errores.
function Modules.SetEnabled(key, enabled)
  local module = Modules.registered[key]
  if not module then
    ns.Print(string.format(L.MODULE_UNKNOWN, table.concat(Modules.order, ", ")))
    return false
  end
  local disabled = DisabledModules()
  if not disabled then
    error("Arsilus: modules can only be switched after login")
  end
  enabled = enabled == true
  disabled[key] = (not enabled) or nil
  local ok, failure = pcall(module.setEnabled, enabled)
  if not ok then
    ns.RecordError("Module:" .. key, failure)
  end
  ns.Print(string.format(enabled and L.MODULE_ENABLED or L.MODULE_DISABLED, module.label))
  if module.deferredInCombat and InCombatLockdown() then
    ns.Print(L.MODULE_AFTER_COMBAT)
  end
  ns.Events:Fire("MODULE_TOGGLED", key, enabled)
  return ok
end

function Modules.Toggle(key)
  return Modules.SetEnabled(key, not Modules.IsEnabled(key))
end
```

- [ ] **Step 7: Sustituir `Arsilus/Core/Commands.lua`**

Leerlo entero (68 líneas). Cambian la cabecera, los comandos del núcleo (los de Curación pasan a su Bootstrap en
la tarea 11), la forma de despacharlos y los globales; se sustituye entero con Edit por bloques:

```lua
-- Comandos: /ars, /arsilus y /hs (el de Healsilus, que se mantiene). El núcleo tiene config (o nada: abre la
-- ventana), diag, debug, minimap, on y off; los módulos añaden los suyos con Commands.Register (Curación: move,
-- toggle, lock, preview; Bolsas: bags).
local _, ns = ...
local L = ns.L

-- Comandos de los módulos: nombre en minúsculas → función(argumento).
local Commands = { handlers = {}, help = {} }
ns.Commands = Commands

-- /ars on|off <módulo>
local function SwitchModule(enabled)
  return function(argument)
    ns.Modules.SetEnabled(string.lower(argument), enabled)
  end
end

local function ToggleSettings()
  ns.Config:Toggle()
end

local CORE_COMMANDS = {
  [""] = ToggleSettings,
  config = ToggleSettings,
  diag = function()
    ns.Diagnostics:Run()
  end,
  debug = function()
    local core = ns.Database.db.global.core
    core.debug = not core.debug
    ns.Print(core.debug and L.DEBUG_ON or L.DEBUG_OFF)
  end,
  minimap = function()
    ns.MinimapButton:SetHidden(not ns.MinimapButton:IsHidden())
  end,
  on = SwitchModule(true),
  off = SwitchModule(false),
}

-- help: línea que sale en la ayuda de /ars, después de la del núcleo. Un módulo no puede tapar un comando del
-- núcleo.
function Commands.Register(name, handler, help)
  local key = string.lower(name)
  if CORE_COMMANDS[key] then
    error("Arsilus: /ars " .. key .. " is a core command")
  end
  if not Commands.handlers[key] and help then
    Commands.help[#Commands.help + 1] = help
  end
  Commands.handlers[key] = handler
end

local function PrintHelp()
  ns.Print(L.HELP)
  for _, line in ipairs(Commands.help) do
    ns.Print(line)
  end
end

-- Cada comando va protegido: uno que falla se anota en /ars diag y no rompe los demás.
local function HandleCommand(message)
  local command, argument = string.match(strtrim(message or ""), "^(%S*)%s*(.-)$")
  command = string.lower(command or "")
  local handler = CORE_COMMANDS[command] or Commands.handlers[command]
  if not handler then
    PrintHelp()
    return
  end
  local ok, failure = pcall(handler, argument or "")
  if not ok then
    ns.RecordError("Command:" .. command, failure)
  end
end
ns.HandleCommand = HandleCommand

SLASH_ARSILUS1 = "/ars"
SLASH_ARSILUS2 = "/arsilus"
SLASH_ARSILUS3 = "/hs"
SlashCmdList.ARSILUS = HandleCommand
```

Grep previo obligatorio: `grep -rn "HandleCommand\|SLASH_HEALSILUS\|SlashCmdList.HEALSILUS" --include=*.lua .`
— lo que salga en `Arsilus_Bags` y sus pruebas se cambia en la tarea 13; nada más debe usarlos.

- [ ] **Step 8: Recortar `Arsilus/Core/Diagnostics.lua`**

Leerlo entero (237 líneas, en dos partes). Se quedan la cabecera, `API_CHECKS`, `EVENT_CHECKS`, los proveedores y
`Run`; `UnresolvedSpells`, `AurasLine`, `AuraReadsLine`, `NeverSecretBuffsLine` y `ThreatLine` pasan a
`Arsilus_Healing/Core/HealingDiagnostics.lua` (tarea 11) y `PlatesLine`, `PlateJoinLine` y `PlateLevelLine` a
`Arsilus_Tank/Core/TankDiagnostics.lua` (tarea 12), que los copian del padre del commit de esta tarea. Cabecera:

```lua
-- /ars diag: qué APIs existen en este cliente, el estado de cada módulo y del traspaso, las líneas de cada
-- módulo (Diagnostics.AddLines), los datos corregidos y los errores guardados.
```

`Status` pasa a ser pública (la usan los módulos):

```lua
function Diagnostics.Status(present)
  return present and L.DIAG_OK or L.DIAG_MISSING
end
```

Nuevas, antes de `Diagnostics.providers`:

```lua
-- Una línea por módulo cargado: encendido o apagado en este personaje.
function Diagnostics.ModuleLines()
  local lines = {}
  for _, key in ipairs(ns.Modules.KeyList()) do
    local state = ns.Modules.IsEnabled(key) and L.MODULE_ON or L.MODULE_OFF
    lines[#lines + 1] = string.format(L.DIAG_MODULE, ns.Modules.Label(key), state)
  end
  return lines
end

-- De dónde se trajo la configuración y qué módulos ya trajeron su parte; nil si no hubo traspaso.
function Diagnostics.HandoverLine()
  local db = ns.Database.db
  if not db.migratedFrom then
    return nil
  end
  local imported = {}
  for name in pairs(db.legacyImported) do
    imported[#imported + 1] = name
  end
  table.sort(imported)
  local done = #imported > 0 and table.concat(imported, ", ") or L.DIAG_NO
  return string.format(L.DIAG_HANDOVER, db.migratedFrom, done)
end
```

El comentario de `Diagnostics.providers` pasa a: "Líneas de los módulos (Curación, Tanque, Bolsas): cada función
devuelve una lista de textos. Si una falla, se anota y el resto de /ars diag sigue." `Run` queda así:

```lua
function Diagnostics:Run()
  local version, build, _, interface = GetBuildInfo()
  ns.Print(string.format(L.DIAG_HEADER, ns.version, tostring(version), tostring(build), tostring(interface)))
  for _, check in ipairs(API_CHECKS) do
    ns.Print(check[1] .. ": " .. Diagnostics.Status(check[2]() ~= nil))
  end
  for _, event in ipairs(EVENT_CHECKS) do
    ns.Print(string.format(L.DIAG_EVENT, event, Diagnostics.Status(ns.IsEventValid(event))))
  end
  for _, line in ipairs(Diagnostics.ModuleLines()) do
    ns.Print(line)
  end
  local handoverLine = Diagnostics.HandoverLine()
  if handoverLine then
    ns.Print(handoverLine)
  end
  ns.Print(string.format(L.DIAG_PROFILE, tostring(ns.Profiles.source), ns.CombatQueue:Count()))
  self:RunProviders()
  if #ns.Database.fixes > 0 then
    ns.Print(string.format(L.DIAG_FIXES, table.concat(ns.Database.fixes, ", ")))
  end
  if #self.errors == 0 then
    ns.Print(L.DIAG_NO_ERRORS)
    return
  end
  for position, entry in ipairs(self.errors) do
    ns.Print(string.format("%d. %s: %s", position, entry.context, entry.message))
  end
end
```

- [ ] **Step 9: Sustituir el cuerpo de `Arsilus/Core/Bootstrap.lua`**

Leerlo entero (40 líneas). La lectura del libro de hechizos (`Spells:Scan`, `SPELLS_CHANGED`) y la creación de
los marcos pasan al Bootstrap de Curación (tarea 11):

```lua
-- Arranque del núcleo: ArsilusDB al cargarse el núcleo y, al entrar al mundo, el orden en que confían los
-- módulos: LOGIN_STARTED (Curación lee el libro de hechizos), perfil activo, PROFILES_READY (Curación crea sus
-- marcos), página de Opciones, botón del minimapa y READY. Los avisos a los módulos van protegidos.
-- También elige otro perfil al cambiar de especialización.
local addonName, ns = ...

ns.Events:RegisterGameEvent("ADDON_LOADED", function(_, loadedName)
  if loadedName == addonName then
    ns.Database:Initialize()
  end
end)

ns.Events:RegisterGameEvent("PLAYER_LOGIN", function()
  ns.Events:FireProtected("LOGIN_STARTED")
  ns.Profiles:Initialize()
  ns.Events:FireProtected("PROFILES_READY")
  ns.Config:RegisterSettingsCategory()
  ns.MinimapButton:Initialize()
  ns.Events:FireProtected("READY")
end)

local function OnSpecializationChanged(_, unit)
  if unit and unit ~= "player" then
    return
  end
  if ns.Profiles.active then
    ns.Profiles:Refresh()
  end
end

ns.Events:RegisterGameEvent("PLAYER_SPECIALIZATION_CHANGED", OnSpecializationChanged)
ns.Events:RegisterGameEvent("ACTIVE_TALENT_GROUP_CHANGED", OnSpecializationChanged)
```

El orden ADDON_LOADED del núcleo / de los módulos da igual: `Database.RegisterSection` prepara al momento el
apartado si `ArsilusDB` ya está cargado, y si no lo prepara `Database:Initialize` (tarea 6).

- [ ] **Step 10: Textos del interruptor, del diagnóstico y de la ayuda**

En `Arsilus/Locales/enUS.lua`, cambiar:

```lua
L.ERROR_RECORDED = "error in %s: %s (see /ars diag)"
L.DIAG_HEADER = "Arsilus %s · client %s (%s) · Interface %s"
L.HELP = "Commands: /ars (settings), /ars diag, /ars debug, /ars minimap, /ars on|off <module> (/arsilus and /hs work too)"
```

y añadir al final:

```lua
-- Módulos (Core/Modules.lua): /ars on|off, pestaña Módulos, menú del minimapa y /ars diag.
L.MODULE_ENABLED = "Module %s: on."
L.MODULE_DISABLED = "Module %s: off for this character. Turn it on in the Modules tab, the minimap menu or with /ars on."
L.MODULE_AFTER_COMBAT = "It will apply when combat ends."
L.MODULE_UNKNOWN = "Unknown module. Modules: %s"
L.MODULE_ON = "on"
L.MODULE_OFF = "off"
L.DIAG_MODULE = "Module %s: %s"
L.DIAG_HANDOVER = "Settings brought over from %s · modules done: %s"
```

En `Arsilus/Locales/esES.lua`, igual:

```lua
L.ERROR_RECORDED = "error en %s: %s (consulta /ars diag)"
L.DIAG_HEADER = "Arsilus %s · cliente %s (%s) · Interface %s"
L.HELP = "Comandos: /ars (configuración), /ars diag, /ars debug, /ars minimap, /ars on|off <módulo> (también valen /arsilus y /hs)"
```

```lua
-- Módulos (Core/Modules.lua): /ars on|off, pestaña Módulos, menú del minimapa y /ars diag.
L.MODULE_ENABLED = "Módulo %s: activado."
L.MODULE_DISABLED = "Módulo %s: desactivado en este personaje. Actívalo en la pestaña Módulos, en el menú del minimapa o con /ars on."
L.MODULE_AFTER_COMBAT = "Se aplicará al salir de combate."
L.MODULE_UNKNOWN = "Módulo desconocido. Módulos: %s"
L.MODULE_ON = "activado"
L.MODULE_OFF = "desactivado"
L.DIAG_MODULE = "Módulo %s: %s"
L.DIAG_HANDOVER = "Configuración traída de %s · módulos ya traspasados: %s"
```

- [ ] **Step 11: Ejecutar**

Run: `luajit tests/run.lua tests/core`
Expected: PASS todo `tests/core` salvo los ficheros que aún cargan Curación (`test_profiles`, `test_config`,
`test_widgets`, `test_media_curves`, `test_minimap_button`, `test_load_all`, `test_package`), que se adaptan en las
tareas 10, 11, 14 y 16. Anotar la lista exacta de fallos y comprobar que cada uno tiene su tarea.

- [ ] **Step 12: Commit**

```bash
git add Arsilus/Core/Modules.lua Arsilus/Core/Events.lua Arsilus/Core/Commands.lua Arsilus/Core/Diagnostics.lua Arsilus/Core/Bootstrap.lua Arsilus/Locales tests/core tests/healing/test_healing_diagnostics.lua tests/tank/test_tank_diagnostics.lua tests/run.lua
git commit -m "Núcleo: interruptor de módulos, /ars /arsilus /hs, diagnóstico por módulo y arranque protegido

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 10: Núcleo — ventana por grupos, pestaña Módulos, menú del minimapa y controles comunes

**Files:**
- Modify: `Arsilus/UI/Config.lua`, `Arsilus/UI/MinimapButton.lua`, `Arsilus/UI/Widgets.lua`, `Arsilus/Frames/Media.lua`, `Arsilus/Locales/enUS.lua`, `Arsilus/Locales/esES.lua`
- Create: `Arsilus/UI/TabModules.lua`, `tests/core/test_tab_modules.lua`
- Modify: `tests/core/test_config.lua`, `tests/core/test_minimap_button.lua`, `tests/core/test_widgets.lua`, `tests/core/test_media_curves.lua`, `tests/run.lua`
- Create: `tests/healing/test_healing_extensions.lua` (casos copiados sin cambios; se adaptan en la tarea 11)

El icono `Arsilus/Media/Icons/modules.tga` lo genera la tarea 16 (`tools/icons/modules.svg`); en las pruebas las
texturas son rutas, así que no hace falta antes.

- [ ] **Step 1: Apartar los casos que pasan a la curación**

Crear `tests/healing/test_healing_extensions.lua` con la cabecera de `require` y, sin cambiarlos: el caso "writes
section settings into the active profile…" de `tests/core/test_config.lua` (con su `LoadConfig`), el
`describe("Widgets style setter", …)` de `tests/core/test_widgets.lua` (con su `LoadWidgets`) y los casos "builds
the dispel color map…" y "builds the health color curve…" de `tests/core/test_media_curves.lua` (con `LoadMedia`
e `InstallCurveApi`). Borrarlos de los ficheros del núcleo. No entra aún en `tests/run.lua`.

- [ ] **Step 2: Pruebas de la ventana**

`tests/core/test_config.lua` entero:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = { "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua" }

local function Noop() end

local function LoadConfig()
  local environment = Stubs.NewEnvironment()
  environment.LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid" }
  local ns = Loader.LoadAddons(environment, FILES).core
  ns.Profiles = {
    source = "class", characterKey = "Arsilus-Bah", classToken = "DRUID", active = {},
    ActiveSpecGroup = function()
      return 2
    end,
  }
  return ns, environment
end

-- Marcos de mentira para construir la ventana fuera del juego.
local function UseMockFrames(environment)
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  environment.UIParent = Stubs.NewMock()
end

describe("Config", function()
  it("describes the active profile source", function()
    local ns = LoadConfig()
    assertEquals(ns.Config.DescribeSource(), "Druid · class profile")
    ns.Profiles.source = "character"
    assertEquals(ns.Config.DescribeSource(), "Arsilus-Bah · own profile")
    ns.Profiles.source = "spec"
    assertEquals(ns.Config.DescribeSource(), "Arsilus-Bah · specialization 2")
  end)

  it("describes copy sources", function()
    local ns = LoadConfig()
    assertEquals(ns.Config.DescribeCopySource({ kind = "class", classToken = "PRIEST" }), "PRIEST · class profile")
    assertEquals(ns.Config.DescribeCopySource({ kind = "character", characterKey = "Otro-Bah" }), "Otro-Bah · own profile")
    assertEquals(ns.Config.DescribeCopySource({ kind = "spec", characterKey = "Otro-Bah", specIndex = 1 }), "Otro-Bah · specialization 1")
  end)

  it("groups the tabs by module in the group order, with General last", function()
    local ns = LoadConfig()
    ns.Config:RegisterGroup("tank", "Tank", 20)
    ns.Config:RegisterGroup("healing", "Healing", 10)
    ns.Config:RegisterTab("plates", "Aggro", Noop, nil, "tank icon", "tank")
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:RegisterTab("clicks", "Clicks", Noop, nil, "clicks icon", "healing")
    ns.Config:RegisterTab("frames", "Frames", Noop, nil, "frames icon", "healing")
    assertEquals(ns.Config:SidebarRows(), {
      { kind = "group", key = "healing", label = "Healing" }, { kind = "tab", key = "clicks" }, { kind = "tab", key = "frames" },
      { kind = "group", key = "tank", label = "Tank" }, { kind = "tab", key = "plates" },
      { kind = "group", key = "core", label = "General" }, { kind = "tab", key = "profiles" },
    })
    assertEquals(ns.Config.tabs.profiles.icon, "Interface\\AddOns\\Arsilus\\Media\\Icons\\profiles")
    assertEquals(ns.Config.tabs.plates.icon, "tank icon")
  end)

  it("leaves out groups without tabs and puts a tab of an unknown group at the end", function()
    local ns = LoadConfig()
    ns.Config:RegisterGroup("bags", "Bags", 30)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:RegisterTab("mystery", "Mystery", Noop, nil, nil, "elsewhere")
    assertEquals(ns.Config:SidebarRows(), {
      { kind = "group", key = "core", label = "General" }, { kind = "tab", key = "profiles" },
      { kind = "group", key = "elsewhere", label = "elsewhere" }, { kind = "tab", key = "mystery" },
    })
  end)

  it("refuses a group registered twice", function()
    local ns = LoadConfig()
    assertFalse(pcall(ns.Config.RegisterGroup, ns.Config, "core", "Again", 1))
  end)

  it("places group titles and tabs one under the other from the top of the sidebar", function()
    local ns = LoadConfig()
    local rows = {
      { kind = "group" }, { kind = "tab" }, { kind = "tab" }, { kind = "group" }, { kind = "tab" },
    }
    assertEquals(ns.Config.SidebarOffsets(rows), { -70, -90, -126, -162, -182 })
  end)

  it("builds the themed window with the first tab of the first group selected", function()
    local ns, environment = LoadConfig()
    UseMockFrames(environment)
    local built = {}
    ns.Config:RegisterGroup("healing", "Healing", 10)
    ns.Config:RegisterTab("profiles", "Profiles", function()
      built[#built + 1] = "profiles"
    end)
    ns.Config:RegisterTab("clicks", "Clicks", function()
      built[#built + 1] = "clicks"
    end, nil, nil, "healing")
    ns.Config:Build()
    assertEquals(built, { "profiles", "clicks" })
    assertEquals(environment.UISpecialFrames, { "ArsilusConfigFrame" })
    assertTrue(ns.Config.tabs.clicks.button.selected)
    assertEquals(ns.Config.tabs.profiles.button.selected, false)
    ns.Config:SelectTab("profiles")
    assertTrue(ns.Config.tabs.profiles.button.selected)
    assertEquals(ns.Config.SIZE.content, { 780, 480 })
  end)

  it("builds a tab registered after the window already exists", function()
    local ns, environment = LoadConfig()
    UseMockFrames(environment)
    ns.Config:RegisterTab("profiles", "Profiles", Noop)
    ns.Config:Build()
    local builtPanel
    ns.Config:RegisterGroup("bags", "Bags", 30)
    ns.Config:RegisterTab("bags", "Bags", function(panel)
      builtPanel = panel
    end, nil, "Interface\\AddOns\\Arsilus_Bags\\Media\\Bags", "bags")
    assertTrue(builtPanel ~= nil, "the late tab is built at once")
    ns.Config:SelectTab("bags")
    assertTrue(ns.Config.tabs.bags.button.selected)
    assertEquals(ns.Config.tabs.profiles.button.selected, false)
  end)

  it("adds the header buttons of the modules, before or after the window is built", function()
    local ns, environment = LoadConfig()
    UseMockFrames(environment)
    local clicked = {}
    ns.Config:AddHeaderButton("Move frames", 130, function()
      clicked[#clicked + 1] = "move"
    end, "primary")
    ns.Config:Build()
    ns.Config:AddHeaderButton("Other", 100, Noop)
    assertTrue(ns.Config.headerButtons[1].button ~= nil)
    assertTrue(ns.Config.headerButtons[2].button ~= nil)
    ns.Config.headerButtons[1].onClick()
    assertEquals(clicked, { "move" })
  end)

  it("adds the notes of the modules to the active profile line and skips a failing one", function()
    local ns = LoadConfig()
    ns.Config:AddHeaderNote(function()
      return "style: Healsilus"
    end)
    ns.Config:AddHeaderNote(function()
      return nil
    end)
    ns.Config:AddHeaderNote(function()
      error("broken note")
    end)
    assertEquals(ns.Config.HeaderText(), "Active profile: Druid · class profile · style: Healsilus")
    assertEquals(ns.Diagnostics.errors[1].context, "Config:note")
  end)

  it("refreshes when a module is switched on or off", function()
    local ns = LoadConfig()
    local refreshed = 0
    ns.Config.Refresh = function()
      refreshed = refreshed + 1
    end
    ns.Events:Fire("MODULE_TOGGLED", "tank", false)
    assertEquals(refreshed, 1)
  end)

  it("registers a confirmation dialog that runs the accepted action", function()
    local _, environment = LoadConfig()
    local ran = false
    environment.StaticPopupDialogs.ARSILUS_CONFIRM.OnAccept(nil, function()
      ran = true
    end)
    assertTrue(ran)
  end)
end)
```

- [ ] **Step 3: Pruebas de la pestaña Módulos**

`tests/core/test_tab_modules.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/Config.lua",
  "Arsilus/UI/TabModules.lua",
}

-- Núcleo tras el login, con marcos de mentira y cada casilla creada guardada en boxes.
local function Start()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  SavedData.Start(environment, addons)
  ns.Profiles:Initialize()
  environment.CreateFrame = function()
    return Stubs.NewMock()
  end
  local boxes = {}
  ns.Widgets.Checkbox = function(_, text, getValue, setValue)
    local box = Stubs.NewMock()
    box.text, box.getValue, box.setValue = text, getValue, setValue
    boxes[#boxes + 1] = box
    return box
  end
  local hidden = false
  ns.MinimapButton = {
    IsHidden = function()
      return hidden
    end,
    SetHidden = function(_, value)
      hidden = value
    end,
  }
  return ns, boxes
end

describe("Modules tab", function()
  it("is a tab of the General group", function()
    local ns = Start()
    assertEquals(ns.Config.tabs.modules.group, "core")
    assertEquals(ns.Config.tabs.modules.icon, "Interface\\AddOns\\Arsilus\\Media\\Icons\\modules")
  end)

  it("shows one switch per module in their order and the minimap switch", function()
    local ns, boxes = Start()
    ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
    ns.TabModules.Build(Stubs.NewMock())
    assertEquals({ boxes[1].text, boxes[2].text, boxes[3].text }, { "Healing", "Tank", "Minimap button" })
    assertTrue(boxes[2].getValue())
    boxes[2].setValue(false)
    assertFalse(ns.Modules.IsEnabled("tank"))
    assertFalse(boxes[2].getValue())
    assertTrue(boxes[3].getValue())
    boxes[3].setValue(false)
    assertTrue(ns.MinimapButton:IsHidden())
  end)

  it("says that no module is loaded when there is none", function()
    local ns, boxes = Start()
    ns.TabModules.Build(Stubs.NewMock())
    assertEquals(#boxes, 1)
    assertTrue(ns.TabModules.noneLabel ~= nil)
  end)
end)
```

- [ ] **Step 4: Pruebas del botón del minimapa**

`tests/core/test_minimap_button.lua`: `Near`, `FakeButton`, `FakeIcon` y el `describe("MinimapButton position", …)`
se quedan igual. El arranque y el `describe("MinimapButton behaviour", …)` se sustituyen por:

```lua
local SavedData = require("saved_data")

local FILES = {
  "Arsilus/Core/Events.lua", "Arsilus/Core/CombatQueue.lua", "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
  "Arsilus/Core/Modules.lua", "Arsilus/Core/Profiles.lua", "Arsilus/UI/Widgets.lua", "Arsilus/UI/MinimapButton.lua",
}

-- Núcleo tras el login. menus recoge cada menú abierto (dueño y casillas); calls, las veces que se abre la ventana.
local function LoadMinimapButton()
  local environment = Stubs.NewEnvironment()
  environment.Minimap = {
    GetWidth = function()
      return 140
    end,
  }
  local menus = {}
  environment.MenuUtil = {
    CreateContextMenu = function(owner, generator)
      local root = { items = {} }
      function root:CreateCheckbox(text, isSelected, setSelected)
        self.items[#self.items + 1] = { text = text, isSelected = isSelected, setSelected = setSelected }
      end
      generator(owner, root)
      menus[#menus + 1] = { owner = owner, root = root }
    end,
  }
  local addons = Loader.LoadAddons(environment, FILES)
  local ns = addons.core
  local calls = {}
  ns.Config = {
    RegisterGroup = function() end,
    Toggle = function()
      calls[#calls + 1] = "toggle"
    end,
  }
  SavedData.Start(environment, addons)
  ns.Profiles:Initialize()
  return ns, environment, calls, menus
end

local function RegisterModules(ns)
  ns.Modules.Register("healing", { label = "Healing", order = 10, setEnabled = function() end })
  ns.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
end
```

```lua
describe("MinimapButton behaviour", function()
  it("opens the settings on left click and a switch per module on right click", function()
    local ns, _, calls, menus = LoadMinimapButton()
    RegisterModules(ns)
    local owner = {}
    ns.MinimapButton.OnClick("LeftButton", owner)
    ns.MinimapButton.OnClick("RightButton", owner)
    assertEquals(calls, { "toggle" })
    assertTrue(menus[1].owner == owner)
    local items = menus[1].root.items
    assertEquals({ items[1].text, items[2].text }, { "Healing", "Tank" })
    assertTrue(items[2].isSelected())
    items[2].setSelected()
    assertFalse(ns.Modules.IsEnabled("tank"))
    assertFalse(items[2].isSelected())
  end)

  it("greys the icon out only when every module is off", function()
    local ns = LoadMinimapButton()
    RegisterModules(ns)
    ns.MinimapButton.button, ns.MinimapButton.icon = FakeButton(), FakeIcon()
    ns.Modules.SetEnabled("tank", false)
    assertFalse(ns.MinimapButton.icon.desaturated)
    ns.Modules.SetEnabled("healing", false)
    assertTrue(ns.MinimapButton.icon.desaturated)
    ns.Modules.SetEnabled("tank", true)
    assertFalse(ns.MinimapButton.icon.desaturated)
  end)

  it("says there is nothing to switch when no module is loaded", function()
    local ns, environment, _, menus = LoadMinimapButton()
    ns.MinimapButton.OnClick("RightButton", {})
    assertEquals(#menus, 0)
    local last = environment.__state.printed[#environment.__state.printed]
    assertTrue(string.find(last, "No module is loaded", 1, true) ~= nil, last)
  end)

  it("hides and shows the button and remembers the choice for the whole account", function()
    local ns, environment = LoadMinimapButton()
    local button = FakeButton()
    ns.MinimapButton.button, ns.MinimapButton.icon = button, FakeIcon()
    ns.MinimapButton:SetHidden(true)
    assertTrue(ns.MinimapButton:IsHidden())
    assertTrue(environment.ArsilusDB.global.core.minimap.hide)
    assertFalse(button.shown)
    ns.MinimapButton:SetHidden(false)
    assertFalse(ns.MinimapButton:IsHidden())
    assertTrue(button.shown)
    assertEquals(button.point[1], "CENTER")
    assertTrue(button.point[2] == environment.Minimap)
  end)

  it("answers the minimap addon menu, opening the switches on its button", function()
    local ns, environment, calls, menus = LoadMinimapButton()
    RegisterModules(ns)
    local menuButton = {}
    environment.Arsilus_OnAddonCompartmentClick("Arsilus", "LeftButton", menuButton)
    environment.Arsilus_OnAddonCompartmentClick("Arsilus", "RightButton", menuButton)
    assertEquals(calls, { "toggle" })
    assertTrue(menus[1].owner == menuButton)
  end)

  it("shows the state of each module in the tooltip", function()
    local ns, environment = LoadMinimapButton()
    RegisterModules(ns)
    ns.Modules.SetEnabled("tank", false)
    local lines = {}
    environment.GameTooltip = {
      SetOwner = function() end,
      SetText = function(_, text)
        lines[#lines + 1] = text
      end,
      AddLine = function(_, text)
        lines[#lines + 1] = text
      end,
      Show = function() end,
    }
    ns.MinimapButton.ShowTooltip({})
    assertEquals(lines[1], "Arsilus")
    assertEquals(lines[2], "Module Healing: on")
    assertEquals(lines[3], "Module Tank: off")
  end)
end)
```

- [ ] **Step 5: Pruebas de los controles y de las texturas**

`tests/core/test_widgets.lua`: `FILES` pasa a `{ "Arsilus/Core/Handover.lua", "Arsilus/Core/Database.lua",
"Arsilus/UI/Widgets.lua" }` y `LoadWidgets` usa `Loader.LoadAddons(environment, FILES).core` (sin
`environment.StaticPopupDialogs = {}`, que ya trae el stub). Añadir:

```lua
describe("Widgets position options", function()
  it("offers every anchor point and the outside sides, the same values the saved data accepts", function()
    local ns = LoadWidgets()
    local points, positions = {}, {}
    for _, option in ipairs(ns.Widgets.POINT_OPTIONS) do
      points[option.value] = true
    end
    for _, option in ipairs(ns.Widgets.POSITION_OPTIONS) do
      positions[option.value] = true
    end
    assertEquals(points, ns.Database.ANCHOR_POINTS)
    assertEquals(positions, ns.Database.POSITIONS)
    assertEquals(ns.Widgets.POSITION_OPTIONS[1].label, "Top left")
  end)
end)
```

(Antes de fijar `"Top left"`, comprobar el texto de `L.POINT_TOPLEFT` en `Arsilus/Locales/enUS.lua` y usar ese.)

`tests/core/test_media_curves.lua`: `LoadMedia` carga `Loader.LoadAddons(environment, { "Arsilus/Frames/Media.lua",
"Arsilus/Frames/Curves.lua" }).core`; el resto de casos no cambia.

`tests/run.lua`: añadir `"tests/core/test_tab_modules.lua",` justo después de `"tests/core/test_config.lua",`.

- [ ] **Step 6: Verlas fallar**

Run: `luajit tests/run.lua tests/core/test_config` · `… tests/core/test_tab_modules` · `… tests/core/test_minimap_button` ·
`… tests/core/test_widgets` · `… tests/core/test_media_curves`
Expected: FAIL: `RegisterGroup` nil, `cannot open Arsilus/UI/TabModules.lua`, `HealsilusDB` nil en el minimapa,
`POINT_OPTIONS` nil; las texturas ya pasan.

- [ ] **Step 7: `Arsilus/UI/Widgets.lua`**

Leerlo entero (820 líneas, en cuatro partes). Grep previo:
`grep -rn "SectionGetter\|SectionSetter\|StyleGetter\|StyleSetter\|OpenSpellMenu\|HEALSILUS_CONFIRM\|HealsilusTextDialog" --include=*.lua .`
— los usos de las cinco primeras están en `Arsilus_Healing` y su código pasa a `Arsilus_Healing/Core/Extensions.lua`
(tarea 11, que lo trae completo). Cambios:

1. Borrar `Widgets.SectionGetter`, `Widgets.SectionSetter`, `StyleTable`, `Widgets.StyleGetter`,
   `Widgets.StyleSetter` (con sus comentarios) y `Widgets.OpenSpellMenu`.
2. `StaticPopupDialogs.HEALSILUS_CONFIRM` → `StaticPopupDialogs.ARSILUS_CONFIRM` y, en `Widgets.Confirm`,
   `StaticPopup_Show("ARSILUS_CONFIRM", message, nil, onAccept)`.
3. `"HealsilusTextDialog"` → `"ArsilusTextDialog"` (en `CreateFrame` y en `UISpecialFrames`).
4. Después de `Widgets.MAX_LIST_ROWS = 12`:

```lua
-- Los nueve puntos de un marco y, para lo que se coloca fuera de él (iconos de auras de Curación, textos de las
-- placas de Tanque), además sus cuatro lados. Los valores son los que acepta Database.POSITIONS.
Widgets.POINT_OPTIONS = {
  { value = "TOPLEFT", label = L.POINT_TOPLEFT },
  { value = "TOP", label = L.POINT_TOP },
  { value = "TOPRIGHT", label = L.POINT_TOPRIGHT },
  { value = "LEFT", label = L.POINT_LEFT },
  { value = "CENTER", label = L.POINT_CENTER },
  { value = "RIGHT", label = L.POINT_RIGHT },
  { value = "BOTTOMLEFT", label = L.POINT_BOTTOMLEFT },
  { value = "BOTTOM", label = L.POINT_BOTTOM },
  { value = "BOTTOMRIGHT", label = L.POINT_BOTTOMRIGHT },
}
Widgets.POSITION_OPTIONS = {}
for _, option in ipairs(Widgets.POINT_OPTIONS) do
  Widgets.POSITION_OPTIONS[#Widgets.POSITION_OPTIONS + 1] = option
end
for _, option in ipairs({
  { value = "ABOVE", label = L.AURA_POSITION_ABOVE },
  { value = "BELOW", label = L.AURA_POSITION_BELOW },
  { value = "OUTSIDE_LEFT", label = L.AURA_POSITION_OUTSIDE_LEFT },
  { value = "OUTSIDE_RIGHT", label = L.AURA_POSITION_OUTSIDE_RIGHT },
}) do
  Widgets.POSITION_OPTIONS[#Widgets.POSITION_OPTIONS + 1] = option
end
```

(La tarea 11 borra de `TabAppearance.lua` las listas `POINT_OPTIONS` y `AURA_POSITION_OPTIONS`, que son estas.)

- [ ] **Step 8: `Arsilus/Frames/Media.lua`**

Leerlo entero. Borrar `Media.DispelColorMap` con su comentario (pasa a `Arsilus_Healing/Core/Extensions.lua`).
Grep: `grep -rn "DispelColorMap" --include=*.lua .` — solo deben quedar usos en `Arsilus_Healing` y en
`tests/healing`.

- [ ] **Step 9: `Arsilus/UI/Config.lua`**

Leerlo entero (278 líneas, en dos partes). Grep previo:
`grep -rn "RegisterTab\|TAB_ICONS\|toggleButton\|HealsilusConfigFrame\|ADDON_TOGGLED\|CONFIG_DISABLE\|CONFIG_ENABLE\|CONFIG_STYLE" --include=*.lua .`.
Cambios:

1. Comentario de cabecera:

```lua
-- Ventana de configuración: barra lateral con el logo y las pestañas agrupadas por módulo (Curación, Tanque,
-- Bolsas y General), cabecera con el perfil activo, el aviso de cambios pendientes y lo que añadan los módulos
-- (botones y notas), y una tarjeta con el contenido de la pestaña elegida.
```

2. Tabla y medidas (la tabla `Config.TAB_ICONS` y su bucle se borran: cada pestaña trae su icono o usa el del
núcleo con su clave):

```lua
local Config = {
  tabs = {}, tabOrder = {}, groups = {}, groupLabels = {}, headerButtons = {}, headerNotes = {}, built = false,
  selected = nil,
}
```

```lua
local TAB_HEIGHT, TAB_GAP, TABS_TOP, GROUP_HEIGHT = 32, 4, -70, 20
```

3. `Config:RegisterTab` se sustituye por:

```lua
-- Grupo de la barra lateral: uno por módulo (Modules.Register lo registra) y General ("core") para el núcleo.
function Config:RegisterGroup(key, label, order)
  if self.groups[key] then
    error("Arsilus: settings group " .. tostring(key) .. " registered twice")
  end
  self.groups[key] = { key = key, label = label, order = order }
  if self.built then
    self:LayoutSidebar()
  end
end

-- icon (opcional): textura de la pestaña; sin ella, Media/Icons/<clave> del núcleo. group: su grupo ("core" si
-- no se da). Si la ventana ya está construida (un módulo que carga más tarde), la pestaña se crea al momento.
function Config:RegisterTab(key, label, build, refresh, icon, group)
  self.tabs[key] = {
    key = key, label = label, build = build, refresh = refresh, icon = icon or (ns.MEDIA_PATH .. "Icons\\" .. key),
    group = group or "core",
  }
  self.tabOrder[#self.tabOrder + 1] = key
  if self.built then
    self:BuildTab(key)
    self:LayoutSidebar()
  end
end

local function ByGroupOrder(left, right)
  if left.order ~= right.order then
    return left.order < right.order
  end
  return left.key < right.key
end

-- Filas de la barra lateral: por cada grupo con pestañas, en su orden, su título y sus pestañas en el orden en que
-- se registraron. Una pestaña de un grupo sin registrar va al final, con la clave del grupo como título.
function Config:SidebarRows()
  local byGroup, groups = {}, {}
  for _, key in ipairs(self.tabOrder) do
    local groupKey = self.tabs[key].group
    if not byGroup[groupKey] then
      byGroup[groupKey] = {}
      groups[#groups + 1] = self.groups[groupKey] or { key = groupKey, label = groupKey, order = math.huge }
    end
    table.insert(byGroup[groupKey], key)
  end
  table.sort(groups, ByGroupOrder)
  local rows = {}
  for _, group in ipairs(groups) do
    rows[#rows + 1] = { kind = "group", key = group.key, label = group.label }
    for _, key in ipairs(byGroup[group.key]) do
      rows[#rows + 1] = { kind = "tab", key = key }
    end
  end
  return rows
end

-- Desplazamiento desde arriba de cada fila: un título de grupo ocupa GROUP_HEIGHT; una pestaña, su alto y el hueco.
function Config.SidebarOffsets(rows)
  local offsets, y = {}, TABS_TOP
  for position, row in ipairs(rows) do
    offsets[position] = y
    y = y - (row.kind == "group" and GROUP_HEIGHT or (TAB_HEIGHT + TAB_GAP))
  end
  return offsets
end

-- Coloca los títulos de grupo y los botones de las pestañas (también tras añadir una pestaña o un grupo tarde).
function Config:LayoutSidebar()
  local rows = self:SidebarRows()
  local offsets = Config.SidebarOffsets(rows)
  for _, label in pairs(self.groupLabels) do
    label:Hide()
  end
  for position, row in ipairs(rows) do
    if row.kind == "group" then
      local label = self.groupLabels[row.key]
      if not label then
        label = Widgets.Label(self.sidebar, row.label, "GameFontDisableSmall")
        self.groupLabels[row.key] = label
      end
      label:ClearAllPoints()
      label:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 14, offsets[position] - 4)
      label:Show()
    else
      local button = self.tabs[row.key].button
      button:ClearAllPoints()
      button:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 8, offsets[position])
    end
  end
end
```

4. En `BuildSidebar`, la línea de la versión: `"v" .. tostring(ns.version) .. "  ·  /ars"`.

5. `Config:BuildHeader` pierde los dos botones (el de mover pasa a Curación con `AddHeaderButton`; el de
desactivar lo sustituye la pestaña Módulos): el texto del perfil se ancla a la izquierda del botón de cerrar y la
tabla guarda `close`:

```lua
function Config:BuildHeader(frame)
  local sourceText = Widgets.Label(frame, "", "GameFontHighlight")
  sourceText:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR_WIDTH + MARGIN + 2, -18)
  sourceText:SetWordWrap(false)
  local pendingText = Widgets.Label(frame, L.CONFIG_PENDING, "GameFontHighlightSmall")
  pendingText:SetPoint("TOPLEFT", sourceText, "BOTTOMLEFT", 0, -5)
  pendingText:SetTextColor(ColorValues(THEME.badge))
  pendingText:Hide()

  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -10)
  sourceText:SetPoint("RIGHT", close, "LEFT", -12, 0)

  local divider = Widgets.Line(frame, THEME.border)
  divider:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR_WIDTH + 1, -HEADER_HEIGHT + 4)
  divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -HEADER_HEIGHT + 4)
  divider:SetHeight(1)
  self.sourceText, self.pendingText = sourceText, pendingText
end

-- Botón de cabecera de un módulo (Curación: "Mover marcos"), de derecha a izquierda desde el de cerrar. Si la
-- ventana ya existe se crea al momento.
function Config:AddHeaderButton(label, width, onClick, variant)
  local entry = { label = label, width = width, onClick = onClick, variant = variant }
  self.headerButtons[#self.headerButtons + 1] = entry
  if self.built then
    self:BuildHeaderButton(#self.headerButtons)
  end
end

function Config:BuildHeaderButton(position)
  local entry = self.headerButtons[position]
  local button = Widgets.Button(self.frame, entry.label, entry.width, entry.onClick)
  button:SetHeight(26)
  if entry.variant then
    button:SetVariant(entry.variant)
  end
  local previous = self.headerButtons[position - 1]
  if previous then
    button:SetPoint("RIGHT", previous.button, "LEFT", -8, 0)
  else
    button:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -44, -17)
  end
  entry.button = button
  self.sourceText:SetPoint("RIGHT", button, "LEFT", -12, 0)
end

-- provider() devuelve un texto para la línea del perfil activo (Curación: el estilo activo) o nil.
function Config:AddHeaderNote(provider)
  self.headerNotes[#self.headerNotes + 1] = provider
end

-- Línea de la cabecera: el perfil activo y las notas de los módulos. Una nota que falla se anota y se salta.
function Config.HeaderText()
  local parts = { string.format(L.PROFILES_ACTIVE, Config.DescribeSource()) }
  for _, provider in ipairs(Config.headerNotes) do
    local ok, note = pcall(provider)
    if not ok then
      ns.RecordError("Config:note", note)
    elseif note then
      parts[#parts + 1] = note
    end
  end
  return table.concat(parts, " · ")
end
```

6. `Config:BuildTab(key)` ya no recibe la posición ni coloca el botón (lo hace `LayoutSidebar`):

```lua
-- Botón de la barra lateral y panel de una pestaña.
function Config:BuildTab(key)
  local tab = self.tabs[key]
  tab.button = Widgets.SidebarTab(self.sidebar, tab.label, tab.icon, SIDEBAR_WIDTH - 16, function()
    Config:SelectTab(key)
  end)
  tab.panel = CreateFrame("Frame", nil, self.content)
  tab.panel:SetAllPoints(self.content)
  tab.panel:Hide()
  tab.build(tab.panel)
end
```

7. `Config:Build`:

```lua
function Config:Build()
  local frame = CreateFrame("Frame", "ArsilusConfigFrame", UIParent, "BackdropTemplate")
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  Widgets.Surface(frame, THEME.window, THEME.border)
  Widgets.AccentStrip(frame)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  table.insert(UISpecialFrames, "ArsilusConfigFrame")
  -- Antes de construir nada: los botones de cabecera y las pestañas lo usan.
  self.frame = frame

  self.sidebar = BuildSidebar(frame)
  self:BuildHeader(frame)
  for position in ipairs(self.headerButtons) do
    self:BuildHeaderButton(position)
  end
  self.content = self:BuildCard(frame)
  for _, key in ipairs(self.tabOrder) do
    self:BuildTab(key)
  end
  self.built = true
  self:LayoutSidebar()
  frame:SetScript("OnShow", function()
    Config:Refresh()
  end)
  for _, row in ipairs(self:SidebarRows()) do
    if row.kind == "tab" then
      self:SelectTab(row.key)
      return
    end
  end
end
```

8. `Config:Refresh`:

```lua
function Config:Refresh()
  if not self.built or not self.frame:IsShown() or not ns.Profiles.active then
    return
  end
  self.sourceText:SetText(Config.HeaderText())
  self:UpdatePending()
  local tab = self.tabs[self.selected]
  if tab and tab.refresh then
    tab.refresh(tab.panel)
  end
end
```

9. `Settings.RegisterCanvasLayoutCategory(panel, "Arsilus")`.

10. Al final: el receptor de `"ADDON_TOGGLED"` pasa a `"MODULE_TOGGLED"` y se añade el grupo del núcleo:

```lua
ns.Events:Register("MODULE_TOGGLED", function()
  Config:Refresh()
end)

Config:RegisterGroup("core", L.GROUP_GENERAL, 100)
```

- [ ] **Step 10: Escribir `Arsilus/UI/TabModules.lua`**

```lua
-- Pestaña Módulos (grupo General): un interruptor por módulo cargado, que se aplica al momento y se guarda en este
-- personaje, y el botón del minimapa, que es de toda la cuenta. Las pestañas de un módulo apagado siguen en la
-- ventana: sus opciones se pueden cambiar igual.
local _, ns = ...
local L = ns.L
local Widgets = ns.Widgets

local TabModules = { column = nil, noneLabel = nil }
ns.TabModules = TabModules

local CHECKBOX_HEIGHT, NOTE_HEIGHT = 26, 40
local WIDTH = 2 * Widgets.SECTION_WIDTH

function TabModules.Build(panel)
  local column = Widgets.Column(panel, 0, 0)
  local modules = column:Add(Widgets.Section(panel, L.MODULES_TITLE, WIDTH))
  local keys = ns.Modules.KeyList()
  for _, key in ipairs(keys) do
    modules:Add(Widgets.Checkbox(modules.frame, ns.Modules.Label(key), function()
      return ns.Modules.IsEnabled(key)
    end, function(enabled)
      ns.Modules.SetEnabled(key, enabled)
    end), CHECKBOX_HEIGHT)
  end
  if #keys == 0 then
    TabModules.noneLabel = modules:Add(Widgets.Label(modules.frame, L.MODULES_NONE, "GameFontHighlightSmall"), CHECKBOX_HEIGHT)
  end
  local note = modules:Add(Widgets.Label(modules.frame, L.MODULES_NOTE, "GameFontDisableSmall"), NOTE_HEIGHT)
  note:SetWidth(WIDTH - 2 * Widgets.SECTION_PADDING)
  local account = column:Next(Widgets.Section(panel, L.MODULES_ACCOUNT, WIDTH))
  account:Add(Widgets.Checkbox(account.frame, L.MINIMAP_SHOW, function()
    return not ns.MinimapButton:IsHidden()
  end, function(shown)
    ns.MinimapButton:SetHidden(not shown)
  end), CHECKBOX_HEIGHT)
  TabModules.column = column
end

function TabModules.Refresh()
  TabModules.column:Refresh()
end

ns.Config:RegisterTab("modules", L.TAB_MODULES, TabModules.Build, TabModules.Refresh)
```

- [ ] **Step 11: `Arsilus/UI/MinimapButton.lua`**

Leerlo entero (154 líneas). Grep previo:
`grep -rn "MinimapButton\.\|Healsilus_OnAddonCompartment\|HealsilusMinimapButton" --include=*.lua --include=*.toc .`.
Cambios (lo que no sale aquí —`Offset`, `AngleFromOffset`, `IsSquareMinimap`, `UpdatePosition`, `FollowCursor` y
el dibujo del botón en `Create`— se queda igual):

```lua
-- Botón del minimapa: clic izquierdo abre la configuración, clic derecho abre un menú con el interruptor de cada
-- módulo y arrastrándolo se mueve alrededor del minimapa. Si todos los módulos están apagados, el icono sale en
-- gris. También responde al desplegable de addons del minimapa (AddonCompartmentFunc en el TOC).
```

```lua
local ON_COLOR, OFF_COLOR = { 0.2, 1, 0.2 }, { 1, 0.3, 0.3 }

-- Posición y si está oculto: de toda la cuenta (ArsilusDB.global.core.minimap).
local function Settings()
  return ns.Database.db.global.core.minimap
end
```

```lua
-- Menú con una casilla por módulo, abierto sobre owner (el botón del minimapa o el del desplegable de addons).
function MinimapButton.OpenModulesMenu(owner)
  local keys = ns.Modules.KeyList()
  if #keys == 0 then
    ns.Print(L.MODULES_NONE)
    return
  end
  ns.Widgets.OpenMenu(owner, function(root)
    for _, key in ipairs(keys) do
      root:CreateCheckbox(ns.Modules.Label(key), function()
        return ns.Modules.IsEnabled(key)
      end, function()
        ns.Modules.Toggle(key)
      end)
    end
  end)
end

function MinimapButton.OnClick(mouseButton, owner)
  if mouseButton == "RightButton" then
    MinimapButton.OpenModulesMenu(owner)
  else
    ns.Config:Toggle()
  end
end

function MinimapButton.ShowTooltip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:SetText("Arsilus")
  for _, key in ipairs(ns.Modules.KeyList()) do
    local enabled = ns.Modules.IsEnabled(key)
    local line = string.format(L.DIAG_MODULE, ns.Modules.Label(key), enabled and L.MODULE_ON or L.MODULE_OFF)
    GameTooltip:AddLine(line, unpack(enabled and ON_COLOR or OFF_COLOR))
  end
  GameTooltip:AddLine(L.MINIMAP_TOOLTIP_LEFT, 1, 1, 1)
  GameTooltip:AddLine(L.MINIMAP_TOOLTIP_RIGHT, 1, 1, 1)
  GameTooltip:AddLine(L.MINIMAP_TOOLTIP_DRAG, 1, 1, 1)
  GameTooltip:Show()
end
```

En `Create`: `CreateFrame("Button", "ArsilusMinimapButton", Minimap)` y el clic pasa el propio botón como dueño
del menú:

```lua
  button:SetScript("OnClick", function(self, mouseButton)
    MinimapButton.OnClick(mouseButton, self)
  end)
```

```lua
function MinimapButton:Refresh()
  self.button:SetShown(not Settings().hide)
  self.icon:SetDesaturated(ns.Modules.AllDisabled())
  self:UpdatePosition()
end

function MinimapButton:IsHidden()
  return Settings().hide
end
```

`SetHidden` e `Initialize` no cambian. El final del fichero:

```lua
ns.Events:Register("MODULE_TOGGLED", function()
  if MinimapButton.button then
    MinimapButton:Refresh()
  end
end)

-- Desplegable de addons del minimapa: el cliente llama a estas funciones globales por su nombre en el TOC, con
-- (nombre del addon, botón del ratón, botón del desplegable).
function Arsilus_OnAddonCompartmentClick(_, mouseButton, menuButton)
  MinimapButton.OnClick(mouseButton, menuButton)
end

function Arsilus_OnAddonCompartmentEnter(_, menuButton)
  MinimapButton.ShowTooltip(menuButton)
end

function Arsilus_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
```

- [ ] **Step 12: Textos del núcleo**

Ver qué queda con el nombre viejo: `grep -n "Healsilus\|/hs" Arsilus/Locales/enUS.lua Arsilus/Locales/esES.lua`.
Cada aparición pasa a "Arsilus" y "/ars" (con `/hs` solo dentro de `L.HELP`, como en la tarea 9). Como mínimo:

```lua
L.CONFIG_TITLE = "Arsilus"
L.SETTINGS_DESCRIPTION = "Arsilus: healing frames, nameplate aggro and bags for WoW Forever, each one a module you can turn off. Type /ars to open the settings at any time."
L.SETTINGS_OPEN = "Open Arsilus settings"
L.MINIMAP_HIDDEN = "Minimap button hidden. Type /ars minimap to show it again."
L.MINIMAP_TOOLTIP_RIGHT = "Right click: turn modules on or off"
```

```lua
L.CONFIG_TITLE = "Arsilus"
L.SETTINGS_DESCRIPTION = "Arsilus: marcos de curación, aggro en las placas y bolsas para WoW Forever, cada uno un módulo que puedes apagar. Escribe /ars para abrir la configuración cuando quieras."
L.SETTINGS_OPEN = "Abrir la configuración de Arsilus"
L.MINIMAP_HIDDEN = "Botón del minimapa oculto. Escribe /ars minimap para volver a mostrarlo."
L.MINIMAP_TOOLTIP_RIGHT = "Clic derecho: activar o desactivar módulos"
```

Borrar de los dos ficheros `CONFIG_DISABLE`, `CONFIG_ENABLE`, `MINIMAP_STATE_ON` y `MINIMAP_STATE_OFF` (ya no los
usa nadie: comprobarlo con grep). Añadir al final de cada uno:

```lua
-- Ventana: grupo del núcleo y pestaña Módulos.
L.GROUP_GENERAL = "General"
L.TAB_MODULES = "Modules"
L.MODULES_TITLE = "On for this character"
L.MODULES_NOTE = "Each switch applies at once and is saved for this character. The tabs of a module that is off stay here, so you can still change its options."
L.MODULES_NONE = "No module is loaded: enable Arsilus_Healing, Arsilus_Tank or Arsilus_Bags in the AddOns list."
L.MODULES_ACCOUNT = "Whole account"
```

```lua
-- Ventana: grupo del núcleo y pestaña Módulos.
L.GROUP_GENERAL = "General"
L.TAB_MODULES = "Módulos"
L.MODULES_TITLE = "Activados en este personaje"
L.MODULES_NOTE = "Cada interruptor se aplica al momento y se guarda en este personaje. Las pestañas de un módulo apagado siguen aquí, para que puedas cambiar sus opciones igual."
L.MODULES_NONE = "No hay ningún módulo cargado: activa Arsilus_Healing, Arsilus_Tank o Arsilus_Bags en la lista de addons."
L.MODULES_ACCOUNT = "Toda la cuenta"
```

- [ ] **Step 13: Ejecutar**

Run: `luajit tests/run.lua tests/core`
Expected: PASS todo `tests/core` salvo `test_profiles`, `test_load_all` y `test_package` (tareas 11, 14 y 16).

- [ ] **Step 14: Commit**

```bash
git add Arsilus tests/core tests/healing/test_healing_extensions.lua tests/run.lua
git commit -m "Núcleo: ventana agrupada por módulos, pestaña Módulos y menú de módulos en el minimapa

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 11: Módulo de curación (`Arsilus_Healing`)

**Files:**
- Create: `Arsilus_Healing/Core/Init.lua`, `Arsilus_Healing/Core/Extensions.lua`, `Arsilus_Healing/Core/HealingDiagnostics.lua`, `Arsilus_Healing/Core/Bootstrap.lua`
- Modify: `Arsilus_Healing/Core/Database.lua`, `Arsilus_Healing/Core/Styles.lua`, `Arsilus_Healing/Frames/Headers.lua`, `Arsilus_Healing/UI/TabAppearance.lua`, `Arsilus_Healing/UI/TabFrames.lua`, las siete pestañas (`RegisterTab`), `Arsilus_Healing/Locales/*.lua`, `Arsilus/Core/Handover.lua` (`LEGACY_VERSION`, `PLATE_FLAGS`)
- Modify: `tests/lib/saved_data.lua` (`StartHealing`), todas las pruebas de `tests/healing`, `tests/core/test_profiles.lua`, `tests/core/test_handover.lua`, `tests/run.lua`
- Create: `tests/healing/test_healing_init.lua`, `tests/healing/test_healing_bootstrap.lua`, `tests/tank/test_tank_database.lua` (casos de placas copiados; se adaptan en la tarea 12)
- Create: `C:\Users\JONS~1\AppData\Local\Temp\claude\s\311016271771\scratchpad\convert_tests.py` (script de una vez, fuera del repositorio)

- [ ] **Step 1: Lo común del traspaso en el núcleo**

Curación y Tanque necesitan los dos la versión final de Healsilus y los nombres de las tres casillas de las placas
de la versión 7; viven una sola vez en `Arsilus/Core/Handover.lua`. Después de `Handover.PROFILE_OWNERS`:

```lua
-- Última versión de HealsilusDB: los pasos antiguos de cada módulo (UpgradeLegacy) llevan su copia hasta ella.
Handover.LEGACY_VERSION = 8

-- Casillas de las placas en frames hasta la versión 7 (texto de la placa → casilla). En la 8 pasaron a plates.
Handover.PLATE_FLAGS = { health = "healthOnPlates", threat = "threatOnPlates", target = "plateLooseWarning" }
```

En `tests/core/test_handover.lua`, dentro de `describe("Handover", …)`:

```lua
  it("knows the last Healsilus version and its old nameplate checkboxes", function()
    local _, core = Start(nil, nil)
    assertEquals(core.Handover.LEGACY_VERSION, 8)
    assertEquals(core.Handover.PLATE_FLAGS, { health = "healthOnPlates", threat = "threatOnPlates", target = "plateLooseWarning" })
  end)
```

- [ ] **Step 2: Ayudante de pruebas para la curación**

En `tests/lib/saved_data.lua`, antes de `return SavedData`:

```lua
-- Arranca ArsilusDB con la curación como en el juego (si se da un HealsilusDB, lo trae el traspaso con sus pasos
-- antiguos) y devuelve la parte de la cuenta de la curación (ArsilusDB.global.healing: estilos, plantillas,
-- posiciones de los bloques y modo mover), que es lo que antes devolvía Database:Initialize de Healsilus.
function SavedData.StartHealing(environment, addons, saved)
  SavedData.Start(environment, addons, saved)
  return addons.healing.Database.db
end
```

- [ ] **Step 3: Pasar las pruebas de curación al cargador nuevo**

`C:\Users\JONS~1\AppData\Local\Temp\claude\s\311016271771\scratchpad\convert_tests.py`:

```python
"""Pasa las pruebas de un módulo al cargador por addons: cada Loader.Load(environment, X) pasa a
Loader.LoadAddons(environment, X).<clave>, y las rutas de texturas de Healsilus a las de la carpeta del módulo.
Uso (desde la raíz): python <ruta>/convert_tests.py tests/healing healing Arsilus_Healing"""
import pathlib
import sys

folder, key, addon = sys.argv[1], sys.argv[2], sys.argv[3]
CALL = "Loader.Load("


def closing_parenthesis(text, opening):
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "(":
            depth += 1
        elif text[index] == ")":
            depth -= 1
            if depth == 0:
                return index
    raise ValueError("unbalanced call at %d" % opening)


def convert(text):
    parts, position = [], 0
    while True:
        start = text.find(CALL, position)
        if start == -1:
            parts.append(text[position:])
            break
        end = closing_parenthesis(text, start + len(CALL) - 1)
        parts.append(text[position:start])
        parts.append("Loader.LoadAddons(" + text[start + len(CALL):end + 1] + "." + key)
        position = end + 1
    converted = "".join(parts)
    return converted.replace("Interface\\\\AddOns\\\\Healsilus\\\\", "Interface\\\\AddOns\\\\" + addon + "\\\\")


for path in sorted(pathlib.Path(folder).glob("test_*.lua")):
    text = path.read_text(encoding="utf-8")
    updated = convert(text)
    if updated != text:
        path.write_text(updated, encoding="utf-8", newline="")
        print(path)
```

```bash
python "C:/Users/JONS~1/AppData/Local/Temp/claude/s/311016271771/scratchpad/convert_tests.py" tests/healing healing Arsilus_Healing
git diff --stat tests/healing
```

Expected: lista los ficheros cambiados. Con `Loader.LoadAddons`, las rutas del núcleo que ya traían las listas
(`Arsilus/Core/Init.lua`, `Arsilus/Locales/enUS.lua`…) no se cargan dos veces: el núcleo entero (menos su
Bootstrap) va siempre delante de un módulo.

Después, a mano, leyendo entero cada fichero que lo use (`grep -ln "HealsilusDB\|Database:Initialize\|disabledCharacters\|Headers:SetEnabled\|ADDON_TOGGLED" tests/healing/*.lua tests/core/test_profiles.lua`),
con estas reglas (`addons` es la tabla que devuelve `Loader.LoadAddons`; donde la prueba solo guardaba
`.healing`, se guarda también `addons`):

| Antes | Después |
| --- | --- |
| `ns.Database:Initialize()` sin datos previos | `SavedData.StartHealing(environment, addons)` |
| `environment.HealsilusDB = X` y `local db = ns.Database:Initialize()` | `local db = SavedData.StartHealing(environment, addons, { healsilus = X })` |
| volver a inicializar el mismo entorno (`environment.HealsilusDB = db` o cambios en `environment.HealsilusDB.*` y otra vez `Initialize`) | cambiar lo mismo en `ns.Database.db.*` y `SavedData.StartHealing(environment, addons, { arsilus = environment.ArsilusDB })` |
| `db.styles`, `db.moveMode`, `db.barLayouts`, `db.framePositions`, `db.presetsInstalled` | igual (`db` es ahora `global.healing`) |
| `db.classProfiles.CLASE.x` | `environment.ArsilusDB.classProfiles.CLASE.healing.x` |
| `db.characters[k].own.x` / `.specs[n].x` | `environment.ArsilusDB.characters[k].own.healing.x` / `.specs[n].healing.x` |
| `assertEquals(db.version, ns.Database.CURRENT_VERSION)` | `assertEquals(environment.ArsilusDB.sectionVersions.healing, 1)` |
| `environment.HealsilusDB == db` | se borra |
| `ns.Database.db = { disabledCharacters = {} }` (`test_headers`) | se borra: `Headers.IsEnabled` pregunta a `Modules` |
| `ns.Headers:SetEnabled(v)` | `ns.Modules.SetEnabled("healing", v)`, con `"Arsilus_Healing/Core/Bootstrap.lua"` al final de la lista de ficheros y `addons.core.Profiles:Initialize()` justo tras `StartHealing` (antes de poner los stubs de la prueba, como en el juego) |
| `ns.Database.db.disabledCharacters[ns.CharacterKey()]` | `environment.ArsilusDB.characters["Arsilus-Bah"].disabledModules.healing` |
| caso de `test_move_mode` que repara `disabledCharacters` y `moveMode` | se queda solo la parte de `moveMode` (lo de los personajes apagados lo prueba `tests/core/test_database.lua`) |
| `"ADDON_TOGGLED"` | `"MODULE_TOGGLED"` |
| textos `"Healsilus is off…"`, `"not a Healsilus style"` | los nuevos de los Steps 11 y 6 |

Cada prueba convertida necesita `local SavedData = require("saved_data")` en la cabecera si usa `SavedData`.

`tests/core/test_profiles.lua` usa la curación (perfil del druida): se convierte igual (con `.core` en vez de
`.healing`, cargando además `Arsilus_Healing/Core/Database.lua`, `Arsilus_Healing/Core/StyleData.lua` y
`Arsilus_Healing/Data/Druid.lua`), y lo que leía de un perfil (`active.frames`, `active.bindings`…) se lee de su
apartado (`active.healing.frames`…). `tests/healing/test_healing_serializer.lua` (copiado en la tarea 8): los
perfiles se exportan e importan con el `Serializer` del núcleo envueltos en su apartado
(`core.Serializer.Export({ healing = perfil })`, y `Import` devuelve `{ healing = apartado }`); los estilos, con el
de la curación (`ns.Serializer.ExportStyle`/`ImportStyle`); "not a Healsilus profile" → "not an Arsilus profile" y
"not a Healsilus style" → "not an Arsilus style".

- [ ] **Step 4: Pruebas nuevas de Init y del arranque de la curación**

`tests/healing/test_healing_init.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local function LoadInit()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_Healing/Core/Init.lua" })
end

describe("Healing Init", function()
  it("shares the core services and sees only its own section of the profiles", function()
    local addons = LoadInit()
    local ns = addons.healing
    assertEquals(ns.name, "Arsilus_Healing")
    assertEquals(ns.MEDIA_PATH, "Interface\\AddOns\\Arsilus_Healing\\Media\\")
    assertTrue(ns.Core == addons.core)
    assertTrue(ns.Events == addons.core.Events)
    assertEquals(ns.Profiles.section, "healing")
    assertEquals(ns.L.MODULE_NAME, "Healing")
  end)

  it("lists every modifier prefix and mouse button", function()
    local ns = LoadInit().healing
    assertEquals(#ns.BINDING_PREFIXES, 8)
    assertEquals(ns.BINDING_PREFIXES[1], "")
    assertEquals(ns.BINDING_PREFIXES[8], "alt-ctrl-shift-")
    assertEquals(ns.MOUSE_BUTTONS, { "1", "2", "3", "4", "5" })
  end)
end)
```

`tests/healing/test_healing_bootstrap.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
  "Arsilus_Healing/Core/Bootstrap.lua",
}

-- La curación con sus piezas de marcos cambiadas por espías: calls recoge lo que se les pide.
local function LoadBootstrap()
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, FILES)
  local ns, core = addons.healing, addons.core
  local calls = {}
  local function Spy(name)
    return function(_, value)
      calls[#calls + 1] = value == nil and name or (name .. ":" .. tostring(value))
    end
  end
  ns.Spells = { Scan = Spy("Spells:Scan") }
  ns.UnitButton = { Initialize = Spy("UnitButton:Initialize") }
  ns.Headers = { Initialize = Spy("Headers:Initialize"), ApplyEnabled = Spy("Headers:ApplyEnabled") }
  ns.MoveMode = { Toggle = Spy("MoveMode:Toggle"), Start = Spy("MoveMode:Start") }
  ns.Preview = { Show = Spy("Preview:Show"), Hide = Spy("Preview:Hide") }
  core.Events:Register("SPELLBOOK_UPDATED", Spy("SPELLBOOK_UPDATED"))
  return ns, core, environment, calls, addons
end

local function Login(environment, addons)
  SavedData.Start(environment, addons)
  addons.core.Profiles:Initialize()
end

describe("Healing bootstrap", function()
  it("registers the healing section, its switch and its settings group", function()
    local _, core = LoadBootstrap()
    assertTrue(core.Database.sections.healing ~= nil)
    assertEquals(core.Modules.KeyList(), { "healing" })
    assertEquals(core.Modules.Label("healing"), "Healing")
    assertEquals(core.Config.groups.healing.order, 10)
  end)

  it("reads the spellbook before the profile and builds its frames once the profile is ready", function()
    local _, core, _, calls = LoadBootstrap()
    core.Events:FireProtected("LOGIN_STARTED")
    core.Events:FireProtected("PROFILES_READY")
    assertEquals(calls, { "Spells:Scan", "UnitButton:Initialize", "Headers:Initialize" })
  end)

  it("rescans the spellbook after login only", function()
    local _, _, environment, calls, addons = LoadBootstrap()
    environment.__fireEvent("SPELLS_CHANGED")
    assertEquals(calls, {})
    Login(environment, addons)
    environment.__fireEvent("SPELLS_CHANGED")
    assertEquals(calls, { "Spells:Scan", "SPELLBOOK_UPDATED" })
  end)

  it("switches healing through its frames, also with /ars toggle", function()
    local _, core, environment, calls, addons = LoadBootstrap()
    Login(environment, addons)
    core.Modules.SetEnabled("healing", false)
    environment.SlashCmdList.ARSILUS("toggle")
    assertTrue(core.Modules.IsEnabled("healing"))
    assertEquals(calls, { "Headers:ApplyEnabled:false", "Headers:ApplyEnabled:true" })
  end)

  it("keeps /ars lock, move and preview", function()
    local ns, core, environment, calls, addons = LoadBootstrap()
    Login(environment, addons)
    local sections = {}
    core.Events:Register("SETTINGS_CHANGED", function(section)
      sections[#sections + 1] = section
    end)
    environment.SlashCmdList.ARSILUS("lock")
    assertFalse(ns.Profiles.active.frames.locked)
    assertEquals(sections, { "frames" })
    environment.SlashCmdList.ARSILUS("move")
    environment.SlashCmdList.ARSILUS("preview 10")
    environment.SlashCmdList.ARSILUS("preview 99")
    environment.SlashCmdList.ARSILUS("preview")
    assertEquals(calls, { "MoveMode:Toggle", "Preview:Show:10", "Preview:Show:40", "Preview:Hide" })
  end)

  it("adds its commands to the help, the move button to the header and the active style to the profile line", function()
    local ns, core, environment, calls, addons = LoadBootstrap()
    Login(environment, addons)
    environment.SlashCmdList.ARSILUS("bogus")
    local printed = environment.__state.printed
    assertTrue(string.find(printed[#printed], "/ars move", 1, true) ~= nil, printed[#printed])
    assertEquals(core.Config.headerButtons[1].label, "Move frames")
    core.Config.headerButtons[1].onClick()
    assertEquals(calls, { "MoveMode:Start" })
    ns.Styles = { activeName = "Healsilus" }
    assertTrue(string.find(core.Config.HeaderText(), "style: Healsilus", 1, true) ~= nil)
  end)
end)
```

`tests/healing/test_healing_extensions.lua` (los casos apartados en la tarea 10): la cabecera de `require` más
`SavedData` no hace falta; cada `LoadX` pasa a cargar con `Loader.LoadAddons(environment, { "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua" })`
y quedarse con `.healing` (y `.core` donde se use `Curves`); en el caso de la curva de vida, `ns.Curves` es el del
núcleo (compartido). El caso de los ajustes del perfil escribe en el apartado de la curación:
`ns.Profiles = { active = ns.Database.DefaultProfile() }`, `ns.Widgets.SectionSetter("frames", "showPets")(true)`,
y comprueba `ns.Profiles.active.frames.showPets` y el aviso `{ "frames" }`. Añadir:

```lua
  it("adds to the core pieces without changing them", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, { "Arsilus_Healing/Core/Database.lua" })
    local ns, core = addons.healing, addons.core
    assertEquals(rawget(core.Widgets, "SectionGetter"), nil)
    assertEquals(core.Media.DispelColorMap, nil)
    assertEquals(core.Serializer.ExportStyle, nil)
    assertTrue(ns.Widgets.THEME == core.Widgets.THEME)
    assertTrue(type(ns.Widgets.SectionGetter) == "function")
  end)
```

`tests/healing/test_healing_diagnostics.lua` (apartado en la tarea 9): `ns.Diagnostics.UnresolvedSpells`,
`AurasLine`, `AuraReadsLine`, `NeverSecretBuffsLine` y `ThreatLine` pasan a `ns.HealingDiagnostics.*`; el `FILES`
pierde `Arsilus/Core/Diagnostics.lua` y `Arsilus/Core/Commands.lua` (ya van en el núcleo) y gana
`"Arsilus_Healing/Core/HealingDiagnostics.lua"`; `environment.HealsilusDB = …` se borra. El caso "prints the
client header first…" se sustituye por:

```lua
  it("gives its lines to /ars diag", function()
    local ns = LoadTools()
    ns.Containers = {
      IsSupported = function()
        return true
      end,
    }
    ns.UnitButton = { alphaFromBooleanWorks = false }
    ns.Headers = { list = {} }
    ns.MissingBuffs = nil
    ns.Styles = nil
    local lines = ns.HealingDiagnostics.Lines()
    assertEquals(lines[1], "Native aura containers: OK")
    assertEquals(lines[2], "SetAlphaFromBoolean: MISSING")
    assertEquals(#lines, 4)
    ns.Styles = { activeName = "Healsilus", context = "solo" }
    lines = ns.HealingDiagnostics.Lines()
    assertEquals(lines[#lines], "Style: Healsilus · situation: solo")
    assertTrue(ns.Diagnostics.providers[1] == ns.HealingDiagnostics.Lines)
  end)
```

(Sin `MissingBuffs` ni `Styles` cargados, como en la prueba de Healsilus: contenedores, alpha, amenaza y
hechizos.)

`tests/run.lua`: añadir tras la última prueba de `tests/healing`:
`"tests/healing/test_healing_init.lua", "tests/healing/test_healing_extensions.lua",
"tests/healing/test_healing_serializer.lua", "tests/healing/test_healing_diagnostics.lua",
"tests/healing/test_healing_bootstrap.lua",`.

- [ ] **Step 5: Verlas fallar**

Run: `luajit tests/run.lua tests/healing`
Expected: FAIL en casi todo: `cannot open Arsilus_Healing/Core/Init.lua`.

- [ ] **Step 6: `Arsilus_Healing/Core/Init.lua` y `Arsilus_Healing/Core/Extensions.lua`**

`Arsilus_Healing/Core/Init.lua`:

```lua
-- Arsilus_Healing: marcos de curación con click-casting. Recibe del núcleo sus servicios con los nombres de
-- siempre (Arsilus.Share) y ve en ns.Profiles.active solo su apartado ("healing") del perfil activo.
local addonName, ns = ...

Arsilus.Share(ns, addonName, "healing")

-- Prefijos de modificador en orden canónico (alt, ctrl, shift) y botones del ratón admitidos.
-- La clave de una asignación es prefijo .. botón: "1", "shift-1", "alt-ctrl-2"...
ns.BINDING_PREFIXES = { "", "alt-", "ctrl-", "shift-", "alt-ctrl-", "alt-shift-", "ctrl-shift-", "alt-ctrl-shift-" }
ns.MOUSE_BUTTONS = { "1", "2", "3", "4", "5" }
```

`Arsilus_Healing/Core/Extensions.lua` (el código de `SectionGetter`, `SectionSetter`, `StyleGetter`,
`StyleSetter`, `OpenSpellMenu`, `DispelColorMap`, `ExportStyle` e `ImportStyle` es el que se quitó del núcleo,
sin cambios salvo dónde vive y el texto de error del estilo):

```lua
-- Lo que la curación añade a piezas del núcleo sin tocarlas (Arsilus.Extend): controles que editan su apartado
-- y el estilo activo y el menú de hechizos (Widgets), el mapa de colores de dispel (Media) y exportar e importar
-- estilos (Serializer). Los otros módulos siguen viendo las piezas del núcleo tal cual.
local _, ns = ...
local Core = ns.Core

-- Estilos exportados como texto: el prefijo de Healsilus se mantiene, así los ya compartidos se siguen pudiendo
-- importar.
local STYLE_PREFIX = "HSS1:"

ns.Widgets = ns.Extend(Core.Widgets, {})
ns.Media = ns.Extend(Core.Media, {})
ns.Serializer = ns.Extend(Core.Serializer, {})
local Widgets = ns.Widgets

function Widgets.SectionGetter(section, key)
  return function()
    return ns.Profiles.active[section][key]
  end
end

function Widgets.SectionSetter(section, key, afterChange)
  return function(value)
    ns.Profiles.active[section][key] = value
    if afterChange then
      afterChange(value)
    end
    ns.Config:Changed(section)
  end
end

-- Controles que editan el estilo activo: StyleGetter("text", "name", "size") lee style.text.name.size.
local function StyleTable(path, depth)
  local current = ns.Styles.active
  for position = 1, depth do
    current = current[path[position]]
  end
  return current
end

function Widgets.StyleGetter(...)
  local path = { ... }
  return function()
    return StyleTable(path, #path - 1)[path[#path]]
  end
end

-- Avisa con la parte del estilo que cambia (path[1]: "bar", "text", "layout", "auras"…): así cada
-- pieza rehace solo lo suyo (las auras, por ejemplo, solo con "auras").
function Widgets.StyleSetter(...)
  local path = { ... }
  return function(value)
    StyleTable(path, #path - 1)[path[#path]] = value
    ns.Config:Changed("style", path[1])
  end
end

function Widgets.OpenSpellMenu(owner, onPick)
  Widgets.OpenMenu(owner, function(root)
    if root.SetScrollMode then
      root:SetScrollMode(400)
    end
    for _, entry in ipairs(ns.Spells:KnownList()) do
      root:CreateButton(entry.name, function()
        onPick(entry)
      end)
    end
  end)
end

-- Mapa { Magic = color, ... } para AddDispelTypeTexture de los contenedores de auras.
-- Usa los colores del perfil (pestaña Debuffs); un tipo que falte toma su color de serie.
function ns.Media.DispelColorMap(colors)
  local defaults = ns.Database.DefaultDispelColors()
  local map = {}
  for _, dispelType in ipairs(ns.Database.DISPEL_TYPES) do
    local color = (colors and colors[dispelType]) or defaults[dispelType]
    map[dispelType] = CreateColor(color.r, color.g, color.b, 1)
  end
  return map
end

function ns.Serializer.ExportStyle(style)
  return Core.Serializer.Encode(STYLE_PREFIX, style)
end

-- Devuelve el estilo normalizado, o nil y un motivo legible.
function ns.Serializer.ImportStyle(text)
  local style, failure = Core.Serializer.Decode(text, STYLE_PREFIX)
  if failure == "wrong kind" then
    return nil, "not an Arsilus style"
  end
  if style == nil then
    return nil, failure
  end
  -- Estilos exportados por versiones anteriores: se pasan al formato actual antes de validar.
  ns.StyleData.UpgradeAuras(style)
  local valid, field = ns.StyleData.ValidateStyle(style)
  if not valid then
    return nil, "invalid field: " .. field
  end
  return ns.StyleData.NormalizeStyle(style, {})
end
```

- [ ] **Step 7: `Arsilus_Healing/Core/Database.lua`: el apartado `healing` y su parte de la cuenta**

Leerlo entero (741 líneas, en cuatro partes). Grep previo de cada nombre que se borra o cambia:
`grep -rn "CURRENT_VERSION\|MIGRATIONS\|Database:Migrate\|Database:Initialize\|NormalizeCharacter\|EachStoredProfile\|AURA_POSITIONS\|EnumFor\|PATH_ENUMS\|PLATE_TEXTS\|PLATE_POSITIONS\|DefaultPlates\|UpgradePlateTexts\|RemoveUnknownPlateFields\|DEFAULT_MINIMAP_ANGLE\|IsPositiveInteger" --include=*.lua .`
— los de las placas solo deben salir en `Arsilus_Tank` (tarea 12) y en las pruebas de tanque; el resto, solo aquí
y en las pruebas que se convierten en este mismo paso.

1. Cabecera y tabla (sustituyen las líneas 1–6):

```lua
-- Apartado "healing" de los perfiles de ArsilusDB (bindings, clicks, frames, auras, buffs, styleRules) y la parte
-- de la cuenta de la curación (ArsilusDB.global.healing: estilos, plantillas, posiciones de los bloques y modo
-- mover): valores de serie, normalización, validación estricta y el traspaso desde Healsilus. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database
local Handover = ns.Core.Handover
local IsPositiveInteger = CoreDatabase.IsPositiveInteger

-- db: la parte de la cuenta de la curación desde que el núcleo la prepara (NormalizeGlobal). fixes: la lista del
-- núcleo (/ars diag). LEGACY_STEPS: los pasos de HealsilusDB de la versión n a la n + 1 en lo que toca a la curación.
local Database = { fixes = CoreDatabase.fixes, db = nil, LEGACY_STEPS = {} }
ns.Database = Database
```

2. Borrar las tablas locales `ANCHOR_POINTS` y `AURA_POSITIONS` y `Database.AURA_POSITIONS`; en `Database.ENUMS`,
`point = CoreDatabase.ANCHOR_POINTS` y `position = CoreDatabase.POSITIONS`. Borrar `Database.DEFAULT_MINIMAP_ANGLE`,
el bloque de las placas (`PLATE_TEXTS`, `PLATE_POSITIONS`, `PATH_ENUMS`, `EnumFor`, `DefaultPlates`, con sus
comentarios), la línea `plates = Database.DefaultPlates(),` de `DefaultProfile`, la definición local de
`IsPositiveInteger` y `Database.IsPositiveInteger`, `UpgradePlateTexts` y `RemoveUnknownPlateFields` (pasan a
Tanque: copiarlos antes a `tests/../scratchpad` no hace falta, la tarea 12 los trae completos).

3. `FillDefaults` usa la del núcleo con las reglas de la curación (sustituye la función entera):

```lua
-- Reglas de FillDefaults para el apartado y los estilos (Core/StyleData.lua): colecciones del usuario, valores
-- permitidos por nombre de campo y rangos.
Database.RULES = {
  opaque = Database.OPAQUE_KEYS,
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
  ranges = Database.RANGES,
}

-- Completa 'target' con 'defaults' sin tocar lo que el usuario ya tiene bien; cada campo corregido se añade a
-- 'fixes' con su ruta (p. ej. "frames.showTanks").
function Database.FillDefaults(target, defaults, path, fixes)
  CoreDatabase.FillDefaults(target, defaults, path, fixes, Database.RULES)
end
```

4. `NormalizeProfile`: borrar su primera línea de placas (`Database.UpgradePlateTexts(profile.plates)`) y la
última (`Database.RemoveUnknownPlateFields(profile.plates, fixes)`). El resto no cambia.

5. `ValidateProfile`: en la lista de secciones, `{ "clicks", "frames", "auras", "buffs", "styleRules" }` (sin
`"plates"`), y borrar el bloque "Cada texto de las placas…". `Database.EnumFor` ya no existe: donde quede, es
`Database.ENUMS[key]`.

6. Borrar `Database.NormalizeCharacter` (lo hace el núcleo), `EachStoredProfile` local y su alias, `Migrate` e
`Initialize`. `SameValue` se queda (lo usa el paso 1).

7. Los pasos antiguos: `Database.MIGRATIONS[n] = function(db)` → `Database.LEGACY_STEPS[n] = function(db)` para
n = 1…6, y dentro de cada uno `EachStoredProfile(db, function(profile)` → `Handover.EachLegacyProfile(db,
function(profile)`, sin tocar los cuerpos (`db` es la copia de `HealsilusDB`). El paso 7 se sustituye (el
comentario y `PLATE_FLAGS` incluidos) por:

```lua
-- Versión 7 → 8: las tres casillas de las placas salen de frames. Tanque las convierte en su apartado cuando trae
-- su parte; aquí solo se quitan.
Database.LEGACY_STEPS[7] = function(db)
  Handover.EachLegacyProfile(db, function(profile)
    if type(profile.frames) == "table" then
      for _, flag in pairs(Handover.PLATE_FLAGS) do
        profile.frames[flag] = nil
      end
    end
  end)
end
```

8. Al final del fichero:

```lua
-- Copia de HealsilusDB llevada a la versión 8 en lo que toca a la curación (Handover.ImportSection). Sin versión
-- se toma como de la 8, igual que hacía Healsilus; una más nueva no se toca (se anota en /ars diag).
function Database.UpgradeLegacy(copy)
  if type(copy.version) ~= "number" then
    return
  end
  if copy.version > Handover.LEGACY_VERSION then
    Database.fixes[#Database.fixes + 1] = "HealsilusDB version " .. copy.version .. " is newer than this addon"
    return
  end
  for version = copy.version, Handover.LEGACY_VERSION - 1 do
    local step = Database.LEGACY_STEPS[version]
    if not step then
      error("Arsilus: no legacy step from version " .. version)
    end
    step(copy)
  end
  copy.version = Handover.LEGACY_VERSION
end

-- Lo de la cuenta que la curación trae de Healsilus (ya puesto al día): estilos, plantillas, posiciones de los
-- bloques y modo mover. Lo normaliza NormalizeGlobal.
function Database.LegacyGlobal(copy)
  return {
    styles = copy.styles, barLayouts = copy.barLayouts, framePositions = copy.framePositions,
    moveMode = copy.moveMode, presetsInstalled = copy.presetsInstalled,
  }
end

-- La parte de la cuenta de la curación (ArsilusDB.global.healing). Los estilos de serie se instalan una sola vez
-- (si luego borras uno, no vuelve).
function Database.NormalizeGlobal(global, fixes)
  if type(global.framePositions) ~= "table" then
    global.framePositions = {}
  end
  local moveDefaults = Database.DefaultMoveMode()
  if type(global.moveMode) ~= "table" then
    global.moveMode = moveDefaults
  end
  for _, key in ipairs({ "grid", "snapToGrid" }) do
    if type(global.moveMode[key]) ~= "boolean" then
      global.moveMode[key] = moveDefaults[key]
    end
  end
  if not IsListed(Database.GRID_SIZES, global.moveMode.gridSize) then
    global.moveMode.gridSize = moveDefaults.gridSize
  end
  if not IsListed(Database.FILL_COUNTS, global.moveMode.fill) then
    global.moveMode.fill = moveDefaults.fill
  end
  if type(global.styles) ~= "table" then
    global.styles = {}
  end
  if global.presetsInstalled ~= true then
    ns.StyleData.InstallPresets(global.styles)
    global.presetsInstalled = true
  end
  -- Plantillas de disposición guardadas (Core/BarLayouts.lua).
  if type(global.barLayouts) ~= "table" then
    global.barLayouts = {}
  end
  if ns.BarLayouts then
    ns.BarLayouts.Normalize(global.barLayouts, fixes)
  end
  for name, style in pairs(global.styles) do
    if type(style) == "table" and ns.StyleData.IsValidName(name) then
      ns.StyleData.NormalizeStyle(style, fixes)
    else
      global.styles[name] = nil
      fixes[#fixes + 1] = "styles." .. tostring(name)
    end
  end
  Database.db = global
  return global
end

-- visit(apartado) por cada perfil guardado con apartado de curación (renombrar o borrar un estilo cambia sus
-- reglas en todos).
function Database.EachStoredProfile(visit)
  CoreDatabase.EachProfile(CoreDatabase.db, function(profile)
    if type(profile.healing) == "table" then
      visit(profile.healing)
    end
  end)
end

-- El apartado "healing" en el núcleo. El perfil de serie de una clase sale de ns.ClassDefaults (el del druida,
-- Data/Druid.lua); las demás clases, el de serie.
function Database.Register()
  CoreDatabase.RegisterSection("healing", {
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      classDefault = function(classToken)
        local factory = ns.ClassDefaults and ns.ClassDefaults[classToken]
        return factory and factory() or nil
      end,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    global = { normalize = Database.NormalizeGlobal },
    migrations = {},
    legacy = { upgrade = Database.UpgradeLegacy, global = Database.LegacyGlobal },
  })
end
```

`ns.BarLayouts` se comprueba porque `BarLayouts.lua` carga después de este fichero y las pruebas de la base de
datos no siempre lo cargan (era así en Healsilus).

9. `Arsilus_Healing/Core/Styles.lua`, en `ReplaceRuleName`: `ns.Database.EachStoredProfile(ns.Database.db, function(profile)`
→ `ns.Database.EachStoredProfile(function(profile)` (el cuerpo no cambia: `profile` es el apartado de curación).

- [ ] **Step 8: Pruebas de la base de datos de curación**

En `tests/healing/test_database.lua` (ya convertido por el script):

1. Mover a `tests/tank/test_tank_database.lua` (sin cambiarlos; se adaptan en la tarea 12) los casos "shows the
   three nameplate texts by default…" y "keeps the points saved by the development version 8…", las tres líneas
   de `ValidateProfile` con `plates` de "accepts the default profile and partial profiles" y las siete entradas con
   `plates` de "rejects wrong types, bad enums…". En `tests/tank/test_tank_database.lua`, cada uno en su
   `describe` con el mismo `LoadDatabase` de cabecera.
2. Añadir a `describe("Database.NormalizeProfile", …)`:

```lua
  it("does not accept the nameplate-only position for aura icons", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.ENUMS.position.ABOVE_LEVEL, nil)
    assertTrue(ns.Database.ENUMS.position.OUTSIDE_LEFT)
    assertEquals(ns.Database.DefaultProfile().plates, nil)
  end)
```

3. Sustituir `describe("Database:Initialize", …)` entero por:

```lua
local SavedData = require("saved_data")

local HEALING_FILES = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
  "Arsilus_Healing/Core/BarLayouts.lua",
}

local function StartHealing(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, HEALING_FILES)
  local db = SavedData.StartHealing(environment, addons, saved)
  return addons, environment, db
end

describe("Healing section", function()
  it("gives every class profile the druid defaults through the core", function()
    local addons = StartHealing()
    addons.core.Profiles:Initialize()
    local section = addons.healing.Profiles.active
    assertEquals(section.bindings["1"], { kind = "spell", spellID = 5185 })
    assertTrue(addons.core.Profiles.active.healing == section)
  end)

  it("normalizes its part of stored profiles and leaves the other sections alone", function()
    local _, environment = StartHealing({
      arsilus = {
        sectionVersions = { healing = 1 },
        classProfiles = { DRUID = { healing = { frames = { showTanks = false } }, tank = { kept = true } } },
        characters = { ["Arsilus-Bah"] = { class = "DRUID", own = { healing = { bindings = {} } }, specs = { [2] = {} } } },
      },
    })
    local stored = environment.ArsilusDB
    assertEquals(stored.classProfiles.DRUID.healing.frames.showTanks, false)
    assertEquals(stored.classProfiles.DRUID.healing.frames.showFocus, true)
    assertEquals(stored.classProfiles.DRUID.tank, { kept = true })
    assertEquals(stored.characters["Arsilus-Bah"].own.healing.frames.showTanks, true)
    assertEquals(stored.characters["Arsilus-Bah"].specs[2].healing.styleRules.solo, "Healsilus")
  end)

  it("keeps its account part: styles with the presets, layouts, frame positions and move mode", function()
    local addons, environment, db = StartHealing()
    assertTrue(db == environment.ArsilusDB.global.healing)
    assertTrue(addons.healing.Database.db == db)
    assertTrue(db.styles["Healsilus"] ~= nil)
    assertTrue(db.presetsInstalled)
    assertEquals(db.framePositions, {})
    assertEquals(db.barLayouts, {})
    assertEquals(db.moveMode, addons.healing.Database.DefaultMoveMode())
  end)

  it("brings the healing part of Healsilus profiles of version 2 with their old steps", function()
    local _, environment = StartHealing({
      healsilus = {
        version = 2,
        classProfiles = { DRUID = { clicks = { buffOverride = false, dispelOverride = false } } },
        characters = {
          ["Arsilus-Bah"] = { class = "DRUID", own = { clicks = { buffOverride = false } }, specs = { [1] = { clicks = {} } } },
        },
      },
    })
    local stored = environment.ArsilusDB
    assertEquals(stored.sectionVersions.healing, 1)
    assertTrue(stored.classProfiles.DRUID.healing.clicks.buffOverride)
    assertTrue(stored.classProfiles.DRUID.healing.clicks.dispelOverride)
    assertTrue(stored.characters["Arsilus-Bah"].own.healing.clicks.buffOverride)
    assertTrue(stored.characters["Arsilus-Bah"].specs[1].healing.clicks.buffOverride)
  end)

  it("turns the dispel click on in profiles saved by version 3", function()
    local _, environment = StartHealing({
      healsilus = { version = 3, classProfiles = { DRUID = { clicks = { dispelOverride = false, buffOverride = false } } } },
    })
    local clicks = environment.ArsilusDB.classProfiles.DRUID.healing.clicks
    assertTrue(clicks.dispelOverride)
    assertFalse(clicks.buffOverride)
  end)

  it("drops the nameplate checkboxes of version 7 from frames and keeps the rest", function()
    local addons, environment = StartHealing({
      healsilus = {
        version = 7,
        classProfiles = { DRUID = { frames = { showTanks = false, healthOnPlates = false, threatOnPlates = true } } },
      },
    })
    local healing = environment.ArsilusDB.classProfiles.DRUID.healing
    assertEquals(healing.frames.healthOnPlates, nil)
    assertEquals(healing.frames.threatOnPlates, nil)
    assertFalse(healing.frames.showTanks)
    assertEquals(healing.plates, nil)
    assertTrue(addons.healing.Database.ValidateProfile(healing))
  end)

  it("brings the account part of Healsilus", function()
    local _, _, db = StartHealing({
      healsilus = {
        version = 8, framePositions = { party = { "BOTTOMLEFT", 10, 20 } },
        moveMode = { grid = false, gridSize = 16, snapToGrid = false, fill = 10 },
      },
    })
    assertEquals(db.framePositions.party, { "BOTTOMLEFT", 10, 20 })
    assertEquals(db.moveMode, { grid = false, gridSize = 16, snapToGrid = false, fill = 10 })
    assertTrue(db.styles["Healsilus"] ~= nil)
  end)

  it("runs the old steps in order, refuses a missing one and leaves newer data alone", function()
    local addons = StartHealing()
    local Database = addons.healing.Database
    local missing = { version = 0 }
    Harness.assertError(function()
      Database.UpgradeLegacy(missing)
    end, "no legacy step from version 0")
    local newer = { version = 9, frames = {} }
    Database.UpgradeLegacy(newer)
    assertEquals(newer, { version = 9, frames = {} })
    assertEquals(Database.fixes[#Database.fixes], "HealsilusDB version 9 is newer than this addon")
    local unversioned = { classProfiles = { DRUID = { clicks = { buffOverride = false } } } }
    Database.UpgradeLegacy(unversioned)
    assertFalse(unversioned.classProfiles.DRUID.clicks.buffOverride)
  end)

  it("visits the healing section of every stored profile", function()
    local addons, environment = StartHealing({
      arsilus = {
        classProfiles = { DRUID = {}, PRIEST = {} },
        characters = { ["Arsilus-Bah"] = { class = "DRUID", own = {}, specs = { [1] = {} } } },
      },
    })
    local seen = 0
    addons.healing.Database.EachStoredProfile(function(section)
      assertTrue(section.frames ~= nil)
      seen = seen + 1
    end)
    assertEquals(seen, 4)
    assertTrue(environment.ArsilusDB.classProfiles.PRIEST.healing ~= nil)
  end)
end)
```

(`SavedData` y su `require` van en la cabecera del fichero con los demás.)

- [ ] **Step 9: `Arsilus_Healing/Frames/Headers.lua`: el interruptor**

Leerlo entero (≈ 480 líneas, en tres partes). Grep previo:
`grep -rn "Headers.IsEnabled\|Headers:SetEnabled\|ADDON_ENABLED\|ADDON_DISABLED\|ADDON_TOGGLE_AFTER_COMBAT\|ADDON_TOGGLED" --include=*.lua .`
(`IsEnabled` lo siguen usando `MoveMode` y `ApplyProfile`; `SetEnabled` desaparece). Sustituir el comentario,
`Headers.IsEnabled` y `Headers:SetEnabled` por:

```lua
-- Curación apagada en este personaje (pestaña Módulos, menú del minimapa, /ars off healing o /ars toggle): no se
-- ve ningún bloque y vuelven los marcos de Blizzard. La elección la guarda Modules.
function Headers.IsEnabled()
  return ns.Modules.IsEnabled("healing")
end

-- Interruptor de la curación (Modules.Register en Core/Bootstrap.lua): aplica la elección ya guardada. En combate,
-- ApplyProfile espera en la cola y se aplica al salir.
function Headers:ApplyEnabled(enabled)
  if not enabled then
    if ns.MoveMode then
      ns.MoveMode:Stop()
    end
    if ns.Preview then
      ns.Preview:Hide()
    end
  end
  self:ApplyProfile(ns.Profiles.active)
  if enabled and ns.UnitButton then
    ns.UnitButton:UpdateAllButtons()
  end
end
```

Y el receptor del cambio de perfil, que recibía el perfil entero, usa el apartado de la curación:

```lua
ns.Events:Register("PROFILE_CHANGED", function()
  Headers:ApplyProfile(ns.Profiles.active, true)
end)
```

- [ ] **Step 10: Pestañas de la curación**

1. Cada pestaña se registra en su grupo con su icono: en `TabAppearance.lua`, `TabAuras.lua`, `TabBuffs.lua`,
   `TabClicks.lua`, `TabDebuffs.lua`, `TabFrames.lua` y `TabStyles.lua`, la última línea
   `ns.Config:RegisterTab(clave, texto, Build, Refresh)` → `ns.RegisterTab(clave, texto, Build, Refresh)`.
2. `TabAppearance.lua`: borrar `TabAppearance.POINT_OPTIONS` y `TabAppearance.AURA_POSITION_OPTIONS` (con sus
   bucles) y cambiar sus usos (`grep -rn "POINT_OPTIONS\|AURA_POSITION_OPTIONS" --include=*.lua .`) por
   `Widgets.POINT_OPTIONS` y `Widgets.POSITION_OPTIONS` (el de `TabPlates.lua` lo cambia la tarea 12).
3. `TabFrames.lua`: borrar la casilla del botón del minimapa (el comentario "El botón del minimapa es de toda la
   cuenta…" y el `sections.other:Add(Widgets.Checkbox(… L.MINIMAP_SHOW …))`): ahora está en la pestaña Módulos.
   Si `tests/healing/test_tab_frames.lua` contaba esa casilla, quitarla de lo esperado.

- [ ] **Step 11: Diagnóstico, arranque y textos de la curación**

`Arsilus_Healing/Core/HealingDiagnostics.lua`: copiar de `Arsilus/Core/Diagnostics.lua` de antes de la tarea 9
(`git show "$(git log -1 --format=%H --grep '^Núcleo: interruptor de módulos')^:Arsilus/Core/Diagnostics.lua"`: el padre del commit de la tarea 9)
las funciones `UnresolvedSpells`, `AurasLine`, `AuraReadsLine`, `NeverSecretBuffsLine` y `ThreatLine` sin cambiar
sus cuerpos, como funciones de `HealingDiagnostics`:

```lua
-- Líneas de la curación en /ars diag: contenedores de auras, alpha por booleano, lectura de auras y de amenaza,
-- hechizos sin resolver, botones de cada cabecera y estilo activo.
local _, ns = ...
local L = ns.L

local HealingDiagnostics = {}
ns.HealingDiagnostics = HealingDiagnostics

-- (aquí las cinco funciones copiadas: function HealingDiagnostics.UnresolvedSpells(profile) … ThreatLine)

function HealingDiagnostics.Lines()
  local Status = ns.Diagnostics.Status
  local lines = {
    string.format(L.DIAG_AURA_CONTAINER, Status(ns.Containers:IsSupported())),
    string.format(L.DIAG_ALPHA_BOOLEAN, Status(ns.UnitButton.alphaFromBooleanWorks)),
  }
  if ns.MissingBuffs then
    lines[#lines + 1] = HealingDiagnostics.AurasLine()
    lines[#lines + 1] = HealingDiagnostics.AuraReadsLine()
    local neverSecretLine = HealingDiagnostics.NeverSecretBuffsLine()
    if neverSecretLine then
      lines[#lines + 1] = neverSecretLine
    end
  end
  lines[#lines + 1] = HealingDiagnostics.ThreatLine()
  local missing = HealingDiagnostics.UnresolvedSpells(ns.Profiles.active)
  if #missing == 0 then
    lines[#lines + 1] = L.DIAG_SPELLS_OK
  else
    lines[#lines + 1] = string.format(L.DIAG_SPELLS_MISSING, table.concat(missing, ", "))
  end
  for _, header in ipairs(ns.Headers.list) do
    lines[#lines + 1] = string.format(L.DIAG_HEADER_BUTTONS, header.healsilusKind, ns.Headers:CountButtons(header))
  end
  if ns.Styles then
    lines[#lines + 1] = string.format(L.DIAG_STYLE, tostring(ns.Styles.activeName), tostring(ns.Styles.context))
  end
  return lines
end

ns.Diagnostics.AddLines(HealingDiagnostics.Lines)
```

(La línea del comentario entre paréntesis no va en el fichero: en su sitio van las cinco funciones.)

`Arsilus_Healing/Core/Bootstrap.lua`:

```lua
-- Arranque de la curación: su apartado de los perfiles, el libro de hechizos antes de elegir perfil, sus marcos
-- cuando hay perfil, sus comandos (/ars move, toggle, lock, preview), su botón y su nota en la cabecera de la
-- ventana y su interruptor.
local _, ns = ...
local L = ns.L

local MAX_PREVIEW = 40

ns.Database.Register()

ns.Events:Register("LOGIN_STARTED", function()
  ns.Spells:Scan()
end)

ns.Events:Register("PROFILES_READY", function()
  -- Si su apartado no se pudo preparar (el error ya está en /ars diag), la curación no arranca en esta sesión y
  -- quedan los marcos de Blizzard.
  if not ns.Core.Database.IsReady("healing") then
    return
  end
  ns.UnitButton:Initialize()
  ns.Headers:Initialize()
end)

ns.Events:RegisterGameEvent("SPELLS_CHANGED", function()
  if not ns.Profiles.active then
    return
  end
  ns.Spells:Scan()
  ns.Events:Fire("SPELLBOOK_UPDATED")
end)

ns.Commands.Register("move", function()
  ns.MoveMode:Toggle()
end, L.HELP_HEALING)

ns.Commands.Register("toggle", function()
  ns.Modules.Toggle("healing")
end)

ns.Commands.Register("lock", function()
  local frames = ns.Profiles.active.frames
  frames.locked = not frames.locked
  ns.Events:Fire("SETTINGS_CHANGED", "frames")
  ns.Print(frames.locked and L.LOCKED or L.UNLOCKED)
end)

ns.Commands.Register("preview", function(argument)
  local count = tonumber(argument)
  if count and count >= 1 then
    ns.Preview:Show(math.min(MAX_PREVIEW, math.floor(count)))
  else
    ns.Preview:Hide()
  end
end)

ns.Config:AddHeaderButton(L.CONFIG_MOVE_FRAMES, 130, function()
  ns.MoveMode:Start()
end, "primary")

ns.Config:AddHeaderNote(function()
  if ns.Styles.activeName then
    return string.format(L.CONFIG_STYLE, ns.Styles.activeName)
  end
  return nil
end)

ns.Modules.Register("healing", {
  label = L.MODULE_NAME, order = 10, deferredInCombat = true,
  setEnabled = function(enabled)
    ns.Headers:ApplyEnabled(enabled)
  end,
})
```

Textos (`Arsilus_Healing/Locales/enUS.lua` y `esES.lua`): borrar `ADDON_ENABLED`, `ADDON_DISABLED` y
`ADDON_TOGGLE_AFTER_COMBAT` (comprobar con grep que nadie los usa); revisar
`grep -n "Healsilus\|/hs" Arsilus_Healing/Locales/*.lua` y pasar cada uno a "Arsilus" / "/ars", salvo
`STYLE_DEFAULT_NAME` y los textos que nombran ese estilo (`STYLES_DELETE_CONFIRM`), que siguen diciendo
"Healsilus" porque es el nombre de un estilo guardado. Como mínimo:

```lua
L.MOVE_DISABLED = "Healing is off for this character: turn it on first in the Modules tab."
L.MOVE_TITLE = "Arsilus: move frames"
```

```lua
L.MOVE_DISABLED = "La curación está desactivada en este personaje: actívala antes en la pestaña Módulos."
L.MOVE_TITLE = "Arsilus: mover marcos"
```

Y al final de cada uno:

```lua
-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana) y sus comandos en la ayuda de /ars.
L.MODULE_NAME = "Healing"
L.HELP_HEALING = "Healing: /ars move (move frames with grid), /ars toggle (turn healing off/on), /ars lock, /ars preview 5|10|20|40, /ars preview (hide)"
```

```lua
-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana) y sus comandos en la ayuda de /ars.
L.MODULE_NAME = "Curación"
L.HELP_HEALING = "Curación: /ars move (mover marcos con rejilla), /ars toggle (desactivar/activar la curación), /ars lock, /ars preview 5|10|20|40, /ars preview (ocultar)"
```

- [ ] **Step 12: Ejecutar**

Run: `luajit tests/run.lua tests/healing` y `luajit tests/run.lua tests/core`
Expected: PASS las dos (en `tests/core` solo pueden fallar `test_load_all` y `test_package`, tareas 14 y 16).
Además: `grep -rn "HealsilusDB" --include=*.lua Arsilus_Healing` no devuelve nada.

- [ ] **Step 13: Commit**

```bash
git add Arsilus_Healing Arsilus/Core/Handover.lua tests
git commit -m "Curación: módulo Arsilus_Healing con su apartado, su interruptor, sus comandos y su traspaso

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 12: Módulo de tanque (`Arsilus_Tank`)

**Files:**
- Create: `Arsilus_Tank/Core/Init.lua`, `Arsilus_Tank/Core/Database.lua`, `Arsilus_Tank/Core/TankDiagnostics.lua`, `Arsilus_Tank/Core/Bootstrap.lua`
- Modify: `Arsilus_Tank/Frames/NamePlateThreat.lua`, `Arsilus_Tank/UI/TabPlates.lua`, `Arsilus_Tank/Locales/enUS.lua`, `Arsilus_Tank/Locales/esES.lua`
- Modify: `tests/tank/test_nameplate_threat.lua`, `tests/tank/test_tab_plates.lua`, `tests/tank/test_tank_database.lua`, `tests/tank/test_tank_diagnostics.lua`, `tests/run.lua`
- Create: `tests/tank/test_tank_bootstrap.lua`

- [ ] **Step 1: Pasar las pruebas de tanque al cargador nuevo**

```bash
python "C:/Users/JONS~1/AppData/Local/Temp/claude/s/311016271771/scratchpad/convert_tests.py" tests/tank tank Arsilus_Tank
grep -n "Arsilus_Healing\|healsilusThreat\|/hs" tests/tank/*.lua
```

Después, a mano (leyendo entero cada fichero de `tests/tank`):

1. En cada lista `FILES`: `"Arsilus_Healing/Core/Database.lua"` → `"Arsilus_Tank/Core/Database.lua"`, y fuera
   `"Arsilus_Healing/Core/StyleData.lua"` y `"Arsilus_Healing/UI/TabAppearance.lua"`. Las rutas del núcleo que
   queden (`Arsilus/Core/Init.lua`, `Arsilus/Frames/Media.lua`…) se pueden dejar: el núcleo entero va delante.
   Ninguna prueba de tanque carga un fichero de la curación (la tarea 15 lo comprueba).
2. `healsilusThreat` → `arsilusThreat` y `/hs diag` → `/ars diag` en comentarios y nombres de casos.
3. `ns.Profiles = { active = ns.Database.NormalizeProfile(ns.Database.DefaultProfile(), {}) }` se queda igual:
   el apartado de tanque es `{ plates = … }`, así que `ns.Profiles.active.plates` sigue siendo lo mismo.

- [ ] **Step 2: Pruebas de la base de datos de tanque**

`tests/tank/test_tank_database.lua` tiene los casos apartados en la tarea 11. Su cabecera:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function LoadDatabase()
  local environment = Stubs.NewEnvironment()
  return Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" }).tank, environment
end

local function StartTank(saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, { "Arsilus_Tank/Core/Database.lua" })
  SavedData.Start(environment, addons, saved)
  return addons, environment
end
```

En los casos movidos, lo que era un perfil entero de Healsilus pasa a ser el apartado de tanque:
`ns.Database.DefaultProfile().plates` sigue igual; `ValidateProfile({ plates = … })` sigue igual; un perfil con
otras secciones (`{ frames = …, plates = … }`) se queda solo con `plates`. Las comprobaciones de
`ValidateProfile` con `plates` van en `describe("Tank section validation", …)`. Añadir:

```lua
describe("Tank section", function()
  it("holds only the nameplate texts and accepts the level spot only for them", function()
    local ns = LoadDatabase()
    assertEquals(ns.Database.DefaultProfile(), { plates = ns.Database.DefaultPlates() })
    assertEquals(ns.Database.PLATE_TEXTS, { "health", "threat", "target" })
    assertTrue(ns.Database.PLATE_POSITIONS.ABOVE_LEVEL)
    assertTrue(ns.Database.PLATE_POSITIONS.OUTSIDE_RIGHT)
    assertTrue(ns.Database.PLATE_POSITIONS.CENTER)
    assertEquals(ns.Core.Database.POSITIONS.ABOVE_LEVEL, nil)
  end)

  it("fills, clamps and cleans a stored section", function()
    local ns = LoadDatabase()
    local fixes = {}
    local section = ns.Database.NormalizeProfile({
      plates = { health = { size = 99, position = "NOWHERE", extra = 1 }, ghost = {} },
    }, fixes)
    assertEquals(section.plates.health.size, 24)
    assertEquals(section.plates.health.position, "CENTER")
    assertEquals(section.plates.health.extra, nil)
    assertEquals(section.plates.ghost, nil)
    assertTrue(section.plates.target.show)
    table.sort(fixes)
    assertEquals(fixes, { "plates.ghost", "plates.health.extra", "plates.health.position", "plates.health.size" })
  end)

  it("refuses anything but the nameplate texts when importing", function()
    local ns = LoadDatabase()
    assertTrue(ns.Database.ValidateProfile({ plates = { threat = { position = "ABOVE_LEVEL" } } }))
    assertTrue(ns.Database.ValidateProfile({}))
    local valid, field = ns.Database.ValidateProfile({ frames = {} })
    assertFalse(valid)
    assertEquals(field, "frames")
    valid, field = ns.Database.ValidateProfile({ plates = { threat = "x" } })
    assertFalse(valid)
    assertEquals(field, "plates.threat")
    valid, field = ns.Database.ValidateProfile({ plates = { health = { position = "NOWHERE" } } })
    assertFalse(valid)
    assertEquals(field, "plates.health.position")
    valid, field = ns.Database.ValidateProfile(3)
    assertFalse(valid)
    assertEquals(field, "profile")
  end)

  it("gives every stored profile its tank section and leaves the healing one alone", function()
    local _, environment = StartTank({
      arsilus = {
        sectionVersions = { tank = 1 },
        classProfiles = { DRUID = { healing = { kept = true }, tank = { plates = { health = { show = false } } } } },
        characters = { ["Arsilus-Bah"] = { class = "DRUID", own = {}, specs = {} } },
      },
    })
    local stored = environment.ArsilusDB
    assertFalse(stored.classProfiles.DRUID.tank.plates.health.show)
    assertTrue(stored.classProfiles.DRUID.tank.plates.threat.show)
    assertEquals(stored.classProfiles.DRUID.healing, { kept = true })
    assertTrue(stored.characters["Arsilus-Bah"].own.tank.plates.target.show)
    assertEquals(stored.global.tank, nil)
  end)

  it("turns the three nameplate checkboxes of Healsilus 7 into its section", function()
    local _, environment = StartTank({
      healsilus = {
        version = 7,
        classProfiles = { DRUID = { frames = { showTanks = false, healthOnPlates = false, plateLooseWarning = true } } },
        characters = {
          ["Arsilus-Bah"] = { class = "DRUID", specs = { [2] = { frames = { threatOnPlates = false } } } },
        },
      },
    })
    local stored = environment.ArsilusDB
    local plates = stored.classProfiles.DRUID.tank.plates
    assertFalse(plates.health.show)
    assertTrue(plates.threat.show)
    assertTrue(plates.target.show)
    assertEquals(plates.health.position, "CENTER")
    assertFalse(stored.characters["Arsilus-Bah"].specs[2].tank.plates.threat.show)
    assertEquals(stored.classProfiles.DRUID.tank.frames, nil)
    assertTrue(stored.legacyImported.tank)
  end)

  it("brings the nameplate section of Healsilus 8 as it was, old points included", function()
    local _, environment = StartTank({
      healsilus = {
        version = 8,
        classProfiles = { DRUID = { plates = { threat = { point = "LEFT", size = 14 }, target = { point = "LEFT" } } } },
      },
    })
    local plates = environment.ArsilusDB.classProfiles.DRUID.tank.plates
    assertEquals(plates.threat.position, "LEFT")
    assertEquals(plates.threat.size, 14)
    assertEquals(plates.threat.point, nil)
    assertEquals(plates.target.position, "BELOW")
  end)

  it("leaves Healsilus data of a newer version as it is", function()
    local ns = LoadDatabase()
    local newer = { version = 9, classProfiles = { DRUID = { frames = { healthOnPlates = false } } } }
    ns.Database.UpgradeLegacy(newer)
    assertEquals(newer.classProfiles.DRUID.plates, nil)
  end)

  it("adds no plates to an old Healsilus profile without plate checkboxes", function()
    local ns = LoadDatabase()
    local old = { version = 7, classProfiles = { DRUID = { frames = { showTanks = false } } } }
    ns.Database.UpgradeLegacy(old)
    assertEquals(old.classProfiles.DRUID.plates, nil)
  end)
end)
```

- [ ] **Step 3: Pruebas del interruptor, de la pestaña, del diagnóstico y del arranque**

En `tests/tank/test_nameplate_threat.lua`, dentro de su `describe`:

```lua
  it("hides every text while tank is off and brings them back when it is on again", function()
    local ns, environment, world = LoadThreat()
    local enabled = true
    ns.Modules = {
      IsEnabled = function(key)
        assertEquals(key, "tank")
        return enabled
      end,
    }
    world.health = 50
    local indicator = AddPlate(environment, world, "nameplate1")
    assertTrue(indicator.healthText.shown)
    enabled = false
    ns.NamePlateThreat:Refresh()
    assertFalse(indicator.healthText.shown)
    assertFalse(indicator.percentText.shown)
    assertFalse(indicator.targetText.shown)
    environment.__fireEvent("UNIT_HEALTH", "nameplate1")
    assertFalse(indicator.healthText.shown)
    enabled = true
    ns.NamePlateThreat:Refresh()
    assertTrue(indicator.healthText.shown)
  end)

  it("does not walk the plates in combat while tank is off", function()
    local ns = LoadThreat()
    local walks = 0
    ns.Modules = {
      IsEnabled = function()
        return false
      end,
    }
    ns.NamePlateThreat.Resync = function()
      walks = walks + 1
      return 0
    end
    ns.NamePlateThreat:Tick(1)
    assertEquals(walks, 0)
    assertEquals(ns.NamePlateThreat.elapsed, 0)
  end)
```

(`ns.Modules` es la tabla compartida del núcleo: se sustituye solo en el `ns` del módulo, como hacen las pruebas
con `ns.Profiles`.)

En `tests/tank/test_tab_plates.lua`, dentro de su `describe`:

```lua
  it("offers the shared positions plus the spot above the level", function()
    local ns = LoadTabPlates()
    local options = ns.TabPlates.POSITION_OPTIONS
    assertEquals(#options, #ns.Widgets.POSITION_OPTIONS + 1)
    for position, option in ipairs(ns.Widgets.POSITION_OPTIONS) do
      assertTrue(options[position] == option)
    end
    assertEquals(options[#options], { value = "ABOVE_LEVEL", label = "Just above the level" })
  end)

  it("puts its tab in the tank group with its own icon", function()
    local ns = LoadTabPlates()
    local tab = ns.Config.tabs.plates
    assertEquals(tab.group, "tank")
    assertEquals(tab.icon, "Interface\\AddOns\\Arsilus_Tank\\Media\\Icons\\plates")
  end)
```

(`Config.tabs[clave]` guarda `group` e `icon` tal como los deja `Config:RegisterTab` de la tarea 10.)

`tests/tank/test_tank_diagnostics.lua` (apartado en la tarea 9): `FILES` pasa a
`{ "Arsilus_Tank/Core/Database.lua", "Arsilus_Tank/Core/TankDiagnostics.lua" }`; su `LoadTools` deja de
arrancar `HealsilusDB` y pone el apartado de serie:

```lua
local function LoadTools()
  local environment = Stubs.NewEnvironment()
  local ns = Loader.LoadAddons(environment, FILES).tank
  ns.Profiles = { active = ns.Database.DefaultProfile() }
  return ns, environment
end
```

`ns.Diagnostics.PlatesLine`, `PlateJoinLine` y `PlateLevelLine` → `ns.TankDiagnostics.*` (los textos esperados no
cambian). Añadir:

```lua
  it("gives its lines to /ars diag, the level line only when it was searched", function()
    local ns = LoadTools()
    local searched = 0
    ns.NamePlateThreat = {
      EnemyCount = function()
        return 0
      end,
      ReadSummary = function()
        return { readable = 0, secret = 0, none = 0, unread = 0 }
      end,
      LevelSummary = function()
        return 0, searched
      end,
      JoinedSummary = function()
        return { readable = 0, secret = 0, none = 0, unread = 0 }, 0, 0
      end,
    }
    assertEquals(#ns.TankDiagnostics.Lines(), 2)
    searched = 3
    local lines = ns.TankDiagnostics.Lines()
    assertEquals(#lines, 3)
    assertEquals(lines[1], ns.TankDiagnostics.PlatesLine())
    assertTrue(ns.Diagnostics.providers[1] == ns.TankDiagnostics.Lines)
  end)
```

`tests/tank/test_tank_bootstrap.lua`:

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local FILES = { "Arsilus_Tank/Core/Database.lua", "Arsilus_Tank/Core/Bootstrap.lua" }

describe("Tank bootstrap", function()
  it("registers the tank section, its switch and its settings group", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, FILES)
    local core = addons.core
    assertTrue(core.Database.sections.tank ~= nil)
    assertEquals(core.Modules.KeyList(), { "tank" })
    assertEquals(core.Modules.Label("tank"), "Tank")
    assertEquals(core.Config.groups.tank.order, 20)
  end)

  it("switches tank at once, also in combat, by refreshing the nameplates", function()
    local environment = Stubs.NewEnvironment()
    local addons = Loader.LoadAddons(environment, FILES)
    local refreshed = 0
    addons.tank.NamePlateThreat = {
      Refresh = function()
        refreshed = refreshed + 1
      end,
    }
    SavedData.Start(environment, addons)
    addons.core.Profiles:Initialize()
    environment.__state.inCombat = true
    addons.core.Modules.SetEnabled("tank", false)
    assertEquals(refreshed, 1)
    local printed = environment.__state.printed
    assertEquals(printed[#printed], "|cff33ff99Arsilus:|r Module Tank: off for this character. Turn it on in the"
      .. " Modules tab, the minimap menu or with /ars on.")
    addons.core.Modules.SetEnabled("tank", true)
    assertEquals(refreshed, 2)
  end)
end)
```

(Sin `deferredInCombat`, en combate no se añade `L.MODULE_AFTER_COMBAT`: la última línea es la del interruptor.)

`tests/run.lua`: tras las pruebas de `tests/tank` que ya hay, `"tests/tank/test_tank_database.lua",
"tests/tank/test_tank_diagnostics.lua", "tests/tank/test_tank_bootstrap.lua",`.

- [ ] **Step 4: Verlas fallar**

Run: `luajit tests/run.lua tests/tank`
Expected: FAIL: `cannot open Arsilus_Tank/Core/Init.lua`.

- [ ] **Step 5: `Arsilus_Tank/Core/Init.lua` y `Arsilus_Tank/Core/Database.lua`**

`Arsilus_Tank/Core/Init.lua`:

```lua
-- Arsilus_Tank: tu % de amenaza, el % de vida y a quién pega cada enemigo, en las placas de nombre. Recibe del
-- núcleo sus servicios con los nombres de siempre (Arsilus.Share) y ve en ns.Profiles.active solo su apartado
-- ("tank").
local addonName, ns = ...

Arsilus.Share(ns, addonName, "tank")
```

`Arsilus_Tank/Core/Database.lua`:

```lua
-- Apartado "tank" de los perfiles de ArsilusDB: los textos de las placas de nombre (plates). Valores de serie,
-- normalización, validación estricta y el traspaso desde Healsilus. Sin APIs de WoW.
local _, ns = ...
local CoreDatabase = ns.Core.Database
local Handover = ns.Core.Handover

local Database = { fixes = CoreDatabase.fixes }
ns.Database = Database

-- Textos en las placas (Frames/NamePlateThreat.lua), los tres a la vista de serie: health, el % de vida en
-- todas; threat, tu % de amenaza en la de cada enemigo; target, a quién pega el mob ("» Nombre"). position es
-- uno de los nueve puntos de la barra de vida, un lado por fuera (ABOVE, BELOW, OUTSIDE_LEFT, OUTSIDE_RIGHT) o
-- justo encima del recuadro del nivel (ABOVE_LEVEL); x e y, el desplazamiento desde ahí; size, el tamaño de la
-- letra; background, un fondo oscuro detrás para leerlo mejor.
Database.PLATE_TEXTS = { "health", "threat", "target" }

Database.PLATE_POSITIONS = { ABOVE_LEVEL = true }
for value in pairs(CoreDatabase.POSITIONS) do
  Database.PLATE_POSITIONS[value] = true
end

Database.ENUMS = { position = Database.PLATE_POSITIONS }
Database.RANGES = { size = { 6, 24 }, x = { -60, 60 }, y = { -60, 60 } }

-- Reglas de FillDefaults del núcleo para este apartado: valores permitidos por nombre de campo y rangos.
Database.RULES = {
  enumFor = function(key)
    return Database.ENUMS[key]
  end,
  ranges = Database.RANGES,
}

function Database.DefaultPlates()
  return {
    health = { show = true, position = "CENTER", x = 0, y = 0, size = 10, background = false },
    threat = { show = true, position = "RIGHT", x = 0, y = 0, size = 10, background = false },
    target = { show = true, position = "BELOW", x = 0, y = 0, size = 10, background = false },
  }
end

function Database.DefaultProfile()
  return { plates = Database.DefaultPlates() }
end

-- Placas guardadas por la versión 8 en desarrollo de Healsilus: cada texto tenía point (solo los nueve puntos
-- de dentro de la barra) en vez de position. Se pasa a position, salvo en target: el nombre de a quién pega el
-- mob iba dentro, a la izquierda, y el usuario lo quiere fuera, así que toma la posición de serie.
function Database.UpgradePlateTexts(plates)
  if type(plates) ~= "table" then
    return
  end
  for textKey, text in pairs(plates) do
    if type(text) == "table" and text.point ~= nil then
      if text.position == nil and textKey ~= "target" then
        text.position = text.point
      end
      text.point = nil
    end
  end
end

-- Quita de plates lo que ya no existe: textos y campos desconocidos dentro de cada texto.
function Database.RemoveUnknownPlateFields(plates, fixes)
  local defaults = Database.DefaultPlates()
  for textKey, text in pairs(plates) do
    local textDefaults = defaults[textKey]
    if textDefaults == nil then
      plates[textKey] = nil
      fixes[#fixes + 1] = "plates." .. tostring(textKey)
    else
      for field in pairs(text) do
        if textDefaults[field] == nil then
          text[field] = nil
          fixes[#fixes + 1] = "plates." .. tostring(textKey) .. "." .. tostring(field)
        end
      end
    end
  end
end

function Database.NormalizeProfile(profile, fixes)
  fixes = fixes or Database.fixes
  Database.UpgradePlateTexts(profile.plates)
  CoreDatabase.FillDefaults(profile, Database.DefaultProfile(), "", fixes, Database.RULES)
  Database.RemoveUnknownPlateFields(profile.plates, fixes)
  return profile
end

-- Validación estricta para apartados importados: cualquier campo desconocido o mal tipado rechaza todo.
-- Devuelve true, o false y la ruta del primer campo que falla.
function Database.ValidateProfile(profile)
  if type(profile) ~= "table" then
    return false, "profile"
  end
  for key in pairs(profile) do
    if key ~= "plates" then
      return false, tostring(key)
    end
  end
  if profile.plates == nil then
    return true
  end
  if type(profile.plates) ~= "table" then
    return false, "plates"
  end
  local defaults = Database.DefaultPlates()
  for textKey, text in pairs(profile.plates) do
    local textPath = "plates." .. tostring(textKey)
    local textDefaults = defaults[textKey]
    if textDefaults == nil or type(text) ~= "table" then
      return false, textPath
    end
    for field, value in pairs(text) do
      local defaultValue = textDefaults[field]
      local allowed = Database.ENUMS[field]
      if defaultValue == nil or type(value) ~= type(defaultValue) or (allowed and not allowed[value]) then
        return false, textPath .. "." .. tostring(field)
      end
    end
  end
  return true
end

-- Copia de HealsilusDB (Handover.ImportSection) o perfil de un texto HS2: (Handover.SplitProfile) puesto al día en
-- lo que toca al tanque. En las compilaciones de desarrollo de la 0.0.5 (versión 7) las tres casillas de las placas
-- estaban en frames (Handover.PLATE_FLAGS); pasan a plates con lo que el usuario tenía marcado. Un perfil sin
-- ninguna de esas casillas no gana plates: así un texto de la 0.0.2 a la 0.0.4, que no trae nada del tanque, no
-- trae apartado del tanque y no pisa el tuyo al importarlo. Lo demás lo pone NormalizeProfile. Una versión más
-- nueva no se toca (la curación la anota).
function Database.UpgradeLegacy(copy)
  if type(copy.version) ~= "number" or copy.version >= Handover.LEGACY_VERSION then
    return
  end
  Handover.EachLegacyProfile(copy, function(profile)
    if type(profile.frames) ~= "table" then
      return
    end
    local plates = type(profile.plates) == "table" and profile.plates or {}
    local found = false
    for textKey, flag in pairs(Handover.PLATE_FLAGS) do
      local shown = profile.frames[flag]
      if type(shown) == "boolean" then
        if type(plates[textKey]) ~= "table" then
          plates[textKey] = {}
        end
        plates[textKey].show = shown
        found = true
      end
    end
    if found then
      profile.plates = plates
    end
  end)
end

-- El apartado "tank" en el núcleo: sin parte de la cuenta y sin perfil de clase propio.
function Database.Register()
  CoreDatabase.RegisterSection("tank", {
    version = 1,
    profile = {
      defaults = Database.DefaultProfile,
      normalize = Database.NormalizeProfile,
      validate = Database.ValidateProfile,
    },
    migrations = {},
    legacy = { upgrade = Database.UpgradeLegacy },
  })
end
```

`UpgradePlateTexts`, `RemoveUnknownPlateFields`, `DefaultPlates` y `PLATE_TEXTS` son los que la tarea 11 borró de
la curación, sin cambios; `PLATE_POSITIONS` se construye con `POSITIONS` del núcleo y `ENUMS` sustituye a
`PATH_ENUMS`/`EnumFor` (en este apartado `position` solo existe dentro de cada texto).

- [ ] **Step 6: `Arsilus_Tank/Frames/NamePlateThreat.lua`: el interruptor**

Leerlo entero (1085 líneas, en seis partes). Grep previo:
`grep -rn "healsilusThreat\|LayoutAndUpdateAll\|NamePlateThreat:Refresh" --include=*.lua .`

1. `Settings` (sustituye la función local):

```lua
-- Ajustes de las placas del perfil activo; nil sin perfil aún, con el apartado del tanque sin preparar en esta
-- sesión (el error está en /ars diag) o con el tanque apagado en este personaje: así todo lo que se pinta se
-- esconde (Update, UpdateHealth, SyncBackgrounds) y nada se recoloca (Layout).
local function Settings()
  local profile = ns.Profiles.active
  if not profile or not ns.Core.Database.IsReady("tank") or not ns.Modules.IsEnabled("tank") then
    return nil
  end
  return profile.plates
end
```

2. En `Tick`, la primera condición: `if not InCombat() or not Settings() then` (apagado no se repasan placas cada
   0,3 s; el resto de la función no cambia).
3. Antes de `local function UpdateAll()`, sustituir la función local `LayoutAndUpdateAll` por:

```lua
-- Otro perfil, otros ajustes de las placas o el tanque encendido o apagado (Modules.Register en
-- Core/Bootstrap.lua): se recolocan los textos y se rehacen.
function NamePlateThreat:Refresh()
  self:LayoutAll()
  self:UpdateAll()
end
```

   y en los receptores de `PROFILE_CHANGED` y `SETTINGS_CHANGED`, `LayoutAndUpdateAll()` →
   `NamePlateThreat:Refresh()` (el de `PROFILE_CHANGED` pasa a `function() NamePlateThreat:Refresh() end`).
4. `plate.healsilusThreat` → `plate.arsilusThreat` (dos sitios), "Textos de Healsilus" → "Textos de Arsilus" y
   `/hs diag` → `/ars diag` en los comentarios.

- [ ] **Step 7: Pestaña, diagnóstico, arranque y textos**

`Arsilus_Tank/UI/TabPlates.lua`: la lista de posiciones toma las comunes del núcleo:

```lua
-- Posiciones de cada texto: las comunes (dentro y a los lados de la barra, Widgets.POSITION_OPTIONS) y, además,
-- justo encima del recuadro del nivel.
TabPlates.POSITION_OPTIONS = {}
for _, option in ipairs(Widgets.POSITION_OPTIONS) do
  TabPlates.POSITION_OPTIONS[#TabPlates.POSITION_OPTIONS + 1] = option
end
TabPlates.POSITION_OPTIONS[#TabPlates.POSITION_OPTIONS + 1] = { value = "ABOVE_LEVEL", label = L.PLATES_POSITION_ABOVE_LEVEL }
```

y la última línea, `ns.RegisterTab("plates", L.TAB_PLATES, TabPlates.Build, TabPlates.Refresh)`. En su comentario
de cabecera, "los textos que Healsilus pone" → "los textos que Arsilus pone".

`Arsilus_Tank/Core/TankDiagnostics.lua` (`PlatesLine`, `PlateJoinLine` y `PlateLevelLine` copiadas, con sus
comentarios, de
`git show "$(git log -1 --format=%H --grep '^Núcleo: interruptor de módulos')^:Arsilus/Core/Diagnostics.lua"` —el padre del commit de la tarea 9—, como funciones de `TankDiagnostics`, sin
cambiar sus cuerpos):

```lua
-- Líneas del tanque en /ars diag: si los textos de las placas están activados, cómo llegó tu % de amenaza en el
-- último combate, las placas de mobs que se sumaron a la pelea y el recuadro del nivel.
local _, ns = ...
local L = ns.L

local TankDiagnostics = {}
ns.TankDiagnostics = TankDiagnostics

function TankDiagnostics.PlatesLine()
  local plates = ns.Profiles.active.plates
  local enabled = plates.health.show or plates.threat.show or plates.target.show
  local summary = ns.NamePlateThreat:ReadSummary()
  local total = summary.readable + summary.secret + summary.none + summary.unread
  return string.format(L.DIAG_PLATES, enabled and L.DIAG_YES or L.DIAG_NO, ns.NamePlateThreat:EnemyCount(),
    total, summary.readable, summary.secret, summary.none, summary.unread)
end

function TankDiagnostics.PlateJoinLine()
  local summary, recovered, unplaced = ns.NamePlateThreat:JoinedSummary()
  local total = summary.readable + summary.secret + summary.none + summary.unread
  return string.format(L.DIAG_PLATES_JOINED, total, summary.readable, summary.secret, summary.none, summary.unread,
    recovered, unplaced)
end

function TankDiagnostics.PlateLevelLine()
  local found, searched = ns.NamePlateThreat:LevelSummary()
  if searched == 0 then
    return nil
  end
  return string.format(L.DIAG_PLATE_LEVEL, found, searched)
end

function TankDiagnostics.Lines()
  local lines = { TankDiagnostics.PlatesLine(), TankDiagnostics.PlateJoinLine() }
  local levelLine = TankDiagnostics.PlateLevelLine()
  if levelLine then
    lines[#lines + 1] = levelLine
  end
  return lines
end

ns.Diagnostics.AddLines(TankDiagnostics.Lines)
```

(Los comentarios de cada función, los de Healsilus, van encima de ella al copiarla.)

`Arsilus_Tank/Core/Bootstrap.lua`:

```lua
-- Arranque del tanque: su apartado de los perfiles y su interruptor. Al momento también en combate: las placas
-- no son marcos protegidos y sus textos se pueden esconder o enseñar siempre.
local _, ns = ...
local L = ns.L

ns.Database.Register()

ns.Modules.Register("tank", {
  label = L.MODULE_NAME, order = 20,
  setEnabled = function()
    ns.NamePlateThreat:Refresh()
  end,
})
```

Textos: al final de `Arsilus_Tank/Locales/enUS.lua`:

```lua
-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Tank"
```

y de `esES.lua`:

```lua
-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana).
L.MODULE_NAME = "Tanque"
```

`grep -n "Healsilus\|/hs" Arsilus_Tank/Locales/*.lua`: cada uno pasa a "Arsilus" / "/ars".

- [ ] **Step 8: Ejecutar**

Run: `luajit tests/run.lua tests/tank` y `luajit tests/run.lua tests/core/test_loader`
Expected: PASS las dos. Además `grep -rn "Arsilus_Healing\|ns\.Headers\|ns\.Styles" Arsilus_Tank tests/tank` no
devuelve nada.

- [ ] **Step 9: Commit**

```bash
git add Arsilus_Tank tests/tank tests/run.lua
git commit -m "Tanque: módulo Arsilus_Tank con su apartado de placas, su interruptor y su traspaso

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 13: Módulo de bolsas (`Arsilus_Bags`)

**Files:**
- Modify: `Arsilus_Bags/Core/Init.lua`, `Arsilus_Bags/Core/Database.lua`, `Arsilus_Bags/Core/Bootstrap.lua`, `Arsilus_Bags/Frames/BlizzardBags.lua`, `Arsilus_Bags/Frames/TooltipCounts.lua`, `Arsilus_Bags/UI/TabBags.lua`, `Arsilus_Bags/Core/CharacterStore.lua` y `Arsilus_Bags/Frames/ItemButton.lua` (solo comentarios), `Arsilus_Bags/Locales/enUS.lua`, `Arsilus_Bags/Locales/esES.lua`
- Modify: `tests/lib/bags_world.lua`, `tests/bags/*.lua`

Las bolsas no usan `Arsilus.Share`: no tienen apartado en los perfiles (sus opciones son de la cuenta, en
`ArsilusBagsDB`) y ya llegaban al núcleo por `ns.Core`, con sus propios `Print`, `RecordError` y `Protect`.
Cambian el global del núcleo, el nombre de sus datos guardados, el arranque (cuando el núcleo ya conoce al
personaje) y el interruptor.

- [ ] **Step 1: El mundo de pruebas de las bolsas carga el núcleo de verdad**

Leer `tests/lib/bags_world.lua` entero (435 líneas, en tres partes). Desde la tarea 4 `Loader.Load` ya no crea la
tabla del addon, así que `BagsWorld.New` falla: el núcleo se carga ahora con `Loader.LoadAddons` junto al módulo.

1. Borrar `BagsWorld.CORE_FILES` (el núcleo entero, menos su arranque, lo pone `LoadAddons` delante del módulo),
   la línea `environment.HealsilusDB = { … }` y la línea `world.core = Loader.Load(environment, BagsWorld.CORE_FILES)`
   de `BagsWorld.New`. En la cabecera, `local SavedData = require("saved_data")` tras `local Loader = …`, y en el
   comentario de cabecera "la parte del núcleo de Healsilus que usa el módulo" → "el núcleo de Arsilus".
2. `BagsWorld.ModuleFiles` lee `"Arsilus_Bags/Arsilus_Bags.toc"` (si el script de la tarea 3 no lo cambió ya).
3. `World:LoadModule` y `World:Login` se sustituyen por:

```lua
-- files: los del TOC del módulo si no se dicen otros. El núcleo entero (menos su arranque) se carga delante,
-- como en el juego.
function World:LoadModule(files)
  local addons = Loader.LoadAddons(self.environment, files or BagsWorld.ModuleFiles())
  self.core, self.ns = addons.core, addons.bags
  return self.ns
end

-- Entrada como en el juego: ADDON_LOADED con los datos de las bolsas (saved), el núcleo arranca ArsilusDB
-- (arsilus: su contenido, opcional), elige el perfil del personaje y avisa de que está listo (READY), que es
-- cuando las bolsas se ponen en marcha.
function World:Login(saved, arsilus)
  self.environment.ArsilusBagsDB = saved or false
  self:Fire("ADDON_LOADED", "Arsilus_Bags")
  SavedData.Start(self.environment, { core = self.core }, { arsilus = arsilus })
  self.core.Profiles:Initialize()
  self.core.Events:FireProtected("PROFILES_READY")
  self.core.Events:FireProtected("READY")
end
```

`world.core` solo lo usan las pruebas después de `LoadModule` (`grep -n "world.core" tests/bags/*.lua`: ninguna
antes). Si cargar el núcleo entero con los marcos falsos de `FakeFrames` pide algo que el mundo no tiene, añadirlo
en `BagsWorld.New` junto a `environment.UIParent` (lo que pida el error, igual que en la tarea 4).

- [ ] **Step 2: Pasar las pruebas de las bolsas a los nombres nuevos**

En `tests/bags/*.lua` (leyendo entero cada fichero que salga en
`grep -ln "HealsilusBagsDB\|Healsilus_Bags\|HEALSILUS\|/hs \|Healsilus.toc\|Healsilus's" tests/bags/*.lua`):

| Antes | Después |
| --- | --- |
| `HealsilusBagsDB` | `ArsilusBagsDB` |
| `"Healsilus_Bags/…"` (rutas que el script de la tarea 3 no cambió) y `ns.name == "Healsilus_Bags"` | `"Arsilus_Bags/…"`, `"Arsilus_Bags"` |
| `SlashCmdList.HEALSILUS(...)` | `SlashCmdList.ARSILUS(...)` |
| `"/hs bags"` en nombres de casos y textos | `"/ars bags"` |
| `"Interface\\AddOns\\Healsilus_Bags\\Media\\Bags"` | `"Interface\\AddOns\\Arsilus_Bags\\Media\\Bags"` |
| "Healsilus's core", "Healsilus's options" en nombres de casos | "Arsilus's core", "Arsilus's options" |

Los nombres de los marcos (`HealsilusBagsFrame`, `HealsilusBankFrame`, `HealsilusBagsItem1`,
`HealsilusBankPurchaseButton`) y el campo `healsilusItem` no cambian (el spec lo pide así: no se ven).

`tests/bags/test_init.lua`: el caso de la versión y el de la dependencia pasan a:

```lua
  it("takes its version from the core, the same as its TOC", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Arsilus_Bags/Core/Init.lua" })
    assertEquals(ns.version, world.core.version)
    assertEquals(TocVersion("Arsilus_Bags/Arsilus_Bags.toc"), TocVersion("Arsilus/Arsilus.toc"))
  end)

  it("depends on Arsilus and saves ArsilusBagsDB", function()
    local toc = ReadFile("Arsilus_Bags/Arsilus_Bags.toc")
    assertTrue(string.find(toc, "## Dependencies: Arsilus", 1, true) ~= nil)
    assertTrue(string.find(toc, "## SavedVariables: ArsilusBagsDB", 1, true) ~= nil)
    assertTrue(string.find(toc, "## Interface: 16001", 1, true) ~= nil)
  end)
```

y el primero comprueba además `assertTrue(ns.Core == world.environment.Arsilus)`.

`tests/bags/test_tab_bags.lua`, en el caso de la pestaña:

```lua
  it("is registered in the bags group of Arsilus's options with its own icon", function()
    local ns, world = Load()
    local Config = world.core.Config
    assertEquals(Config.tabOrder[#Config.tabOrder], "bags")
    assertEquals(Config.tabs.bags.label, "Bags")
    assertEquals(Config.tabs.bags.group, "bags")
    assertEquals(Config.tabs.bags.icon, "Interface\\AddOns\\Arsilus_Bags\\Media\\Bags")
    assertEquals(ns.TabBags.ICON, Config.tabs.bags.icon)
    assertEquals(Config.groups.bags.order, 30)
  end)
```

- [ ] **Step 3: Pruebas del interruptor y del arranque**

En `tests/bags/test_bootstrap.lua`, `Load` acepta el contenido de `ArsilusDB`:

```lua
local function Load(saved, prepare, arsilus)
  local world = BagsWorld.New()
  if prepare then
    prepare(world)
  end
  local ns = world:LoadModule()
  world:Login(saved, arsilus)
  return ns, world
end

-- ArsilusDB con las bolsas apagadas en el personaje de las pruebas.
local BAGS_OFF = { characters = { ["Arsilus-Bah"] = { class = "DRUID", disabledModules = { bags = true } } } }
```

y se añade:

```lua
describe("Bags switch", function()
  it("registers its switch in the core", function()
    local _, world = Load()
    assertEquals(world.core.Modules.KeyList(), { "bags" })
    assertEquals(world.core.Modules.Label("bags"), "Bags")
  end)

  it("starts only once the core knows the character", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule()
    world.environment.ArsilusBagsDB = false
    world:Fire("ADDON_LOADED", "Arsilus_Bags")
    world:Fire("PLAYER_LOGIN")
    assertFalse(ns.Bags.started)
    world:Login(nil)
    assertTrue(ns.Bags.started)
  end)

  it("leaves Blizzard's bags alone and counts nothing in tooltips when off for this character", function()
    local ns, world = Load({ characters = { ["Arsilus-Bah"] = { class = "DRUID", bags = { { link = LINEN, count = 3 } } } } },
      nil, BAGS_OFF)
    local environment = world.environment
    assertFalse(ns.BlizzardBags.installed)
    environment.ToggleAllBags()
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    environment.SlashCmdList.ARSILUS("bags")
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(string.find(Printed(world), "Bags are off for this character", 1, true) ~= nil, Printed(world))
    world.tooltipLines = {}
    world.tooltipCallback(environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {})
  end)

  it("switching off closes its windows and gives the bags back to Blizzard, and on takes them again", function()
    local ns, world = Load()
    local environment = world.environment
    ns.Bags.windows.bags:Open()
    world.core.Modules.SetEnabled("bags", false)
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertFalse(ns.BlizzardBags.installed)
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    world.core.Modules.SetEnabled("bags", true)
    assertTrue(ns.BlizzardBags.installed)
    environment.ToggleAllBags()
    assertTrue(environment.HealsilusBagsFrame:IsShown())
  end)

  it("waits for the end of combat to switch", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    world.state.inCombat = true
    world.core.Modules.SetEnabled("bags", false)
    assertTrue(ns.BlizzardBags.installed)
    assertTrue(world.environment.HealsilusBagsFrame:IsShown())
    assertTrue(string.find(Printed(world), "It will apply when combat ends.", 1, true) ~= nil, Printed(world))
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertFalse(ns.BlizzardBags.installed)
    assertFalse(world.environment.HealsilusBagsFrame:IsShown())
  end)

  it("keeps saving what the character carries while off", function()
    local ns, world = Load(nil, nil, BAGS_OFF)
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertEquals(ns.db.characters["Arsilus-Bah"].bags, { { link = LINEN, count = 3 } })
  end)
end)
```

(`world.tooltipLines` y `world.tooltipCallback` los pone el mundo al enganchar `TooltipDataProcessor`, como en el
caso "saves the bags and repaints…".)

- [ ] **Step 4: Verlas fallar**

Run: `luajit tests/run.lua tests/bags`
Expected: FAIL: `ns.Core` es nil (`Healsilus` ya no existe) y no hay `Modules.Register("bags")`.

- [ ] **Step 5: Init, datos guardados, pestaña y textos**

`Arsilus_Bags/Core/Init.lua`, las líneas 1–12 pasan a:

```lua
-- Arsilus Bags: tabla del módulo y acceso al núcleo de Arsilus (el global Arsilus).
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

-- Núcleo de Arsilus: IsSecret, CharacterKey, RecordError, Print, CombatQueue, Events, Modules, Widgets,
-- Config, Commands, Diagnostics y Media. El TOC declara la dependencia, así que ya está cargado.
ns.Core = Arsilus

ns.name = addonName
-- La del núcleo: todas las TOC dicen la misma (tests/bags/test_init.lua, tools/check.lua).
ns.version = ns.Core.version
ns.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName) .. "\\Media\\"
```

y al final:

```lua
-- ¿Bolsas encendidas en este personaje? (pestaña Módulos, menú del minimapa, /ars on|off bags). Antes de que el
-- núcleo conozca al personaje, encendidas.
function ns.IsEnabled()
  return ns.Core.Modules.IsEnabled("bags")
end
```

El comentario "Los errores del módulo salen en /hs diag" → "/ars diag".

`Arsilus_Bags/Core/Database.lua`: `HealsilusBagsDB` → `ArsilusBagsDB` (comentario de cabecera, comentario de
`Initialize` y sus dos líneas):

```lua
-- ADDON_LOADED: el cliente ya ha cargado ArsilusBagsDB.
function Database:Initialize()
  ArsilusBagsDB = Database.Normalize(ArsilusBagsDB)
  ns.db = ArsilusBagsDB
  return ns.db
end
```

`Arsilus_Bags/UI/TabBags.lua`: cabecera "ventana de opciones de Arsilus" y `ArsilusBagsDB.settings`;
`TabBags.ICON = "Interface\\AddOns\\Arsilus_Bags\\Media\\Bags"`; en `TabBags.Register`, la pestaña va en el grupo
de las bolsas:

```lua
  ns.Core.Config:RegisterTab("bags", L.TAB_LABEL, TabBags.Build, TabBags.Refresh, TabBags.ICON, "bags")
```

`Arsilus_Bags/Core/CharacterStore.lua` (línea 3) e `Arsilus_Bags/Frames/ItemButton.lua` (línea 6): "Healsilus" →
"Arsilus" en el comentario.

Textos, `Arsilus_Bags/Locales/enUS.lua`: `L.COMMAND_HELP = "/ars bags (open or close the bags)"` y al final:

```lua
-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana) y aviso de /ars bags apagadas.
L.MODULE_NAME = "Bags"
L.DISABLED_NOTE = "Bags are off for this character: turn them on in the Modules tab, the minimap menu or with /ars on bags."
```

`esES.lua`: `L.COMMAND_HELP = "/ars bags (abrir o cerrar las bolsas)"` y al final:

```lua
-- Nombre del módulo (pestaña Módulos, menú del minimapa y grupo de la ventana) y aviso de /ars bags apagadas.
L.MODULE_NAME = "Bolsas"
L.DISABLED_NOTE = "Las bolsas están desactivadas en este personaje: actívalas en la pestaña Módulos, en el menú del minimapa o con /ars on bags."
```

- [ ] **Step 6: Interruptor en las piezas que tocan a Blizzard**

`Arsilus_Bags/Frames/BlizzardBags.lua`:

```lua
-- Se sustituyen las de Blizzard con la opción activada y las bolsas encendidas en este personaje.
function BlizzardBags.IsReplacing()
  return ns.db ~= nil and ns.db.settings.replaceBlizzard == true and ns.IsEnabled()
end
```

`Arsilus_Bags/Frames/TooltipCounts.lua`, primera condición de `OnTooltipItem`:

```lua
  if not ns.db or not ns.db.settings.tooltipCounts or not ns.IsEnabled() or not IsCountedTooltip(tooltip) then
```

y en su comentario de cabecera, "Se puede apagar en las opciones" → "Se puede apagar en las opciones o apagando el
módulo".

- [ ] **Step 7: Arranque e interruptor en `Arsilus_Bags/Core/Bootstrap.lua`**

Leerlo entero (323 líneas, en dos partes).

1. Comentario de cabecera: "PLAYER_LOGIN: ventanas…" → "READY del núcleo (ya conoce al personaje y su
   interruptor): ventanas…", y `/hs bags`, `/hs diag` → `/ars bags`, `/ars diag`.
2. `Bags:ToggleBags`:

```lua
-- /ars bags y el botón de la pestaña: con las bolsas apagadas en este personaje, solo un aviso.
function Bags:ToggleBags()
  if not ns.IsEnabled() then
    ns.Print(L.DISABLED_NOTE)
    return
  end
  self.windows.bags:Toggle()
end
```

3. Tras `Bags:SettingChanged`:

```lua
-- Interruptor de las bolsas (Modules.Register, abajo): apagadas, se cierran sus ventanas y vuelven las bolsas y
-- el banco de Blizzard; encendidas, la sustitución vuelve según su opción. Los tooltips y /ars bags miran el
-- interruptor cada vez y el inventario se sigue guardando. En combate espera a salir (cerrar ventanas con botones
-- seguros y mover marcos de Blizzard no se puede con el bloqueo); si se cambia dos veces, vale la última.
function Bags:ApplyEnabled()
  if not self.started then
    return
  end
  ns.Core.CombatQueue:Run("BagsEnabled", function()
    if not ns.IsEnabled() then
      for _, window in pairs(Bags.windows) do
        window:Close()
      end
    end
    ns.BlizzardBags:SetInstalled(ns.BlizzardBags.IsReplacing())
  end)
end
```

4. En `Bags:OnEvent`, borrar la rama `elseif event == "PLAYER_LOGIN" then self:Start()`, y en la lista `events`
   quitar `"PLAYER_LOGIN"`.
5. Al final del fichero:

```lua
-- Las bolsas se ponen en marcha cuando el núcleo ya sabe quién es el personaje (READY, tras elegir su perfil):
-- antes no se puede leer su interruptor y se sustituirían las bolsas de Blizzard aunque estén apagadas.
ns.Core.Events:Register("READY", function()
  ns.Protect("Start", Bags.Start, Bags)
end)

ns.Core.Modules.Register("bags", {
  label = L.MODULE_NAME, order = 30, deferredInCombat = true,
  setEnabled = function()
    Bags:ApplyEnabled()
  end,
})
```

- [ ] **Step 8: Ejecutar**

Run: `luajit tests/run.lua tests/bags` y después `luajit tests/run.lua`
Expected: PASS las dos, salvo `tests/core/test_load_all.lua` y `tests/core/test_package.lua` (tareas 14 y 16).
`grep -rn "HealsilusBagsDB\|Healsilus_Bags\|= Healsilus$" --include=*.lua Arsilus_Bags tests` no devuelve nada.

- [ ] **Step 9: Commit**

```bash
git add Arsilus_Bags tests/lib/bags_world.lua tests/bags
git commit -m "Bolsas: Arsilus_Bags con ArsilusBagsDB, arranque tras conocer al personaje e interruptor

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 13b: Objetos de misión en las bolsas (exclamación y reborde amarillo)

Pedido por el usuario el 2026-12-06 (spec, apartado "Objetos de misión en las bolsas"): las casillas marcan los
objetos de misión como las bolsas de Blizzard. Va después de la tarea 13, cuando las pruebas de bolsas vuelven a
estar en verde.

**Files:**
- Modify: `Arsilus_Bags/Core/Categories.lua` (constante de la clase "Misión"), `Arsilus_Bags/Core/Inventory.lua`
  (`QuestMark`, `ReadSlot`, `FromSaved`), `Arsilus_Bags/Frames/ItemButton.lua` (textura y `PaintQuest`),
  `Arsilus_Bags/Core/Bootstrap.lua` (eventos de misión), `docs/testing/in-game-checklist.md` (apartado 40)
- Modify (pruebas): `tests/lib/fake_frames.lua`, `tests/lib/bags_world.lua`, `tests/bags/test_inventory.lua`,
  `tests/bags/test_item_button.lua`, `tests/bags/test_bootstrap.lua`

- [ ] **Step 1: El mundo de pruebas sabe de misiones**

Leer enteros `tests/lib/fake_frames.lua` y `tests/lib/bags_world.lua`. En `FakeFrames.New`, en el bloque de las
plantillas `ItemButton`, junto a `object.IconBorder`:

```lua
    object.IconQuestTexture = FakeFrames.New(state, "Texture", nil, object)
```

En `bags_world.lua`, `world.quests = {}` junto a `cooldowns = {}` en `BagsWorld.New`, las dos texturas de Blizzard
junto a `environment.C_Container` y su lector dentro de `environment.C_Container`:

```lua
  -- Rutas de FrameXML (ContainerFrame.lua) de las marcas de misión de las bolsas.
  environment.TEXTURE_ITEM_QUEST_BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang"
  environment.TEXTURE_ITEM_QUEST_BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder"
```

```lua
    -- world.quests["bolsa:hueco"] = { isQuestItem, questID, isActive, secret }; sin entrada, no es de misión.
    -- secret: el cliente da questID como valor secreto.
    GetContainerItemQuestInfo = function(bag, slot)
      local quest = world.quests[bag .. ":" .. slot]
      if not quest then
        return { isQuestItem = false, questID = nil, isActive = false }
      end
      return {
        isQuestItem = quest.isQuestItem == true,
        questID = quest.secret and Stubs.MakeSecret() or quest.questID,
        isActive = quest.isActive == true,
      }
    end,
```

- [ ] **Step 2: Pruebas que fallan**

En `tests/bags/test_inventory.lua` (con su `Load` de siempre):

```lua
  it("marks a slot like Blizzard's bags: exclamation, yellow border or nothing", function()
    local ns, world = Load()
    world:Put(0, 1, 2725, 1)
    world:Put(0, 2, 2725, 1)
    world:Put(0, 3, 2725, 1)
    world:Put(0, 4, 2589, 5)
    world.quests["0:1"] = { questID = 1001, isActive = false }
    world.quests["0:2"] = { questID = 1002, isActive = true }
    world.quests["0:3"] = { isQuestItem = true }
    assertEquals(ns.Inventory.ReadSlot(0, 1).questMark, "bang")
    assertEquals(ns.Inventory.ReadSlot(0, 2).questMark, "border")
    assertEquals(ns.Inventory.ReadSlot(0, 3).questMark, "border")
    assertNil(ns.Inventory.ReadSlot(0, 4).questMark)
  end)

  it("marks nothing when the client gives the quest as a secret", function()
    local ns, world = Load()
    world:Put(0, 1, 2725, 1)
    world.quests["0:1"] = { questID = 1001, isActive = false, secret = true }
    assertNil(ns.Inventory.ReadSlot(0, 1).questMark)
  end)

  it("puts the yellow border on saved quest items and never the exclamation", function()
    local ns = Load()
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2725), count = 1 }, { link = BagsWorld.Link(2589), count = 3 },
    })
    assertEquals(items[1].questMark, "border")
    assertNil(items[2].questMark)
  end)
```

(Si `test_inventory.lua` no tiene `BagsWorld` ni `assertNil` a mano, añadirlos a sus `require` y locales como en
`test_item_button.lua`.)

En `tests/bags/test_item_button.lua`:

```lua
  it("shows Blizzard's quest marks on a live button and clears them when the slot changes", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    local quest = button.IconQuestTexture
    world:Put(0, 1, 2725, 1)
    world.quests["0:1"] = { questID = 1001, isActive = false }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(quest.texture, "Interface\\ContainerFrame\\UI-Icon-QuestBang")
    assertTrue(quest:IsShown())

    world.quests["0:1"] = { questID = 1001, isActive = true }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(quest.texture, "Interface\\ContainerFrame\\UI-Icon-QuestBorder")
    assertTrue(quest:IsShown())

    world:Put(0, 1, 2589, 5)
    world.quests["0:1"] = nil
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertFalse(quest:IsShown())

    ns.ItemButton.UpdateLive(button, nil)
    assertFalse(quest:IsShown())
  end)

  it("shows the yellow border on a saved quest item", function()
    local ns, world = Load()
    local button = ns.ItemButton.CreateSaved(world.environment.UIParent, 36, function() end)
    local items = ns.Inventory.FromSaved({ { link = BagsWorld.Link(2725), count = 1 } })
    ns.ItemButton.UpdateSaved(button, items[1])
    assertEquals(button.healsilusQuest.texture, "Interface\\ContainerFrame\\UI-Icon-QuestBorder")
    assertTrue(button.healsilusQuest:IsShown())
    ns.ItemButton.UpdateSaved(button, ns.Inventory.FromSaved({ { link = BagsWorld.Link(2589), count = 1 } })[1])
    assertFalse(button.healsilusQuest:IsShown())
  end)
```

En `tests/bags/test_bootstrap.lua`, con su forma de arrancar el módulo, abrir las bolsas y disparar eventos (leerla
entera antes y usar sus ayudantes; los nombres de abajo son los del flujo que describe la prueba):

```lua
  it("repaints the open bags in place when the quest log changes", function()
    -- Arrancar con un objeto que empieza una misión en 0:1 (world.quests["0:1"] = { questID = 1001, isActive =
    -- false }), abrir las bolsas y localizar su botón (el de la ventana "bags" con healsilusBag 0 e ID 1).
    -- Aceptar la misión: world.quests["0:1"].isActive = true y disparar QUEST_ACCEPTED; correr los temporizadores
    -- (C_Timer.After 0). Su IconQuestTexture pasa al reborde y el botón no se ha movido (mismos puntos).
    -- Abandonarla: world.quests["0:1"].isActive = false y disparar QUEST_REMOVED: vuelve la exclamación.
    -- UNIT_QUEST_LOG_CHANGED con "party1" no programa nada (Bags.updateScheduled sigue false); con "player" sí.
    -- Con las bolsas cerradas, QUEST_ACCEPTED solo marca la ventana (window.dirty == true).
  end)
```

Esta última se escribe con los ayudantes reales de `test_bootstrap.lua` siguiendo exactamente esos pasos y
comprobaciones (cada línea de comentario es una aserción o una acción).

Run: `luajit tests/run.lua tests/bags`
Expected: fallan las seis nuevas (`questMark` nil, `IconQuestTexture` sin textura, `healsilusQuest` nil, los
eventos de misión sin efecto); el resto sigue en verde.

- [ ] **Step 3: La clase "Misión", una sola vez**

En `Arsilus_Bags/Core/Categories.lua`, antes de `Categories.CLASS_CATEGORY`:

```lua
-- Clase de objeto "Misión" (Enum.ItemClass.Questitem).
Categories.QUEST_CLASS = 12
```

y en `CLASS_CATEGORY`, `[12] = "quest"` → `[Categories.QUEST_CLASS] = "quest"`.

- [ ] **Step 4: Leer la marca de cada hueco**

En `Arsilus_Bags/Core/Inventory.lua`, después de `Readable`:

```lua
-- Marca de misión de un hueco, como las bolsas de Blizzard: "bang" si el objeto empieza una misión que aún no
-- tienes, "border" si es de misión, nil si no lo es. Un secreto no se puede comparar: sin marca.
function Inventory.QuestMark(bag, slot)
  local info = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
  if not info then
    return nil
  end
  local IsSecret = ns.Core.IsSecret
  if IsSecret(info.questID) or IsSecret(info.isActive) or IsSecret(info.isQuestItem) then
    return nil
  end
  if info.questID and not info.isActive then
    return "bang"
  end
  if info.questID or info.isQuestItem then
    return "border"
  end
  return nil
end
```

En `ReadSlot`, en la tabla que devuelve, `questMark = Inventory.QuestMark(bag, slot),`. En `FromSaved`, en cada
objeto, `questMark = classID == ns.Categories.QUEST_CLASS and "border" or nil,` (lo guardado solo tiene el enlace:
saber si la misión ya la tienes necesita el hueco, así que nunca hay exclamación). Actualizar el comentario de
cabecera de `ReadSlot`/`FromSaved` si nombra los campos.

- [ ] **Step 5: Pintar la marca**

En `Arsilus_Bags/Frames/ItemButton.lua`, tras las constantes:

```lua
-- Marcas de misión de Blizzard (ContainerFrame): exclamación y reborde amarillo.
ItemButton.QUEST_TEXTURES = { bang = TEXTURE_ITEM_QUEST_BANG, border = TEXTURE_ITEM_QUEST_BORDER }

-- Textura de la marca para los botones propios (los guardados), encima del icono como la de Blizzard.
local function CreateQuestTexture(button)
  local texture = button:CreateTexture(nil, "OVERLAY", nil, 1)
  texture:SetAllPoints(button)
  texture:Hide()
  return texture
end

-- mark: "bang", "border" o nil (sin marca).
function ItemButton.PaintQuest(button, mark)
  local texture = button.healsilusQuest
  local path = mark and ItemButton.QUEST_TEXTURES[mark]
  if path then
    texture:SetTexture(path)
    texture:Show()
  else
    texture:Hide()
  end
end
```

En `CreateLive`, tras ocultar `BattlepayItemTexture`: la textura de misión de la plantilla, la misma que usa
Blizzard (en clientes con la plantilla vieja va con el nombre del botón, como en Bagnon):

```lua
  button.healsilusQuest = button.IconQuestTexture or _G[button:GetName() .. "IconQuestTexture"]
    or CreateQuestTexture(button)
```

En `CreateSaved`, tras `button.Count`: `button.healsilusQuest = CreateQuestTexture(button)`. En `UpdateLive`, al
final: `ItemButton.PaintQuest(button, item and item.questMark)`. En `UpdateSaved`, al final:
`ItemButton.PaintQuest(button, item.questMark)`. En la cabecera del fichero, tras "sin el marco ni el borde de
calidad de Blizzard": "; las marcas de misión sí, las de Blizzard".

- [ ] **Step 6: Repintar al cambiar el diario de misiones**

En `Arsilus_Bags/Core/Bootstrap.lua`:

1. `NewPending` devuelve también `quests = false`.
2. `Bags.EVENT_WORK` gana `QUEST_ACCEPTED = "quests", QUEST_REMOVED = "quests", UNIT_QUEST_LOG_CHANGED = "quests"`,
   y su comentario: "quests (repintar en su sitio las ventanas abiertas: cambió el diario de misiones)".
3. En `Bags:OnEvent`, antes de la rama de `Bags.EVENT_WORK`: las misiones de los demás no cambian tus marcas.

```lua
  elseif event == "UNIT_QUEST_LOG_CHANGED" and ... ~= "player" then
    return
```

4. En `Bags:UpdateLight`, dentro de `if window:IsOpen() then`, al principio:

```lua
      if pending.quests then
        window:RepaintInPlace()
      end
```

(`RepaintInPlace` vuelve a leer cada hueco a la vista y lo repinta sin moverlo: vale en combate. Las ventanas
cerradas ya se marcan con `window.dirty = true` en la rama de abajo.)

Run: `luajit tests/run.lua tests/bags` y luego `luajit tests/run.lua`
Expected: todo en verde.

- [ ] **Step 7: Checklist**

En `docs/testing/in-game-checklist.md`, al final del apartado 40 (bolsas):

```markdown
- [ ] Objetos de misión, como en las bolsas de Blizzard: el que empieza una misión que aún no tienes lleva la exclamación; al aceptar la misión pasa al reborde amarillo sin que se mueva nada (también en combate), y si la abandonas vuelve la exclamación. Los demás objetos de misión llevan el reborde amarillo. En las bolsas guardadas de otro personaje, los objetos de misión llevan el reborde y nunca la exclamación.
```

- [ ] **Step 8: Commit**

```bash
git add Arsilus_Bags tests/lib/fake_frames.lua tests/lib/bags_world.lua tests/bags docs/testing/in-game-checklist.md
git commit -m "Bolsas: exclamación y reborde amarillo de Blizzard en los objetos de misión

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 14: Pruebas de punta a punta: traspaso completo y los cinco addons juntos

**Files:**
- Create: `tests/core/test_handover_flow.lua`
- Modify: `tests/core/test_load_all.lua` (entero: 23 líneas, cambia de forma), `tests/run.lua`

Las tareas 6–13 prueban cada pieza por separado. Aquí se prueban juntas, con datos como los que el usuario tiene
guardados: una cuenta de Healsilus 0.0.5 (versión 8) y otra más antigua (versión 6), un módulo que se activa en
una sesión posterior y los cinco TOC cargados y arrancados como en el juego.

- [ ] **Step 1: `tests/core/test_handover_flow.lua`**

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local SavedData = require("saved_data")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local HEALING = {
  "Arsilus_Healing/Core/Database.lua", "Arsilus_Healing/Core/StyleData.lua", "Arsilus_Healing/Data/Druid.lua",
  "Arsilus_Healing/Core/BarLayouts.lua",
}
local TANK = { "Arsilus_Tank/Core/Database.lua" }
local BOTH = {}
for _, list in ipairs({ HEALING, TANK }) do
  for _, path in ipairs(list) do
    BOTH[#BOTH + 1] = path
  end
end

-- Una sesión de juego: carga los módulos dados, arranca ArsilusDB y elige el perfil del personaje.
local function Session(files, saved)
  local environment = Stubs.NewEnvironment()
  local addons = Loader.LoadAddons(environment, files)
  SavedData.Start(environment, addons, saved)
  addons.core.Profiles:Initialize()
  return addons, environment
end

-- Cuenta de Healsilus 0.0.5 (versión 8): placas en su sección, un personaje con Healsilus apagado y otro con
-- perfil propio.
local function HealsilusV8()
  return {
    version = 8, debug = true, minimap = { angle = 90, hide = true },
    disabledCharacters = { ["Otro-Bah"] = true },
    framePositions = { party = { "TOPLEFT", 5, -5 } },
    moveMode = { grid = false, gridSize = 16, snapToGrid = true, fill = 10 },
    classProfiles = {
      DRUID = {
        frames = { showTanks = false },
        plates = { threat = { show = true, position = "ABOVE_LEVEL", size = 14 } },
      },
    },
    characters = {
      ["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, specs = {} },
      ["Otro-Bah"] = { class = "PRIEST", useClassProfile = false, own = { frames = { showPets = true } }, specs = {} },
    },
  }
end

-- Cuenta de una versión antigua (6): casillas de las placas aún en frames y hotsMax 4.
local function HealsilusV6()
  return {
    version = 6,
    classProfiles = {
      DRUID = { frames = { showTanks = false, healthOnPlates = false, threatOnPlates = true }, auras = { hotsMax = 4 } },
    },
    characters = { ["Arsilus-Bah"] = { class = "DRUID", useClassProfile = true, specs = {} } },
  }
end

describe("Handover from Healsilus, end to end", function()
  it("brings a Healsilus 0.0.5 account into the core and every module on the first login", function()
    local addons, environment = Session(BOTH, { healsilus = HealsilusV8() })
    local stored = environment.ArsilusDB
    assertEquals(stored.migratedFrom, "HealsilusDB")
    assertEquals(stored.legacyImported, { healing = true, tank = true })
    assertEquals(stored.global.core.minimap.angle, 90)
    assertTrue(stored.global.core.minimap.hide)
    assertTrue(stored.global.core.debug)
    assertEquals(stored.characters["Otro-Bah"].disabledModules, { healing = true })
    assertEquals(stored.characters["Arsilus-Bah"].disabledModules, {})
    assertFalse(stored.characters["Otro-Bah"].useClassProfile)
    assertTrue(stored.characters["Otro-Bah"].own.healing.frames.showPets)
    assertTrue(stored.characters["Otro-Bah"].own.tank.plates.health.show)
    assertEquals(stored.global.healing.framePositions.party, { "TOPLEFT", 5, -5 })
    assertEquals(stored.global.healing.moveMode.gridSize, 16)
    assertFalse(addons.healing.Profiles.active.frames.showTanks)
    assertEquals(addons.tank.Profiles.active.plates.threat.position, "ABOVE_LEVEL")
    assertEquals(addons.tank.Profiles.active.plates.threat.size, 14)
    assertEquals(addons.healing.Profiles.active.plates, nil)
    assertEquals(addons.tank.Profiles.active.frames, nil)
    assertEquals(environment.HealsilusDB, HealsilusV8())
  end)

  it("takes an older account through every old step of each module", function()
    local addons, environment = Session(BOTH, { healsilus = HealsilusV6() })
    local healing = addons.healing.Profiles.active
    assertEquals(healing.auras.hotsMax, 3)
    assertFalse(healing.frames.showTanks)
    assertEquals(healing.frames.healthOnPlates, nil)
    local plates = addons.tank.Profiles.active.plates
    assertFalse(plates.health.show)
    assertTrue(plates.threat.show)
    assertTrue(plates.target.show)
    assertEquals(environment.ArsilusDB.sectionVersions, { healing = 1, tank = 1 })
  end)

  it("brings a module's part in a later session and never brings the same part twice", function()
    local first, firstEnvironment = Session(HEALING, { healsilus = HealsilusV8() })
    first.healing.Profiles.active.frames.showTanks = true
    local stored = firstEnvironment.ArsilusDB
    assertEquals(stored.legacyImported, { healing = true })
    assertEquals(stored.classProfiles.DRUID.tank, nil)
    local second = Session(BOTH, { arsilus = stored, healsilus = HealsilusV8() })
    assertTrue(second.healing.Profiles.active.frames.showTanks)
    assertEquals(second.tank.Profiles.active.plates.threat.size, 14)
    assertEquals(stored.legacyImported, { healing = true, tank = true })
  end)

  it("gives the defaults to a module first loaded after the Healsilus addon was removed", function()
    local _, firstEnvironment = Session(HEALING, { healsilus = HealsilusV8() })
    local stored = firstEnvironment.ArsilusDB
    local second = Session(BOTH, { arsilus = stored })
    assertEquals(second.tank.Profiles.active, second.tank.Database.NormalizeProfile(second.tank.Database.DefaultProfile(), {}))
    assertEquals(stored.legacyImported, { healing = true })
    assertEquals(stored.sectionVersions.tank, 1)
  end)

  it("starts from scratch without Healsilus and switches modules per character", function()
    local addons, environment = Session(BOTH)
    local stored = environment.ArsilusDB
    assertEquals(stored.migratedFrom, nil)
    assertEquals(addons.healing.Profiles.active.bindings["1"], { kind = "spell", spellID = 5185 })
    addons.core.Modules.Register("tank", { label = "Tank", order = 20, setEnabled = function() end })
    addons.core.Modules.SetEnabled("tank", false)
    assertEquals(stored.characters["Arsilus-Bah"].disabledModules, { tank = true })
  end)
end)
```

(En el último caso, `Modules.Register` se llama a mano porque la sesión no carga los `Bootstrap` de los módulos.)

Y, en otro `describe` del mismo fichero, los textos `HS2:` tal como los exportaban las versiones publicadas (la
0.0.2 y la 0.0.3, datos de la versión 6; la 0.0.4, versión 7; la 0.0.5, versión 8). Un texto sin nada del tanque no
toca tu apartado del tanque:

```lua
local function ImportHealsilusText(addons, flat)
  local text = addons.core.Serializer.Encode("HS2:", flat)
  local sections, reason = addons.core.Serializer.Import(text)
  assertEquals(reason, nil)
  addons.core.Profiles:ImportSections(sections)
  return sections
end

describe("Healsilus profile texts", function()
  it("imports a 0.0.2 text: keeps four HoTs and leaves your tank settings alone", function()
    local addons = Session(BOTH)
    addons.tank.Profiles.active.plates.threat.show = false
    local sections = ImportHealsilusText(addons, { frames = { showTanks = false }, auras = { hotsMax = 4 } })
    assertEquals(sections.tank, nil)
    assertEquals(addons.healing.Profiles.active.auras.hotsMax, 4)
    assertEquals(addons.healing.Profiles.active.frames.showTanks, false)
    assertEquals(addons.tank.Profiles.active.plates.threat.show, false)
  end)

  it("imports a 0.0.5 text with its plates", function()
    local addons = Session(BOTH)
    local sections = ImportHealsilusText(addons, {
      frames = { showTanks = false },
      plates = { threat = { show = true, position = "ABOVE_LEVEL", size = 14 } },
    })
    assertTrue(sections.tank ~= nil)
    assertEquals(addons.tank.Profiles.active.plates.threat.position, "ABOVE_LEVEL")
    assertEquals(addons.tank.Profiles.active.plates.threat.size, 14)
    assertEquals(addons.healing.Profiles.active.frames.showTanks, false)
  end)

  it("turns the plate checkboxes of a 0.0.5 development text into tank settings", function()
    local addons = Session(BOTH)
    ImportHealsilusText(addons, { frames = { healthOnPlates = false, threatOnPlates = true } })
    assertEquals(addons.healing.Profiles.active.frames.healthOnPlates, nil)
    assertEquals(addons.tank.Profiles.active.plates.health.show, false)
    assertEquals(addons.tank.Profiles.active.plates.threat.show, true)
  end)
end)
```

(Comprobar contra `Handover.PLATE_FLAGS` qué casilla corresponde a qué texto de las placas y ajustar las claves
`health`/`threat` de la última prueba si se llaman de otra forma; la idea es que cada casilla marcada o desmarcada
acabe en la misma placa del apartado del tanque.)

- [ ] **Step 2: `tests/core/test_load_all.lua` entero**

```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

-- Los cinco addons en el orden en que los carga el cliente (Healsilus antes que Arsilus por OptionalDeps).
local TOCS = {
  "Healsilus/Healsilus.toc", "Arsilus/Arsilus.toc", "Arsilus_Healing/Arsilus_Healing.toc",
  "Arsilus_Tank/Arsilus_Tank.toc", "Arsilus_Bags/Arsilus_Bags.toc",
}

-- Carga los cinco con todos sus ficheros, en un entorno permisivo (cualquier API que falte devuelve un objeto
-- falso). Los datos guardados empiezan vacíos: false, como en SavedData.
local function LoadAll()
  local environment = Stubs.NewEnvironment({ permissive = true })
  environment.ArsilusDB, environment.HealsilusDB, environment.ArsilusBagsDB = false, false, false
  local files = {}
  for _, toc in ipairs(TOCS) do
    for _, path in ipairs(Loader.TocFiles(toc)) do
      files[#files + 1] = path
    end
  end
  return Loader.LoadAddons(environment, files), environment
end

local function Has(ns, names)
  for _, name in ipairs(names) do
    assertTrue(type(ns[name]) == "table", name)
  end
end

local function Tabs(rows)
  local keys = {}
  for _, row in ipairs(rows) do
    keys[#keys + 1] = row.kind == "group" and ("[" .. row.label .. "]") or row.key
  end
  return keys
end

describe("Full addon load", function()
  it("loads every file of the five TOCs in order without errors", function()
    local addons = LoadAll()
    Has(addons.core, { "Events", "CombatQueue", "Handover", "Database", "Modules", "Profiles", "Serializer", "Media",
      "Curves", "Widgets", "Config", "TabModules", "Diagnostics", "Commands" })
    Has(addons.healing, { "Database", "Spells", "Styles", "ClickCast", "Prediction", "Containers", "MissingBuffs",
      "UnitButton", "Headers", "Preview", "MoveMode", "HealingDiagnostics" })
    Has(addons.tank, { "Database", "NamePlateThreat", "TabPlates", "TankDiagnostics" })
    Has(addons.bags, { "Database", "Inventory", "BagWindow", "BlizzardBags", "Bags" })
    assertEquals(addons.core.Modules.KeyList(), { "healing", "tank", "bags" })
    assertEquals(addons.core.Database.sectionOrder, { "healing", "tank" })
    assertEquals(#addons.core.Diagnostics.errors, 0)
  end)

  it("groups the settings tabs by module: healing, tank, then the general ones", function()
    local addons = LoadAll()
    assertEquals(Tabs(addons.core.Config:SidebarRows()), {
      "[Healing]", "clicks", "frames", "appearance", "auras", "debuffs", "buffs", "styles",
      "[Tank]", "plates",
      "[General]", "modules", "profiles",
    })
  end)

  it("logs in like the game: every module starts and the bags tab joins its group", function()
    local addons, environment = LoadAll()
    for _, name in ipairs({ "Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags" }) do
      environment.__fireEvent("ADDON_LOADED", name)
    end
    environment.__fireEvent("PLAYER_LOGIN")
    local errors = {}
    for _, entry in ipairs(addons.core.Diagnostics.errors) do
      errors[#errors + 1] = entry.context .. ": " .. tostring(entry.message)
    end
    assertEquals(errors, {})
    assertTrue(addons.bags.Bags.started)
    assertTrue(addons.healing.Profiles.active ~= false)
    assertTrue(addons.tank.Profiles.active.plates ~= nil)
    local tabs = Tabs(addons.core.Config:SidebarRows())
    assertEquals(tabs[#tabs - 3], "[Bags]")
    assertEquals(tabs[#tabs - 2], "bags")
  end)
end)
```

`tests/run.lua`: `"tests/core/test_handover_flow.lua",` justo antes de `"tests/core/test_load_all.lua",`.

- [ ] **Step 3: Ejecutar**

Run: `luajit tests/run.lua tests/core/test_handover_flow` y `luajit tests/run.lua tests/core/test_load_all`
Expected: PASS. Si el arranque completo anota un error, leer su contexto y su mensaje (salen en la propia
aserción): si es una API que el entorno permisivo no imita bien (un número donde devuelve un objeto falso), se
pone ese valor en `LoadAll` (`environment.NombreDeLaAPI = function() return … end`); si es un fallo del addon, se
corrige el addon con su prueba en la tarea que lo creó y se vuelve aquí. Nunca se quita la aserción de "sin
errores".

- [ ] **Step 4: La suite entera**

Run: `luajit tests/run.lua`
Expected: PASS todo salvo `tests/core/test_package.lua` (tarea 16).

- [ ] **Step 5: Commit**

```bash
git add tests/core/test_handover_flow.lua tests/core/test_load_all.lua tests/run.lua
git commit -m "Pruebas: traspaso completo desde Healsilus 0.0.5 y antiguas, y los cinco addons cargados y arrancados

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 15: Comprobaciones estáticas para los cinco addons (`tools/check.lua`)

**Files:**
- Modify: `tools/check.lua` (239 líneas)

Leerlo entero antes. Cambian la lista de addons, los textos (los módulos caen en los del núcleo), la lista de
pruebas, y se añaden dos comprobaciones: la misma versión en todas partes y la frontera entre módulos (un módulo
solo usa el núcleo, como pide el spec).

- [ ] **Step 1: Ver cómo falla hoy**

Run: `luajit tools/check.lua`
Expected: FAIL: `Healsilus.toc not found`, `Healsilus_Bags/Healsilus_Bags.toc not found` y "test file not listed"
o rutas que ya no casan con `^tests/test_`.

- [ ] **Step 2: Cabecera y lista de addons**

Las líneas 1–4 pasan a:

```lua
-- Comprobaciones estáticas de los addons del repositorio: luajit tools/check.lua (desde la raíz).
-- Para Healsilus (addon de transición), Arsilus (núcleo) y sus módulos Arsilus_Healing, Arsilus_Tank y
-- Arsilus_Bags: 1) TOC y ficheros, 2) sintaxis, 3) globales, 4) patrones prohibidos y abreviaturas,
-- 5) traducciones (paridad, claves usadas; los módulos caen en las del núcleo), 6) listas de pruebas de
-- tests/run.lua (tests/<parte>/test_*.lua), 7) la misma versión en todas las TOC y en el código del núcleo,
-- 8) fronteras: un módulo solo usa el núcleo, nunca otro módulo (ni su código ni sus pruebas).
```

`ADDONS` (sustituye la tabla y su comentario):

```lua
-- root: carpeta del addon. folders: subcarpetas con su Lua ("" = la carpeta entera). globals: las que puede
-- escribir (Arsilus_OnAddonCompartment* las busca el cliente por nombre: líneas AddonCompartmentFunc del TOC).
-- localeFallback: addon cuyos textos usa cuando le falta una clave (Arsilus.Share). module: módulo del núcleo;
-- tests: su carpeta de pruebas.
local ADDONS = {
  { name = "Healsilus", toc = "Healsilus/Healsilus.toc", root = "Healsilus/", folders = { "" }, globals = {} },
  {
    name = "Arsilus", toc = "Arsilus/Arsilus.toc", root = "Arsilus/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" },
    globals = {
      Arsilus = true, ArsilusDB = true, SLASH_ARSILUS1 = true, SLASH_ARSILUS2 = true, SLASH_ARSILUS3 = true,
      Arsilus_OnAddonCompartmentClick = true, Arsilus_OnAddonCompartmentEnter = true,
      Arsilus_OnAddonCompartmentLeave = true,
    },
  },
  {
    name = "Arsilus_Healing", toc = "Arsilus_Healing/Arsilus_Healing.toc", root = "Arsilus_Healing/",
    folders = { "Core/", "Data/", "Frames/", "Auras/", "UI/", "Locales/" }, globals = {},
    localeFallback = "Arsilus", module = true, tests = "tests/healing/",
  },
  {
    name = "Arsilus_Tank", toc = "Arsilus_Tank/Arsilus_Tank.toc", root = "Arsilus_Tank/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" }, globals = {},
    localeFallback = "Arsilus", module = true, tests = "tests/tank/",
  },
  {
    name = "Arsilus_Bags", toc = "Arsilus_Bags/Arsilus_Bags.toc", root = "Arsilus_Bags/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" }, globals = { ArsilusBagsDB = true },
    module = true, tests = "tests/bags/",
  },
}

-- Lo que Arsilus.Share pone en la tabla de cada módulo además de los servicios de SHARED_NAMES (que el núcleo ya
-- define con ns.Nombre =): no cuentan como nombres de otro módulo aunque Bags los defina por su cuenta.
local SHARE_NAMES = { Core = true, L = true, MEDIA_PATH = true, Profiles = true, RegisterTab = true }
```

El Healsilus de transición no tiene `Locales`: `LoadLocale` devuelve `nil` y sus textos quedan vacíos, sin
problemas (no usa ninguno).

- [ ] **Step 3: Textos con respaldo en el núcleo**

En `CheckLocales`, tras calcular `english` y `spanish`, y sustituyendo el bucle de las claves usadas:

```lua
  englishByAddon[addon.name] = english
  local fallback = addon.localeFallback and englishByAddon[addon.localeFallback] or {}
  -- Una clave del módulo que ya está en el núcleo lo taparía con otro texto: cada texto vive en un solo sitio.
  for key in pairs(english) do
    if fallback[key] ~= nil then
      Problem(englishPath .. " repeats core key " .. key)
    end
  end
  local localesFolder = addon.root .. "Locales/"
  for _, path in ipairs(addonFiles) do
    if string.sub(path, 1, #localesFolder) ~= localesFolder then
      local content = ReadFile(path)
      for key in string.gmatch(content, "%f[%w_]L%.([%a_][%w_]*)") do
        if english[key] == nil and fallback[key] == nil then
          Problem(path .. ": uses undefined translation L." .. key)
        end
      end
    end
  end
```

y justo encima de `local function CheckLocales`: `local englishByAddon = {}`. El núcleo va antes que los módulos en
`ADDONS`, así que sus textos ya están cuando se comprueban los de un módulo.

- [ ] **Step 4: Versión y fronteras**

Antes de `local addonFileCount = 0`:

```lua
-- 7) La misma versión en todas las TOC y en el código del núcleo (ns.version de Arsilus/Core/Init.lua; las
-- bolsas la toman de ahí).
local function TocVersion(path)
  return string.match(ReadFile(path) or "", "## Version:%s*([^%s]+)")
end

local function CheckVersions()
  local coreVersion = TocVersion("Arsilus/Arsilus.toc")
  for _, addon in ipairs(ADDONS) do
    local version = TocVersion(addon.toc)
    if version ~= coreVersion then
      Problem(addon.toc .. " has version " .. tostring(version) .. ", the core has " .. tostring(coreVersion))
    end
  end
  local codeVersion = string.match(ReadFile("Arsilus/Core/Init.lua") or "", 'ns%.version%s*=%s*"([^"]+)"')
  if codeVersion ~= coreVersion then
    Problem("Arsilus/Core/Init.lua has version " .. tostring(codeVersion) .. ", its TOC has " .. tostring(coreVersion))
  end
end

-- 8) Fronteras. Nombres que un addon pone en su tabla (ns.Nombre = … o function ns.Nombre…).
local function DefinedNames(files)
  local names = {}
  for _, path in ipairs(files) do
    local content = ReadFile(path)
    for name in string.gmatch(content, "%f[%w_]ns%.(%u[%w_]*)%s*=[^=]") do
      names[name] = true
    end
    for name in string.gmatch(content, "function ns%.(%u[%w_]*)") do
      names[name] = true
    end
  end
  return names
end

-- filesByAddon[nombre] = sus ficheros Lua. Un módulo no nombra la carpeta de otro módulo ni usa ns.Nombre que solo
-- define otro módulo (no él, ni el núcleo, ni Share); las pruebas de un módulo no cargan ficheros de otro.
local function CheckBoundaries(filesByAddon)
  local defined = {}
  for name, files in pairs(filesByAddon) do
    defined[name] = DefinedNames(files)
  end
  for _, addon in ipairs(ADDONS) do
    if addon.module then
      for _, other in ipairs(ADDONS) do
        if other.module and other ~= addon then
          for _, path in ipairs(filesByAddon[addon.name]) do
            local content = ReadFile(path)
            if string.find(content, other.name, 1, true) then
              Problem(path .. ": mentions the module " .. other.name)
            end
            for name in string.gmatch(content, "%f[%w_]ns%.(%u[%w_]*)") do
              if defined[other.name][name] and not defined[addon.name][name] and not defined.Arsilus[name]
                and not SHARE_NAMES[name] then
                Problem(path .. ": uses ns." .. name .. " from " .. other.name)
              end
            end
          end
          for _, path in ipairs(repositoryFiles) do
            if string.sub(path, 1, #addon.tests) == addon.tests and string.match(path, "%.lua$")
              and string.find(ReadFile(path), '"' .. other.root, 1, true) then
              Problem(path .. ": loads files of " .. other.name)
            end
          end
        end
      end
    end
  end
end
```

El bucle principal guarda los ficheros de cada addon y llama a las dos:

```lua
local addonFileCount = 0
local filesByAddon = {}
for _, addon in ipairs(ADDONS) do
  local addonFiles = CheckToc(addon)
  filesByAddon[addon.name] = addonFiles
  addonFileCount = addonFileCount + #addonFiles
  CheckGlobals(addon, addonFiles)
  CheckForbidden(addonFiles)
  CheckLocales(addon, addonFiles)
end
CheckVersions()
CheckBoundaries(filesByAddon)
```

- [ ] **Step 5: Pruebas en carpetas**

`IsTestFile` pasa a:

```lua
-- 6) Listas de pruebas: tests/core, tests/healing, tests/tank y tests/bags (tests/lib son ayudantes).
local function IsTestFile(path)
  return string.match(path, "^tests/[%w_]+/test_[%w_]+%.lua$") ~= nil
end
```

- [ ] **Step 5b: No dar por bueno un repositorio sin ficheros**

Hoy, si `git ls-files` falla (por ejemplo dentro de Docker desde un worktree, cuyo `.git` apunta a una ruta de
Windows), `ListRepositoryFiles` devuelve una lista vacía y el script dice `check: OK (0 addon files, 0 Lua files)`:
un error tragado. Al final de `ListRepositoryFiles`, antes del `return files`:

```lua
  if #files == 0 then
    error("git ls-files listed no files: run tools/check.lua from the root of a git checkout", 0)
  end
```

Run: `GIT_DIR=/nonexistent luajit tools/check.lua; echo "exit $?"`
Expected: el mensaje de arriba y `exit 1`. Y `luajit tools/check.lua` sigue en `check: OK (...)`.

- [ ] **Step 6: Ejecutar y comprobar que detecta lo que debe**

Run: `luajit tools/check.lua`
Expected: `check: OK (N addon files, M Lua files)`. Si sale "writes global" o "uses undefined translation", es
un fallo de las tareas 5–13: se corrige allí (con su prueba), no se añade a las listas de aquí.

Después, para ver que cada comprobación nueva salta (sin dejar nada de esto en el repositorio):

```bash
printf '\nlocal _ = ns.Headers\n' >> Arsilus_Tank/Core/Bootstrap.lua
sed -i 's/## Version: 0.1.0/## Version: 0.0.9/' Arsilus_Bags/Arsilus_Bags.toc
printf '\nL.MODULES_TITLE = "x"\n' >> Arsilus_Tank/Locales/enUS.lua
luajit tools/check.lua; echo "exit $?"
git checkout -- Arsilus_Tank/Core/Bootstrap.lua Arsilus_Bags/Arsilus_Bags.toc Arsilus_Tank/Locales/enUS.lua
luajit tools/check.lua
```

Expected: la primera ejecución termina con `exit 1` y lista "uses ns.Headers from Arsilus_Healing", "has version
0.0.9" y "repeats core key MODULES_TITLE" (y "esES.lua is missing key MODULES_TITLE"); la segunda, `check: OK`.

- [ ] **Step 7: Commit**

```bash
git add tools/check.lua
git commit -m "check: los cinco addons, textos con respaldo en el núcleo, versión común y fronteras entre módulos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 16: Empaquetado, enlaces locales, CI, release e iconos

**Files:**
- Modify: `tools/package.sh` (entero), `tools/package.ps1` (entero), `tools/link-addon.ps1`, `tools/Dockerfile` (comentario), `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `tools/icons/build.py`
- Create: `tools/icons/modules.svg`, `Arsilus/Media/Icons/modules.tga` (generado)
- Modify: `tests/core/test_package.lua` (entero)

Cada addon es ahora una carpeta con su `<carpeta>.toc` dentro: el empaquetado copia las cinco carpetas tal cual.
Los dos scripts de empaquetado se escriben enteros porque su forma cambia (de "la raíz y una subcarpeta" a "una
lista de carpetas").

- [ ] **Step 1: Pruebas del empaquetado**

`tests/core/test_package.lua`:

```lua
local Harness = require("harness")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

-- tools/package.sh necesita sh, zip y unzip (los trae la imagen de tools/Dockerfile). Sin ellos (p. ej. LuaJIT
-- solo en Windows) estas pruebas no hacen nada.
local ADDONS = { "Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags" }

local function Run(command)
  local handle = io.popen(command .. " 2>&1; echo \"exit:$?\"")
  local output = handle:read("*a")
  handle:close()
  local status = tonumber(string.match(output, "exit:(%d+)%s*$"))
  return status, (string.gsub(output, "exit:%d+%s*$", ""))
end

local function ToolsAvailable()
  local status = Run("command -v sh && command -v zip && command -v unzip")
  return status == 0
end

local function TocVersion()
  local handle = assert(io.open("Arsilus/Arsilus.toc", "rb"))
  local version = string.match(handle:read("*a"), "## Version:%s*([^%s]+)")
  handle:close()
  return version
end

local function TemporaryDirectory()
  local status, path = Run("mktemp -d")
  assertEquals(status, 0)
  return string.match(path, "^%s*(.-)%s*$")
end

-- Copia de las cinco carpetas, README.md y tools/ en una carpeta temporal, para estropearla sin tocar el
-- repositorio. Devuelve su ruta.
local function CopyRepository()
  local copy = TemporaryDirectory()
  local status, output = Run("cp -R README.md tools " .. table.concat(ADDONS, " ") .. " " .. copy)
  assertEquals(status, 0, output)
  return copy
end

describe("tools/package.sh", function()
  it("builds Arsilus-<version>.zip with the five addon folders: TOC, code and Media", function()
    if not ToolsAvailable() then
      return
    end
    local temporary = TemporaryDirectory()
    local version = TocVersion()
    local built, output = Run("DIST_DIRECTORY=" .. temporary .. " sh tools/package.sh v" .. version)
    assertEquals(built, 0, output)
    local archive = temporary .. "/Arsilus-" .. version .. ".zip"
    assertEquals(string.match(output, "^%s*(.-)%s*$"), archive)
    local _, listing = Run("unzip -Z1 " .. archive)
    for _, expected in ipairs({
      "Healsilus/Healsilus.toc", "Healsilus/Handover.lua",
      "Arsilus/Arsilus.toc", "Arsilus/README.md", "Arsilus/Core/Init.lua", "Arsilus/Media/Logo.tga",
      "Arsilus/Media/Icons/profiles.tga", "Arsilus/Media/Icons/modules.tga",
      "Arsilus_Healing/Arsilus_Healing.toc", "Arsilus_Healing/Core/BarLayouts.lua", "Arsilus_Healing/Media/Icons/clicks.tga",
      "Arsilus_Tank/Arsilus_Tank.toc", "Arsilus_Tank/Frames/NamePlateThreat.lua", "Arsilus_Tank/Media/Icons/plates.tga",
      "Arsilus_Bags/Arsilus_Bags.toc", "Arsilus_Bags/Core/Bootstrap.lua", "Arsilus_Bags/Media/Bags.tga",
    }) do
      assertTrue(string.find(listing, expected, 1, true) ~= nil, expected)
    end
    for _, unwanted in ipairs({ "tests/", "tools/", "docs/", ".github/" }) do
      assertTrue(string.find(listing, unwanted, 1, true) == nil, "no " .. unwanted .. " in the package")
    end
    Run("rm -rf " .. temporary)
  end)

  it("refuses a tag that does not match the TOC version", function()
    if not ToolsAvailable() then
      return
    end
    local temporary = TemporaryDirectory()
    local status, output = Run("DIST_DIRECTORY=" .. temporary .. " sh tools/package.sh v99.0.0")
    assertTrue(status ~= 0)
    assertTrue(string.find(output, "does not match the TOC version", 1, true) ~= nil, output)
    Run("rm -rf " .. temporary)
  end)

  it("refuses a module whose TOC has another version", function()
    if not ToolsAvailable() then
      return
    end
    local copy = CopyRepository()
    Run("sed -i 's/^## Version: .*/## Version: 0.0.9/' " .. copy .. "/Arsilus_Tank/Arsilus_Tank.toc")
    local status, output = Run("DIST_DIRECTORY=" .. copy .. "/dist sh " .. copy .. "/tools/package.sh")
    assertTrue(status ~= 0)
    assertTrue(string.find(output, "Arsilus_Tank.toc version '0.0.9' does not match", 1, true) ~= nil, output)
    Run("rm -rf " .. copy)
  end)

  it("refuses a Lua file that no TOC loads", function()
    if not ToolsAvailable() then
      return
    end
    local copy = CopyRepository()
    Run("touch " .. copy .. "/Arsilus_Bags/Core/Stray.lua")
    local status, output = Run("DIST_DIRECTORY=" .. copy .. "/dist sh " .. copy .. "/tools/package.sh")
    assertTrue(status ~= 0)
    assertTrue(string.find(output, "not listed in Arsilus_Bags.toc", 1, true) ~= nil, output)
    assertTrue(string.find(output, "Core/Stray.lua", 1, true) ~= nil, output)
    Run("rm -rf " .. copy)
  end)
end)
```

Run (en la imagen de desarrollo, que tiene `sh`, `zip` y `unzip`):
`docker build -t arsilus-dev tools` y `docker run --rm -v "$PWD:/addon" arsilus-dev luajit tests/run.lua tests/core/test_package`
Expected: FAIL: `TOC file not found: …/Healsilus.toc`.

- [ ] **Step 2: `tools/package.sh` entero**

```sh
#!/bin/sh
# Empaqueta los addons en <dist>/Arsilus-<versión>.zip con sus cinco carpetas (Healsilus, Arsilus,
# Arsilus_Healing, Arsilus_Tank y Arsilus_Bags), listas para descomprimir en Interface\AddOns.
#
# Uso: tools/package.sh [versión esperada]
#   Si se pasa una versión (la etiqueta "v1.2.0" o "1.2.0"), debe coincidir con "## Version:" de Arsilus.toc.
#   Todas las TOC deben tener la misma versión.
#
# Comprueba antes de empaquetar, para cada addon, que cada fichero de su TOC existe y que no hay ficheros .lua
# fuera del TOC (el juego no los cargaría).
# Variables opcionales: DIST_DIRECTORY (carpeta de salida, por defecto dist/).
# Imprime en la salida estándar la ruta del zip creado; los errores van a la salida de error.
set -eu

root_directory=$(cd "$(dirname "$0")/.." && pwd)
dist_directory=${DIST_DIRECTORY:-"$root_directory/dist"}
# Cada addon es una carpeta con su <carpeta>.toc dentro, en el orden en que los carga el cliente.
addons="Healsilus Arsilus Arsilus_Healing Arsilus_Tank Arsilus_Bags"
core_toc="$root_directory/Arsilus/Arsilus.toc"

# Versión de "## Version:" de un TOC (vacía si no la tiene).
toc_version() {
  tr -d '\r' < "$1" | sed -n 's/^## Version:[[:space:]]*\([^[:space:]]*\).*$/\1/p'
}

if [ ! -f "$core_toc" ]; then
  echo "error: TOC file not found: $core_toc" >&2
  exit 1
fi
version=$(toc_version "$core_toc")
if [ -z "$version" ]; then
  echo "error: no '## Version:' line in $core_toc" >&2
  exit 1
fi

if [ $# -gt 0 ]; then
  expected_version=${1#v}
  if [ "$expected_version" != "$version" ]; then
    echo "error: version $expected_version does not match the TOC version $version" >&2
    exit 1
  fi
fi

problems=0

# check_addon <carpeta>: su TOC existe y tiene la versión del núcleo, cada fichero que lista existe y cada .lua de
# la carpeta está en él. Marca problems=1 si encuentra algo.
check_addon() {
  addon_directory="$root_directory/$1"
  addon_toc="$addon_directory/$1.toc"
  if [ ! -f "$addon_toc" ]; then
    echo "error: TOC file not found: $addon_toc" >&2
    problems=1
    return
  fi
  addon_version=$(toc_version "$addon_toc")
  if [ "$addon_version" != "$version" ]; then
    echo "error: $1.toc version '$addon_version' does not match Arsilus.toc version $version" >&2
    problems=1
  fi
  # Ficheros que carga el TOC (líneas que no son comentarios ni están vacías), con "/" como separador
  # (\134 es la barra invertida en octal).
  toc_entries=$(tr -d '\r' < "$addon_toc" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' | tr '\134' '/')
  if [ -z "$toc_entries" ]; then
    echo "error: $addon_toc does not list any file" >&2
    problems=1
    return
  fi
  for entry in $toc_entries; do
    if [ ! -f "$addon_directory/$entry" ]; then
      echo "error: listed in $1.toc but missing: $entry" >&2
      problems=1
    fi
  done
  lua_files=$(cd "$addon_directory" && find . -type f -name '*.lua' | sed 's|^\./||' | sort)
  for lua_file in $lua_files; do
    listed=0
    for entry in $toc_entries; do
      if [ "$entry" = "$lua_file" ]; then
        listed=1
      fi
    done
    if [ "$listed" -eq 0 ]; then
      echo "error: Lua file not listed in $1.toc (the game would never load it): $lua_file" >&2
      problems=1
    fi
  done
}

for addon in $addons; do
  check_addon "$addon"
done
if [ "$problems" -ne 0 ]; then
  exit 1
fi

mkdir -p "$dist_directory"
dist_directory=$(cd "$dist_directory" && pwd)
archive="$dist_directory/Arsilus-$version.zip"
rm -f "$archive"

staging_directory=$(mktemp -d)
trap 'rm -rf "$staging_directory"' EXIT
for addon in $addons; do
  cp -R "$root_directory/$addon" "$staging_directory/$addon"
done
cp "$root_directory/README.md" "$staging_directory/Arsilus/"
# shellcheck disable=SC2086 # addons is a list of folder names without spaces, split on purpose
(cd "$staging_directory" && zip -r -X -q "$archive" $addons -x '*.DS_Store')

echo "$archive"
```

- [ ] **Step 3: `tools/package.ps1` entero**

```powershell
# Empaqueta los addons para una release: dist/Arsilus-<versión>.zip con las cinco carpetas del juego (Healsilus,
# Arsilus, Arsilus_Healing, Arsilus_Tank y Arsilus_Bags). Todas las TOC deben tener la versión de Arsilus.toc.
$ErrorActionPreference = "Stop"
$repository = Split-Path -Parent $PSScriptRoot
$addons = @("Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags")

function Get-TocVersion([string]$tocPath) {
  $versionLine = Select-String -Path $tocPath -Pattern "^## Version: (.+)$"
  if (-not $versionLine) {
    throw "$tocPath has no ## Version line"
  }
  return $versionLine.Matches[0].Groups[1].Value.Trim()
}

$version = Get-TocVersion (Join-Path $repository "Arsilus\Arsilus.toc")
foreach ($addon in $addons) {
  $addonVersion = Get-TocVersion (Join-Path $repository "$addon\$addon.toc")
  if ($addonVersion -ne $version) {
    throw "$addon.toc version $addonVersion does not match Arsilus.toc version $version"
  }
}

$distribution = Join-Path $repository "dist"
$staging = Join-Path $distribution "staging"
if (Test-Path $staging) {
  Remove-Item -Recurse -Force $staging
}
New-Item -ItemType Directory -Force $staging | Out-Null
foreach ($addon in $addons) {
  Copy-Item -Recurse (Join-Path $repository $addon) (Join-Path $staging $addon)
}
Copy-Item (Join-Path $repository "README.md") (Join-Path $staging "Arsilus")

$archive = Join-Path $distribution "Arsilus-$version.zip"
if (Test-Path $archive) {
  Remove-Item -Force $archive
}
# Entradas con "/" (Compress-Archive de PowerShell 5.1 usa "\" y algunos descompresores no lo entienden).
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($archive, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($file in Get-ChildItem -Recurse -File $staging) {
    $relative = $file.FullName.Substring($staging.Length + 1).Replace("\", "/")
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $relative) | Out-Null
  }
}
finally {
  $zip.Dispose()
}
Remove-Item -Recurse -Force $staging
Write-Output $archive
```

- [ ] **Step 4: Enlaces locales, imagen, CI y release**

`tools/link-addon.ps1`: comentario de cabecera "Enlaza cada carpeta de addon del repositorio (Healsilus, Arsilus,
Arsilus_Healing, Arsilus_Tank y Arsilus_Bags) en AddOns con una junction (no copia ficheros)." y la lista:

```powershell
$links = foreach ($name in @("Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags")) {
  @{ Name = $name; Source = (Join-Path $repository $name) }
}
```

`tools/Dockerfile`: sin cambios de contenido (no nombra el addon).

`.github/workflows/ci.yml`: `healsilus-dev` → `arsilus-dev` (cuatro sitios), el nombre del artefacto
`name: Healsilus` → `name: Arsilus` y el paso "Package the addon" → "Package the addons".

`.github/workflows/release.yml`:

1. En "Decide which version to publish": `tr -d '\r' < Healsilus.toc` → `tr -d '\r' < Arsilus/Arsilus.toc`.
2. `healsilus-dev` → `arsilus-dev` (tres sitios).
3. En "Publish the GitHub release": `archive="dist/Arsilus-${version}.zip"` y `title="Arsilus $TAG"`.
4. Comentario de cabecera: "con el zip listo para Interface\AddOns" → "con el zip de las cinco carpetas listo para
   Interface\AddOns", y "## Version:" del TOC → "## Version:" de Arsilus/Arsilus.toc.

- [ ] **Step 5: Icono de la pestaña Módulos y `build.py`**

`tools/icons/modules.svg` (mismo trazo que los demás: blanco, 1,9 de grosor, 24 × 24):

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="64" height="64" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">
  <rect x="3.5" y="3.5" width="7" height="7" rx="1.5"/>
  <rect x="13.5" y="3.5" width="7" height="7" rx="1.5"/>
  <rect x="3.5" y="13.5" width="7" height="7" rx="1.5"/>
  <path d="M17 13.5v7M13.5 17h7"/>
</svg>
```

`tools/icons/build.py`: las texturas van a la carpeta de su addon. Sustituir `MEDIA`, `BAGS_MEDIA`, `TAB_ICONS` y
`main` por:

```python
ROOT = HERE.parent.parent
# Iconos de pestaña de cada addon: van a <addon>/Media/Icons/<nombre>.tga.
TAB_ICONS = {
    "Arsilus": ["profiles", "modules"],
    "Arsilus_Healing": ["clicks", "frames", "appearance", "auras", "debuffs", "buffs", "styles"],
    "Arsilus_Tank": ["plates"],
}
```

```python
def main():
    count = 0
    for addon, names in TAB_ICONS.items():
        for name in names:
            render(HERE / f"{name}.svg", 64, ROOT / addon / "Media" / "Icons" / f"{name}.tga")
            count += 1
    render(HERE / "logo.svg", 128, ROOT / "Arsilus" / "Media" / "Logo.tga")
    render(HERE / "bags.svg", 64, ROOT / "Arsilus_Bags" / "Media" / "Bags.tga")
    print("%d iconos de pestaña, Arsilus/Media/Logo.tga, Arsilus_Bags/Media/Bags.tga" % count)
```

y en el docstring, "Genera las texturas de Media/" → "Genera las texturas de <addon>/Media/".

```bash
python tools/icons/build.py
git status --short -- '*.tga'
```

Expected: solo `?? Arsilus/Media/Icons/modules.tga` es nuevo; los demás `.tga` salen iguales (si `git status`
marca alguno como modificado, la versión de cairosvg dibuja distinto: `git checkout -- <ese .tga>` para no cambiar
iconos que no tocan). Si `cairosvg` no carga en Windows (le falta la DLL de Cairo), generarlo en un contenedor:

```bash
docker run --rm -v "$PWD:/addon" -w /addon python:3.12-slim sh -c "apt-get update -qq && apt-get install -y -qq libcairo2 > /dev/null && pip install -q cairosvg pillow && python tools/icons/build.py"
```

- [ ] **Step 6: Ejecutar**

```bash
docker build -t arsilus-dev tools
docker run --rm -v "$PWD:/addon" arsilus-dev luajit tests/run.lua tests/core/test_package
docker run --rm -v "$PWD:/addon" arsilus-dev shellcheck tools/package.sh
docker run --rm -v "$PWD:/addon" arsilus-dev
docker run --rm -v "$PWD:/repo" --workdir /repo rhysd/actionlint:1.7.12 -color
powershell -NoProfile -File tools/package.ps1
```

Expected: las cuatro pruebas del empaquetado pasan; shellcheck y actionlint sin avisos; la imagen por defecto
(`check.lua` y toda la suite) termina en `check: OK` y sin fallos; `package.ps1` imprime
`…\dist\Arsilus-0.1.0.zip`. Abrir ese zip y ver las cinco carpetas en su raíz.

- [ ] **Step 7: Commit**

```bash
git add tools .github tests/core/test_package.lua Arsilus/Media/Icons/modules.tga
git commit -m "Empaquetado: Arsilus-<versión>.zip con las cinco carpetas, CI, release e icono de Módulos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 17: Documentación: README, CLAUDE.md, notas de la 0.1.0 y checklist

**Files:**
- Modify: `README.md` (entero: casi todas sus secciones cambian), `CLAUDE.md`, `docs/testing/in-game-checklist.md`
- Create: `docs/releases/v0.1.0.md`

Leer cada fichero entero antes de cambiarlo (`CLAUDE.md` en dos partes). Los enlaces de GitHub ya apuntan a
`jotagalindo/arsilus`: GitHub redirige el nombre viejo tras renombrar el repositorio (tarea 19) y así no hay que
volver a tocarlos.

- [ ] **Step 1: `README.md`**

```markdown
# Arsilus

[![CI](https://github.com/jotagalindo/arsilus/actions/workflows/ci.yml/badge.svg)](https://github.com/jotagalindo/arsilus/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/jotagalindo/arsilus?include_prereleases)](https://github.com/jotagalindo/arsilus/releases)

Addons para **World of Warcraft: Forever**, hechos desde cero para las restricciones de addons de la arquitectura
Midnight (valores secretos): un núcleo, **Arsilus**, y tres módulos que se activan y desactivan por separado.

| Addon | Qué es |
|---|---|
| `Arsilus` | El núcleo: ventana de opciones, perfiles, minimapa, comandos y diagnóstico. Necesario para los demás. |
| `Arsilus_Healing` | Curación: marcos de grupo y banda con click-casting (estilo HealBot). |
| `Arsilus_Tank` | Tanque: tu % de amenaza, el % de vida y a quién pega cada enemigo, en las placas de nombre. |
| `Arsilus_Bags` | Bolsas: todas en una ventana por apartados, el banco y tus otros personajes. |
| `Healsilus` | De transición: trae tu configuración de Healsilus la primera vez. Después puedes quitarlo. |

Arsilus es la continuación de **Healsilus** (hasta la v0.0.5): tu configuración se traspasa sola.

> **Estado: beta (v0.1.0).** Las pruebas offline pasan, pero falta la verificación en el juego ([checklist](docs/testing/in-game-checklist.md)). Si algo falla, abre un issue con la salida de `/ars diag`.

![Boceto de los marcos](docs/images/frames-mockup.svg)

## Instalación

1. Descarga `Arsilus-X.Y.Z.zip` de la última [release](https://github.com/jotagalindo/arsilus/releases).
2. Descomprímelo en `World of Warcraft\_forever_\Interface\AddOns`. Quedan cinco carpetas: `Arsilus`,
   `Arsilus_Healing`, `Arsilus_Tank`, `Arsilus_Bags` y `Healsilus`. Los módulos que no quieras puedes
   desactivarlos en la lista de AddOns del juego (o al momento, en la pestaña **Módulos**).
3. Si venías de Healsilus 0.0.5 o anterior: borra `AddOns\Healsilus_Bags` si la tienes. La carpeta `Healsilus`
   nueva sustituye a la vieja y solo sirve para traer tu configuración.
4. Desactiva HealBot para que no compitan por los clics, **cierra y abre el juego** y escribe `/ars`.

## Qué hace

**Núcleo (Arsilus)**
- Ventana de opciones con las pestañas agrupadas por módulo: Curación, Tanque, Bolsas y General.
- Pestaña **Módulos**: enciende o apaga cada módulo al momento en este personaje, sin `/reload`. También desde el
  clic derecho del botón del minimapa y con `/ars on|off healing|tank|bags`.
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
  El banco se abre al lado en el banquero, con sus huecos de bolsa en el pie (cambiar la bolsa de cada uno y
  comprar el siguiente), y puedes ver las bolsas y el banco guardados de tus otros personajes. En los tooltips de
  objeto, cuántos tiene cada personaje. Sus opciones son de toda la cuenta (pestaña **Bolsas**).

## Normas de Blizzard

El addon nunca decide qué hechizo lanzar ni a quién: cada lanzamiento es un clic tuyo sobre una asignación fija.
Los valores secretos solo se pasan a widgets nativos y nada seguro se toca en combate.

## Comandos

`/ars`, `/arsilus` y `/hs` son lo mismo.

| Comando | Qué hace |
|---|---|
| `/ars` | Abre la configuración |
| `/ars diag` | Diagnóstico del cliente, del núcleo y de cada módulo |
| `/ars on <módulo>` · `/ars off <módulo>` | Enciende o apaga un módulo en este personaje (`healing`, `tank`, `bags`) |
| `/ars minimap` | Muestra u oculta el botón del minimapa (clic izquierdo: configuración; derecho: módulos) |
| `/ars debug` | Mensajes de depuración |
| `/ars lock` | Curación: bloquea o desbloquea los marcos para moverlos |
| `/ars move` | Curación: modo mover (bloques de ejemplo, imán y rejilla) |
| `/ars toggle` | Curación: la apaga o la enciende en este personaje |
| `/ars preview 5` (10, 20, 40) | Curación: vista previa con miembros falsos; `/ars preview` la cierra |
| `/ars bags` | Bolsas: abre o cierra las bolsas |

## Instalación (desarrollo)

```powershell
powershell -ExecutionPolicy Bypass -File tools/link-addon.ps1
```

Enlaza las cinco carpetas del repositorio en `AddOns` (junctions: no copia nada). Luego, en el juego, cierra y abre
el juego la primera vez y `/ars`.

## Desarrollo

Requisitos: Docker. El contenedor trae LuaJIT (Lua 5.1, la versión del cliente), git, shellcheck y zip.

```powershell
docker build -t arsilus-dev tools
```

```powershell
docker run --rm -v "${PWD}:/addon" arsilus-dev
```

El segundo comando ejecuta `luajit tools/check.lua` (TOC y ficheros, sintaxis, globales, patrones prohibidos,
traducciones, la misma versión en todas las TOC y que un módulo solo use el núcleo) y `luajit tests/run.lua`
(pruebas offline sobre un cliente simulado, `tests/lib/wow_stubs.lua`). Las pruebas están en `tests/core`,
`tests/healing`, `tests/tank` y `tests/bags`; `luajit tests/run.lua tests/tank` ejecuta solo las de una carpeta.
Sin Docker también funcionan con LuaJIT instalado (`scoop install luajit`).

Para generar el zip en local (queda en `dist/`):

```powershell
docker run --rm -v "${PWD}:/addon" arsilus-dev sh tools/package.sh
```

El zip lleva las cinco carpetas. El script comprueba, en cada addon, que existen todos los ficheros que lista su
TOC, que no hay ningún `.lua` fuera de él (el juego no lo cargaría) y que todas las TOC tienen la versión del
núcleo. En Windows sin Docker, `tools/package.ps1` hace el mismo zip.

### Cómo se reparte el código

- Cada módulo declara `## Dependencies: Arsilus` y recibe los servicios del núcleo con `Arsilus.Share`: su tabla
  tiene `ns.Events`, `ns.Widgets`, `ns.Config`… y en `ns.Profiles.active` ve solo su apartado del perfil.
- Un módulo nunca usa otro módulo; `tools/check.lua` lo comprueba.
- Lo que un módulo añade al núcleo lo registra: su apartado de los perfiles (`Database.RegisterSection`), su
  interruptor (`Modules.Register`), sus pestañas (`ns.RegisterTab`), sus comandos (`Commands.Register`) y sus
  líneas de `/ars diag` (`Diagnostics.AddLines`).

### Integración continua

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) se ejecuta en cada push a `main` y en cada pull request:

- **Lint**: `tools/check.lua`, shellcheck de `tools/package.sh` y actionlint de los workflows.
- **Tests**: `tests/run.lua` y empaquetado; el zip queda como artefacto de la ejecución.

### Publicar una release

1. Cambia `## Version:` en las cinco TOC y `ns.version` en `Arsilus/Core/Init.lua` (por ejemplo a `0.1.1`; las
   bolsas toman la del núcleo y `tools/check.lua` y `tools/package.sh` no aceptan versiones distintas) y escribe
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
| `Arsilus/`, `Arsilus_Healing/`, `Arsilus_Tank/`, `Arsilus_Bags/`, `Healsilus/` | Los cinco addons, cada uno con su TOC |
| `tools/check.lua` | Comprobaciones estáticas |
| `tests/run.lua` | Pruebas offline (lista de ficheros de prueba) |
| `tools/package.sh` | Zip de la release (`tools/package.ps1`: lo mismo en PowerShell) |
| `tools/Dockerfile` | Entorno de desarrollo y CI |
| `tools/icons/` | Logo e iconos (SVG) y `build.py`, que genera los `.tga` de cada `<addon>/Media/` |
| `.github/workflows/` | CI y release |
```

- [ ] **Step 2: `CLAUDE.md`**

1. Título: `# Arsilus — contexto para Claude`.
2. "Qué es", primer párrafo:

```markdown
Addons para **World of Warcraft: Forever** (modo de época vanilla de Blizzard, nivel 60), hechos desde cero: el
núcleo **Arsilus** (ventana de opciones, perfiles con un apartado por módulo, minimapa, comandos `/ars`, `/arsilus`
y `/hs`, diagnóstico e interruptor de módulos por personaje) y los módulos `Arsilus_Healing` (marcos de curación con
click-casting, estilo HealBot; no es un fork), `Arsilus_Tank` (amenaza y vida en las placas) y `Arsilus_Bags`
(bolsas). `Healsilus` es el addon de transición que carga `HealsilusDB` para el traspaso. Hasta la v0.0.5 todo era
un solo addon, Healsilus. Repo: GitHub `jotagalindo/arsilus` (antes `healsilus`). Versiones publicadas como beta
(0.x, prerelease). Diseño del reparto: `docs/superpowers/specs/2026-12-06-arsilus-core-rework-design.md`.
```

3. "Reglas de Forever": `/hs diag` → `/ars diag`; el punto del bus pasa a: "El bus `ns.Events`
   (`Arsilus/Core/Events.lua`) no protege a los receptores con `Fire`: si uno falla, los siguientes del mismo
   evento no se ejecutan. Los avisos de arranque (`LOGIN_STARTED`, `PROFILES_READY`, `READY`) van con
   `FireProtected`, que anota el fallo y sigue. Lo crítico se escucha en un marco propio o protegido con `pcall`."
4. "Cómo se trabaja": el punto de las traducciones pasa a: "Cada addon tiene sus `Locales/enUS.lua` y
   `Locales/esES.lua` con las mismas claves. Los módulos de curación y tanque caen en los textos del núcleo si les
   falta una clave, y no pueden repetir una del núcleo (lo comprueba check.lua)." Añadir: "Un módulo solo usa el
   núcleo (`ns.Core`, los servicios de `Arsilus.SHARED_NAMES`), nunca otro módulo; check.lua lo comprueba en el
   código y en las pruebas (`tests/core`, `tests/healing`, `tests/tank`, `tests/bags`)." El de la release: "Subir
   la versión = las cinco TOC + `Arsilus/Core/Init.lua` + notas."
5. "Instalar en el juego" entero:

```markdown
## Instalar en el juego

- En `AddOns` van cinco carpetas, **copias** (no enlaces al repo): `Arsilus`, `Arsilus_Healing`, `Arsilus_Tank`,
  `Arsilus_Bags` y `Healsilus` (la de transición). Los cambios del repo no llegan solos al juego.
- Para instalar: copia de seguridad de las carpetas instaladas y luego, por cada una,
  `robocopy <repo>\<carpeta> "<AddOns>\<carpeta>" /MIR`.
- Con el juego abierto basta `/reload` si no hay ficheros nuevos en ningún TOC; si los hay, cerrar y abrir el juego.
- Datos guardados: `ArsilusDB` (núcleo, perfiles con un apartado por módulo, en `WTF\Account\*\SavedVariables\Arsilus.lua`),
  `ArsilusBagsDB` (bolsas, `Arsilus_Bags.lua`) y `HealsilusDB` (lo que había, solo se lee para el traspaso; `Healsilus.lua`).
- Volver al enlace con el repo: `powershell -File tools/link-addon.ps1` (crea las cinco junctions; antes, borrar las copias).
```

6. "Estado actual": sustituir las dos cabeceras y todo lo que hay hasta "## Registro" por:

```markdown
## Estado actual (2026-12-06)

- `main` lleva los PR #5–#11 fusionados (amenaza en todas las placas, buffs en BG, clic de buff de grupo, bolsas…).
- Rework a Arsilus (núcleo + Healing, Tank, Bags + Healsilus de transición) en la rama
  `claude/arsiulus-core-rework-4daa8a`, PR contra `main`; versión 0.1.0. Plan:
  `docs/superpowers/plans/2026-12-06-arsilus-core-rework.md`.
- Pendiente: probar en el juego el apartado 42 de la checklist (traspaso, módulos e interruptor).
```

   (Si en ese momento hay algo más abierto, se añade como punto; lo de las sesiones del 2026-12-01 y 12-02 ya está
   en `main` y en el Registro.)
7. Al final de "Registro":

```markdown
### 2026-12-06 — Healsilus pasa a ser Arsilus: núcleo y tres módulos (PR del rework)

- Qué: un núcleo (`Arsilus`) y los módulos `Arsilus_Healing`, `Arsilus_Tank` y `Arsilus_Bags`, más `Healsilus`
  como addon de transición. Perfiles en `ArsilusDB` con un apartado por módulo (`Database.RegisterSection`);
  bolsas en `ArsilusBagsDB`, de la cuenta. Interruptor de cada módulo por personaje, al momento (pestaña Módulos,
  menú del minimapa, `/ars on|off`). `/ars`, `/arsilus` y `/hs`. Release 0.1.0, un zip con cinco carpetas.
- Traspaso: la primera vez, el núcleo copia personajes, minimapa y depuración de `HealsilusDB`; cada módulo trae su
  parte la primera vez que se carga (aunque sea otro día). `HealsilusDB` nunca se cambia. Probado de punta a punta
  con cuentas de las versiones 6 y 8 (`tests/core/test_handover_flow.lua`).
- Instalación: el fichero `Healsilus_Bags.lua` de `WTF` se renombra a mano a `Arsilus_Bags.lua` con la variable
  `ArsilusBagsDB` (las bolsas nunca salieron en una release).
- Pendiente: apartado 42 de la checklist en el juego.
```

- [ ] **Step 3: `docs/releases/v0.1.0.md`**

```markdown
Primera beta de **Arsilus**, la continuación de Healsilus: ahora es un núcleo con tres módulos que puedes encender
y apagar por separado.

> ⚠️ **Beta.** Las pruebas offline y los checks estáticos pasan. Si algo falla, abre un issue con la salida de `/ars diag`.

## Novedades desde Healsilus v0.0.5

### Un núcleo y tres módulos
- **Arsilus** (el núcleo): la ventana de opciones, los perfiles, el botón del minimapa, los comandos y el
  diagnóstico.
- **Arsilus_Healing**: los marcos de curación con click-casting de siempre.
- **Arsilus_Tank**: la pestaña Aggro: tu % de amenaza, el % de vida y a quién pega cada enemigo en las placas.
- **Arsilus_Bags**: las bolsas, que ya no son un addon aparte de Healsilus sino un módulo más.
- En la ventana, las pestañas van agrupadas por módulo: Curación, Tanque, Bolsas y General.

### Encender y apagar cada módulo al momento
- Pestaña **Módulos** (grupo General): un interruptor por módulo. Se aplica al instante, sin `/reload`, y se
  guarda por personaje.
- También desde el **clic derecho del botón del minimapa** (un menú con los módulos; el icono sale en gris si todos
  están apagados) y con `/ars on healing`, `/ars off tank`, `/ars off bags`…
- En combate, la curación y las bolsas esperan a salir de combate para cambiar. El tanque cambia al momento.
- Sustituye al antiguo "Desactivar Healsilus": si lo tenías desactivado en algún personaje, ahí la curación queda
  apagada.

### Comandos
- `/ars` y `/arsilus`. `/hs` sigue funcionando.

### Tu configuración se traspasa sola
- La primera vez que entras con Arsilus se traen tus perfiles, estilos, plantillas, posiciones de los bloques,
  placas, el botón del minimapa y quién tenía Healsilus desactivado. Healsilus no se borra: si algo no te gusta,
  puedes volver a la versión anterior.
- La carpeta `Healsilus` del zip solo sirve para ese traspaso, que es de toda la cuenta. Cuando hayas entrado una
  vez con todos los módulos que uses activados en la lista de AddOns, puedes quitarla. Un módulo que se active por
  primera vez sin ella empieza con su configuración de serie.
- Los perfiles exportados con Healsilus se pueden seguir importando.

## Instalación
1. Descarga `Arsilus-0.1.0.zip`.
2. **Con el juego cerrado**, descomprímelo en `World of Warcraft\_forever_\Interface\AddOns`. Deben quedar
   `Arsilus`, `Arsilus_Healing`, `Arsilus_Tank`, `Arsilus_Bags` y `Healsilus`.
3. Si tenías `AddOns\Healsilus_Bags`, bórrala.
4. Abre el juego y escribe `/ars`.

## Pendiente de comprobar en el juego
Toda la lista está en [docs/testing/in-game-checklist.md](https://github.com/jotagalindo/arsilus/blob/v0.1.0/docs/testing/in-game-checklist.md). Para esta versión, el apartado 42.
```

- [ ] **Step 4: Checklist**

1. En los apartados que siguen vigentes, `/hs` → `/ars` (los comandos viejos siguen funcionando, pero la
   checklist usa los nuevos) y "Healsilus" → "Arsilus" donde nombra el addon, no el estilo de serie "Healsilus".
2. En el apartado 13, las dos últimas casillas (desactivar desde el minimapa y "Activar Healsilus") pasan a decir
   que ahora va en el apartado 42.
3. En el 40, "Healsilus Bags" → "Arsilus Bags" y la primera casilla: "La primera vez, tras cerrar y abrir el juego:
   "Arsilus Bags" sale en la lista de AddOns y se activa sin errores."
4. Al final (el 41 es el repaso de rendimiento):

```markdown
## 42. Arsilus: núcleo, módulos y traspaso desde Healsilus
- [ ] Tras instalar (con el juego cerrado): en la lista de AddOns salen Arsilus, Arsilus Healing, Arsilus Tank, Arsilus Bags y Healsilus (Arsilus), todos activados y sin errores.
- [ ] Al entrar: los bloques de curación están donde los tenías, con tus clics, tu estilo y tus plantillas; las placas con tus textos de Aggro (también "encima del nivel" con fondo); las bolsas con tus apartados a mano y tus otros personajes.
- [ ] `/ars diag`: una línea por módulo ("Module Healing: on"…), "Settings brought over from HealsilusDB · modules done: healing, tank" y ningún error.
- [ ] `/ars`, `/arsilus` y `/hs` abren la ventana. Barra lateral: Curación (siete pestañas), Tanque (Aggro), Bolsas y General (Módulos y Perfiles), cada grupo con su título.
- [ ] Pestaña Módulos: desmarcar Curación quita los bloques y vuelven los marcos de Blizzard al momento; marcarla los devuelve. Tras `/reload` sigue como lo dejaste; en otro personaje no cambia.
- [ ] Desmarcar Tanque: desaparecen los textos de las placas al momento (también en combate); marcarlo los devuelve.
- [ ] Desmarcar Bolsas: se cierran nuestras bolsas, la B abre las de Blizzard y el banquero el banco de Blizzard; los tooltips ya no cuentan. `/ars bags` dice que están apagadas. Marcarlas las devuelve.
- [ ] En combate, apagar Curación o Bolsas avisa "It will apply when combat ends." / "Se aplicará al salir de combate." y se aplica al salir, sin "acción bloqueada".
- [ ] Clic derecho en el botón del minimapa: menú con los tres módulos marcados; desmarcar uno lo apaga. Con los tres apagados, el icono sale en gris.
- [ ] `/ars off tank` y `/ars on tank` hacen lo mismo; `/ars off nada` dice qué módulos hay.
- [ ] Desactivar Arsilus Tank en la lista de AddOns y entrar: no sale el grupo Tanque ni su línea en `/ars diag`; lo demás funciona. Volver a activarlo: vuelve con tus textos.
- [ ] Lo mismo con Arsilus Bags: sin él, la B abre las bolsas de Blizzard, no sale el grupo Bolsas y `/ars bags` dice qué comandos hay. Al volver a activarlo siguen tus apartados a mano y tus otros personajes.
- [ ] Importar un perfil exportado con Healsilus (texto que empieza por `HS2:`) en Perfiles: se importa entero (curación y placas).
- [ ] Quitar la carpeta `Healsilus` y entrar: todo sigue igual.
```

(Los textos citados son los de `L.MODULE_AFTER_COMBAT`, `L.DIAG_MODULE` y `L.DIAG_HANDOVER` de la tarea 9; con el
cliente en español salen sus versiones de `esES.lua`.)

- [ ] **Step 5: Comprobar y commit**

Run: `luajit tools/check.lua` y `grep -rn "/hs \|Healsilus_Bags\|healsilus-dev\|Healsilus-" README.md CLAUDE.md docs/releases/v0.1.0.md`
Expected: `check: OK`; el grep solo devuelve las menciones a propósito (`/hs` como alias en README, CLAUDE.md y las
notas; `Healsilus_Bags` en las instrucciones de borrar la carpeta vieja; ninguna de `healsilus-dev`).

```bash
git add README.md CLAUDE.md docs/releases/v0.1.0.md docs/testing/in-game-checklist.md
git commit -m "Docs: Arsilus en el README y CLAUDE.md, notas de la 0.1.0 y apartado 42 de la checklist

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

### Task 18: Pull request con el CI en verde

**Files:** ninguno nuevo.

- [ ] **Step 1: Todo en verde en local**

```bash
luajit tools/check.lua
luajit tests/run.lua
docker build -t arsilus-dev tools
docker run --rm -v "$PWD:/addon" arsilus-dev luajit tests/run.lua
docker run --rm -v "$PWD:/addon" arsilus-dev shellcheck tools/package.sh
docker run --rm -v "$PWD:/addon" arsilus-dev sh tools/package.sh
git status --short
```

Expected: `check: OK` (en local: dentro de Docker, desde un worktree, `git ls-files` no funciona y el script
falla a propósito desde la tarea 15; el CI lo pasa en Linux con un clon normal), la suite sin fallos en local y en
Docker (en Docker con las cuatro pruebas del empaquetado ejecutándose, no saltadas),
shellcheck sin avisos, `dist/Arsilus-0.1.0.zip` creado y el árbol limpio (`dist/` está en `.gitignore`; si no,
añadirlo en un commit aparte).

- [ ] **Step 2: Revisión del diff entero antes de abrir la PR**

```bash
git diff --stat origin/main...HEAD
git log --oneline origin/main..HEAD
```

Leer el diff por módulo (`git diff origin/main...HEAD -- Arsilus`, luego `Arsilus_Healing`, `Arsilus_Tank`,
`Arsilus_Bags`, `Healsilus`, `tests`, `tools`) buscando: código repetido entre núcleo y módulos, `TODO`, prints de
depuración, nombres abreviados, comentarios que aún digan "Healsilus" donde ya es Arsilus (salvo el estilo de serie
y los nombres de marcos que el spec deja), y cualquier `pcall` que se trague un error sin `RecordError`. Corregir
lo que salga en commits pequeños, con su prueba si cambia comportamiento.

- [ ] **Step 3: Subir la rama y abrir la PR**

```bash
git push -u origin claude/arsiulus-core-rework-4daa8a
gh pr create --base main --title "Arsilus 0.1.0 beta: núcleo y módulos de curación, tanque y bolsas" --body-file - <<'EOF'
Splits Healsilus into the Arsilus core and its healing, tank and bags modules, with a per-character module switch.

## Qué cambia
- **Arsilus** (núcleo): ventana agrupada por módulo, pestaña Módulos, perfiles con un apartado por módulo, minimapa con menú de módulos, `/ars`, `/arsilus` y `/hs`, `/ars diag` con una línea por módulo.
- **Arsilus_Healing**, **Arsilus_Tank** y **Arsilus_Bags**: lo que había, cada uno con su carpeta, su TOC, sus textos y su interruptor (al momento, guardado por personaje; curación y bolsas esperan a salir de combate).
- **Healsilus** (transición): solo carga `HealsilusDB` para el traspaso.

## Traspaso
- La primera vez, el núcleo trae personajes, minimapa y depuración; cada módulo trae su parte la primera vez que se carga. `HealsilusDB` nunca se cambia.
- Los perfiles exportados con Healsilus (`HS2:`) se siguen importando.

## Pruebas
- `luajit tools/check.lua` y `luajit tests/run.lua` en verde, con pruebas nuevas del traspaso de punta a punta (cuentas de las versiones 6 y 8), de los cinco addons cargados y arrancados juntos, del interruptor de cada módulo y del empaquetado.
- `check.lua` comprueba además la misma versión en todas las TOC y que ningún módulo use otro.
- Pendiente en el juego: apartado 42 de la checklist.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
gh pr checks --watch
```

Expected: la URL de la PR y todos los checks en verde. Si el CI falla, leer el log (`gh run view --log-failed`),
reproducirlo en local con la imagen, corregirlo con su prueba y volver a subir.

- [ ] **Step 4: Fusionar cuando el usuario lo diga**

El auto-merge está desactivado y la fusión la decide el usuario (CLAUDE.md). Con su visto bueno:

```bash
gh pr merge --squash
git fetch origin
gh run list --workflow release.yml --limit 1
gh run watch "$(gh run list --workflow release.yml --limit 1 --json databaseId --jq '.[0].databaseId')"
gh release view v0.1.0 --json tagName,isPrerelease,assets --jq '{tag: .tagName, prerelease: .isPrerelease, assets: [.assets[].name]}'
```

Expected: PR fusionada; el workflow de release termina bien y `v0.1.0` es *prerelease* con `Arsilus-0.1.0.zip`.

### Task 19: Renombrar el repositorio a `jotagalindo/arsilus`

**Files:** ninguno (cambia GitHub y la configuración de git local).

- [ ] **Step 1: Renombrar**

```bash
gh repo rename arsilus --repo jotagalindo/healsilus --yes
git remote set-url origin https://github.com/jotagalindo/arsilus.git
git fetch origin
gh repo view jotagalindo/arsilus --json name,url --jq '.name + " " + .url'
```

Expected: `arsilus https://github.com/jotagalindo/arsilus`. GitHub redirige el nombre viejo (enlaces de releases
anteriores, clones con la URL vieja), así que nada de lo publicado se rompe.

- [ ] **Step 2: Comprobar los enlaces del README y del badge**

```bash
gh run list --repo jotagalindo/arsilus --limit 3
curl -sI https://github.com/jotagalindo/arsilus/actions/workflows/ci.yml/badge.svg | head -1
```

Expected: las ejecuciones de antes del cambio de nombre siguen listadas y el badge responde `HTTP/2 200`.

- [ ] **Step 3: El checkout principal**

El checkout principal (`C:\Users\Jonás\Documents\Personal\repos\healsilus`) comparte la configuración de git con
este worktree: el `set-url` del Step 1 ya vale para él (`git -C C:/Users/Jonás/Documents/Personal/repos/healsilus remote -v`
lo confirma). La carpeta local se queda con su nombre: renombrarla rompería los worktrees de las sesiones abiertas.

### Task 20: Instalar la 0.1.0 en el juego

**Files:** ninguno del repositorio (el juego: `Interface\AddOns` y `WTF`).

Rutas: `$game = "C:\Program Files (x86)\World of Warcraft\_forever_"`, `$addons = "$game\Interface\AddOns"`. Todo
con el **juego cerrado** (al salir, el cliente escribe los datos guardados y pisaría el cambio del Step 4).

- [ ] **Step 1: ¿Se ha tocado la copia instalada después de la tarea 2?**

En la tarea 2 (Step 3) la rama se igualó con la copia del juego. Si durante el rework se instaló algún arreglo en el
juego, ese cambio no está en la 0.1.0 y se perdería al sustituirla:

```powershell
$since = [datetime](git log claude/arsiulus-core-rework-4daa8a -1 --format=%cI --grep "^Pasada de rendimiento")
Get-ChildItem -Recurse -File "$addons\Healsilus", "$addons\Healsilus_Bags" |
  Where-Object { $_.LastWriteTime -gt $since } |
  Select-Object FullName, LastWriteTime
```

Expected: ninguna fila. Si sale alguna, es un arreglo instalado después: llevarlo a Arsilus antes de seguir, en una
rama nueva desde `origin/main` con su prueba y su PR (formato de la tarea 18), publicar la 0.1.1 con los mismos
pasos de la tarea 18 e instalar esa versión en lugar de la 0.1.0.

- [ ] **Step 2: Copias de seguridad**

```powershell
$stamp = "2026-12-06-arsilus"
Copy-Item -Recurse "$addons\Healsilus" "$game\Interface\Healsilus-backup-$stamp"
Copy-Item -Recurse "$addons\Healsilus_Bags" "$game\Interface\Healsilus_Bags-backup-$stamp"
Get-ChildItem "$game\WTF\Account\*\SavedVariables\Healsilus*.lua" | ForEach-Object {
  Copy-Item $_.FullName "$($_.FullName).backup-$stamp"
}
Get-ChildItem "$game\Interface\*-backup-$stamp", "$game\WTF\Account\*\SavedVariables\*.backup-$stamp"
```

Expected: las dos carpetas de copia y una copia de `Healsilus.lua` y `Healsilus_Bags.lua` por cuenta.

- [ ] **Step 3: Instalar las cinco carpetas**

```powershell
gh release download v0.1.0 --repo jotagalindo/arsilus --pattern "Arsilus-0.1.0.zip" --dir $env:TEMP --clobber
$unpacked = Join-Path $env:TEMP "Arsilus-0.1.0"
Expand-Archive -Force (Join-Path $env:TEMP "Arsilus-0.1.0.zip") $unpacked
foreach ($addon in @("Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags")) {
  robocopy (Join-Path $unpacked $addon) (Join-Path $addons $addon) /MIR /NJH /NJS /NDL
}
Remove-Item -Recurse -Force "$addons\Healsilus_Bags"
Get-ChildItem $addons -Directory | Where-Object { $_.Name -match "silus" } | Select-Object Name
```

Expected: `Arsilus`, `Arsilus_Bags`, `Arsilus_Healing`, `Arsilus_Tank` y `Healsilus` (y `Richarsilus`, que es otro
addon del usuario y no se toca). `AddOns\Healsilus` ahora solo tiene `Healsilus.toc` y `Handover.lua`.
(`robocopy` devuelve 1 cuando copia ficheros: no es un error.)

- [ ] **Step 4: Los datos guardados de las bolsas**

Las bolsas nunca salieron en una release: el traspaso no las cubre y su fichero se renombra a mano.

```powershell
foreach ($file in Get-ChildItem "$game\WTF\Account\*\SavedVariables\Healsilus_Bags.lua") {
  $target = Join-Path $file.DirectoryName "Arsilus_Bags.lua"
  $text = [System.IO.File]::ReadAllText($file.FullName)
  if ($text -notmatch "^HealsilusBagsDB = ") {
    throw "$($file.FullName) does not start with HealsilusBagsDB"
  }
  $renamed = [regex]::Replace($text, "^HealsilusBagsDB = ", "ArsilusBagsDB = ")
  [System.IO.File]::WriteAllText($target, $renamed, (New-Object System.Text.UTF8Encoding($false)))
  Remove-Item $file.FullName
  Get-Content $target -TotalCount 1
}
```

Expected: por cada cuenta, la primera línea de `Arsilus_Bags.lua` es `ArsilusBagsDB = {`. Se escribe en UTF-8 sin
BOM, como lo escribe el cliente. `Healsilus.lua` (con `HealsilusDB`) se queda tal cual: lo lee el traspaso.

- [ ] **Step 5: Avisar al usuario**

Decirle que abra el juego (arranque completo, no `/reload`: hay addons y ficheros nuevos), que la primera vez el
traspaso trae su configuración, y que siga el apartado 42 de la checklist. Incluir las rutas de las copias de
seguridad del Step 2 por si hay que volver atrás: con el juego cerrado, borrar las cinco carpetas nuevas, devolver
`Healsilus-backup-2026-12-06-arsilus` y `Healsilus_Bags-backup-2026-12-06-arsilus` a `AddOns` con su nombre y
restaurar los `.backup-2026-12-06-arsilus` de `WTF` (borrando `Arsilus.lua` y `Arsilus_Bags.lua`).

- [ ] **Step 6: Estado en CLAUDE.md**

En `CLAUDE.md`, "Estado actual": `main` = v0.1.0 publicada, instalada en el juego el día de hoy desde el zip de la
release, copias de seguridad con las rutas del Step 2, y pendiente el apartado 42. En una rama nueva desde
`origin/main` (`claude/arsilus-installed`), commit `docs: estado tras instalar Arsilus 0.1.0` y PR con el mismo
formato de la tarea 18.
