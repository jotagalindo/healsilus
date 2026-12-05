# Healsilus Bags — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un addon aparte, `Healsilus_Bags`, que sustituye las bolsas y el banco de Blizzard por una ventana al estilo de Healsilus con apartados por tipo de objeto, buscador, otros personajes y recuentos en los tooltips.

**Architecture:** Carpeta `Healsilus_Bags/` en la raíz del repo, con su TOC (`## Dependencies: Healsilus`). Usa el núcleo de Healsilus por el global `Healsilus` (tema y controles, cola de combate, errores, opciones). La lógica (`Core/`) es pura y se prueba fuera del juego; los marcos (`Frames/`, `UI/`) se prueban con marcos falsos (`tests/lib/fake_frames.lua`) en un mundo falso de bolsas (`tests/lib/bags_world.lua`). Los botones de objeto son los de Blizzard (`ContainerFrameItemButtonTemplate`), colgados de un marco por bolsa con el número de bolsa como ID, como Bagnon. Las ventanas de bolsa de Blizzard siguen funcionando dentro de un marco oculto y la nuestra copia su estado abierta/cerrada con `hooksecurefunc`.

**Tech Stack:** Lua 5.1 (WoW Forever, `## Interface: 16001`), LuaJIT 2.1 para pruebas y comprobaciones, sh y PowerShell para empaquetar e instalar.

**Spec:** [docs/superpowers/specs/2026-12-03-healsilus-bags-design.md](../specs/2026-12-03-healsilus-bags-design.md)

---

## Convenciones (léelas antes de cada tarea)

1. **Estilo:** 2 espacios, comentario de cabecera en español en cada fichero, comentarios en español, identificadores en inglés. Sin abreviaturas (`buf`, `len`, `cnt`, `tmp`, `val`, `idx`: `tools/check.lua` las rechaza). Cada fichero del módulo empieza con `local _, ns = ...` (o `local addonName, ns = ...`).
2. **Globales:** el módulo solo escribe `HealsilusBagsDB`. Los marcos con nombre (`HealsilusBagsFrame`, `HealsilusBankFrame`, `HealsilusBagsItemN`) los crea el cliente, no cuentan.
3. **Traducciones:** toda clave `L.X` usada en el módulo está en `Healsilus_Bags/Locales/enUS.lua` y en `esES.lua` (se crean completas en la tarea 2).
4. **TOC:** cada fichero nuevo del módulo se añade a `Healsilus_Bags/Healsilus_Bags.toc` en el orden de la lista final (más abajo). Un fichero del TOC que aún no existe hace fallar `tools/check.lua`, así que cada tarea añade solo los suyos.
5. **Pruebas:** cada `tests/bags/test_*.lua` nuevo se añade a `TEST_FILES` de `tests/run.lua`.
6. **Combate:** en combate no se crean botones ni se mueven; se repintan donde están y se reordena al salir (`Core.CombatQueue:Run`).
7. **Contaminación (taint):** nunca escribir en un botón de objeto un campo que lea la plantilla de Blizzard para saber la bolsa (`bagID`): la bolsa sale del ID del marco padre. Nuestros campos llevan el prefijo `healsilus`.
8. **Bloques de fichero completo:** en este plan, un bloque de código precedido de `<!-- file: ruta -->` es el contenido completo de ese fichero.
9. **Verificación de cada tarea** (desde la raíz del repo, antes del commit):

```powershell
luajit tests/run.lua
```

```powershell
luajit tools/check.lua
```

10. **Commits** en inglés, terminados en `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Mapa de ficheros

Núcleo de Healsilus (tres puntos de enganche):

- Modificar `UI/Config.lua`: `RegisterTab(key, label, build, refresh, icon)` crea la pestaña al momento si la ventana ya existe (`Config:BuildTab`).
- Modificar `Core/Commands.lua`: `ns.Commands.Register(name, handler, help)`.
- Modificar `Core/Diagnostics.lua`: `ns.Diagnostics.AddLines(provider)` y `Diagnostics:RunProviders()`.

Infraestructura:

- Modificar `tests/lib/loader.lua`: `Load(environment, files, ns, addonName)` y `TocFiles` con la carpeta del TOC.
- Crear `tests/lib/fake_frames.lua`, `tests/lib/bags_world.lua`.
- Modificar `tools/check.lua` (los dos addons), `tests/run.lua`.
- Modificar `tools/package.sh`, `tools/package.ps1`, `tools/link-addon.ps1`, `tests/test_package.lua`, `tools/icons/build.py`; crear `tools/icons/bags.svg`.

Módulo `Healsilus_Bags/` (orden del TOC):

| Fichero | Responsabilidad |
| --- | --- |
| `Core/Init.lua` | `ns` del módulo, `ns.Core` (= global `Healsilus`), `RecordError`, `Print`, `Protect` |
| `Locales/enUS.lua`, `Locales/esES.lua` | textos |
| `Core/Categories.lua` | a qué apartado va cada objeto; cambios a mano |
| `Core/Database.lua` | `HealsilusBagsDB` normalizado |
| `Core/Inventory.lua` | IDs de bolsas y banco, lectura de huecos, apartados ordenados, objetos guardados |
| `Core/CharacterStore.lua` | lo que tiene cada personaje; recuentos por objeto |
| `Core/Search.lua` | coincidencias del buscador |
| `Frames/TooltipCounts.lua` | líneas de recuento en los tooltips de objeto |
| `Frames/ItemButton.lua` | botón de Blizzard con nuestro estilo, botón de solo lectura |
| `Frames/BagWindow.lua` | ventanas de bolsas y banco: reparto, cabecera, pie, menús |
| `Frames/BlizzardBags.lua` | sustituye las bolsas y el banco de Blizzard |
| `UI/TabBags.lua` | pestaña "Bolsas" de las opciones |
| `Core/Bootstrap.lua` | eventos, guardado, comando `/hs bags`, línea de `/hs diag` |

Pruebas del módulo en `tests/bags/`: `test_init.lua`, `test_categories.lua`, `test_database.lua`, `test_inventory.lua`, `test_character_store.lua`, `test_search.lua`, `test_tooltip_counts.lua`, `test_item_button.lua`, `test_bag_window.lua`, `test_blizzard_bags.lua`, `test_tab_bags.lua`, `test_bootstrap.lua`.

Nota sobre el spec: la clave de cada personaje es la de Healsilus (`ns.CharacterKey()`, "Nombre-Reino"), no "Reino-Nombre"; el nombre que se muestra es lo que va antes del guion. La base de datos va en su propio `Core/Database.lua` en vez de en `Core/Init.lua`.

---

## Task 1: Puntos de enganche en el núcleo

**Files:**
- Modify: `UI/Config.lua:58-61` (`RegisterTab`) y `UI/Config.lua:142-179` (`Build`)
- Modify: `Core/Commands.lua`
- Modify: `Core/Diagnostics.lua:115-160` (`Run`)
- Test: `tests/test_config.lua`, `tests/test_diagnostics_commands.lua`

- [ ] **Step 1: Pruebas que fallan**

En `tests/test_config.lua`, dentro de `describe("Config", ...)`, después de "builds the themed window with one sidebar tab per registered tab":

```lua
  it("builds a tab registered after the window already exists, with the icon it brings", function()
    local ns, environment = LoadConfig()
    environment.CreateFrame = function()
      return Stubs.NewMock()
    end
    environment.UIParent = Stubs.NewMock()
    environment.UISpecialFrames = {}
    ns.Headers = {
      IsEnabled = function()
        return true
      end,
    }
    local icons = {}
    local originalSidebarTab = ns.Widgets.SidebarTab
    ns.Widgets.SidebarTab = function(parent, text, icon, ...)
      icons[text] = icon
      return originalSidebarTab(parent, text, icon, ...)
    end
    ns.Config:RegisterTab("clicks", "Clicks", function() end)
    ns.Config:Build()
    local builtPanel = nil
    ns.Config:RegisterTab("bags", "Bags", function(panel)
      builtPanel = panel
    end, nil, "Interface\\AddOns\\Healsilus_Bags\\Media\\Bags")
    assertTrue(builtPanel ~= nil, "the late tab is built at once")
    assertEquals(ns.Config.tabOrder, { "clicks", "bags" })
    assertEquals(icons.Bags, "Interface\\AddOns\\Healsilus_Bags\\Media\\Bags")
    assertEquals(icons.Clicks, "Interface\\AddOns\\Healsilus\\Media\\Icons\\clicks")
    ns.Config:SelectTab("bags")
    assertTrue(ns.Config.tabs.bags.button.selected)
    assertEquals(ns.Config.tabs.clicks.button.selected, false)
  end)
```

En `tests/test_diagnostics_commands.lua`, en el `describe` de los comandos (después de "prints the help for unknown commands"):

```lua
  it("runs commands registered by modules and lists their help after the core help", function()
    local ns, environment = LoadTools()
    local received = {}
    ns.Commands.Register("bags", function(argument)
      received[#received + 1] = argument
    end, "/hs bags (open or close the bags)")
    environment.SlashCmdList.HEALSILUS("bags")
    environment.SlashCmdList.HEALSILUS("BAGS bank")
    assertEquals(received, { "", "bank" })
    environment.SlashCmdList.HEALSILUS("nothing")
    local printed = environment.__state.printed
    assertTrue(string.find(printed[#printed - 1], "/hs diag", 1, true) ~= nil)
    assertTrue(string.find(printed[#printed], "/hs bags (open or close the bags)", 1, true) ~= nil)
  end)

  it("records a failing module command instead of breaking /hs", function()
    local ns, environment = LoadTools()
    ns.Commands.Register("bags", function()
      error("broken")
    end, "help")
    environment.SlashCmdList.HEALSILUS("bags")
    assertEquals(#ns.Diagnostics.errors, 1)
    assertEquals(ns.Diagnostics.errors[1].context, "Command:bags")
  end)
```

Y en el `describe("Diagnostics", ...)`:

```lua
  it("prints the lines of module diagnostics and records a module that fails", function()
    local ns, environment = LoadTools()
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
```

- [ ] **Step 2: Comprobar que fallan**

Run: `luajit tests/run.lua`
Expected: FAIL en las tres pruebas nuevas ("attempt to index field 'Commands'", "attempt to call field 'AddLines'", la pestaña tardía sin construir).

- [ ] **Step 3: `UI/Config.lua`**

Sustituir `Config:RegisterTab` por:

```lua
-- icon (opcional): textura de la pestaña; sin él se usa el de Media/Icons con su clave. Si la ventana
-- ya está construida (un módulo que carga más tarde), la pestaña se crea al momento.
function Config:RegisterTab(key, label, build, refresh, icon)
  self.tabs[key] = { key = key, label = label, build = build, refresh = refresh, icon = icon }
  self.tabOrder[#self.tabOrder + 1] = key
  if self.built then
    self:BuildTab(key, #self.tabOrder)
  end
end
```

Añadir, justo antes de `function Config:Build()`:

```lua
-- Botón de la barra lateral y panel de una pestaña, en su fila (position: su puesto en tabOrder).
function Config:BuildTab(key, position)
  local tab = self.tabs[key]
  local icon = tab.icon or self.TAB_ICONS[key] or ns.MEDIA_PATH .. "Icons\\frames"
  tab.button = Widgets.SidebarTab(self.sidebar, tab.label, icon, SIDEBAR_WIDTH - 16, function()
    Config:SelectTab(key)
  end)
  tab.button:SetPoint("TOPLEFT", self.sidebar, "TOPLEFT", 8, TABS_TOP - (position - 1) * (TAB_HEIGHT + TAB_GAP))
  tab.panel = CreateFrame("Frame", nil, self.content)
  tab.panel:SetAllPoints(self.content)
  tab.panel:Hide()
  tab.build(tab.panel)
end
```

Y en `Config:Build()` cambiar el bloque desde `local sidebar = BuildSidebar(frame)` hasta el final del bucle `for` por:

```lua
  self.sidebar = BuildSidebar(frame)
  self:BuildHeader(frame)
  self.content = self:BuildCard(frame)
  for position, key in ipairs(self.tabOrder) do
    self:BuildTab(key, position)
  end
```

- [ ] **Step 4: `Core/Commands.lua`**

Cabecera:

```lua
-- Comandos: /hs (configuración), /hs diag, /hs debug, /hs lock, /hs move, /hs toggle, /hs preview N,
-- /hs minimap, y los que añadan los módulos con ns.Commands.Register (Healsilus Bags: /hs bags).
```

Después de `local MAX_PREVIEW = 40`:

```lua
-- Comandos de los módulos: nombre en minúsculas → función(argumento). Los del núcleo mandan.
local Commands = { handlers = {}, help = {} }
ns.Commands = Commands

-- help: línea que sale en la ayuda de /hs, después de la del núcleo.
function Commands.Register(name, handler, help)
  local key = string.lower(name)
  if not Commands.handlers[key] and help then
    Commands.help[#Commands.help + 1] = help
  end
  Commands.handlers[key] = handler
end
```

Y la rama `else` de `HandleCommand`:

```lua
  else
    local handler = Commands.handlers[command]
    if handler then
      local ok, failure = pcall(handler, argument)
      if not ok then
        ns.RecordError("Command:" .. command, failure)
      end
    else
      ns.Print(L.HELP)
      for _, line in ipairs(Commands.help) do
        ns.Print(line)
      end
    end
  end
```

- [ ] **Step 5: `Core/Diagnostics.lua`**

Antes de `function Diagnostics:Run()`:

```lua
-- Líneas de los módulos (Healsilus Bags): cada función devuelve una lista de textos. Si una falla, se
-- anota y el resto de /hs diag sigue.
Diagnostics.providers = {}

function Diagnostics.AddLines(provider)
  Diagnostics.providers[#Diagnostics.providers + 1] = provider
end

function Diagnostics:RunProviders()
  for _, provider in ipairs(self.providers) do
    local ok, lines = pcall(provider)
    if not ok then
      ns.RecordError("Diagnostics:module", lines)
    elseif type(lines) == "table" then
      for _, line in ipairs(lines) do
        ns.Print(line)
      end
    end
  end
end
```

En `Diagnostics:Run()`, justo después del bloque `if ns.Styles then ... end` (antes de `if #ns.Database.fixes > 0`):

```lua
  self:RunProviders()
```

- [ ] **Step 6: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 7: Commit**

```bash
git add UI/Config.lua Core/Commands.lua Core/Diagnostics.lua tests/test_config.lua tests/test_diagnostics_commands.lua
git commit -m "feat: let modules add settings tabs, /hs commands and diag lines"
```


## Task 2: Esqueleto del módulo, mundo de pruebas y comprobaciones

**Files:**
- Modify: `tests/lib/loader.lua`
- Create: `tests/lib/fake_frames.lua`, `tests/lib/bags_world.lua`
- Create: `Healsilus_Bags/Healsilus_Bags.toc`, `Healsilus_Bags/Core/Init.lua`, `Healsilus_Bags/Locales/enUS.lua`, `Healsilus_Bags/Locales/esES.lua`
- Modify: `tools/check.lua` (los dos addons), `tests/run.lua`
- Test: `tests/bags/test_init.lua`

- [ ] **Step 1: El cargador de pruebas admite otro addon**

En `tests/lib/loader.lua`, cabecera y las dos funciones:

```lua
-- Carga ficheros de un addon en un entorno falso, pasando (nombre del addon, ns) como hace el cliente.
local Loader = {}

-- rawget: en un entorno permisivo cualquier global ausente devuelve un objeto falso.
-- addonName: "Healsilus" si no se dice otro (el módulo de bolsas pasa "Healsilus_Bags").
function Loader.Load(environment, files, ns, addonName)
  ns = ns or rawget(environment, "__ns") or {}
  environment.__ns = ns
  for _, path in ipairs(files) do
    local chunk, loadError = loadfile(path)
    if not chunk then
      error(loadError, 2)
    end
    setfenv(chunk, environment)
    chunk(addonName or "Healsilus", ns)
  end
  return ns
end

-- Lista de ficheros del TOC con barras normales, en orden de carga, con la carpeta del TOC delante
-- ("Healsilus_Bags/Core/Init.lua" para el TOC del módulo).
function Loader.TocFiles(tocPath)
  tocPath = tocPath or "Healsilus.toc"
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
```

- [ ] **Step 2: Marcos falsos**

<!-- file: tests/lib/fake_frames.lua -->
```lua
-- Marcos falsos para las pruebas del módulo de bolsas: recuerdan puntos, tamaño, texto, textura,
-- visibilidad, padre, ID, scripts y eventos. Show y Hide lanzan OnShow y OnHide como en el juego, y
-- SetText de una caja de texto lanza OnTextChanged. Cualquier otro método (nombre en PascalCase)
-- existe y no hace nada; un campo que nadie ha puesto vale nil.
local FakeFrames = {}

local Methods = {}

function Methods:SetPoint(point, relativeTo, relativePoint, x, y)
  self.points[#self.points + 1] = { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y }
end

function Methods:ClearAllPoints()
  self.points = {}
end

function Methods:SetAllPoints(target)
  self.points = { { point = "ALL", relativeTo = target } }
end

function Methods:GetPoint(index)
  local point = self.points[index or 1]
  if not point then
    return nil
  end
  return point.point, point.relativeTo, point.relativePoint, point.x, point.y
end

function Methods:SetSize(width, height)
  self.width, self.height = width, height
end

function Methods:SetWidth(width)
  self.width = width
end

function Methods:SetHeight(height)
  self.height = height
end

function Methods:GetWidth()
  return self.width
end

function Methods:GetHeight()
  return self.height
end

function Methods:RunScript(kind, ...)
  local handler = self.scripts[kind]
  if handler then
    return handler(self, ...)
  end
end

function Methods:Show()
  if not self.shown then
    self.shown = true
    self:RunScript("OnShow")
  end
end

function Methods:Hide()
  if self.shown then
    self.shown = false
    self:RunScript("OnHide")
  end
end

function Methods:SetShown(shown)
  if shown then
    self:Show()
  else
    self:Hide()
  end
end

function Methods:IsShown()
  return self.shown
end

function Methods:SetAlpha(alpha)
  self.alpha = alpha
end

function Methods:GetAlpha()
  return self.alpha
end

function Methods:SetID(id)
  self.id = id
end

function Methods:GetID()
  return self.id
end

function Methods:SetParent(parent)
  self.parent = parent
end

function Methods:GetParent()
  return self.parent
end

function Methods:GetName()
  return self.name
end

function Methods:SetScript(kind, handler)
  self.scripts[kind] = handler
end

function Methods:GetScript(kind)
  return self.scripts[kind]
end

function Methods:HookScript(kind, handler)
  local previous = self.scripts[kind]
  self.scripts[kind] = function(...)
    if previous then
      previous(...)
    end
    handler(...)
  end
end

function Methods:RegisterEvent(event)
  self.events[event] = true
end

function Methods:UnregisterEvent(event)
  self.events[event] = nil
end

function Methods:SetText(text)
  self.text = text
  if self.kind == "EditBox" then
    self:RunScript("OnTextChanged", true)
  end
end

function Methods:GetText()
  return self.text
end

function Methods:SetTexture(texture)
  self.texture = texture
end

function Methods:SetDesaturated(desaturated)
  self.desaturated = desaturated
end

function Methods:SetAttribute(name, value)
  self.attributes = self.attributes or {}
  self.attributes[name] = value
end

function Methods:GetAttribute(name)
  return self.attributes and self.attributes[name]
end

function Methods:GetFrameLevel()
  return self.frameLevel
end

function Methods:SetFrameLevel(level)
  self.frameLevel = level
end

function Methods:SetBackdropBorderColor(red, green, blue)
  self.borderColor = { red, green, blue }
end

function Methods:SetChecked(checked)
  self.checked = checked
end

function Methods:GetChecked()
  return self.checked
end

function Methods:SetValue(value)
  self.value = value
  self:RunScript("OnValueChanged", value)
end

function Methods:GetValue()
  return self.value
end

function Methods:GetStringWidth()
  return 50
end

function Methods:CreateTexture()
  return FakeFrames.New(self.state, "Texture", nil, self)
end

function Methods:CreateFontString()
  return FakeFrames.New(self.state, "FontString", nil, self)
end

-- Clic de ratón: OnClick y después PostClick, como el cliente.
function Methods:Click(mouseButton)
  self:RunScript("OnClick", mouseButton)
  self:RunScript("PostClick", mouseButton)
end

-- Enfriamiento con valores secretos (CooldownFrame_Set no los acepta; el marco sí).
function Methods:SetCooldown(start, duration)
  self.cooldown = { start, duration }
end

local function DoNothing()
  return nil
end

local Meta = {
  __index = function(_, key)
    local method = Methods[key]
    if method then
      return method
    end
    if type(key) == "string" and string.match(key, "^%u") then
      return DoNothing
    end
    return nil
  end,
}

-- state: el de wow_stubs (para que __fireEvent llegue a los marcos y los nombres sean globales).
function FakeFrames.New(state, kind, name, parent, template)
  local object = {
    state = state, kind = kind, name = name, parent = parent, template = template,
    shown = true, alpha = 1, id = 0, width = 0, height = 0, frameLevel = 1,
    points = {}, scripts = {}, events = {},
  }
  setmetatable(object, Meta)
  if template and string.find(template, "ItemButton", 1, true) then
    object.shown = false
    object.icon = FakeFrames.New(state, "Texture", nil, object)
    object.Count = FakeFrames.New(state, "FontString", nil, object)
    object.Cooldown = FakeFrames.New(state, "Cooldown", nil, object)
    object.IconBorder = FakeFrames.New(state, "Texture", nil, object)
    object.EmptyBagIcon = FakeFrames.New(state, "Texture", nil, object)
    object.NewItemTexture = FakeFrames.New(state, "Texture", nil, object)
    object.BattlepayItemTexture = FakeFrames.New(state, "Texture", nil, object)
  end
  if state then
    state.frames[#state.frames + 1] = object
    if name then
      state.environment[name] = object
    end
  end
  return object
end

return FakeFrames
```

- [ ] **Step 3: Mundo falso de bolsas**

<!-- file: tests/lib/bags_world.lua -->
```lua
-- Mundo falso para las pruebas del módulo de bolsas: carga la parte del núcleo de Healsilus que usa el
-- módulo y luego los ficheros del módulo, con bolsas y objetos de mentira, marcos falsos, menús que se
-- pueden recorrer, ventanas de bolsa de Blizzard y tooltips.
local Stubs = require("wow_stubs")
local Loader = require("loader")
local FakeFrames = require("fake_frames")

local BagsWorld = {}

BagsWorld.CORE_FILES = {
  "Core/Init.lua", "Locales/enUS.lua", "Core/Events.lua", "Core/CombatQueue.lua", "Core/Database.lua",
  "Core/StyleData.lua", "Frames/Media.lua", "UI/Widgets.lua", "UI/Config.lua", "Core/Diagnostics.lua",
  "Core/Commands.lua",
}

-- Objetos conocidos: clase 0 consumible, 2 arma, 7 comerciable, 12 misión, 15 miscelánea.
BagsWorld.ITEMS = {
  [118] = { name = "Minor Healing Potion", classID = 0, quality = 1, icon = 134830 },
  [2140] = { name = "Carving Knife", classID = 2, quality = 2, icon = 135641 },
  [2589] = { name = "Linen Cloth", classID = 7, quality = 1, icon = 132889 },
  [2725] = { name = "Green Hills of Stranglethorn - Page 1", classID = 12, quality = 1, icon = 134332 },
  [4306] = { name = "Silk Cloth", classID = 7, quality = 1, icon = 132905 },
  [5374] = { name = "Small Pocket Watch", classID = 15, quality = 0, icon = 134376 },
  [6948] = { name = "Hearthstone", classID = 15, quality = 1, icon = 134414 },
  [19019] = { name = "Thunderfury", classID = 2, quality = 5, icon = 135349 },
  [4245] = { name = "Small Silk Pack", classID = 1, quality = 1, icon = 133652 },
  [14046] = { name = "Runecloth Bag", classID = 1, quality = 1, icon = 133654 },
}

-- Hueco de inventario de cada bolsa equipada (como CharacterBag0Slot = 20 para la bolsa 1).
BagsWorld.FIRST_BAG_INVENTORY_SLOT = 20
-- Banco por pestañas de Forever: la bolsa de cada pestaña está en (Characterbanktab, pestaña) y sus
-- objetos en CharacterBankTab_1 + pestaña - 1. Aquí la primera pestaña es la bolsa 5, la primera del
-- banco de este mundo (4 bolsas equipadas; en Forever, con la de componentes, es la 6).
BagsWorld.BANK_TAB_BAG_SLOTS = -2
BagsWorld.FIRST_BANK_TAB = 5

local QUALITY_COLORS = {
  [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
  [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 },
}
BagsWorld.QUALITY_COLORS = QUALITY_COLORS

function BagsWorld.Link(itemID)
  return "|cffffffff|Hitem:" .. itemID .. "::::::::60:::::|h[" .. BagsWorld.ITEMS[itemID].name .. "]|h|r"
end

local function ItemIDFrom(item)
  if type(item) == "number" then
    return item
  end
  return tonumber(string.match(tostring(item), "item:(%d+)"))
end

-- Menú de MenuUtil que guarda sus entradas para recorrerlas en las pruebas.
local function NewMenu()
  local menu = { entries = {} }
  function menu:CreateButton(text, callback)
    local entry = NewMenu()
    entry.kind, entry.text, entry.callback = "button", text, callback
    self.entries[#self.entries + 1] = entry
    return entry
  end
  function menu:CreateRadio(text, isSelected, setSelected, data)
    local entry = { kind = "radio", text = text, isSelected = isSelected, callback = setSelected, data = data }
    self.entries[#self.entries + 1] = entry
    return entry
  end
  function menu:CreateTitle(text)
    self.entries[#self.entries + 1] = { kind = "title", text = text }
  end
  function menu:CreateDivider()
    self.entries[#self.entries + 1] = { kind = "divider" }
  end
  -- Primera entrada cuyo texto contiene text.
  function menu:Find(text)
    for _, entry in ipairs(self.entries) do
      if entry.text and string.find(entry.text, text, 1, true) then
        return entry
      end
    end
    return nil
  end
  return menu
end

local World = {}
World.__index = World

-- options: locale ("enUS" de serie).
function BagsWorld.New(options)
  options = options or {}
  local environment = Stubs.NewEnvironment({ locale = options.locale })
  local state = environment.__state
  local world = setmetatable({
    environment = environment, state = state, bags = {}, money = 12345, menus = {}, confirmations = {},
    tooltipLines = {}, bankCloses = 0, altDown = false, cooldowns = {},
    -- equipped[hueco de inventario] = { itemID, locked }; cursorItem: lo que lleva el cursor;
    -- bagActions: PutItemInBag y PickupBagFromSlot por orden ({ "put", hueco }).
    equipped = {}, cursorItem = nil, bagActions = {},
    -- Pestañas del banco: max (las que puede haber), purchased (compradas, la 1 incluida), cost de la
    -- siguiente y bags[pestaña] = { itemID, locked } con la bolsa que lleva cada una.
    bankTabs = { max = 0, purchased = 1, cost = 0, bags = {} },
  }, World)

  environment.CreateFrame = function(kind, name, parent, template)
    return FakeFrames.New(state, kind, name, parent, template)
  end
  environment.UIParent = FakeFrames.New(state, "Frame", "UIParent")
  environment.UISpecialFrames = {}
  environment.StaticPopupDialogs = {}
  environment.SlashCmdList = {}
  environment.HealsilusDB = { debug = false, minimap = { angle = 225, hide = false } }
  environment.RAID_CLASS_COLORS = {
    DRUID = { r = 1, g = 0.49, b = 0.04 }, PRIEST = { r = 1, g = 1, b = 1 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 },
  }
  environment.BACKPACK_CONTAINER = 0
  environment.NUM_BAG_SLOTS = 4
  environment.NUM_BANKBAGSLOTS = 2
  environment.NUM_CONTAINER_FRAMES = 2
  environment.GetMoney = function()
    return world.money
  end
  -- Como en Forever: el oro con iconos solo está en C_CurrencyInfo; la global de antes no existe.
  environment.GetCoinTextureString = nil
  environment.C_CurrencyInfo = {
    GetCoinTextureString = function(money)
      return tostring(money) .. "c"
    end,
  }
  environment.IsAltKeyDown = function()
    return world.altDown
  end
  environment.IsModifiedClick = function()
    return world.altDown
  end
  environment.HandleModifiedItemClick = function(link)
    world.modifiedLink = link
    return true
  end
  environment.SetItemButtonCount = function(button, count)
    button.shownCount = count
  end
  environment.SetItemButtonDesaturated = function(button, desaturated)
    button.desaturated = desaturated
  end
  environment.SetItemButtonTexture = function(button, texture)
    button.icon:SetTexture(texture)
  end
  -- Como el de Blizzard, no acepta secretos (los compararía).
  environment.CooldownFrame_Set = function(cooldown, start, duration, enable)
    assert(not Stubs.IsSecret(start) and not Stubs.IsSecret(duration), "CooldownFrame_Set compares secrets")
    cooldown.cooldownSet = { start, duration, enable }
  end
  environment.GetInventoryItemTexture = function(unit, inventorySlot)
    local equipped = unit == "player" and world.equipped[inventorySlot]
    return equipped and BagsWorld.ITEMS[equipped.itemID].icon or nil
  end
  environment.GetInventoryItemLink = function(unit, inventorySlot)
    local equipped = unit == "player" and world.equipped[inventorySlot]
    return equipped and BagsWorld.Link(equipped.itemID) or nil
  end
  environment.IsInventoryItemLocked = function(inventorySlot)
    local equipped = world.equipped[inventorySlot]
    return equipped ~= nil and equipped.locked == true
  end
  environment.CursorHasItem = function()
    return world.cursorItem ~= nil
  end
  environment.PutItemInBag = function(inventorySlot)
    world.bagActions[#world.bagActions + 1] = { "put", inventorySlot }
    return true
  end
  environment.PickupBagFromSlot = function(inventorySlot)
    world.bagActions[#world.bagActions + 1] = { "pickup", inventorySlot }
  end
  environment.Enum.BagIndex = {
    Characterbanktab = BagsWorld.BANK_TAB_BAG_SLOTS, CharacterBankTab_1 = BagsWorld.FIRST_BANK_TAB,
  }
  environment.Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
  environment.ItemLocation = {
    CreateFromBagAndSlot = function(_, bagID, slotIndex)
      return { bagID = bagID, slotIndex = slotIndex }
    end,
  }
  -- La bolsa de una pestaña del banco en ese sitio, o nil.
  local function BankTabBag(bag, slot)
    if bag ~= BagsWorld.BANK_TAB_BAG_SLOTS or slot > world.bankTabs.purchased then
      return nil
    end
    return world.bankTabs.bags[slot]
  end
  world.BankTabBag = BankTabBag
  environment.C_Container = {
    ContainerIDToInventoryID = function(bag)
      return BagsWorld.FIRST_BAG_INVENTORY_SLOT + bag - 1
    end,
    PickupContainerItem = function(bag, slot)
      world.bagActions[#world.bagActions + 1] = { "container", bag, slot }
    end,
    GetContainerNumSlots = function(bag)
      local container = world.bags[bag]
      return container and container.size or 0
    end,
    GetContainerNumFreeSlots = function(bag)
      local container = world.bags[bag]
      if not container then
        return 0, 0
      end
      local free = container.size
      for _ in pairs(container.items) do
        free = free - 1
      end
      return free, container.family
    end,
    GetContainerItemInfo = function(bag, slot)
      local container = world.bags[bag]
      local entry = container and container.items[slot]
      if not entry then
        return nil
      end
      local item = BagsWorld.ITEMS[entry.itemID]
      return {
        itemID = entry.secret and Stubs.MakeSecret() or entry.itemID, hyperlink = BagsWorld.Link(entry.itemID),
        stackCount = entry.count, quality = item.quality, iconFileID = item.icon, isLocked = entry.locked,
        isReadable = false,
      }
    end,
    -- world.cooldowns["bolsa:hueco"] = { inicio, duración, activo }; sin entrada, sin enfriamiento.
    GetContainerItemCooldown = function(bag, slot)
      local cooldown = world.cooldowns[bag .. ":" .. slot]
      if cooldown then
        return cooldown[1], cooldown[2], cooldown[3]
      end
      return 0, 0, 1
    end,
  }
  environment.C_Item = {
    GetItemInfoInstant = function(item)
      local itemID = ItemIDFrom(item)
      local info = itemID and BagsWorld.ITEMS[itemID]
      if not info then
        return nil
      end
      return itemID, "Type", "Subtype", "", info.icon, info.classID, 0
    end,
    GetItemQualityByID = function(item)
      local itemID = ItemIDFrom(item)
      local info = itemID and BagsWorld.ITEMS[itemID]
      return info and info.quality
    end,
    GetItemNameByID = function(itemID)
      local info = BagsWorld.ITEMS[itemID]
      return info and info.name
    end,
    GetItemQualityColor = function(quality)
      local color = QUALITY_COLORS[quality]
      return color[1], color[2], color[3]
    end,
    DoesItemExist = function(location)
      return BankTabBag(location.bagID, location.slotIndex) ~= nil
    end,
    GetItemIcon = function(location)
      local bag = BankTabBag(location.bagID, location.slotIndex)
      return bag and BagsWorld.ITEMS[bag.itemID].icon or nil
    end,
    GetItemLink = function(location)
      local bag = BankTabBag(location.bagID, location.slotIndex)
      return bag and BagsWorld.Link(bag.itemID) or nil
    end,
    IsLocked = function(location)
      local bag = BankTabBag(location.bagID, location.slotIndex)
      return bag ~= nil and bag.locked == true
    end,
  }
  environment.C_Bank = {
    CloseBankFrame = function()
      world.bankCloses = world.bankCloses + 1
    end,
    FetchMaxNumBankTabs = function(bankType)
      return bankType == environment.Enum.BankType.Character and world.bankTabs.max or 0
    end,
    FetchPurchasedBankTabData = function()
      local tabs = {}
      for tab = 1, world.bankTabs.purchased do
        tabs[tab] = { ID = BagsWorld.FIRST_BANK_TAB + tab - 1, name = "Tab " .. tab }
      end
      return tabs
    end,
    CanPurchaseBankTab = function()
      return world.bankTabs.purchased < world.bankTabs.max
    end,
    FetchNextPurchasableBankTabData = function()
      if world.bankTabs.purchased >= world.bankTabs.max then
        return nil
      end
      return { tabCost = world.bankTabs.cost, canAfford = world.money >= world.bankTabs.cost }
    end,
  }
  environment.MenuUtil = {
    CreateContextMenu = function(owner, generator)
      local root = NewMenu()
      root.owner = owner
      generator(owner, root)
      world.menus[#world.menus + 1] = root
    end,
  }
  environment.StaticPopup_Show = function(name, text, _, data)
    world.confirmations[#world.confirmations + 1] = { name = name, text = text, data = data }
  end
  environment.hooksecurefunc = function(name, hook)
    local original = environment[name]
    environment[name] = function(...)
      original(...)
      hook(...)
    end
  end
  environment.GameTooltip = FakeFrames.New(state, "GameTooltip", "GameTooltip", environment.UIParent)
  environment.GameTooltip.AddDoubleLine = function(_, left, right, red, green, blue)
    world.tooltipLines[#world.tooltipLines + 1] = { left = left, right = right, color = { red, green, blue } }
  end
  environment.GameTooltip.SetHyperlink = function(_, link)
    world.tooltipLink = link
  end
  -- Como el cliente: true si en ese hueco hay algo.
  environment.GameTooltip.SetInventoryItem = function(_, unit, inventorySlot)
    world.tooltipInventorySlot = inventorySlot
    return unit == "player" and world.equipped[inventorySlot] ~= nil
  end
  environment.GameTooltip.SetBagItem = function(_, bag, slot)
    world.tooltipBagItem = { bag, slot }
    return BankTabBag(bag, slot) ~= nil
  end
  environment.GameTooltip.SetText = function(_, text)
    world.tooltipText = text
  end
  environment.GameTooltip.AddLine = function(_, text, red, green, blue)
    world.tooltipLines[#world.tooltipLines + 1] = { left = text, color = { red, green, blue } }
  end
  environment.ItemRefTooltip = FakeFrames.New(state, "GameTooltip", "ItemRefTooltip", environment.UIParent)
  environment.TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, callback)
      world.tooltipKind, world.tooltipCallback = kind, callback
    end,
  }
  environment.Enum.TooltipDataType = { Item = 0 }

  -- Ventanas de bolsa de Blizzard: la 1 es la mochila cuando está abierta.
  for index = 1, 2 do
    local frame = FakeFrames.New(state, "Frame", "ContainerFrame" .. index, environment.UIParent)
    frame.shown = false
  end
  environment.OpenAllBags = function()
    environment.ContainerFrame1:SetID(0)
    environment.ContainerFrame1:Show()
  end
  environment.CloseAllBags = function()
    environment.ContainerFrame1:Hide()
    environment.ContainerFrame2:Hide()
  end
  environment.ToggleAllBags = function()
    if environment.ContainerFrame1:IsShown() then
      environment.CloseAllBags()
    else
      environment.OpenAllBags()
    end
  end
  environment.ToggleBackpack = function()
    environment.ToggleAllBags()
  end
  environment.BankFrame = FakeFrames.New(state, "Frame", "BankFrame", environment.UIParent)
  environment.BankFrame.shown = false
  environment.BankFrame:SetScript("OnHide", function()
    world.blizzardBankHidden = true
  end)
  -- El botón de comprar del banco de Blizzard (BankFrame.BankPanel.PurchaseButton en Forever).
  environment.BankFrame.BankPanel = FakeFrames.New(state, "Frame", nil, environment.BankFrame)
  environment.BankFrame.BankPanel.PurchaseButton = FakeFrames.New(state, "Button", nil, environment.BankFrame.BankPanel)
  environment.ShowUIPanel = function(panel)
    panel:Show()
  end
  environment.HideUIPanel = function(panel)
    panel:Hide()
  end

  world:SetBag(0, 8)
  world.core = Loader.Load(environment, BagsWorld.CORE_FILES)
  return world
end

function BagsWorld.ModuleFiles()
  return Loader.TocFiles("Healsilus_Bags/Healsilus_Bags.toc")
end

-- family: 0 bolsa normal; otra cifra, bolsa especial (carcaj, bolsa de almas...).
function World:SetBag(bag, size, family)
  self.bags[bag] = { size = size, family = family or 0, items = {} }
end

-- extra: { locked = true } o { secret = true } (el número de objeto llega secreto).
function World:Put(bag, slot, itemID, count, extra)
  extra = extra or {}
  self.bags[bag].items[slot] = { itemID = itemID, count = count or 1, locked = extra.locked == true, secret = extra.secret == true }
end

function World:Clear(bag, slot)
  self.bags[bag].items[slot] = nil
end

-- files: los del TOC del módulo si no se dicen otros.
function World:LoadModule(files)
  self.ns = Loader.Load(self.environment, files or BagsWorld.ModuleFiles(), {}, "Healsilus_Bags")
  return self.ns
end

function World:Fire(event, ...)
  self.environment.__fireEvent(event, ...)
end

function World:RunTimers()
  self.environment.__runTimers()
end

-- Carga del módulo como en el juego: ADDON_LOADED con los datos guardados y luego PLAYER_LOGIN.
function World:Login(saved)
  self.environment.HealsilusBagsDB = saved
  self:Fire("ADDON_LOADED", "Healsilus_Bags")
  self:Fire("PLAYER_LOGIN")
end

function World:LastMenu()
  return self.menus[#self.menus]
end

return BagsWorld
```

- [ ] **Step 4: Prueba que falla**

<!-- file: tests/bags/test_init.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local function ReadFile(path)
  local handle = assert(io.open(path, "rb"))
  local content = handle:read("*a")
  handle:close()
  return content
end

local function TocVersion(path)
  return string.match(ReadFile(path), "## Version:%s*([^%s]+)")
end

describe("Bags module setup", function()
  it("uses Healsilus's core through its global and records errors under Bags", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua" })
    assertTrue(ns.Core == world.core)
    assertEquals(ns.name, "Healsilus_Bags")
    assertTrue(ns.Protect("Test", function()
      error("broken")
    end) == false)
    assertEquals(world.core.Diagnostics.errors[1].context, "Bags:Test")
    assertTrue(ns.Protect("Test", function() end))
  end)

  it("declares the same version as Healsilus, in its TOC and in its code", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule({ "Healsilus_Bags/Core/Init.lua" })
    assertEquals(TocVersion("Healsilus_Bags/Healsilus_Bags.toc"), TocVersion("Healsilus.toc"))
    assertEquals(ns.version, TocVersion("Healsilus.toc"))
  end)

  it("depends on Healsilus and saves HealsilusBagsDB", function()
    local toc = ReadFile("Healsilus_Bags/Healsilus_Bags.toc")
    assertTrue(string.find(toc, "## Dependencies: Healsilus", 1, true) ~= nil)
    assertTrue(string.find(toc, "## SavedVariables: HealsilusBagsDB", 1, true) ~= nil)
    assertTrue(string.find(toc, "## Interface: 16001", 1, true) ~= nil)
  end)

  it("speaks Spanish on Spanish clients", function()
    local world = BagsWorld.New({ locale = "esES" })
    local ns = world:LoadModule({
      "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Locales/esES.lua",
    })
    assertEquals(ns.L.BAGS_TITLE, "Bolsas")
    assertEquals(ns.L.CATEGORY_JUNK, "Basura")
  end)
end)
```

En `tests/run.lua`, al final de `TEST_FILES`:

```lua
  "tests/bags/test_init.lua",
```

Run: `luajit tests/run.lua`
Expected: FAIL ("cannot open Healsilus_Bags/Core/Init.lua").

- [ ] **Step 5: TOC, Init y traducciones del módulo**

<!-- file: Healsilus_Bags/Healsilus_Bags.toc -->
```
## Interface: 16001
## Title: Healsilus |cffff9900Bags|r
## Notes: Healsilus-style bags: every bag in one window by sections, the bank, your other characters and item counts in tooltips.
## Notes-esES: Bolsas al estilo de Healsilus: todas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.
## Notes-esMX: Bolsas al estilo de Healsilus: todas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.
## Author: jotagalindo
## Version: 0.0.5
## Dependencies: Healsilus
## SavedVariables: HealsilusBagsDB
## IconTexture: Interface\AddOns\Healsilus\Media\Logo

Core\Init.lua
Locales\enUS.lua
Locales\esES.lua
```

<!-- file: Healsilus_Bags/Core/Init.lua -->
```lua
-- Healsilus Bags: tabla del módulo y acceso al núcleo de Healsilus (el global Healsilus).
-- Este fichero solo usa APIs de WoW dentro de funciones, para poder probarse fuera del juego.
local addonName, ns = ...

ns.name = addonName
-- Debe coincidir con "## Version" de Healsilus_Bags.toc y de Healsilus.toc (tests/bags/test_init.lua).
ns.version = "0.0.5"
ns.MEDIA_PATH = "Interface\\AddOns\\" .. tostring(addonName) .. "\\Media\\"

-- Núcleo de Healsilus: IsSecret, CharacterKey, RecordError, Print, CombatQueue, Widgets, Config,
-- Commands, Diagnostics y Media. El TOC declara la dependencia, así que ya está cargado.
ns.Core = Healsilus

-- Traducciones: los ficheros de Locales rellenan esta tabla. Si falta una clave, se muestra la clave.
ns.L = setmetatable({}, {
  __index = function(_, key)
    return key
  end,
})

-- Los errores del módulo salen en /hs diag con el prefijo "Bags:".
function ns.RecordError(context, message)
  ns.Core.RecordError("Bags:" .. context, message)
end

function ns.Print(message)
  ns.Core.Print(message)
end

-- Ejecuta action protegida: si falla, se anota y devuelve false; si no, true.
function ns.Protect(context, action, ...)
  local ok, failure = pcall(action, ...)
  if not ok then
    ns.RecordError(context, failure)
  end
  return ok
end
```

<!-- file: Healsilus_Bags/Locales/enUS.lua -->
```lua
-- Textos en inglés del módulo de bolsas: se cargan siempre y sirven de respaldo para cualquier idioma.
local _, ns = ...
local L = ns.L

-- Ventanas
L.BAGS_TITLE = "Bags"
L.BANK_TITLE = "Bank"
L.TITLE_OTHER = "%s · %s"
L.SEARCH_HINT = "Search"
L.CHARACTERS_BUTTON = "Characters"
L.BANK_BUTTON = "Bank"
L.DELETE_CHARACTER = "Delete character…"
L.DELETE_CONFIRM = "Delete the saved bags and bank of %s?"
L.NO_BANK_SAVED = "No bank saved for %s yet: visit a banker with that character."
L.FOOTER_SLOTS = "%d/%d free"
L.FOOTER_SAVED = "%d items (saved)"
L.MOVE_MENU_TITLE = "Show in section"
L.BAG_SLOT_EMPTY = "Empty bag slot"
L.BAG_SLOT_HINT = "Drop a bag here to put it in this slot (it swaps the one there). Drag this one to take it out or move it."
L.BANK_SLOT_BUY = "Buy this bank bag slot"
L.BANK_SLOT_COST = "Price: %s"
L.BANK_SLOT_BUY_CLICK = "Click to buy it (the game asks you to confirm)."
L.BANK_SLOT_BUY_COMBAT = "You can buy it out of combat."
L.BANK_SLOT_LOCKED = "Bank bag slot not bought"
L.BANK_SLOT_BUY_FIRST = "Buy the ones before it first."

-- Apartados
L.CATEGORY_EQUIPMENT = "Equipment"
L.CATEGORY_CONSUMABLES = "Consumables"
L.CATEGORY_MATERIALS = "Materials"
L.CATEGORY_QUEST = "Quest"
L.CATEGORY_OTHER = "Other"
L.CATEGORY_JUNK = "Junk"
L.CATEGORY_FREE = "Free"
L.CATEGORY_AUTOMATIC = "Automatic"

-- Tooltips
L.TOOLTIP_LINE = "%d (bags %d, bank %d)"
L.TOOLTIP_TOTAL = "Total"

-- Pestaña de opciones
L.TAB_LABEL = "Bags"
L.TAB_SECTION = "Bags window"
L.OPTION_REPLACE = "Use these bags instead of Blizzard's"
L.OPTION_COLUMNS = "Items per row"
L.OPTION_SIZE = "Item size"
L.OPTION_TOOLTIPS = "Show how many your characters have in item tooltips"
L.TAB_HELP = "B, the backpack button and \"open all bags\" open this window. Drag it by any part that is not an item or a button to move it, also in combat. Alt + right-click an item to move it to another section; \"Automatic\" puts it back."
L.OPEN_BAGS = "Open the bags"
L.RESET_POSITIONS = "Put the windows back in place"

-- Comando y diagnóstico
L.COMMAND_HELP = "/hs bags (open or close the bags)"
L.DIAG_LINE = "Bags: replaces Blizzard's %s, saved characters %d, items the client could not classify %d, item buttons %d for %d slots"
L.DIAG_NOT_LOADED = "Bags: saved data not loaded yet"
L.YES = "yes"
L.NO = "no"
```

<!-- file: Healsilus_Bags/Locales/esES.lua -->
```lua
-- Textos en español del módulo de bolsas (clientes esES y esMX).
local _, ns = ...

local locale = GetLocale()
if locale ~= "esES" and locale ~= "esMX" then
  return
end

local L = ns.L

-- Ventanas
L.BAGS_TITLE = "Bolsas"
L.BANK_TITLE = "Banco"
L.TITLE_OTHER = "%s · %s"
L.SEARCH_HINT = "Buscar"
L.CHARACTERS_BUTTON = "Personajes"
L.BANK_BUTTON = "Banco"
L.DELETE_CHARACTER = "Borrar personaje…"
L.DELETE_CONFIRM = "¿Borrar las bolsas y el banco guardados de %s?"
L.NO_BANK_SAVED = "Aún no hay banco guardado de %s: visita a un banquero con ese personaje."
L.FOOTER_SLOTS = "%d/%d libres"
L.FOOTER_SAVED = "%d objetos (guardados)"
L.MOVE_MENU_TITLE = "Mostrar en el apartado"
L.BAG_SLOT_EMPTY = "Hueco de bolsa vacío"
L.BAG_SLOT_HINT = "Suelta aquí una bolsa para ponerla en este hueco (cambia la que haya). Arrastra esta para quitarla o moverla."
L.BANK_SLOT_BUY = "Comprar este hueco de bolsa del banco"
L.BANK_SLOT_COST = "Precio: %s"
L.BANK_SLOT_BUY_CLICK = "Haz clic para comprarlo (el juego te pide confirmarlo)."
L.BANK_SLOT_BUY_COMBAT = "Puedes comprarlo fuera de combate."
L.BANK_SLOT_LOCKED = "Hueco de bolsa del banco sin comprar"
L.BANK_SLOT_BUY_FIRST = "Compra antes los anteriores."

-- Apartados
L.CATEGORY_EQUIPMENT = "Equipo"
L.CATEGORY_CONSUMABLES = "Consumibles"
L.CATEGORY_MATERIALS = "Materiales"
L.CATEGORY_QUEST = "Misión"
L.CATEGORY_OTHER = "Otros"
L.CATEGORY_JUNK = "Basura"
L.CATEGORY_FREE = "Libres"
L.CATEGORY_AUTOMATIC = "Automático"

-- Tooltips
L.TOOLTIP_LINE = "%d (bolsas %d, banco %d)"
L.TOOLTIP_TOTAL = "Total"

-- Pestaña de opciones
L.TAB_LABEL = "Bolsas"
L.TAB_SECTION = "Ventana de bolsas"
L.OPTION_REPLACE = "Usar estas bolsas en vez de las de Blizzard"
L.OPTION_COLUMNS = "Objetos por fila"
L.OPTION_SIZE = "Tamaño de los objetos"
L.OPTION_TOOLTIPS = "Cuántos tienen tus personajes en los tooltips de objeto"
L.TAB_HELP = "La B, el botón de la mochila y \"abrir todas las bolsas\" abren esta ventana. Para moverla, arrástrala por cualquier parte que no sea un objeto o un botón, también en combate. Alt + clic derecho en un objeto lo cambia de apartado; \"Automático\" lo devuelve a su sitio."
L.OPEN_BAGS = "Abrir las bolsas"
L.RESET_POSITIONS = "Recolocar las ventanas"

-- Comando y diagnóstico
L.COMMAND_HELP = "/hs bags (abrir o cerrar las bolsas)"
L.DIAG_LINE = "Bolsas: sustituye a las de Blizzard %s, personajes guardados %d, objetos que el cliente no supo clasificar %d, botones de objeto %d para %d huecos"
L.DIAG_NOT_LOADED = "Bolsas: los datos guardados aún no se han cargado"
L.YES = "sí"
L.NO = "no"
```

- [ ] **Step 6: `tools/check.lua` revisa los dos addons**

Sustituir el fichero entero. Cambios respecto al actual: una lista `ADDONS` (Healsilus en la raíz y Healsilus_Bags en su carpeta, cada uno con sus carpetas y sus globales permitidos) y las comprobaciones 1, 3, 4 y 5 en funciones que se llaman para cada addon; la 6 acepta también `tests/bags/test_*.lua`.

<!-- file: tools/check.lua -->
```lua
-- Comprobaciones estáticas de los addons del repositorio: luajit tools/check.lua (desde la raíz).
-- Para Healsilus (en la raíz) y Healsilus_Bags (en su carpeta): 1) TOC y ficheros, 2) sintaxis,
-- 3) globales, 4) patrones prohibidos y abreviaturas, 5) traducciones (paridad y claves usadas),
-- 6) listas de pruebas de tests/run.lua (tests/test_*.lua y tests/bags/test_*.lua).
local interpreter = (arg and arg[-1]) or "luajit"
local problems = {}

local function Problem(message)
  problems[#problems + 1] = message
end

local function ReadFile(path)
  local handle = io.open(path, "rb")
  if not handle then
    return nil
  end
  local content = handle:read("*a")
  handle:close()
  return content
end

local function ListRepositoryFiles()
  local handle = io.popen("git ls-files --cached --others --exclude-standard")
  local files = {}
  for line in handle:lines() do
    if ReadFile(line) then
      files[#files + 1] = line
    end
  end
  handle:close()
  return files
end

-- root: carpeta del addon dentro del repositorio ("" para Healsilus, que vive en la raíz).
-- Las funciones Healsilus_OnAddonCompartment* las busca el cliente por nombre (líneas AddonCompartmentFunc del TOC).
local ADDONS = {
  {
    name = "Healsilus", toc = "Healsilus.toc", root = "",
    folders = { "Core/", "Data/", "Frames/", "Auras/", "UI/", "Locales/" },
    globals = {
      Healsilus = true, HealsilusDB = true, SLASH_HEALSILUS1 = true, SLASH_HEALSILUS2 = true,
      Healsilus_OnAddonCompartmentClick = true, Healsilus_OnAddonCompartmentEnter = true,
      Healsilus_OnAddonCompartmentLeave = true,
    },
  },
  {
    name = "Healsilus_Bags", toc = "Healsilus_Bags/Healsilus_Bags.toc", root = "Healsilus_Bags/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" },
    globals = { HealsilusBagsDB = true },
  },
}

local function IsAddonFile(addon, path)
  if not string.match(path, "%.lua$") then
    return false
  end
  for _, folder in ipairs(addon.folders) do
    local prefix = addon.root .. folder
    if string.sub(path, 1, #prefix) == prefix then
      return true
    end
  end
  return false
end

local repositoryFiles = ListRepositoryFiles()

-- 1) TOC: cada fichero listado existe, ninguno dos veces y ningún .lua del addon fuera del TOC.
local function CheckToc(addon)
  local tocText = ReadFile(addon.toc)
  if not tocText then
    Problem(addon.toc .. " not found")
    tocText = ""
  end
  if not string.find(tocText, "## Interface: 16001", 1, true) then
    Problem(addon.toc .. " must declare ## Interface: 16001")
  end
  local tocSet = {}
  for line in string.gmatch(tocText, "[^\r\n]+") do
    local trimmed = string.match(line, "^%s*(.-)%s*$")
    if trimmed ~= "" and string.sub(trimmed, 1, 1) ~= "#" then
      local normalized = addon.root .. (string.gsub(trimmed, "\\", "/"))
      if tocSet[normalized] then
        Problem(addon.toc .. " lists a file twice: " .. normalized)
      end
      tocSet[normalized] = true
      if not ReadFile(normalized) then
        Problem(addon.toc .. " lists a missing file: " .. normalized)
      end
    end
  end
  local addonFiles = {}
  for _, path in ipairs(repositoryFiles) do
    if IsAddonFile(addon, path) then
      addonFiles[#addonFiles + 1] = path
      if not tocSet[path] then
        Problem("file not listed in " .. addon.toc .. ": " .. path)
      end
    end
  end
  return addonFiles
end

-- 3) Globales escritas por el addon (instrucción GSET del bytecode de LuaJIT)
local function CheckGlobals(addon, addonFiles)
  for _, path in ipairs(addonFiles) do
    local handle = io.popen(interpreter .. ' -bl "' .. path .. '"')
    local listing = handle:read("*a")
    handle:close()
    for name in string.gmatch(listing, 'GSET[^\n]-; "([^"]+)"') do
      if not addon.globals[name] then
        Problem(path .. ": writes global '" .. name .. "'")
      end
    end
  end
end

-- 4) Patrones prohibidos en el código de los addons
local FORBIDDEN = {
  { text = "COMBAT_LOG_EVENT", reason = "combat log events are blocked for addons" },
  { text = "loadstring", reason = "imported text must never be executed" },
  { text = "RunScript", reason = "arbitrary text must never be executed" },
  { text = "setfenv", reason = "no environment tricks in addon code" },
}
local function CheckForbidden(addonFiles)
  for _, path in ipairs(addonFiles) do
    local content = ReadFile(path)
    for _, rule in ipairs(FORBIDDEN) do
      if string.find(content, rule.text, 1, true) then
        Problem(path .. ": uses " .. rule.text .. " (" .. rule.reason .. ")")
      end
    end
  end
end

-- 5) Traducciones: las mismas claves en los dos idiomas y ninguna clave usada sin definir.
local function LoadLocale(addon, path, locale)
  local chunk = loadfile(path)
  if not chunk then
    return nil
  end
  local ns = { L = {} }
  setfenv(chunk, {
    GetLocale = function()
      return locale
    end,
  })
  chunk(addon.name, ns)
  return ns.L
end

local function CheckLocales(addon, addonFiles)
  local englishPath, spanishPath = addon.root .. "Locales/enUS.lua", addon.root .. "Locales/esES.lua"
  local english = LoadLocale(addon, englishPath, "enUS") or {}
  local spanish = LoadLocale(addon, spanishPath, "esES") or {}
  for key in pairs(english) do
    if spanish[key] == nil then
      Problem(spanishPath .. " is missing key " .. key)
    end
  end
  for key in pairs(spanish) do
    if english[key] == nil then
      Problem(englishPath .. " is missing key " .. key)
    end
  end
  local localesFolder = addon.root .. "Locales/"
  for _, path in ipairs(addonFiles) do
    if string.sub(path, 1, #localesFolder) ~= localesFolder then
      local content = ReadFile(path)
      for key in string.gmatch(content, "%f[%w_]L%.([%a_][%w_]*)") do
        if english[key] == nil then
          Problem(path .. ": uses undefined translation L." .. key)
        end
      end
    end
  end
end

local addonFileCount = 0
for _, addon in ipairs(ADDONS) do
  local addonFiles = CheckToc(addon)
  addonFileCount = addonFileCount + #addonFiles
  CheckGlobals(addon, addonFiles)
  CheckForbidden(addonFiles)
  CheckLocales(addon, addonFiles)
end

-- 2) Sintaxis de todo el Lua del repositorio
local luaFiles = {}
for _, path in ipairs(repositoryFiles) do
  if string.match(path, "%.lua$") then
    luaFiles[#luaFiles + 1] = path
    local chunk, loadError = loadfile(path)
    if not chunk then
      Problem("syntax error: " .. tostring(loadError))
    end
  end
end

-- 4b) Abreviaturas en todo el Lua. Este fichero se excluye porque contiene la propia lista.
local BANNED_NAMES = { "buf", "len", "cnt", "tmp", "val", "idx" }
for _, path in ipairs(luaFiles) do
  if path ~= "tools/check.lua" then
    local content = ReadFile(path)
    for _, name in ipairs(BANNED_NAMES) do
      if string.find(content, "%f[%w_]" .. name .. "%f[^%w_]") then
        Problem(path .. ": abbreviated identifier '" .. name .. "'")
      end
    end
  end
end

-- 6) Listas de pruebas
local function IsTestFile(path)
  return string.match(path, "^tests/test_[%w_]+%.lua$") ~= nil
    or string.match(path, "^tests/bags/test_[%w_]+%.lua$") ~= nil
end
local runText = ReadFile("tests/run.lua") or ""
local listed = {}
for path in string.gmatch(runText, '"(tests/[%w_/]-test_[%w_]+%.lua)"') do
  listed[path] = true
  if not ReadFile(path) then
    Problem("tests/run.lua lists a missing file: " .. path)
  end
end
for _, path in ipairs(repositoryFiles) do
  if IsTestFile(path) and not listed[path] then
    Problem("test file not listed in tests/run.lua: " .. path)
  end
end

if #problems > 0 then
  for _, message in ipairs(problems) do
    io.stderr:write("check: " .. message .. "\n")
  end
  print(string.format("check: %d problem(s)", #problems))
  os.exit(1)
end
print(string.format("check: OK (%d addon files, %d Lua files)", addonFileCount, #luaFiles))
```

- [ ] **Step 7: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; `check: OK (…)` contando los 3 ficheros del módulo.

- [ ] **Step 8: Commit**

```bash
git add tests/lib/loader.lua tests/lib/fake_frames.lua tests/lib/bags_world.lua tests/bags/test_init.lua tests/run.lua tools/check.lua Healsilus_Bags
git commit -m "feat(bags): module skeleton, fake bags world for tests and checks for both addons"
```


## Task 3: Categorías y base de datos

**Files:**
- Create: `Healsilus_Bags/Core/Categories.lua`, `Healsilus_Bags/Core/Database.lua`
- Modify: `Healsilus_Bags/Healsilus_Bags.toc` (añadir `Core\Categories.lua` y `Core\Database.lua` tras `Locales\esES.lua`), `tests/run.lua`
- Test: `tests/bags/test_categories.lua`, `tests/bags/test_database.lua`

- [ ] **Step 1: Pruebas que fallan**

<!-- file: tests/bags/test_categories.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertError = Harness.assertEquals, Harness.assertError

local function Load(locale)
  local world = BagsWorld.New({ locale = locale })
  return world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Locales/esES.lua",
    "Healsilus_Bags/Core/Categories.lua",
  })
end

describe("Bags categories", function()
  it("sends each item class to its section", function()
    local Categories = Load().Categories
    assertEquals(Categories.For(2140, 2, 2, {}), "equipment")
    assertEquals(Categories.For(1, 4, 1, {}), "equipment")
    assertEquals(Categories.For(118, 0, 1, {}), "consumables")
    assertEquals(Categories.For(2589, 7, 1, {}), "materials")
    assertEquals(Categories.For(1, 5, 1, {}), "materials")
    assertEquals(Categories.For(1, 9, 1, {}), "materials")
    assertEquals(Categories.For(2725, 12, 1, {}), "quest")
    assertEquals(Categories.For(6948, 15, 1, {}), "other")
  end)

  it("sends items the client cannot classify yet to Other", function()
    local Categories = Load().Categories
    assertEquals(Categories.For(nil, nil, nil, {}), "other")
    assertEquals(Categories.For(6948, nil, 1, {}), "other")
  end)

  it("puts poor quality items in Junk whatever their class", function()
    local Categories = Load().Categories
    assertEquals(Categories.For(5374, 15, 0, {}), "junk")
    assertEquals(Categories.For(1, 2, 0, {}), "junk")
  end)

  it("follows a manual change and drops it with Automatic", function()
    local Categories = Load().Categories
    local overrides = {}
    Categories.SetOverride(overrides, 6948, "consumables")
    assertEquals(overrides, { [6948] = "consumables" })
    assertEquals(Categories.For(6948, 15, 1, overrides), "consumables")
    assertEquals(Categories.For(5374, 15, 0, { [5374] = "other" }), "other")
    Categories.SetOverride(overrides, 6948, "automatic")
    assertEquals(overrides, {})
    assertEquals(Categories.For(6948, 15, 1, overrides), "other")
  end)

  it("refuses unknown sections and ignores them in saved changes", function()
    local Categories = Load().Categories
    assertError(function()
      Categories.SetOverride({}, 1, "nonsense")
    end, "unknown section")
    assertEquals(Categories.For(6948, 15, 1, { [6948] = "nonsense" }), "other")
  end)

  it("keeps the sections in the window order", function()
    local Categories = Load().Categories
    assertEquals(Categories.ORDER, { "equipment", "consumables", "materials", "quest", "other", "junk" })
  end)

  it("names every section in English and Spanish", function()
    local english = Load().Categories
    assertEquals(english.Label("equipment"), "Equipment")
    assertEquals(english.Label("free"), "Free")
    assertEquals(english.Label("automatic"), "Automatic")
    local spanish = Load("esES").Categories
    assertEquals(spanish.Label("materials"), "Materiales")
    assertEquals(spanish.Label("quest"), "Misión")
    assertEquals(spanish.Label("free"), "Libres")
  end)
end)
```

<!-- file: tests/bags/test_database.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Database.lua",
  })
  return ns, world
end

describe("Bags database", function()
  it("fills a new database with the defaults", function()
    local ns = Load()
    assertEquals(ns.Database.Normalize(nil), {
      version = 1,
      settings = { replaceBlizzard = true, columns = 10, itemSize = 36, tooltipCounts = true },
      overrides = {}, characters = {}, positions = {},
    })
  end)

  it("keeps valid settings and clamps the numbers to their limits", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      settings = { replaceBlizzard = false, columns = 50, itemSize = 10, tooltipCounts = false },
    })
    assertEquals(data.settings, { replaceBlizzard = false, columns = 20, itemSize = 28, tooltipCounts = false })
    data = ns.Database.Normalize({ settings = { replaceBlizzard = "yes", columns = "ten", itemSize = 40.4 } })
    assertEquals(data.settings, { replaceBlizzard = true, columns = 10, itemSize = 40, tooltipCounts = true })
  end)

  it("drops manual changes to unknown sections or without an item number", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      overrides = { [6948] = "consumables", [118] = "nonsense", ["2589"] = "materials" },
    })
    assertEquals(data.overrides, { [6948] = "consumables" })
  end)

  it("keeps saved characters and drops broken slots", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      characters = {
        ["Arsilus-Bah"] = {
          class = "DRUID", money = 500,
          bags = { { link = "first", count = 3 }, { link = 5 }, "junk", { link = "second", count = 0 } },
          bank = { { link = "third", count = 1 } },
        },
        ["Otro-Bah"] = "broken",
        [7] = {},
      },
    })
    assertEquals(data.characters, {
      ["Arsilus-Bah"] = {
        class = "DRUID", money = 500, bags = { { link = "first", count = 3 } }, bank = { { link = "third", count = 1 } },
      },
    })
  end)

  it("keeps a character without a saved bank without inventing one", function()
    local ns = Load()
    local data = ns.Database.Normalize({ characters = { ["Otro-Bah"] = { bags = {} } } })
    assertEquals(data.characters["Otro-Bah"], { money = 0, bags = {} })
  end)

  it("keeps window positions that make sense", function()
    local ns = Load()
    local data = ns.Database.Normalize({
      positions = {
        bags = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 10, y = -20 },
        bank = { point = 5 },
      },
    })
    assertEquals(data.positions, { bags = { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 10, y = -20 } })
  end)

  it("normalizes the saved variable on load and shares it with the module", function()
    local ns, world = Load()
    world.environment.HealsilusBagsDB = { settings = { columns = 12 } }
    ns.Database:Initialize()
    assertEquals(world.environment.HealsilusBagsDB.settings.columns, 12)
    assertTrue(ns.db == world.environment.HealsilusBagsDB)
  end)
end)
```

En `tests/run.lua`, tras `"tests/bags/test_init.lua",`:

```lua
  "tests/bags/test_categories.lua",
  "tests/bags/test_database.lua",
```

- [ ] **Step 2: Comprobar que fallan**

Run: `luajit tests/run.lua`
Expected: FAIL ("cannot open Healsilus_Bags/Core/Categories.lua").

- [ ] **Step 3: Implementación**

<!-- file: Healsilus_Bags/Core/Categories.lua -->
```lua
-- A qué apartado va cada objeto: por su clase (C_Item.GetItemInfoInstant) y su calidad, o el que el
-- jugador eligió a mano (HealsilusBagsDB.overrides, por número de objeto, para todos los personajes).
local _, ns = ...

local Categories = {}
ns.Categories = Categories

-- Orden de los apartados en la ventana. "free" (Libres) va siempre al final y no guarda objetos.
Categories.ORDER = { "equipment", "consumables", "materials", "quest", "other", "junk" }
Categories.VALID = {}
for _, category in ipairs(Categories.ORDER) do
  Categories.VALID[category] = true
end

-- Clases de objeto: 0 consumible, 2 arma, 4 armadura, 5 componente, 7 comerciable, 9 receta, 12 misión.
Categories.CLASS_CATEGORY = {
  [0] = "consumables", [2] = "equipment", [4] = "equipment", [5] = "materials", [7] = "materials",
  [9] = "materials", [12] = "quest",
}

Categories.AUTOMATIC = "automatic"
local POOR_QUALITY = 0

-- classID nil: el cliente aún no sabe la clase del objeto; va a "other".
function Categories.Automatic(classID, quality)
  if quality == POOR_QUALITY then
    return "junk"
  end
  if classID == nil then
    return "other"
  end
  return Categories.CLASS_CATEGORY[classID] or "other"
end

function Categories.For(itemID, classID, quality, overrides)
  local chosen = itemID and overrides and overrides[itemID]
  if chosen and Categories.VALID[chosen] then
    return chosen
  end
  return Categories.Automatic(classID, quality)
end

-- category: un apartado de ORDER, o "automatic" (o nil) para quitar el cambio a mano.
function Categories.SetOverride(overrides, itemID, category)
  if category == nil or category == Categories.AUTOMATIC then
    overrides[itemID] = nil
    return
  end
  if not Categories.VALID[category] then
    error("unknown section " .. tostring(category))
  end
  overrides[itemID] = category
end

-- Nombre del apartado en el idioma del cliente (también "free" y "automatic").
function Categories.Label(category)
  return ns.L["CATEGORY_" .. string.upper(category)]
end
```

<!-- file: Healsilus_Bags/Core/Database.lua -->
```lua
-- Datos guardados de las bolsas (HealsilusBagsDB, de la cuenta): opciones, cambios de apartado a mano,
-- posiciones de las ventanas y lo que tiene cada personaje. Se normalizan al cargar: lo que falta se
-- rellena con lo de serie y lo que no se entiende se descarta.
local _, ns = ...

local Database = { VERSION = 1 }
ns.Database = Database

Database.DEFAULT_SETTINGS = { replaceBlizzard = true, columns = 10, itemSize = 36, tooltipCounts = true }
Database.LIMITS = { columns = { 6, 20 }, itemSize = { 28, 44 } }

local function Boolean(value, fallback)
  if type(value) == "boolean" then
    return value
  end
  return fallback
end

local function Number(value, limits, fallback)
  if type(value) ~= "number" or value ~= value then
    return fallback
  end
  return math.max(limits[1], math.min(limits[2], math.floor(value + 0.5)))
end

-- Lista de huecos ocupados { link, count }; nil si no es una lista.
local function NormalizeSlots(list)
  if type(list) ~= "table" then
    return nil
  end
  local slots = {}
  for _, entry in ipairs(list) do
    if type(entry) == "table" and type(entry.link) == "string" and type(entry.count) == "number" and entry.count > 0 then
      slots[#slots + 1] = { link = entry.link, count = math.floor(entry.count) }
    end
  end
  return slots
end

-- bank queda en nil si ese personaje aún no ha visitado el banco.
local function NormalizeCharacter(saved)
  if type(saved) ~= "table" then
    return nil
  end
  return {
    class = type(saved.class) == "string" and saved.class or nil,
    money = type(saved.money) == "number" and saved.money or 0,
    bags = NormalizeSlots(saved.bags) or {},
    bank = NormalizeSlots(saved.bank),
  }
end

local function NormalizePosition(saved)
  if type(saved) ~= "table" or type(saved.point) ~= "string" or type(saved.relativePoint) ~= "string"
    or type(saved.x) ~= "number" or type(saved.y) ~= "number" then
    return nil
  end
  return { point = saved.point, relativePoint = saved.relativePoint, x = saved.x, y = saved.y }
end

function Database.Normalize(saved)
  local data = type(saved) == "table" and saved or {}
  local settings = type(data.settings) == "table" and data.settings or {}
  local defaults = Database.DEFAULT_SETTINGS
  local normalized = {
    version = Database.VERSION,
    settings = {
      replaceBlizzard = Boolean(settings.replaceBlizzard, defaults.replaceBlizzard),
      columns = Number(settings.columns, Database.LIMITS.columns, defaults.columns),
      itemSize = Number(settings.itemSize, Database.LIMITS.itemSize, defaults.itemSize),
      tooltipCounts = Boolean(settings.tooltipCounts, defaults.tooltipCounts),
    },
    overrides = {}, characters = {}, positions = {},
  }
  if type(data.overrides) == "table" then
    for itemID, category in pairs(data.overrides) do
      if type(itemID) == "number" and ns.Categories.VALID[category] then
        normalized.overrides[itemID] = category
      end
    end
  end
  if type(data.characters) == "table" then
    for key, character in pairs(data.characters) do
      if type(key) == "string" then
        normalized.characters[key] = NormalizeCharacter(character)
      end
    end
  end
  if type(data.positions) == "table" then
    normalized.positions.bags = NormalizePosition(data.positions.bags)
    normalized.positions.bank = NormalizePosition(data.positions.bank)
  end
  return normalized
end

-- ADDON_LOADED: el cliente ya ha cargado HealsilusBagsDB.
function Database:Initialize()
  HealsilusBagsDB = Database.Normalize(HealsilusBagsDB)
  ns.db = HealsilusBagsDB
  return ns.db
end
```

Y en `Healsilus_Bags/Healsilus_Bags.toc`, después de `Locales\esES.lua`:

```
Core\Categories.lua
Core\Database.lua
```

- [ ] **Step 4: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 5: Commit**

```bash
git add Healsilus_Bags tests/bags/test_categories.lua tests/bags/test_database.lua tests/run.lua
git commit -m "feat(bags): sections by item class with manual changes, and the saved data"
```

---

## Task 4: Inventario

**Files:**
- Create: `Healsilus_Bags/Core/Inventory.lua`
- Modify: TOC (tras `Core\Database.lua`: `Core\Inventory.lua`), `tests/run.lua`
- Test: `tests/bags/test_inventory.lua`

- [ ] **Step 1: Prueba que falla**

<!-- file: tests/bags/test_inventory.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertNil = Harness.assertEquals, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Inventory.lua",
  })
  return ns, world
end

local function ItemIDs(items)
  local ids = {}
  for _, item in ipairs(items) do
    ids[#ids + 1] = item.itemID
  end
  return ids
end

describe("Bags inventory", function()
  it("lists the backpack and the equipped bags", function()
    local ns, world = Load()
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4 })
    world.environment.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
    assertEquals(ns.Inventory.BagIDs(), { 0, 1, 2, 3, 4, 5 })
  end)

  it("lists the bank like Bagnon does in Forever", function()
    local ns, world = Load()
    assertEquals(ns.Inventory.BankIDs(), { 5, 6 })
    world.environment.BANK_CONTAINER = -1
    assertEquals(ns.Inventory.BankIDs(), { -1, 5, 6 })
    world.environment.NUM_BANKBAGSLOTS = nil
    world.environment.Constants = { InventoryConstants = { NumCharacterBankSlots = 3 } }
    assertEquals(ns.Inventory.BankIDs(), { -1, 5, 6, 7 })
  end)

  it("reads the occupied slots and counts the free ones, keeping the first free slot of a normal bag", function()
    local ns, world = Load()
    world:SetBag(0, 2)
    world:Put(0, 1, 2589, 5)
    world:Put(0, 2, 118, 2, { locked = true })
    world:SetBag(1, 2, 8)
    world:Put(1, 1, 4306)
    world:SetBag(2, 3)
    world:Put(2, 1, 6948)
    local read = ns.Inventory.Read({ 0, 1, 2 })
    assertEquals(read.total, 7)
    assertEquals(read.freeCount, 3)
    assertEquals(read.firstFree, { bag = 2, slot = 2 })
    assertEquals(ItemIDs(read.items), { 2589, 118, 4306, 6948 })
    assertEquals(read.items[1], {
      bag = 0, slot = 1, itemID = 2589, link = BagsWorld.Link(2589), count = 5, quality = 1, icon = 132889,
      classID = 7, locked = false, readable = false,
    })
    assertEquals(read.items[2].locked, true)
  end)

  it("uses a special bag for the free slot when no normal bag has room", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:Put(0, 1, 2589)
    world:SetBag(1, 2, 8)
    local read = ns.Inventory.Read({ 0, 1 })
    assertEquals(read.firstFree, { bag = 1, slot = 1 })
    assertEquals(read.freeCount, 2)
  end)

  it("has no free slot when the bags are full", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:Put(0, 1, 2589)
    local read = ns.Inventory.Read({ 0 })
    assertNil(read.firstFree)
    assertEquals(read.freeCount, 0)
  end)

  it("does not keep a secret item number and sends that item to Other", function()
    local ns, world = Load()
    world:Put(0, 1, 2589, 1, { secret = true })
    local item = ns.Inventory.ReadSlot(0, 1)
    assertNil(item.itemID)
    assertNil(item.classID)
    local sections = ns.Inventory.Sections({ item }, {})
    assertEquals(sections[1].key, "other")
  end)

  it("splits items into sections in order and sorts each by quality, item number and stack", function()
    local ns, world = Load()
    world:SetBag(0, 10)
    local contents = { 2589, 19019, 118, 5374, 2725, 2140, 6948, 4306, 2589 }
    for slot, itemID in ipairs(contents) do
      world:Put(0, slot, itemID, slot == 9 and 10 or 3)
    end
    local sections = ns.Inventory.Sections(ns.Inventory.Read({ 0 }).items, {})
    local keys = {}
    for _, section in ipairs(sections) do
      keys[#keys + 1] = section.key
    end
    assertEquals(keys, { "equipment", "consumables", "materials", "quest", "other", "junk" })
    assertEquals(ItemIDs(sections[1].items), { 19019, 2140 })
    assertEquals(ItemIDs(sections[3].items), { 2589, 2589, 4306 })
    assertEquals(sections[3].items[1].count, 10)
    assertEquals(sections[3].items[1].category, "materials")
  end)

  it("leaves out empty sections and follows manual changes", function()
    local ns, world = Load()
    world:Put(0, 1, 6948)
    world:Put(0, 2, 118)
    local sections = ns.Inventory.Sections(ns.Inventory.Read({ 0 }).items, { [6948] = "consumables" })
    assertEquals(#sections, 1)
    assertEquals(sections[1].key, "consumables")
    assertEquals(ItemIDs(sections[1].items), { 118, 6948 })
  end)

  it("rebuilds saved items from their links", function()
    local ns = Load()
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2140), count = 1 }, { link = BagsWorld.Link(2589), count = 20 },
    })
    assertEquals(items[1], {
      slot = 1, itemID = 2140, link = BagsWorld.Link(2140), count = 1, quality = 2, icon = 135641, classID = 2,
      locked = false,
    })
    assertEquals(items[2].count, 20)
    assertEquals(items[2].classID, 7)
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_inventory.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL ("cannot open Healsilus_Bags/Core/Inventory.lua").

- [ ] **Step 2: Implementación**

<!-- file: Healsilus_Bags/Core/Inventory.lua -->
```lua
-- Lee las bolsas y el banco del personaje (un objeto por hueco ocupado, con lo necesario para
-- clasificarlo, ordenarlo y pintarlo), reparte los objetos en apartados y rehace los objetos guardados
-- de otros personajes a partir de su enlace.
local _, ns = ...

local Inventory = {}
ns.Inventory = Inventory

-- Tipo de bolsa: 0 normal; cualquier otro (carcaj, bolsa de almas, de hierbas...) no admite de todo.
local NORMAL_BAG = 0

local function EquippedBagCount()
  return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

-- Mochila (0) y bolsas equipadas.
function Inventory.BagIDs()
  local ids = {}
  for bag = BACKPACK_CONTAINER or 0, EquippedBagCount() do
    ids[#ids + 1] = bag
  end
  return ids
end

-- Como Bagnon en Forever: el hueco principal del banco si el cliente lo tiene y, justo después de las
-- bolsas equipadas, las bolsas o pestañas del banco (las que no tienes miden 0 huecos).
function Inventory.BankIDs()
  local ids = {}
  if BANK_CONTAINER then
    ids[#ids + 1] = BANK_CONTAINER
  end
  local slots = NUM_BANKBAGSLOTS
  if not slots and Constants and Constants.InventoryConstants then
    slots = Constants.InventoryConstants.NumCharacterBankSlots
  end
  local first = EquippedBagCount() + 1
  for bag = first, first + (slots or 0) - 1 do
    ids[#ids + 1] = bag
  end
  return ids
end

-- Un secreto no se puede comparar ni guardar: cuenta como desconocido.
local function Readable(value)
  if ns.Core.IsSecret(value) then
    return nil
  end
  return value
end

-- nil si el hueco está vacío.
function Inventory.ReadSlot(bag, slot)
  local info = C_Container.GetContainerItemInfo(bag, slot)
  if not info then
    return nil
  end
  local itemID = Readable(info.itemID)
  local classID = nil
  if itemID then
    classID = select(6, C_Item.GetItemInfoInstant(itemID))
  end
  return {
    bag = bag, slot = slot, itemID = itemID, link = Readable(info.hyperlink),
    count = Readable(info.stackCount) or 1, quality = Readable(info.quality), icon = Readable(info.iconFileID),
    classID = Readable(classID), locked = Readable(info.isLocked) == true,
    readable = Readable(info.isReadable) == true,
  }
end

-- items: objetos de los huecos ocupados; total y freeCount: huecos; firstFree: el primer hueco libre,
-- en una bolsa normal si hay alguno; nil si todo está lleno.
function Inventory.Read(bagIDs)
  local result = { items = {}, total = 0, freeCount = 0, firstFree = nil }
  local firstSpecialFree = nil
  for _, bag in ipairs(bagIDs) do
    local slots = C_Container.GetContainerNumSlots(bag) or 0
    local family = NORMAL_BAG
    if slots > 0 then
      local _, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
      family = Readable(bagFamily) or NORMAL_BAG
    end
    for slot = 1, slots do
      result.total = result.total + 1
      local item = Inventory.ReadSlot(bag, slot)
      if item then
        result.items[#result.items + 1] = item
      else
        result.freeCount = result.freeCount + 1
        if family == NORMAL_BAG then
          result.firstFree = result.firstFree or { bag = bag, slot = slot }
        else
          firstSpecialFree = firstSpecialFree or { bag = bag, slot = slot }
        end
      end
    end
  end
  result.firstFree = result.firstFree or firstSpecialFree
  return result
end

-- De más a menos calidad y luego por número de objeto: un orden que no cambia cuando el cliente
-- termina de cargar los nombres. Montones del mismo objeto, el más grande primero.
local function Compare(left, right)
  local leftQuality, rightQuality = left.quality or -1, right.quality or -1
  if leftQuality ~= rightQuality then
    return leftQuality > rightQuality
  end
  local leftID, rightID = left.itemID or 0, right.itemID or 0
  if leftID ~= rightID then
    return leftID < rightID
  end
  if left.count ~= right.count then
    return left.count > right.count
  end
  if left.bag ~= right.bag then
    return left.bag < right.bag
  end
  return left.slot < right.slot
end

-- Apartados con objetos, en el orden de Categories.ORDER: { { key = "equipment", items = {...} } }.
-- Anota en cada objeto su apartado (item.category).
function Inventory.Sections(items, overrides)
  local byCategory = {}
  for _, item in ipairs(items) do
    local category = ns.Categories.For(item.itemID, item.classID, item.quality, overrides)
    item.category = category
    local list = byCategory[category]
    if not list then
      list = {}
      byCategory[category] = list
    end
    list[#list + 1] = item
  end
  local sections = {}
  for _, category in ipairs(ns.Categories.ORDER) do
    local list = byCategory[category]
    if list then
      table.sort(list, Compare)
      sections[#sections + 1] = { key = category, items = list }
    end
  end
  return sections
end

-- Objetos guardados ({ link, count }) de otro personaje o de tu banco lejos del banquero. No tienen
-- bolsa: slot es su puesto en la lista.
function Inventory.FromSaved(entries)
  local items = {}
  for position, entry in ipairs(entries) do
    local itemID, _, _, _, icon, classID = C_Item.GetItemInfoInstant(entry.link)
    local quality = nil
    if C_Item.GetItemQualityByID then
      quality = C_Item.GetItemQualityByID(entry.link)
    end
    items[#items + 1] = {
      slot = position, itemID = itemID, link = entry.link, count = entry.count, quality = quality, icon = icon,
      classID = classID, locked = false,
    }
  end
  return items
end
```

TOC: añadir `Core\Inventory.lua` tras `Core\Database.lua`.

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_inventory.lua tests/run.lua
git commit -m "feat(bags): read bags and bank, split items into sorted sections"
```

---

## Task 5: Personajes guardados y buscador

**Files:**
- Create: `Healsilus_Bags/Core/CharacterStore.lua`, `Healsilus_Bags/Core/Search.lua`
- Modify: TOC (tras `Core\Inventory.lua`: `Core\CharacterStore.lua`, `Core\Search.lua`), `tests/run.lua`
- Test: `tests/bags/test_character_store.lua`, `tests/bags/test_search.lua`

- [ ] **Step 1: Pruebas que fallan**

<!-- file: tests/bags/test_character_store.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue,
  Harness.assertFalse, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  return world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/CharacterStore.lua",
  })
end

local LINEN, SILK = BagsWorld.Link(2589), BagsWorld.Link(4306)

describe("Bags character store", function()
  it("saves bags and bank of a character with class and money", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 500 }, "bags", {
      { link = LINEN, count = 10 }, { link = nil, count = 1 }, { link = SILK, count = 2 },
    })
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 600 }, "bank", { { link = LINEN, count = 2 } })
    assertEquals(characters["Arsilus-Bah"], {
      class = "DRUID", money = 600,
      bags = { { link = LINEN, count = 10 }, { link = SILK, count = 2 } },
      bank = { { link = LINEN, count = 2 } },
    })
  end)

  it("counts an item over every character, bags and bank apart", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 10 } })
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bank", { { link = LINEN, count = 2 } })
    CharacterStore.Save(characters, "Otro-Bah", { class = "PRIEST", money = 0 }, "bags", {
      { link = LINEN, count = 1 }, { link = LINEN, count = 1 }, { link = SILK, count = 5 },
    })
    assertEquals(CharacterStore.Count(characters, 2589), {
      { key = "Arsilus-Bah", class = "DRUID", bags = 10, bank = 2, total = 12 },
      { key = "Otro-Bah", class = "PRIEST", bags = 2, bank = 0, total = 2 },
    })
    assertEquals(CharacterStore.Count(characters, 19019), {})
  end)

  it("counts again after a save changes the bags", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 10 } })
    assertEquals(CharacterStore.Count(characters, 2589)[1].total, 10)
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 4 } })
    assertEquals(CharacterStore.Count(characters, 2589)[1].total, 4)
  end)

  it("keeps the counts index when a save brings the same slots, and saves money and class apart", function()
    local CharacterStore = Load().CharacterStore
    local characters = {}
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 0 }, "bags", { { link = LINEN, count = 10 } })
    local version = CharacterStore.version
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 50 }, "bags", { { link = LINEN, count = 10 } })
    assertEquals(CharacterStore.version, version)
    assertEquals(characters["Arsilus-Bah"].money, 50)
    CharacterStore.SaveInfo(characters, "Arsilus-Bah", { class = "DRUID", money = 80 })
    assertEquals(characters["Arsilus-Bah"].money, 80)
    assertEquals(CharacterStore.version, version)
    CharacterStore.Save(characters, "Arsilus-Bah", { class = "DRUID", money = 80 }, "bank", {})
    assertTrue(CharacterStore.version > version)
    assertEquals(characters["Arsilus-Bah"].bank, {})
    CharacterStore.SaveInfo(characters, "Nuevo-Bah", { class = "MAGE", money = 1 })
    assertEquals(characters["Nuevo-Bah"], { class = "MAGE", money = 1, bags = {} })
  end)

  it("deletes another character but never the current one", function()
    local CharacterStore = Load().CharacterStore
    local characters = { ["Arsilus-Bah"] = { bags = {} }, ["Otro-Bah"] = { bags = {} } }
    assertFalse(CharacterStore.Delete(characters, "Arsilus-Bah", "Arsilus-Bah"))
    assertFalse(CharacterStore.Delete(characters, "Nadie-Bah", "Arsilus-Bah"))
    assertTrue(CharacterStore.Delete(characters, "Otro-Bah", "Arsilus-Bah"))
    assertNil(characters["Otro-Bah"])
    assertTrue(characters["Arsilus-Bah"] ~= nil)
  end)

  it("lists the current character first and the rest by name", function()
    local CharacterStore = Load().CharacterStore
    local characters = { ["Zeta-Bah"] = {}, ["Arsilus-Bah"] = {}, ["Beta-Bah"] = {} }
    assertEquals(CharacterStore.Keys(characters, "Zeta-Bah"), { "Zeta-Bah", "Arsilus-Bah", "Beta-Bah" })
  end)

  it("reads item numbers from links and names from keys", function()
    local CharacterStore = Load().CharacterStore
    assertEquals(CharacterStore.ItemIDFromLink(LINEN), 2589)
    assertNil(CharacterStore.ItemIDFromLink(nil))
    assertNil(CharacterStore.ItemIDFromLink("no link"))
    assertEquals(CharacterStore.DisplayName("Arsilus-Bah"), "Arsilus")
  end)
end)
```

<!-- file: tests/bags/test_search.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue,
  Harness.assertFalse, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  return world:LoadModule({ "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Core/Search.lua" }).Search
end

describe("Bags search", function()
  it("matches names without minding upper and lower case", function()
    local Search = Load()
    local query = Search.Normalize("  LiNeN ")
    assertEquals(query, "linen")
    assertTrue(Search.Matches(query, "Linen Cloth"))
    assertFalse(Search.Matches(query, "Silk Cloth"))
  end)

  it("matches everything with an empty search", function()
    local Search = Load()
    assertTrue(Search.Matches(Search.Normalize(""), "Linen Cloth"))
    assertTrue(Search.Matches(Search.Normalize(nil), nil))
  end)

  it("does not match a name the client has not loaded yet", function()
    local Search = Load()
    assertFalse(Search.Matches("linen", nil))
  end)

  it("takes the name from the link, or asks the client by item number", function()
    local Search = Load()
    assertEquals(Search.ItemName({ link = BagsWorld.Link(2589) }), "Linen Cloth")
    assertEquals(Search.ItemName({ itemID = 4306 }), "Silk Cloth")
    assertNil(Search.ItemName({}))
  end)

  it("treats search text as plain text", function()
    local Search = Load()
    assertTrue(Search.Matches(Search.Normalize("page 1"), "Green Hills of Stranglethorn - Page 1"))
    assertFalse(Search.Matches(Search.Normalize("%a"), "Linen Cloth"))
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_character_store.lua",` y `"tests/bags/test_search.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL (ficheros sin crear).

- [ ] **Step 2: Implementación**

<!-- file: Healsilus_Bags/Core/CharacterStore.lua -->
```lua
-- Lo que tiene cada personaje, guardado en HealsilusBagsDB.characters (compartido por la cuenta):
-- clase, oro y, de bolsas y banco, la lista de huecos ocupados (enlace y cantidad). La clave es la de
-- Healsilus ("Nombre-Reino"). Los recuentos por objeto (tooltips) usan un índice que se rehace solo
-- cuando algo cambia.
local _, ns = ...

local CharacterStore = { version = 0 }
ns.CharacterStore = CharacterStore

local index, indexSource, indexVersion = nil, nil, -1

local function Touch()
  CharacterStore.version = CharacterStore.version + 1
end

function CharacterStore.ItemIDFromLink(link)
  if type(link) ~= "string" then
    return nil
  end
  return tonumber(string.match(link, "item:(%d+)"))
end

-- "Arsilus-Bah" → "Arsilus" (los nombres de personaje no llevan guion).
function CharacterStore.DisplayName(key)
  return string.match(key, "^([^%-]+)") or key
end

-- info: { class, money }. Solo clase y oro (los recuentos no dependen de ellos). Crea el personaje si
-- aún no está guardado.
function CharacterStore.SaveInfo(characters, key, info)
  local character = characters[key]
  if not character then
    character = { bags = {} }
    characters[key] = character
  end
  character.class = info.class or character.class
  character.money = info.money or character.money or 0
  return character
end

-- ¿Las dos listas de huecos guardados tienen lo mismo, en el mismo orden? saved puede ser nil.
local function SameSlots(saved, slots)
  if saved == nil or #saved ~= #slots then
    return false
  end
  for position, entry in ipairs(slots) do
    local other = saved[position]
    if other.link ~= entry.link or other.count ~= entry.count then
      return false
    end
  end
  return true
end

-- info: { class, money }. kind: "bags" o "bank". items: los de Inventory.Read (con link y count);
-- los que no tienen enlace legible no se guardan. Si los huecos no cambiaron, el índice de los
-- recuentos no se rehace.
function CharacterStore.Save(characters, key, info, kind, items)
  local character = CharacterStore.SaveInfo(characters, key, info)
  local slots = {}
  for _, item in ipairs(items) do
    if type(item.link) == "string" then
      slots[#slots + 1] = { link = item.link, count = item.count or 1 }
    end
  end
  if not SameSlots(character[kind], slots) then
    character[kind] = slots
    Touch()
  end
  return character
end

-- Nunca el personaje actual. Devuelve true si lo borró.
function CharacterStore.Delete(characters, key, currentKey)
  if key == currentKey or characters[key] == nil then
    return false
  end
  characters[key] = nil
  Touch()
  return true
end

-- El personaje actual primero (si está guardado) y el resto por orden alfabético.
function CharacterStore.Keys(characters, currentKey)
  local keys = {}
  for key in pairs(characters) do
    if key ~= currentKey then
      keys[#keys + 1] = key
    end
  end
  table.sort(keys)
  if characters[currentKey] then
    table.insert(keys, 1, currentKey)
  end
  return keys
end

-- { [itemID] = { [clave] = { bags = n, bank = n } } }
local function BuildIndex(characters)
  local built = {}
  for key, character in pairs(characters) do
    for _, kind in ipairs({ "bags", "bank" }) do
      for _, entry in ipairs(character[kind] or {}) do
        local itemID = CharacterStore.ItemIDFromLink(entry.link)
        if itemID then
          local perItem = built[itemID]
          if not perItem then
            perItem = {}
            built[itemID] = perItem
          end
          local counts = perItem[key]
          if not counts then
            counts = { bags = 0, bank = 0 }
            perItem[key] = counts
          end
          counts[kind] = counts[kind] + entry.count
        end
      end
    end
  end
  return built
end

-- Quién tiene el objeto: { { key, class, bags, bank, total } } por orden de clave; vacío si nadie.
function CharacterStore.Count(characters, itemID)
  if index == nil or indexSource ~= characters or indexVersion ~= CharacterStore.version then
    index, indexSource, indexVersion = BuildIndex(characters), characters, CharacterStore.version
  end
  local result = {}
  for key, counts in pairs(index[itemID] or {}) do
    local character = characters[key]
    result[#result + 1] = {
      key = key, class = character and character.class, bags = counts.bags, bank = counts.bank,
      total = counts.bags + counts.bank,
    }
  end
  table.sort(result, function(left, right)
    return left.key < right.key
  end)
  return result
end
```

<!-- file: Healsilus_Bags/Core/Search.lua -->
```lua
-- Buscador de las ventanas: qué objetos coinciden con el texto (sin distinguir mayúsculas). El texto
-- se busca tal cual, sin patrones de Lua. Un nombre que el cliente aún no tiene no coincide; se vuelve
-- a mirar al repintar.
local _, ns = ...

local Search = {}
ns.Search = Search

function Search.Normalize(query)
  if type(query) ~= "string" then
    return ""
  end
  return string.lower(strtrim(query))
end

-- normalizedQuery: lo que devuelve Normalize.
function Search.Matches(normalizedQuery, name)
  if normalizedQuery == "" then
    return true
  end
  if type(name) ~= "string" then
    return false
  end
  return string.find(string.lower(name), normalizedQuery, 1, true) ~= nil
end

-- El nombre va dentro del enlace ("|h[Nombre]|h"); si no hay enlace, se pide al cliente.
function Search.ItemName(item)
  if type(item.link) == "string" then
    local name = string.match(item.link, "|h%[(.-)%]|h")
    if name then
      return name
    end
  end
  if item.itemID and C_Item and C_Item.GetItemNameByID then
    return C_Item.GetItemNameByID(item.itemID)
  end
  return nil
end
```

TOC: añadir `Core\CharacterStore.lua` y `Core\Search.lua` tras `Core\Inventory.lua`.

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_character_store.lua tests/bags/test_search.lua tests/run.lua
git commit -m "feat(bags): saved characters with item counts, and the search"
```

---

## Task 6: Recuentos en los tooltips

**Files:**
- Create: `Healsilus_Bags/Frames/TooltipCounts.lua`
- Modify: TOC (tras `Core\Search.lua`: `Frames\TooltipCounts.lua`), `tests/run.lua`
- Test: `tests/bags/test_tooltip_counts.lua`

- [ ] **Step 1: Prueba que falla**

<!-- file: tests/bags/test_tooltip_counts.lua -->
```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

local LINEN = BagsWorld.Link(2589)

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Database.lua", "Healsilus_Bags/Core/CharacterStore.lua",
    "Healsilus_Bags/Frames/TooltipCounts.lua",
  })
  ns.db = ns.Database.Normalize({
    characters = {
      ["Arsilus-Bah"] = { class = "DRUID", bags = { { link = LINEN, count = 10 } }, bank = { { link = LINEN, count = 2 } } },
      ["Otro-Bah"] = { class = "PRIEST", bags = { { link = LINEN, count = 2 } } },
    },
  })
  assertTrue(ns.TooltipCounts:Initialize())
  return ns, world
end

describe("Bags tooltip counts", function()
  it("adds one line per character in its class color and the total", function()
    local _, world = Load()
    assertEquals(world.tooltipKind, 0)
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {
      { left = "Arsilus:", right = "12 (bags 10, bank 2)", color = { 1, 0.49, 0.04 } },
      { left = "Otro:", right = "2 (bags 2, bank 0)", color = { 1, 1, 1 } },
      { left = "Total:", right = "14", color = { 1, 1, 1 } },
    })
  end)

  it("adds no total with a single character", function()
    local ns, world = Load()
    ns.db.characters["Otro-Bah"] = nil
    ns.CharacterStore.version = ns.CharacterStore.version + 1
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(#world.tooltipLines, 1)
  end)

  it("adds nothing when nobody has the item, the item is secret or the option is off", function()
    local ns, world = Load()
    world.tooltipCallback(world.environment.GameTooltip, { id = 19019 })
    world.tooltipCallback(world.environment.GameTooltip, { id = Stubs.MakeSecret() })
    world.tooltipCallback(world.environment.GameTooltip, {})
    world.tooltipCallback(world.environment.GameTooltip, nil)
    ns.db.settings.tooltipCounts = false
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {})
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("only writes on the game tooltip and the chat link tooltip", function()
    local _, world = Load()
    local comparison = world.environment.CreateFrame("GameTooltip", "ShoppingTooltip1")
    world.tooltipCallback(comparison, { id = 2589 })
    assertEquals(world.tooltipLines, {})
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_tooltip_counts.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL (fichero sin crear).

- [ ] **Step 2: Implementación**

<!-- file: Healsilus_Bags/Frames/TooltipCounts.lua -->
```lua
-- Cuántos tienen tus personajes de cada objeto, al final de su tooltip: "Arsilus: 12 (bolsas 10,
-- banco 2)" con el nombre del color de su clase y "Total: 14" si son dos o más. Se engancha con
-- TooltipDataProcessor (todos los tooltips de objeto: bolsas, banco, tienda, botín, enlaces del chat).
-- Un objeto secreto o sin número no añade nada. Se puede apagar en las opciones.
local _, ns = ...
local L = ns.L

local TooltipCounts = {}
ns.TooltipCounts = TooltipCounts

-- Líneas para un objeto: { { left, right, r, g, b } }. Vacío si nadie lo tiene.
function TooltipCounts.Lines(characters, itemID)
  local counts = ns.CharacterStore.Count(characters, itemID)
  local lines = {}
  local total = 0
  for _, entry in ipairs(counts) do
    local red, green, blue = ns.Core.Media.ClassColor(entry.class)
    lines[#lines + 1] = {
      left = ns.CharacterStore.DisplayName(entry.key) .. ":",
      right = string.format(L.TOOLTIP_LINE, entry.total, entry.bags, entry.bank),
      r = red, g = green, b = blue,
    }
    total = total + entry.total
  end
  if #counts >= 2 then
    lines[#lines + 1] = { left = L.TOOLTIP_TOTAL .. ":", right = tostring(total), r = 1, g = 1, b = 1 }
  end
  return lines
end

-- Solo el tooltip normal y el de los enlaces del chat (no los de comparar equipo).
local function IsCountedTooltip(tooltip)
  return tooltip ~= nil and (tooltip == GameTooltip or tooltip == ItemRefTooltip)
end

function TooltipCounts.OnTooltipItem(tooltip, data)
  if not ns.db or not ns.db.settings.tooltipCounts or not IsCountedTooltip(tooltip) then
    return
  end
  if data == nil or ns.Core.IsSecret(data) then
    return
  end
  local itemID = data.id
  if ns.Core.IsSecret(itemID) or type(itemID) ~= "number" then
    return
  end
  for _, line in ipairs(TooltipCounts.Lines(ns.db.characters, itemID)) do
    tooltip:AddDoubleLine(line.left, line.right, line.r, line.g, line.b, line.r, line.g, line.b)
  end
end

-- Devuelve false (y lo anota) si el cliente no tiene TooltipDataProcessor.
function TooltipCounts:Initialize()
  if not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall or not Enum or not Enum.TooltipDataType then
    ns.RecordError("TooltipCounts", "TooltipDataProcessor missing")
    return false
  end
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    ns.Protect("TooltipCounts", TooltipCounts.OnTooltipItem, tooltip, data)
  end)
  return true
end
```

TOC: añadir `Frames\TooltipCounts.lua` tras `Core\Search.lua`.

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_tooltip_counts.lua tests/run.lua
git commit -m "feat(bags): item counts of every character in tooltips"
```


## Task 7: Botones de objeto

**Files:**
- Create: `Healsilus_Bags/Frames/ItemButton.lua`
- Modify: TOC (tras `Frames\TooltipCounts.lua`: `Frames\ItemButton.lua`), `tests/run.lua`
- Test: `tests/bags/test_item_button.lua`

- [ ] **Step 1: Prueba que falla**

<!-- file: tests/bags/test_item_button.lua -->
```lua
local Harness = require("harness")
local Stubs = require("wow_stubs")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertNil = Harness.assertEquals, Harness.assertTrue, Harness.assertNil

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule({
    "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
    "Healsilus_Bags/Core/Inventory.lua", "Healsilus_Bags/Frames/ItemButton.lua",
  })
  return ns, world
end

local function NewLive(ns, world, bag, slot)
  local holder = world.environment.CreateFrame("Frame", nil, world.environment.UIParent)
  holder:SetID(bag)
  return ns.ItemButton.CreateLive(holder, slot, 36), holder
end

describe("Bags item buttons", function()
  it("uses Blizzard's item button on the bag holder, with the slot as its ID and no Blizzard updates", function()
    local ns, world = Load()
    local button, holder = NewLive(ns, world, 2, 5)
    assertEquals(button.template, "ContainerFrameItemButtonTemplate")
    assertTrue(button:GetParent() == holder)
    assertEquals(button:GetID(), 5)
    assertEquals(button:GetName(), "HealsilusBagsItem1")
    assertTrue(world.environment.HealsilusBagsItem1 == button)
    assertNil(button.scripts.OnEvent)
    assertNil(button.scripts.OnShow)
    assertNil(button.bagID)
    assertEquals(button.IconBorder:GetAlpha(), 0)
    assertEquals(button:GetWidth(), 36)
    assertEquals(ns.ItemButton.created, 1)
  end)

  it("paints an item: icon, count, lock, cooldown and the quality border", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    world:Put(0, 1, 2140, 1, { locked = true })
    world.cooldowns["0:1"] = { 100, 30, 1 }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    assertEquals(button.hasItem, true)
    assertNil(button.readable)
    assertEquals(button.icon.texture, 135641)
    assertEquals(button.shownCount, 1)
    assertEquals(button.desaturated, true)
    assertEquals(button.Cooldown.cooldownSet, { 100, 30, 1 })
    assertEquals(button.healsilusBorder.borderColor, { 0.12, 1, 0 })
    assertEquals(button.healsilusItem.itemID, 2140)
    assertEquals(button.healsilusBag, 0)

    world:Put(0, 1, 2589, 20)
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(0, 1))
    local border = world.core.Widgets.THEME.border
    assertEquals(button.healsilusBorder.borderColor, { border[1], border[2], border[3] })
    assertEquals(button.shownCount, 20)
    assertEquals(button.desaturated, false)

    ns.ItemButton.UpdateLive(button, nil)
    assertNil(button.hasItem)
    assertNil(button.icon.texture)
    assertEquals(button.shownCount, 0)
    assertEquals(button.Cooldown.cooldownSet, { 0, 0, 0 })
    assertNil(button.healsilusItem)
  end)

  it("hands a secret cooldown straight to the cooldown frame without comparing it", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 3, 2)
    world:SetBag(3, 4)
    world:Put(3, 2, 118)
    local secretStart, secretDuration = Stubs.MakeSecret(), Stubs.MakeSecret()
    world.cooldowns["3:2"] = { secretStart, secretDuration, 1 }
    ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(3, 2))
    assertTrue(button.Cooldown.cooldown[1] == secretStart)
    assertTrue(button.Cooldown.cooldown[2] == secretDuration)
    assertNil(button.Cooldown.cooldownSet)
    assertEquals(#world.core.Diagnostics.errors, 0)
  end)

  it("dims items that do not match the search", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    ns.ItemButton.SetMatched(button, false)
    assertEquals(button:GetAlpha(), 0.25)
    ns.ItemButton.SetMatched(button, true)
    assertEquals(button:GetAlpha(), 1)
  end)

  it("asks to move the item only with Alt and the right button", function()
    local ns, world = Load()
    local button = NewLive(ns, world, 0, 1)
    local moved = {}
    ns.ItemButton.HookMove(button, function(clicked)
      moved[#moved + 1] = clicked
    end)
    button:Click("RightButton")
    world.altDown = true
    button:Click("LeftButton")
    assertEquals(#moved, 0)
    button:Click("RightButton")
    assertEquals(#moved, 1)
    assertTrue(moved[1] == button)
  end)

  it("shows a saved item read only, with the tooltip and the chat link of its link", function()
    local ns, world = Load()
    local moved = {}
    local button = ns.ItemButton.CreateSaved(world.environment.UIParent, 36, function(clicked)
      moved[#moved + 1] = clicked
    end)
    local items = ns.Inventory.FromSaved({
      { link = BagsWorld.Link(2589), count = 20 }, { link = BagsWorld.Link(19019), count = 1 },
    })
    ns.ItemButton.UpdateSaved(button, items[1])
    assertEquals(button.icon.texture, 132889)
    assertEquals(button.Count.text, "20")
    button:RunScript("OnEnter")
    assertEquals(world.tooltipLink, BagsWorld.Link(2589))
    world.altDown = true
    button:Click("LeftButton")
    assertEquals(world.modifiedLink, BagsWorld.Link(2589))
    button:Click("RightButton")
    assertEquals(#moved, 1)

    ns.ItemButton.UpdateSaved(button, items[2])
    assertEquals(button.Count.text, "")
    assertEquals(button.healsilusBorder.borderColor, { 1, 0.5, 0 })
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_item_button.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL ("cannot open Healsilus_Bags/Frames/ItemButton.lua").

- [ ] **Step 2: Implementación**

<!-- file: Healsilus_Bags/Frames/ItemButton.lua -->
```lua
-- Botones de objeto de las ventanas de bolsas.
-- Vivos: los de Blizzard (ContainerFrameItemButtonTemplate), con todo lo de siempre: usar, arrastrar,
-- vender, equipar, partir montones, enfriamiento y tooltip. Cada uno es de un hueco fijo: cuelga de un
-- marco por bolsa con el número de la bolsa como ID y lleva el hueco como su propio ID, como Bagnon (la
-- plantilla saca la bolsa del ID del padre; nunca se escribe button.bagID). Se les quitan OnEvent y
-- OnShow: los repinta el módulo. Estilo de Healsilus: fondo del tema, borde de 1 px del color de la
-- calidad y sin el marco ni el borde de calidad de Blizzard.
-- De solo lectura: botones propios para lo guardado (otros personajes, tu banco lejos del banquero):
-- icono, borde, número y tooltip del enlace. No se usan ni se arrastran.
-- Nuestros campos en los botones llevan el prefijo healsilus.
local _, ns = ...

local ItemButton = { created = 0 }
ns.ItemButton = ItemButton

ItemButton.TEMPLATE = "ContainerFrameItemButtonTemplate"
ItemButton.DIMMED_ALPHA = 0.25
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BORDER_BACKDROP = { edgeFile = WHITE, edgeSize = 1 }
local COMMON_QUALITY = 1
-- Recorte del icono para quitarle el borde que ya trae la textura.
local ICON_CROP = 0.08

local function Theme()
  return ns.Core.Widgets.THEME
end

-- Color del borde: el de la calidad si es poco común o mejor; el gris del tema si es común, pobre o
-- el cliente aún no la sabe.
function ItemButton.BorderColor(quality)
  if type(quality) == "number" and quality > COMMON_QUALITY and C_Item and C_Item.GetItemQualityColor then
    local red, green, blue = C_Item.GetItemQualityColor(quality)
    if red then
      return red, green, blue
    end
  end
  local border = Theme().border
  return border[1], border[2], border[3]
end

function ItemButton.PaintBorder(button, quality)
  button.healsilusBorder:SetBackdropBorderColor(ItemButton.BorderColor(quality))
end

-- Fondo del tema debajo del icono y borde de 1 px por encima.
local function AddStyle(button)
  local control = Theme().control
  local background = button:CreateTexture(nil, "BACKGROUND", nil, -8)
  background:SetAllPoints(button)
  background:SetColorTexture(control[1], control[2], control[3], control[4])
  local border = CreateFrame("Frame", nil, button, "BackdropTemplate")
  border:SetAllPoints(button)
  border:SetFrameLevel(button:GetFrameLevel() + 2)
  border:SetBackdrop(BORDER_BACKDROP)
  button.healsilusBackground = background
  button.healsilusBorder = border
  ItemButton.PaintBorder(button, nil)
end

local function FitIcon(button)
  local icon = button.icon
  icon:ClearAllPoints()
  icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
end

-- holder: marco de la bolsa (su ID es el número de la bolsa). Solo fuera de combate.
function ItemButton.CreateLive(holder, slot, size)
  ItemButton.created = ItemButton.created + 1
  local button = CreateFrame("ItemButton", "HealsilusBagsItem" .. ItemButton.created, holder, ItemButton.TEMPLATE)
  button:SetID(slot)
  button:SetSize(size, size)
  button:SetScript("OnEvent", nil)
  button:SetScript("OnShow", nil)
  button.healsilusBag = holder:GetID()
  button.healsilusCooldown = button.Cooldown or _G[button:GetName() .. "Cooldown"]
  if button.ClearNormalTexture then
    button:ClearNormalTexture()
  end
  if button.IconBorder then
    button.IconBorder:SetAlpha(0)
  end
  if button.NewItemTexture then
    button.NewItemTexture:Hide()
  end
  if button.BattlepayItemTexture then
    button.BattlepayItemTexture:Hide()
  end
  FitIcon(button)
  AddStyle(button)
  return button
end

-- Enfriamiento del objeto de su hueco, como Bagnon (CooldownFrame_Set). Si el cliente lo da como
-- secreto no se puede comparar: se pasa tal cual al marco de enfriamiento, que sí lo acepta. Usa
-- button.hasItem, que pone UpdateLive; vale en combate.
function ItemButton.UpdateCooldown(button)
  local cooldown = button.healsilusCooldown
  if not cooldown then
    return
  end
  if not button.hasItem then
    CooldownFrame_Set(cooldown, 0, 0, 0)
    return
  end
  local start, duration, enable = C_Container.GetContainerItemCooldown(button.healsilusBag, button:GetID())
  local IsSecret = ns.Core.IsSecret
  if IsSecret(start) or IsSecret(duration) or IsSecret(enable) then
    cooldown:SetCooldown(start, duration)
    return
  end
  CooldownFrame_Set(cooldown, start, duration, enable)
end

-- item: el de Inventory.ReadSlot, o nil si el hueco está vacío. Solo pinta: vale en combate.
-- hasItem y readable son los campos que lee la plantilla de Blizzard (como hace Bagnon).
function ItemButton.UpdateLive(button, item)
  button.healsilusItem = item
  button.hasItem = item ~= nil or nil
  button.readable = item ~= nil and item.readable == true or nil
  SetItemButtonTexture(button, item and item.icon or nil)
  SetItemButtonCount(button, item and item.count or 0)
  SetItemButtonDesaturated(button, item ~= nil and item.locked == true)
  ItemButton.UpdateCooldown(button)
  ItemButton.PaintBorder(button, item and item.quality)
end

-- Los objetos que no coinciden con el buscador se apagan; no se mueven.
function ItemButton.SetMatched(button, matched)
  button:SetAlpha(matched and 1 or ItemButton.DIMMED_ALPHA)
end

-- onMove(button) con Alt + clic derecho. La plantilla de Blizzard no hace nada con ese clic (va a
-- OnModifiedClick); el gancho corre después de su OnClick.
function ItemButton.HookMove(button, onMove)
  button:HookScript("OnClick", function(self, mouseButton)
    if mouseButton == "RightButton" and IsAltKeyDown() then
      onMove(self)
    end
  end)
end

local function ShowSavedTooltip(button)
  local item = button.healsilusItem
  if item and item.link then
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(item.link)
    GameTooltip:Show()
  end
end

local function HideTooltip()
  GameTooltip:Hide()
end

-- Botón de solo lectura: tooltip del enlace, Mayús + clic lo enlaza en el chat (o lo que diga el
-- clic modificado del cliente) y Alt + clic derecho abre el menú de apartados (onMove).
function ItemButton.CreateSaved(parent, size, onMove)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(size, size)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  FitIcon(button)
  button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
  AddStyle(button)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:SetScript("OnEnter", ShowSavedTooltip)
  button:SetScript("OnLeave", HideTooltip)
  button:SetScript("OnClick", function(self, mouseButton)
    local item = self.healsilusItem
    if not item then
      return
    end
    if mouseButton == "RightButton" and IsAltKeyDown() then
      onMove(self)
    elseif item.link and IsModifiedClick() then
      HandleModifiedItemClick(item.link)
    end
  end)
  return button
end

-- item: uno de Inventory.FromSaved.
function ItemButton.UpdateSaved(button, item)
  button.healsilusItem = item
  button.icon:SetTexture(item.icon)
  button.Count:SetText(item.count > 1 and tostring(item.count) or "")
  ItemButton.PaintBorder(button, item.quality)
end
```

TOC: añadir `Frames\ItemButton.lua` tras `Frames\TooltipCounts.lua`.

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_item_button.lua tests/run.lua
git commit -m "feat(bags): Blizzard item buttons in Healsilus style, and read-only buttons"
```

---

## Task 8: Ventana de bolsas y de banco

**Files:**
- Create: `Healsilus_Bags/Frames/BagSlots.lua`, `Healsilus_Bags/Frames/BankSlots.lua`, `Healsilus_Bags/Frames/BagWindow.lua`
- Modify: TOC (tras `Frames\ItemButton.lua`: `Frames\BagSlots.lua`, `Frames\BankSlots.lua` y `Frames\BagWindow.lua`), `tests/run.lua`
- Test: `tests/bags/test_bag_window.lua`

Reparto (de arriba abajo, en píxeles desde la esquina de arriba a la izquierda): cabecera de 68 (título
y botones en la primera fila, buscador a 40), y por cada apartado un título de 20 y su rejilla
(objeto + 4 de separación), con 6 entre apartados; después Libres con un solo hueco; 10 de margen y
26 de pie. Ancho: 10 + columnas × tamaño + (columnas − 1) × 4 + 10, nunca menos de 260.

- [ ] **Step 1: Prueba que falla**

<!-- file: tests/bags/test_bag_window.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse, assertNil = Harness.assertEquals, Harness.assertTrue,
  Harness.assertFalse, Harness.assertNil

local WINDOW_FILES = {
  "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
  "Healsilus_Bags/Core/Database.lua", "Healsilus_Bags/Core/Inventory.lua", "Healsilus_Bags/Core/CharacterStore.lua",
  "Healsilus_Bags/Core/Search.lua", "Healsilus_Bags/Frames/ItemButton.lua", "Healsilus_Bags/Frames/BagSlots.lua",
  "Healsilus_Bags/Frames/BankSlots.lua",
  "Healsilus_Bags/Frames/BagWindow.lua",
}

local function Load(saved)
  local world = BagsWorld.New()
  local ns = world:LoadModule(WINDOW_FILES)
  ns.db = ns.Database.Normalize(saved)
  return ns, world
end

-- Punto de un botón respecto a la ventana: { punto, punto relativo, x, y }.
local function Position(button, frame)
  local point = button.points[1]
  assertTrue(point.relativeTo == frame, "anchored to the window")
  return { point.point, point.relativePoint, point.x, point.y }
end

local function Titles(window)
  local titles = {}
  for _, labels in ipairs(window.sectionTitles) do
    if labels.name:IsShown() then
      titles[#titles + 1] = labels.name.text .. " " .. labels.count.text
    end
  end
  return titles
end

local SAVED_CHARACTERS = {
  characters = {
    ["Arsilus-Bah"] = { class = "DRUID", money = 12345, bags = {} },
    ["Otro-Bah"] = {
      class = "PRIEST", money = 999,
      bags = { { link = BagsWorld.Link(2589), count = 20 }, { link = BagsWorld.Link(2140), count = 1 } },
    },
  },
}

describe("Bags window layout", function()
  it("stacks the sections, then Free, and sizes the window", function()
    local ns = Load()
    local materials = {}
    for position = 1, 12 do
      materials[position] = { itemID = 2589 + position }
    end
    local equipment = { { itemID = 2140 }, { itemID = 19019 } }
    local layout = ns.BagWindow.ComputeLayout({
      { key = "equipment", items = equipment }, { key = "materials", items = materials },
    }, 3, 10, 36)
    assertEquals(layout.width, 416)
    assertEquals(layout.height, 332)
    assertEquals(layout.titles, {
      { key = "equipment", count = 2, x = 10, y = 68 }, { key = "materials", count = 12, x = 10, y = 130 },
      { key = "free", count = 3, x = 10, y = 232 },
    })
    assertTrue(layout.cells[2].item == equipment[2])
    assertEquals({ layout.cells[2].x, layout.cells[2].y }, { 50, 88 })
    assertTrue(layout.cells[13].item == materials[11])
    assertEquals({ layout.cells[13].x, layout.cells[13].y }, { 10, 190 })
    assertEquals(layout.free, { x = 10, y = 252 })
  end)

  it("writes the money with Forever's C_CurrencyInfo, another client's global, or the bare number", function()
    local ns, world = Load()
    assertEquals(ns.BagWindow.MoneyText(250), "250c")
    world.environment.C_CurrencyInfo = nil
    world.environment.GetCoinTextureString = function(money)
      return "global " .. money
    end
    assertEquals(ns.BagWindow.MoneyText(250), "global 250")
    world.environment.GetCoinTextureString = nil
    assertEquals(ns.BagWindow.MoneyText(250), "250")
  end)

  it("is only the header and the footer without items", function()
    local ns = Load()
    local layout = ns.BagWindow.ComputeLayout({}, nil, 10, 36)
    assertEquals(layout.height, 112)
    assertEquals(layout.titles, {})
    assertNil(layout.free)
  end)
end)

describe("Bags window", function()
  it("shows the bags by sections with the item buttons of their slots, Free and the footer", function()
    local ns, world = Load()
    world:SetBag(0, 4)
    world:Put(0, 1, 2589, 5)
    world:Put(0, 2, 2140)
    world:Put(0, 3, 5374)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame = window.frame
    assertTrue(world.environment.HealsilusBagsFrame == frame)
    assertTrue(frame:IsShown())
    assertEquals(window.title.text, "Bags")
    assertEquals({ frame:GetWidth(), frame:GetHeight() }, { 416, 354 })
    assertEquals(Titles(window), { "Equipment 1", "Materials 1", "Junk 1", "Free 1" })
    local knife = window.liveButtons["0:2"]
    assertEquals(Position(knife, frame), { "TOPLEFT", "TOPLEFT", 10, -88 })
    assertEquals(knife:GetParent():GetID(), 0)
    assertEquals(knife:GetID(), 2)
    assertTrue(knife:IsShown())
    local free = window.liveButtons["0:4"]
    assertEquals(Position(free, frame), { "TOPLEFT", "TOPLEFT", 10, -274 })
    assertTrue(free:IsShown())
    assertNil(free.healsilusItem)
    assertTrue(window.freeOverlay:IsShown())
    assertTrue(window.freeOverlay.points[1].relativeTo == free)
    assertEquals(window.freeLabel.text, "1")
    assertEquals(window.footerSlots.text, "1/4 free")
    assertEquals(window.footerMoney.text, "12345c")
    assertEquals(window.liveCount, 4)
    assertTrue(world.environment.UISpecialFrames[1] == "HealsilusBagsFrame")
  end)

  it("follows the items per row and the item size", function()
    local ns, world = Load({ settings = { columns = 6, itemSize = 30 } })
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(window.frame:GetWidth(), 300)
    assertEquals(window.liveButtons["0:1"]:GetWidth(), 30)
    ns.db.settings.columns = 12
    window:Refresh()
    assertEquals(window.frame:GetWidth(), 20 + 12 * 30 + 11 * 4)
  end)

  it("creates and moves nothing in combat: repaints in place and lays out when combat ends", function()
    local ns, world = Load()
    world:SetBag(0, 3)
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local cloth, empty = window.liveButtons["0:1"], window.liveButtons["0:2"]
    assertEquals(Position(empty, window.frame), { "TOPLEFT", "TOPLEFT", 10, -150 })

    world.state.inCombat = true
    world:Put(0, 2, 118)
    world:SetBag(1, 2)
    window:Refresh()
    assertEquals(Position(empty, window.frame), { "TOPLEFT", "TOPLEFT", 10, -150 })
    assertEquals(empty.icon.texture, 134830)
    assertEquals(window.liveCount, 3)
    assertEquals(world.core.CombatQueue:Count(), 1)

    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertEquals(Titles(window), { "Consumables 1", "Materials 1", "Free 3" })
    assertEquals(Position(empty, window.frame), { "TOPLEFT", "TOPLEFT", 10, -88 })
    assertEquals(Position(cloth, window.frame), { "TOPLEFT", "TOPLEFT", 10, -150 })
    assertTrue(window.liveButtons["0:3"]:IsShown())
    assertEquals(window.liveCount, 5)
  end)

  it("dims what does not match the search without moving anything, and Escape clears it", function()
    local ns, world = Load()
    world:Put(0, 1, 2589)
    world:Put(0, 2, 4306)
    world:Put(0, 3, 118)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local silk = window.liveButtons["0:2"]
    local before = Position(silk, window.frame)
    window.searchBox:SetText("LINEN")
    assertEquals(window.liveButtons["0:1"]:GetAlpha(), 1)
    assertEquals(silk:GetAlpha(), 0.25)
    assertEquals(window.liveButtons["0:3"]:GetAlpha(), 0.25)
    assertEquals(window.liveButtons["0:4"]:GetAlpha(), 0.25)
    assertFalse(window.searchHint:IsShown())
    assertEquals(Position(silk, window.frame), before)
    window.searchBox:RunScript("OnEscapePressed")
    assertEquals(window.searchBox:GetText(), "")
    assertEquals(silk:GetAlpha(), 1)
    assertTrue(window.searchHint:IsShown())
  end)

  it("moves an item to another section with Alt + right click, and back with Automatic", function()
    local ns, world = Load()
    world:Put(0, 1, 6948)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    assertEquals(Titles(window)[1], "Other 1")
    world.altDown = true
    window.liveButtons["0:1"]:Click("RightButton")
    local menu = world:LastMenu()
    assertEquals(menu.entries[1], { kind = "title", text = "Show in section" })
    assertFalse(menu:Find("Consumables").isSelected())
    assertTrue(menu:Find("Automatic").isSelected())
    menu:Find("Consumables").callback()
    assertEquals(ns.db.overrides, { [6948] = "consumables" })
    assertEquals(Titles(window)[1], "Consumables 1")
    window.liveButtons["0:1"]:Click("RightButton")
    world:LastMenu():Find("Automatic").callback()
    assertEquals(ns.db.overrides, {})
    assertEquals(Titles(window)[1], "Other 1")
  end)

  it("shows another character's saved bags read only, and the bank button asks for that bank", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local asked = {}
    local window = ns.BagWindow.New("bags", {
      onShowBank = function(key)
        asked[#asked + 1] = key or "current"
      end,
    })
    window:Open()
    window.bankButton:Click()
    window:OpenCharacterMenu(window.charactersButton)
    local menu = world:LastMenu()
    assertEquals(menu.entries[1].text, "|cffff7d0aArsilus|r")
    assertEquals(menu.entries[2].text, "|cffffffffOtro|r")
    assertTrue(menu.entries[1].isSelected())
    menu.entries[2].callback()
    assertEquals(window.characterKey, "Otro-Bah")
    assertEquals(window.title.text, "Bags · Otro")
    assertEquals(Titles(window), { "Equipment 1", "Materials 1" })
    assertEquals(window.savedButtons[1].healsilusItem.itemID, 2140)
    assertEquals(window.savedButtons[2].Count.text, "20")
    assertTrue(window.savedButtons[2]:IsShown())
    assertFalse(window.liveButtons["0:1"]:IsShown())
    assertFalse(window.freeOverlay:IsShown())
    assertEquals(window.footerSlots.text, "2 items (saved)")
    assertEquals(window.footerMoney.text, "999c")
    window.bankButton:Click()
    assertEquals(asked, { "current", "Otro-Bah" })

    window:OpenCharacterMenu(window.charactersButton)
    world:LastMenu().entries[1].callback()
    assertNil(window.characterKey)
    assertEquals(window.title.text, "Bags")
    assertFalse(window.savedButtons[1]:IsShown())
  end)

  it("deletes another saved character after confirming, never the current one", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    window:ShowCharacter("Otro-Bah")
    window:OpenCharacterMenu(window.charactersButton)
    local delete = world:LastMenu():Find("Delete character")
    assertEquals(#delete.entries, 1)
    assertEquals(delete.entries[1].text, "|cffffffffOtro|r")
    delete.entries[1].callback()
    local confirmation = world.confirmations[1]
    assertEquals(confirmation.name, "HEALSILUS_CONFIRM")
    assertEquals(confirmation.text, "Delete the saved bags and bank of Otro?")
    confirmation.data()
    assertNil(ns.db.characters["Otro-Bah"])
    assertTrue(ns.db.characters["Arsilus-Bah"] ~= nil)
    assertNil(window.characterKey)
    assertEquals(window.title.text, "Bags")
  end)

  it("says when a character has no saved bank, and shows the live bank at the banker", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local bank = ns.BagWindow.New("bank", {})
    assertTrue(world.environment.HealsilusBankFrame == bank.frame)
    assertNil(bank.bankButton)
    bank:ShowCharacter("Otro-Bah")
    bank:Open()
    assertEquals(bank.title.text, "Bank · Otro")
    assertTrue(bank.message:IsShown())
    assertEquals(bank.message.text, "No bank saved for Otro yet: visit a banker with that character.")
    assertEquals(bank.frame:GetHeight(), 142)

    ns.bankOpen = true
    world:SetBag(5, 4)
    world:Put(5, 1, 2589)
    bank:ShowCharacter("Arsilus-Bah")
    assertNil(bank.characterKey)
    assertFalse(bank.message:IsShown())
    assertEquals(bank.title.text, "Bank")
    assertEquals(bank.liveButtons["5:1"]:GetParent():GetID(), 5)
    assertTrue(bank.liveButtons["5:1"]:IsShown())
    assertEquals(bank.footerSlots.text, "3/4 free")
  end)

  it("remembers where it was dragged, and the bank starts beside the bags", function()
    local ns, world = Load()
    local window = ns.BagWindow.New("bags", {})
    local UIParent = world.environment.UIParent
    assertEquals(Position(window.frame, UIParent), { "BOTTOMRIGHT", "BOTTOMRIGHT", -60, 110 })
    window.frame:ClearAllPoints()
    window.frame:SetPoint("CENTER", UIParent, "CENTER", 30, -40)
    window.frame:RunScript("OnDragStop")
    assertEquals(ns.db.positions.bags, { point = "CENTER", relativePoint = "CENTER", x = 30, y = -40 })
    local again = ns.BagWindow.New("bags", {})
    assertEquals(Position(again.frame, UIParent), { "CENTER", "CENTER", 30, -40 })
    local bank = ns.BagWindow.New("bank", { anchor = window.frame })
    assertEquals(Position(bank.frame, window.frame), { "TOPRIGHT", "TOPLEFT", -12, 0 })
  end)

  it("moves when dragged by its background, with the move cursor, and drops where it is if closed mid drag", function()
    local ns, world = Load()
    local environment = world.environment
    local cursors = {}
    environment.SetCursor = function(cursor)
      cursors[#cursors + 1] = cursor
    end
    environment.ResetCursor = function()
      cursors[#cursors + 1] = "reset"
    end
    local window = ns.BagWindow.New("bags", {})
    local frame = window.frame
    local moves = {}
    frame.StartMoving = function()
      moves[#moves + 1] = "start"
    end
    frame.StopMovingOrSizing = function()
      moves[#moves + 1] = "stop"
    end
    frame:RunScript("OnEnter")
    frame:RunScript("OnLeave")
    assertEquals(cursors, { "UI_MOVE_CURSOR", "reset" })
    window:Open()
    frame:RunScript("OnDragStart")
    assertTrue(window.moving)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", environment.UIParent, "TOPLEFT", 200, -150)
    window:Close()
    assertEquals(moves, { "start", "stop" })
    assertFalse(window.moving)
    assertEquals(ns.db.positions.bags, { point = "TOPLEFT", relativePoint = "TOPLEFT", x = 200, y = -150 })
  end)

  it("goes back to its default place and forgets the saved one", function()
    local ns, world = Load({ positions = { bags = { point = "CENTER", relativePoint = "CENTER", x = 5, y = 6 } } })
    local window = ns.BagWindow.New("bags", {})
    local UIParent = world.environment.UIParent
    assertEquals(Position(window.frame, UIParent), { "CENTER", "CENTER", 5, 6 })
    window:ResetPosition()
    assertNil(ns.db.positions.bags)
    assertEquals(Position(window.frame, UIParent), { "BOTTOMRIGHT", "BOTTOMRIGHT", -60, 110 })
  end)

  it("repaints only the asked slots, the cooldowns or the money, without laying out again", function()
    local ns, world = Load()
    world:Put(0, 1, 2589, 2)
    world:Put(0, 2, 118)
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local cloth, potion = window.liveButtons["0:1"], window.liveButtons["0:2"]
    local before = Position(potion, window.frame)
    world:Put(0, 1, 2589, 2, { locked = true })
    world:Put(0, 2, 118, 1, { locked = true })
    window:RepaintSlots({ ["0:1"] = true })
    assertEquals(cloth.desaturated, true)
    assertEquals(potion.desaturated, false)
    world.cooldowns["0:2"] = { 50, 120, 1 }
    window:RefreshCooldowns()
    assertEquals(potion.Cooldown.cooldownSet, { 50, 120, 1 })
    world.money = 777
    window:UpdateMoney()
    assertEquals(window.footerMoney.text, "777c")
    assertEquals(Position(potion, window.frame), before)
  end)

  it("lays out when opened only if something changed while it was closed", function()
    local ns, world = Load()
    world:Put(0, 1, 2589)
    local window = ns.BagWindow.New("bags", {})
    assertTrue(window.dirty)
    window:Open()
    assertFalse(window.dirty)
    window:Close()
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    window:Open()
    assertEquals(reads, 0)
    window:Close()
    window.dirty = true
    window:Open()
    assertEquals(reads, 1)
  end)

  it("shows each equipped bag in the footer with its icon and size, before the free slots", function()
    local ns, world = Load()
    world:SetBag(1, 14)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local frame = window.frame
    local slots = window.bagSlots.buttons
    assertEquals(#slots, 4)
    assertEquals(Position(slots[1], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 5 })
    assertEquals(Position(slots[2], frame), { "BOTTOMLEFT", "BOTTOMLEFT", 37, 5 })
    assertEquals(slots[1].icon.texture, 133654)
    assertEquals(slots[1].icon.desaturated, false)
    assertEquals(slots[1].Count.text, "14")
    assertEquals(slots[2].icon.texture, ns.BagSlots.EMPTY_ICON)
    assertEquals(slots[2].Count.text, "")
    assertEquals(Position(window.footerSlots, frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10 + 4 * 24 + 3 * 3 + 6, 11 })
  end)

  it("puts the bag on the cursor in a slot by dropping or clicking, and picks one up by dragging", function()
    local ns, world = Load()
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local full, empty = window.bagSlots.buttons[1], window.bagSlots.buttons[2]
    empty:Click()
    empty:RunScript("OnDragStart")
    assertEquals(world.bagActions, {})
    world.cursorItem = 4245
    empty:RunScript("OnReceiveDrag")
    full:Click()
    assertEquals(world.bagActions, { { "put", 21 }, { "put", 20 } })
    world.cursorItem = nil
    full:RunScript("OnDragStart")
    assertEquals(world.bagActions[3], { "pickup", 20 })
    world.altDown = true
    full:Click()
    assertEquals(world.modifiedLink, BagsWorld.Link(14046))
    assertEquals(#world.bagActions, 3)
  end)

  it("neither takes nor puts bags in combat", function()
    local ns, world = Load()
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local full, empty = window.bagSlots.buttons[1], window.bagSlots.buttons[2]
    world.state.inCombat = true
    world.cursorItem = 4245
    empty:RunScript("OnReceiveDrag")
    empty:Click()
    full:RunScript("OnDragStart")
    assertEquals(world.bagActions, {})
  end)

  it("says what each bag slot holds and how to change it", function()
    local ns, world = Load()
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local full, empty = window.bagSlots.buttons[1], window.bagSlots.buttons[2]
    full:RunScript("OnEnter")
    assertEquals(world.tooltipInventorySlot, 20)
    assertNil(world.tooltipText)
    assertEquals(world.tooltipLines[#world.tooltipLines].left, ns.L.BAG_SLOT_HINT)
    assertEquals(full.borderColor, { ns.Core.Widgets.THEME.accent[1], ns.Core.Widgets.THEME.accent[2],
      ns.Core.Widgets.THEME.accent[3] })
    full:RunScript("OnLeave")
    empty:RunScript("OnEnter")
    assertEquals(world.tooltipText, "Empty bag slot")
  end)

  it("lights only the items of the bag under the mouse, and goes back to the search when it leaves", function()
    local ns, world = Load()
    world:SetBag(0, 1)
    world:SetBag(1, 1)
    world:Put(0, 1, 2589)
    world:Put(1, 1, 118)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local cloth, potion = window.liveButtons["0:1"], window.liveButtons["1:1"]
    local bagSlot = window.bagSlots.buttons[1]
    bagSlot:RunScript("OnEnter")
    assertEquals(cloth:GetAlpha(), 0.25)
    assertEquals(potion:GetAlpha(), 1)
    bagSlot:RunScript("OnLeave")
    assertEquals(cloth:GetAlpha(), 1)
    assertEquals(potion:GetAlpha(), 1)
    window.searchBox:SetText("LINEN")
    bagSlot:RunScript("OnEnter")
    bagSlot:RunScript("OnLeave")
    assertEquals(cloth:GetAlpha(), 1)
    assertEquals(potion:GetAlpha(), 0.25)
  end)

  it("repaints the bag slots when a bag is picked up or swapped, and hides them for saved characters", function()
    local ns, world = Load(SAVED_CHARACTERS)
    world:SetBag(1, 14)
    world.equipped[20] = { itemID = 14046 }
    local window = ns.BagWindow.New("bags", {})
    window:Open()
    local bagSlot = window.bagSlots.buttons[1]
    world.equipped[20].locked = true
    window:UpdateBagSlots()
    assertEquals(bagSlot.icon.desaturated, true)
    world.equipped[20] = { itemID = 4245 }
    world:SetBag(1, 6)
    window:Refresh()
    assertEquals(bagSlot.icon.texture, 133652)
    assertEquals(bagSlot.icon.desaturated, false)
    assertEquals(bagSlot.Count.text, "6")

    window:ShowCharacter("Otro-Bah")
    assertFalse(bagSlot:IsShown())
    assertEquals(Position(window.footerSlots, window.frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10, 11 })
    world.equipped[20].locked = true
    window:UpdateBagSlots()
    assertEquals(bagSlot.icon.desaturated, false)
    window:ShowCharacter(nil)
    assertTrue(bagSlot:IsShown())
    assertEquals(bagSlot.icon.desaturated, true)
  end)
end)

-- En el banquero: pestaña 1 (bolsa 5) de serie, la 2 comprada con una bolsa de 6 casillas (bolsa 6), la 3
-- se puede comprar y la 4 no todavía.
local function OpenBankAtBanker(ns, world)
  ns.bankOpen = true
  world:SetBag(5, 4)
  world:SetBag(6, 6)
  world.bankTabs = { max = 4, purchased = 2, cost = 50000, bags = { [2] = { itemID = 14046 } } }
  world.money = 100000
  local bank = ns.BagWindow.New("bank", {})
  bank:Open()
  return bank, bank.bagSlots.buttons, world.environment.HealsilusBankPurchaseButton
end

-- El botón de comprar ocupa justo ese hueco (y solo ese punto).
local function Covers(overlay, slot)
  return #overlay.points == 1 and overlay.points[1].point == "ALL" and overlay.points[1].relativeTo == slot
end

describe("Bank bag slots", function()
  it("shows the bag of each bought bank slot, the next one to buy and the locked rest", function()
    local ns, world = Load()
    local bank, slots = OpenBankAtBanker(ns, world)
    assertEquals(bank.bagSlots.count, 3)
    assertEquals(slots[1].icon.texture, 133654)
    assertEquals(slots[1].Count.text, "6")
    assertFalse(slots[1].lock:IsShown())
    assertEquals(slots[1].icon.desaturated, false)
    assertTrue(slots[2].healsilusBuyable)
    assertTrue(slots[2].lock:IsShown())
    assertEquals(slots[2].icon.desaturated, true)
    assertEquals(slots[2].icon.texture, ns.BagSlots.EMPTY_ICON)
    local accent = ns.Core.Widgets.THEME.accent
    assertEquals(slots[2].borderColor, { accent[1], accent[2], accent[3] })
    assertFalse(slots[3].healsilusBuyable)
    assertTrue(slots[3].lock:IsShown())
    assertEquals(Position(bank.footerSlots, bank.frame), { "BOTTOMLEFT", "BOTTOMLEFT", 10 + 3 * 24 + 2 * 3 + 6, 11 })
  end)

  it("buys the next slot through Blizzard's own buy button, with its price in the tooltip", function()
    local ns, world = Load()
    local bank, slots, overlay = OpenBankAtBanker(ns, world)
    assertEquals(overlay.template, "SecureActionButtonTemplate")
    assertTrue(overlay:IsShown())
    assertTrue(Covers(overlay, slots[2]), "the buy button covers that slot")
    assertEquals(overlay:GetAttribute("type"), "click")
    assertTrue(overlay:GetAttribute("clickbutton") == world.environment.BankFrame.BankPanel.PurchaseButton)
    overlay:RunScript("OnEnter")
    assertTrue(slots[2].healsilusHovered)
    assertEquals(world.tooltipText, "Buy this bank bag slot")
    assertEquals(world.tooltipLines[#world.tooltipLines - 1], { left = "Price: 50000c", color = { 1, 1, 1 } })
    assertEquals(world.tooltipLines[#world.tooltipLines].left, ns.L.BANK_SLOT_BUY_CLICK)
    overlay:RunScript("OnLeave")
    assertFalse(slots[2].healsilusHovered)
    world.money = 100
    bank:UpdateBagSlots()
    slots[2]:RunScript("OnEnter")
    assertEquals(world.tooltipLines[#world.tooltipLines - 1].color, { 1, 0.2, 0.2 })
    slots[3]:RunScript("OnEnter")
    assertEquals(world.tooltipText, "Bank bag slot not bought")

    world.bankTabs.purchased = 3
    bank:Refresh()
    assertFalse(slots[2].healsilusBuyable)
    assertTrue(Covers(overlay, slots[3]), "the buy button covers that slot")
    world.bankTabs.purchased = 4
    bank:Refresh()
    assertFalse(overlay:IsShown())
    assertEquals(overlay.points, {})
  end)

  it("swaps and takes the bag of a bought slot like Blizzard, and lights its items", function()
    local ns, world = Load()
    local bank, slots = OpenBankAtBanker(ns, world)
    world:Put(5, 1, 2589)
    world:Put(6, 1, 118)
    bank:Refresh()
    local bagTabs = ns.BankSlots
    assertTrue(bagTabs.SOURCE == bank.bagSlots.source)
    world.cursorItem = 4245
    slots[1]:RunScript("OnReceiveDrag")
    slots[1]:Click()
    slots[2]:RunScript("OnReceiveDrag")
    world.cursorItem = nil
    slots[1]:RunScript("OnDragStart")
    slots[2]:RunScript("OnDragStart")
    assertEquals(world.bagActions, { { "container", -2, 2 }, { "container", -2, 2 }, { "container", -2, 2 } })
    world.altDown = true
    slots[1]:Click()
    assertEquals(world.modifiedLink, BagsWorld.Link(14046))
    world.altDown = false
    world.state.inCombat = true
    world.cursorItem = 4245
    slots[1]:RunScript("OnReceiveDrag")
    slots[1]:RunScript("OnDragStart")
    assertEquals(#world.bagActions, 3)
    world.state.inCombat = false

    slots[1]:RunScript("OnEnter")
    assertEquals(world.tooltipBagItem, { -2, 2 })
    assertEquals(bank.liveButtons["5:1"]:GetAlpha(), 0.25)
    assertEquals(bank.liveButtons["6:1"]:GetAlpha(), 1)
    slots[1]:RunScript("OnLeave")
    slots[2]:RunScript("OnEnter")
    assertEquals(bank.liveButtons["5:1"]:GetAlpha(), 1)
    assertEquals(bank.liveButtons["6:1"]:GetAlpha(), 1)
  end)

  it("takes the buy button away when the bank window closes or shows a saved bank, never in combat", function()
    local ns, world = Load(SAVED_CHARACTERS)
    local bank, slots, overlay = OpenBankAtBanker(ns, world)
    bank:Close()
    assertFalse(overlay:IsShown())
    assertEquals(overlay.points, {})
    bank:Open()
    assertTrue(overlay:IsShown())
    assertTrue(Covers(overlay, slots[2]), "the buy button covers that slot")

    world.state.inCombat = true
    bank:ReleaseBagSlots()
    bank:ArrangeBagSlots()
    assertTrue(overlay:IsShown())
    world.state.inCombat = false
    bank:ReleaseBagSlots()
    assertFalse(overlay:IsShown())

    bank:Open()
    bank:ArrangeBagSlots()
    assertTrue(overlay:IsShown())
    bank:ShowCharacter("Otro-Bah")
    assertFalse(slots[1]:IsShown())
    assertFalse(overlay:IsShown())
  end)

  it("has no bank bag slots in a client without Forever's bank tabs", function()
    local ns, world = Load()
    world.environment.C_Bank.FetchMaxNumBankTabs = nil
    local bank = ns.BagWindow.New("bank", {})
    assertNil(bank.bagSlots)
    assertNil(world.environment.HealsilusBankPurchaseButton)
  end)
end)

describe("Bags window closing", function()

  it("tells its owner when it closes and forgets the character it was showing", function()
    local ns = Load(SAVED_CHARACTERS)
    local closed = {}
    local window = ns.BagWindow.New("bags", {
      onClosed = function(closedWindow)
        closed[#closed + 1] = closedWindow
      end,
    })
    window:Open()
    window:ShowCharacter("Otro-Bah")
    window.closeButton:Click()
    assertFalse(window:IsOpen())
    assertEquals(#closed, 1)
    assertTrue(closed[1] == window)
    assertNil(window.characterKey)
    window:Toggle()
    assertTrue(window:IsOpen())
    window:SetOpen(false)
    assertFalse(window:IsOpen())
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_bag_window.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL ("cannot open Healsilus_Bags/Frames/BagWindow.lua").

- [ ] **Step 2: Implementación**

Las bolsas equipadas del pie (verlas, cambiarlas y quitarlas), antes que la ventana que las usa:

<!-- file: Healsilus_Bags/Frames/BagSlots.lua -->
```lua
-- Fila de huecos de bolsa en el pie de una ventana, como Bagnon y la barra de bolsas de Blizzard: icono,
-- número de casillas y tooltip de cada uno. Soltar una bolsa encima (o hacer clic con ella en el cursor)
-- la pone en ese hueco y cambia la que hubiera; arrastrar una la coge para quitarla o moverla; Mayús +
-- clic la enlaza en el chat. Al pasar el ratón por una, sus objetos se quedan encendidos y los demás se
-- apagan (onFocus). En combate no se cogen ni se ponen bolsas. Solo se ven con lo de ahora, no con lo
-- guardado de otro personaje.
-- Qué huecos hay y cómo se leen y cambian lo dice su fuente: BagSlots.EQUIPPED (bolsas equipadas, aquí)
-- o la del banco (BankSlots). Las bolsas equipadas usan las funciones del cliente como
-- Blizzard_MainMenuBarBagButtons en Forever: PutItemInBag, PickupBagFromSlot y SetInventoryItem con el
-- hueco de inventario de la bolsa (C_Container.ContainerIDToInventoryID).
local _, ns = ...
local L = ns.L

local BagSlots = {}
ns.BagSlots = BagSlots

BagSlots.SIZE = 24
BagSlots.SPACING = 3
BagSlots.BOTTOM = 5
BagSlots.EMPTY_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
-- Candado de los huecos sin comprar (el del banco de Blizzard).
BagSlots.LOCK_ATLAS = "bankslot-icon-lock"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SLOT_BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }
local ICON_CROP = 0.08

local function Theme()
  return ns.Core.Widgets.THEME
end

-- Bolsas que se pueden cambiar: las equipadas; la mochila no.
function BagSlots.BagIDs()
  local ids = {}
  for _, bag in ipairs(ns.Inventory.BagIDs()) do
    if bag ~= (BACKPACK_CONTAINER or 0) then
      ids[#ids + 1] = bag
    end
  end
  return ids
end

-- Borde de color con el ratón encima o si el hueco se puede comprar.
local function Paint(button)
  local control, border = Theme().control, Theme().border
  local edge = (button.healsilusHovered or button.healsilusBuyable) and Theme().accent or border
  button:SetBackdropColor(control[1], control[2], control[3], control[4])
  button:SetBackdropBorderColor(edge[1], edge[2], edge[3])
end

-- texture: icono de la bolsa (nil: el del hueco vacío). grey: cogida o sin comprar. size: casillas (0: nada).
function BagSlots.Paint(button, texture, grey, size)
  button.icon:SetTexture(texture or BagSlots.EMPTY_ICON)
  button.icon:SetDesaturated(grey == true)
  button.Count:SetText(size > 0 and tostring(size) or "")
  Paint(button)
end

-- Tooltip de un hueco comprado: lo que hace showBag (true si había bolsa que enseñar) o "hueco vacío",
-- y la ayuda para cambiarla.
function BagSlots.BagTooltip(button, showBag)
  local shown = button.healsilusEquipped and showBag()
  if not shown then
    GameTooltip:SetText(L.BAG_SLOT_EMPTY, 1, 1, 1)
  end
  GameTooltip:AddLine(L.BAG_SLOT_HINT, 0.8, 0.8, 0.8, true)
end

-- Fuente de las bolsas equipadas. Cada fuente tiene IDs() (lo que va en cada hueco), Setup(botón, id),
-- Update(botón, contexto), Link, Put (devuelve true si había algo en el cursor), Pickup y Tooltip; y, si
-- quiere, Prepare() (el contexto de cada Update), Arrange(fila) y Release(fila).
local Equipped = {}
BagSlots.EQUIPPED = Equipped

Equipped.IDs = BagSlots.BagIDs

function Equipped.Setup(button, bag)
  button.healsilusBag = bag
  button.healsilusInventorySlot = C_Container.ContainerIDToInventoryID(bag)
end

-- Icono (o el del hueco vacío), casillas de la bolsa y gris mientras está cogida.
function Equipped.Update(button)
  local slot = button.healsilusInventorySlot
  local texture = GetInventoryItemTexture("player", slot)
  button.healsilusEquipped = texture ~= nil
  button.healsilusFocus = button.healsilusBag
  local size = 0
  if texture then
    size = C_Container.GetContainerNumSlots(button.healsilusBag) or 0
  end
  BagSlots.Paint(button, texture, IsInventoryItemLocked(slot) == true, size)
end

function Equipped.Link(button)
  return button.healsilusEquipped and GetInventoryItemLink("player", button.healsilusInventorySlot) or nil
end

function Equipped.Put(button)
  if InCombatLockdown() or not CursorHasItem() then
    return false
  end
  PutItemInBag(button.healsilusInventorySlot)
  return true
end

function Equipped.Pickup(button)
  if InCombatLockdown() or not button.healsilusEquipped then
    return
  end
  PickupBagFromSlot(button.healsilusInventorySlot)
end

function Equipped.Tooltip(button)
  BagSlots.BagTooltip(button, function()
    return GameTooltip:SetInventoryItem("player", button.healsilusInventorySlot)
  end)
end

-- Pone la bolsa del cursor en ese hueco. Devuelve true si había algo en el cursor.
function BagSlots.Put(button)
  return button.healsilusSource.Put(button)
end

-- Coge la bolsa de ese hueco (para quitarla o moverla a otro).
function BagSlots.Pickup(button)
  button.healsilusSource.Pickup(button)
end

function BagSlots.OnClick(button)
  local link = button.healsilusSource.Link(button)
  if link and IsModifiedClick("CHATLINK") then
    HandleModifiedItemClick(link)
    return
  end
  BagSlots.Put(button)
end

function BagSlots.ShowTooltip(button)
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  button.healsilusSource.Tooltip(button)
  GameTooltip:Show()
end

local function CreateSlot(row, parent)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(BagSlots.SIZE, BagSlots.SIZE)
  button:SetBackdrop(SLOT_BACKDROP)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  button.icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  button.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  button.Count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
  button.lock = button:CreateTexture(nil, "OVERLAY")
  button.lock:SetAllPoints(button.icon)
  button.lock:SetAtlas(BagSlots.LOCK_ATLAS)
  button.lock:Hide()
  button.healsilusSource = row.source
  button:RegisterForClicks("LeftButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", BagSlots.OnClick)
  button:SetScript("OnReceiveDrag", BagSlots.Put)
  button:SetScript("OnDragStart", BagSlots.Pickup)
  button:SetScript("OnEnter", function(self)
    self.healsilusHovered = true
    Paint(self)
    BagSlots.ShowTooltip(self)
    if row.onFocus then
      row.onFocus(self.healsilusFocus)
    end
  end)
  button:SetScript("OnLeave", function(self)
    self.healsilusHovered = false
    Paint(self)
    GameTooltip:Hide()
    if row.onFocus then
      row.onFocus(nil)
    end
  end)
  Paint(button)
  return button
end

local Row = {}
Row.__index = Row

-- parent: la ventana. left: margen izquierdo. onFocus(bolsa o nil) al entrar y salir el ratón.
-- source: BagSlots.EQUIPPED si no se dice otra.
function BagSlots.New(parent, left, onFocus, source)
  local row = setmetatable({
    buttons = {}, count = 0, parent = parent, left = left, onFocus = onFocus, source = source or Equipped,
    shown = true,
  }, Row)
  row:Rebuild()
  return row
end

-- Un botón por cada id de la fuente (los que sobran se esconden). Los huecos pueden cambiar: los del
-- banco solo se conocen del todo al hablar con el banquero.
function Row:Rebuild()
  local ids = self.source.IDs()
  for position, id in ipairs(ids) do
    local button = self.buttons[position]
    if not button then
      button = CreateSlot(self, self.parent)
      button:SetPoint("BOTTOMLEFT", self.parent, "BOTTOMLEFT",
        self.left + (position - 1) * (BagSlots.SIZE + BagSlots.SPACING), BagSlots.BOTTOM)
      self.buttons[position] = button
    end
    self.source.Setup(button, id)
  end
  self.count = #ids
  for position = self.count + 1, #self.buttons do
    self.buttons[position]:Hide()
  end
end

-- Ancho de la fila (0 sin huecos).
function Row:Width()
  if self.count == 0 then
    return 0
  end
  return self.count * BagSlots.SIZE + (self.count - 1) * BagSlots.SPACING
end

function Row:Update()
  self:Rebuild()
  local context = self.source.Prepare and self.source.Prepare() or nil
  for position = 1, self.count do
    local button = self.buttons[position]
    button:SetShown(self.shown)
    self.source.Update(button, context)
  end
  self:Arrange()
end

function Row:SetShown(shown)
  self.shown = shown
  for position, button in ipairs(self.buttons) do
    button:SetShown(shown and position <= self.count)
  end
  self:Arrange()
end

-- Lo que la fuente tenga que colocar encima de sus huecos (el botón de comprar del banco).
function Row:Arrange()
  if self.source.Arrange then
    self.source.Arrange(self)
  end
end

-- Lo quita antes de cerrar la ventana o de entrar en combate.
function Row:Release()
  if self.source.Release then
    self.source.Release(self)
  end
end
```

Los huecos de bolsa del banco (pestañas de Forever: ver, cambiar y comprar):

<!-- file: Healsilus_Bags/Frames/BankSlots.lua -->
```lua
-- Huecos de bolsa del banco en el pie de la ventana del banco, como el banco de Blizzard en Forever
-- (Blizzard_UIPanels_Game/Camelot/BankFrame.lua). Allí se llaman pestañas: la primera es el banco de
-- serie y cada una de las demás lleva una bolsa y hay que comprarla. Con el banquero:
--   - un hueco comprado se ve y se cambia como las bolsas equipadas (BagSlots): la bolsa está en
--     (Enum.BagIndex.Characterbanktab, pestaña) y sus objetos en la bolsa CharacterBankTab_1 + pestaña - 1;
--     soltar o coger es C_Container.PickupContainerItem con ese sitio, como Blizzard;
--   - el siguiente sin comprar lleva el borde de color: un clic lo compra. Comprar es una acción
--     protegida, así que el clic va al botón de comprar de Blizzard (su banco sigue abierto, escondido)
--     con un botón seguro invisible encima del hueco (SecureActionButtonTemplate, type "click"). Blizzard
--     pide confirmarlo y enseña el precio. Ese botón seguro solo se coloca fuera de combate: se quita
--     justo antes (PLAYER_REGEN_DISABLED) y vuelve al salir, para que la ventana se pueda seguir moviendo
--     y cerrando en combate;
--   - los demás sin comprar llevan el candado.
local _, ns = ...
local L = ns.L

local BankSlots = {}
ns.BankSlots = BankSlots

-- La pestaña 1 es el banco de serie: no lleva bolsa.
BankSlots.FIRST_TAB = 2
BankSlots.OVERLAY_NAME = "HealsilusBankPurchaseButton"

-- Si el cliente tiene el banco por pestañas de Forever.
function BankSlots.Available()
  return C_Bank ~= nil and C_Bank.FetchMaxNumBankTabs ~= nil and C_Bank.FetchPurchasedBankTabData ~= nil
    and Enum ~= nil and Enum.BagIndex ~= nil and Enum.BagIndex.Characterbanktab ~= nil
    and Enum.BagIndex.CharacterBankTab_1 ~= nil and Enum.BankType ~= nil and ItemLocation ~= nil
end

local function BankType()
  return Enum.BankType.Character
end

-- El botón de comprar del banco de Blizzard.
function BankSlots.BlizzardPurchaseButton()
  local panel = BankFrame and BankFrame.BankPanel
  return (panel and panel.PurchaseButton) or BankFramePurchaseButton
end

local Source = {}
BankSlots.SOURCE = Source

function Source.IDs()
  local ids = {}
  local maximum = C_Bank.FetchMaxNumBankTabs(BankType()) or 0
  for tab = BankSlots.FIRST_TAB, maximum do
    ids[#ids + 1] = tab
  end
  return ids
end

function Source.Setup(button, tab)
  button.healsilusTab = tab
  button.healsilusBag = Enum.BagIndex.CharacterBankTab_1 + tab - 1
  button.healsilusLocation = ItemLocation:CreateFromBagAndSlot(Enum.BagIndex.Characterbanktab, tab)
end

-- Pestañas compradas (purchased[pestaña], como Blizzard), la siguiente que se puede comprar y su precio.
function Source.Prepare()
  local bankType = BankType()
  local purchased = C_Bank.FetchPurchasedBankTabData(bankType) or {}
  local context = { purchased = purchased, nextTab = nil, cost = nil }
  if C_Bank.CanPurchaseBankTab and C_Bank.CanPurchaseBankTab(bankType) == true then
    context.nextTab = #purchased + 1
    context.cost = C_Bank.FetchNextPurchasableBankTabData and C_Bank.FetchNextPurchasableBankTabData(bankType)
  end
  return context
end

function Source.Update(button, context)
  local tab = button.healsilusTab
  local purchased = context.purchased[tab] ~= nil
  local location = button.healsilusLocation
  local hasBag = purchased and C_Item.DoesItemExist(location) == true
  button.healsilusEquipped = hasBag
  button.healsilusFocus = purchased and button.healsilusBag or nil
  button.healsilusBuyable = not purchased and tab == context.nextTab
  button.healsilusCost = button.healsilusBuyable and context.cost or nil
  local texture, locked, size = nil, false, 0
  if hasBag then
    texture = C_Item.GetItemIcon(location)
    locked = C_Item.IsLocked(location) == true
    size = C_Container.GetContainerNumSlots(button.healsilusBag) or 0
  end
  button.lock:SetShown(not purchased)
  ns.BagSlots.Paint(button, texture, locked or not purchased, size)
end

function Source.Link(button)
  return button.healsilusEquipped and C_Item.GetItemLink(button.healsilusLocation) or nil
end

function Source.Put(button)
  if InCombatLockdown() or not CursorHasItem() or button.healsilusFocus == nil then
    return false
  end
  C_Container.PickupContainerItem(Enum.BagIndex.Characterbanktab, button.healsilusTab)
  return true
end

function Source.Pickup(button)
  if InCombatLockdown() or not button.healsilusEquipped then
    return
  end
  C_Container.PickupContainerItem(Enum.BagIndex.Characterbanktab, button.healsilusTab)
end

function Source.Tooltip(button)
  if button.healsilusFocus ~= nil then
    ns.BagSlots.BagTooltip(button, function()
      return GameTooltip:SetBagItem(Enum.BagIndex.Characterbanktab, button.healsilusTab)
    end)
  elseif button.healsilusBuyable then
    GameTooltip:SetText(L.BANK_SLOT_BUY, 1, 1, 1)
    local cost = button.healsilusCost
    if cost and cost.tabCost then
      local green = cost.canAfford == false and 0.2 or 1
      GameTooltip:AddLine(string.format(L.BANK_SLOT_COST, ns.BagWindow.MoneyText(cost.tabCost)), 1, green, green)
    end
    local hint = InCombatLockdown() and L.BANK_SLOT_BUY_COMBAT or L.BANK_SLOT_BUY_CLICK
    GameTooltip:AddLine(hint, 0.8, 0.8, 0.8, true)
  else
    GameTooltip:SetText(L.BANK_SLOT_LOCKED, 1, 1, 1)
    GameTooltip:AddLine(L.BANK_SLOT_BUY_FIRST, 0.8, 0.8, 0.8, true)
  end
end

-- El hueco que se puede comprar, si la fila se ve en una ventana abierta.
local function BuyableSlot(row)
  if not row.shown or not row.parent:IsShown() then
    return nil
  end
  for position = 1, row.count do
    local button = row.buttons[position]
    if button.healsilusBuyable then
      return button
    end
  end
  return nil
end

-- Pone el botón seguro encima del hueco que se puede comprar, o lo quita. En combate no se toca (se
-- quitó antes de entrar y se vuelve a poner al salir).
function Source.Arrange(row)
  local overlay = row.purchaseOverlay
  if InCombatLockdown() or not overlay then
    return
  end
  local blizzard = BankSlots.BlizzardPurchaseButton()
  local target = blizzard and BuyableSlot(row)
  overlay:ClearAllPoints()
  if target then
    overlay:SetAttribute("clickbutton", blizzard)
    overlay:SetAllPoints(target)
    overlay.healsilusSlot = target
    overlay:Show()
  else
    overlay.healsilusSlot = nil
    overlay:Hide()
  end
end

function Source.Release(row)
  local overlay = row.purchaseOverlay
  if InCombatLockdown() or not overlay then
    return
  end
  overlay.healsilusSlot = nil
  overlay:Hide()
  overlay:ClearAllPoints()
end

-- Botón seguro invisible: su clic es el del botón de comprar de Blizzard. El ratón encima pinta el
-- hueco de debajo y su tooltip, como si estuviera sobre él.
local function CreatePurchaseOverlay()
  local overlay = CreateFrame("Button", BankSlots.OVERLAY_NAME, UIParent, "SecureActionButtonTemplate")
  overlay:SetFrameStrata("DIALOG")
  overlay:RegisterForClicks("LeftButtonUp")
  overlay:SetAttribute("type", "click")
  overlay:Hide()
  local function Forward(script)
    return function(self)
      local slot = self.healsilusSlot
      local handler = slot and slot:GetScript(script)
      if handler then
        handler(slot)
      end
    end
  end
  overlay:SetScript("OnEnter", Forward("OnEnter"))
  overlay:SetScript("OnLeave", Forward("OnLeave"))
  return overlay
end

-- Fila de huecos del banco (BagSlots.New con esta fuente) o nil si el cliente no tiene estas pestañas.
function BankSlots.New(parent, left, onFocus)
  if not BankSlots.Available() then
    return nil
  end
  local row = ns.BagSlots.New(parent, left, onFocus, Source)
  row.purchaseOverlay = CreatePurchaseOverlay()
  return row
end
```

La ventana:

<!-- file: Healsilus_Bags/Frames/BagWindow.lua -->
```lua
-- Ventanas de bolsas y de banco: cabecera (título, buscador, personajes, banco y cerrar), los objetos en
-- apartados apilados, el apartado Libres y el pie (huecos de bolsa: BagSlots en la de bolsas y BankSlots
-- en la del banco; huecos libres y oro). Muestran lo que lleva el personaje
-- ahora mismo (botones de Blizzard, uno por hueco) o lo guardado (botones de solo lectura): otro
-- personaje, o tu banco lejos del banquero. Cerradas no se rehacen: se marcan (dirty) y se rehacen al
-- abrirse o justo antes de entrar en combate, para abrirse ya hechas en combate.
-- En combate no se crean ni se mueven botones: cada uno se repinta en su sitio con lo que haya en su
-- hueco y todo se reordena al salir (Core.CombatQueue).
-- Cada ventana se mueve arrastrando cualquier parte que no sea un botón, un objeto o el buscador (el
-- cursor lo avisa), también en combate: la plantilla de los botones de objeto no es protegida.
local _, ns = ...
local L = ns.L

local BagWindow = {}
ns.BagWindow = BagWindow

BagWindow.PADDING = 10
BagWindow.HEADER_HEIGHT = 68
BagWindow.SEARCH_TOP = 40
BagWindow.SECTION_TITLE_HEIGHT = 20
BagWindow.SECTION_GAP = 6
BagWindow.SPACING = 4
-- El pie lleva las bolsas equipadas (BagSlots), los huecos y el oro.
BagWindow.FOOTER_HEIGHT = 34
BagWindow.FOOTER_TEXT_BOTTOM = 11
BagWindow.FOOTER_GAP = 6
BagWindow.MESSAGE_HEIGHT = 30
BagWindow.MIN_WIDTH = 300
BagWindow.FRAME_NAMES = { bags = "HealsilusBagsFrame", bank = "HealsilusBankFrame" }

-- sections: los de Inventory.Sections. freeCount: huecos libres (nil o 0: sin apartado Libres).
-- Devuelve { width, height, titles = { { key, count, x, y } }, cells = { { item, x, y } }, free = { x, y } }
-- con x e y desde la esquina de arriba a la izquierda de la ventana (y hacia abajo, en positivo).
function BagWindow.ComputeLayout(sections, freeCount, columns, size)
  local padding, spacing = BagWindow.PADDING, BagWindow.SPACING
  local step = size + spacing
  local layout = { width = padding * 2 + columns * size + (columns - 1) * spacing, titles = {}, cells = {} }
  local y = BagWindow.HEADER_HEIGHT
  for _, section in ipairs(sections) do
    layout.titles[#layout.titles + 1] = { key = section.key, count = #section.items, x = padding, y = y }
    y = y + BagWindow.SECTION_TITLE_HEIGHT
    for position, item in ipairs(section.items) do
      local column = (position - 1) % columns
      local row = math.floor((position - 1) / columns)
      layout.cells[#layout.cells + 1] = { item = item, x = padding + column * step, y = y + row * step }
    end
    y = y + math.ceil(#section.items / columns) * step - spacing + BagWindow.SECTION_GAP
  end
  if freeCount and freeCount > 0 then
    layout.titles[#layout.titles + 1] = { key = "free", count = freeCount, x = padding, y = y }
    y = y + BagWindow.SECTION_TITLE_HEIGHT
    layout.free = { x = padding, y = y }
    y = y + size + BagWindow.SECTION_GAP
  end
  if #layout.titles > 0 then
    y = y - BagWindow.SECTION_GAP
  end
  layout.height = y + padding + BagWindow.FOOTER_HEIGHT
  return layout
end

-- Oro con sus iconos. En Forever está en C_CurrencyInfo (la global GetCoinTextureString de otros
-- clientes no existe); sin ninguna de las dos, el número a secas.
function BagWindow.MoneyText(money)
  if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
    return C_CurrencyInfo.GetCoinTextureString(money)
  end
  if GetCoinTextureString then
    return GetCoinTextureString(money)
  end
  return tostring(money)
end

-- Nombre del personaje con el color de su clase.
function BagWindow.ColoredName(key, class)
  local red, green, blue = ns.Core.Media.ClassColor(class)
  local function Byte(value)
    return math.floor(value * 255 + 0.5)
  end
  return string.format("|cff%02x%02x%02x%s|r", Byte(red), Byte(green), Byte(blue), ns.CharacterStore.DisplayName(key))
end

local Window = {}
Window.__index = Window

-- Cursor de mover sobre las partes de la ventana que se pueden arrastrar.
local function ShowMoveCursor()
  if SetCursor then
    SetCursor("UI_MOVE_CURSOR")
  end
end

local function ResetMoveCursor()
  if ResetCursor then
    ResetCursor()
  end
end

-- kind: "bags" o "bank". options (todo opcional): onClosed(window), onShowBank(characterKey o nil),
-- onChanged() (algo cambió para todas las ventanas: apartados, personajes) y anchor (marco al que se
-- pega la ventana del banco mientras no tenga posición guardada). Necesita ns.db.
function BagWindow.New(kind, options)
  local window = setmetatable({
    kind = kind, options = options or {}, characterKey = nil, query = "", holders = {}, liveButtons = {},
    liveCount = 0, savedButtons = {}, sectionTitles = {}, showingLive = false, dirty = true, moving = false,
  }, Window)
  window:Build()
  return window
end

function Window:Build()
  local Widgets = ns.Core.Widgets
  local THEME = Widgets.THEME
  local padding = BagWindow.PADDING
  local name = BagWindow.FRAME_NAMES[self.kind]
  local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetSize(BagWindow.MIN_WIDTH, BagWindow.HEADER_HEIGHT + padding + BagWindow.FOOTER_HEIGHT)
  Widgets.Surface(frame, THEME.window, THEME.border)
  Widgets.AccentStrip(frame)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  -- La posición la guarda el módulo (HealsilusBagsDB), no la caché de marcos del cliente.
  if frame.SetDontSavePosition then
    frame:SetDontSavePosition(true)
  end
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function()
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function()
    self:StopMoving()
  end)
  frame:SetScript("OnEnter", ShowMoveCursor)
  frame:SetScript("OnLeave", ResetMoveCursor)
  frame:Hide()
  frame:SetScript("OnShow", function()
    if self.dirty then
      ns.Protect("Window:Show", self.Refresh, self)
    else
      ns.Protect("Window:Show", self.ArrangeBagSlots, self)
    end
  end)
  frame:SetScript("OnHide", function()
    ns.Protect("Window:Hide", self.OnClosed, self)
  end)
  table.insert(UISpecialFrames, name)
  self.frame = frame

  self.title = Widgets.Label(frame, "", "GameFontNormalLarge")
  self.title:SetPoint("TOPLEFT", frame, "TOPLEFT", padding, -14)
  self.closeButton = Widgets.Button(frame, "X", 22, function()
    self:Close()
  end)
  self.closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -9)
  self.charactersButton = Widgets.Button(frame, L.CHARACTERS_BUTTON, 76, function(button)
    self:OpenCharacterMenu(button)
  end)
  self.charactersButton:SetPoint("RIGHT", self.closeButton, "LEFT", -4, 0)
  if self.kind == "bags" then
    self.bankButton = Widgets.Button(frame, L.BANK_BUTTON, 56, function()
      if self.options.onShowBank then
        self.options.onShowBank(self.characterKey)
      end
    end)
    self.bankButton:SetPoint("RIGHT", self.charactersButton, "LEFT", -4, 0)
  end
  self:BuildSearch()

  self.message = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.message:SetPoint("TOPLEFT", frame, "TOPLEFT", padding, -(BagWindow.HEADER_HEIGHT + 4))
  self.message:SetPoint("RIGHT", frame, "RIGHT", -padding, 0)
  self.message:Hide()
  self.footerSlots = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.footerMoney = Widgets.Label(frame, "", "GameFontHighlightSmall")
  self.footerMoney:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -padding, BagWindow.FOOTER_TEXT_BOTTOM)
  self.footerMoney:SetJustifyH("RIGHT")
  local function Focus(bag)
    self:FocusBag(bag)
  end
  if self.kind == "bags" then
    self.bagSlots = ns.BagSlots.New(frame, padding, Focus)
  else
    self.bagSlots = ns.BankSlots.New(frame, padding, Focus)
  end
  self:PlaceFooterText(self.bagSlots ~= nil)

  -- Número de huecos libres encima del hueco de Libres; no recoge el ratón, así que soltar un objeto
  -- ahí lo suelta en el botón de debajo (el primer hueco libre).
  self.freeOverlay = CreateFrame("Frame", nil, frame)
  self.freeOverlay:SetFrameLevel(frame:GetFrameLevel() + 20)
  self.freeLabel = Widgets.Label(self.freeOverlay, "", "GameFontHighlight")
  self.freeLabel:SetPoint("CENTER", self.freeOverlay, "CENTER", 0, 0)
  self.freeOverlay:Hide()
  self:RestorePosition()
end

function Window:BuildSearch()
  local Widgets = ns.Core.Widgets
  local padding = BagWindow.PADDING
  local box = CreateFrame("EditBox", nil, self.frame, "BackdropTemplate")
  box:SetHeight(22)
  box:SetPoint("TOPLEFT", self.frame, "TOPLEFT", padding, -BagWindow.SEARCH_TOP)
  box:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -padding, -BagWindow.SEARCH_TOP)
  box:SetAutoFocus(false)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetTextInsets(8, 8, 0, 0)
  Widgets.Surface(box, Widgets.THEME.control, Widgets.THEME.border)
  local hint = Widgets.Label(box, L.SEARCH_HINT, "GameFontDisableSmall")
  hint:SetPoint("LEFT", box, "LEFT", 8, 0)
  box:SetScript("OnTextChanged", function(edited)
    local text = edited:GetText() or ""
    hint:SetShown(text == "")
    self:SetSearch(text)
  end)
  box:SetScript("OnEscapePressed", function(edited)
    edited:SetText("")
    edited:ClearFocus()
  end)
  box:SetScript("OnEnterPressed", function(edited)
    edited:ClearFocus()
  end)
  self.searchBox = box
  self.searchHint = hint
end

function Window:StartMoving()
  self.moving = true
  self.frame:StartMoving()
end

-- Suelta la ventana donde esté y guarda el sitio.
function Window:StopMoving()
  self.moving = false
  self.frame:StopMovingOrSizing()
  self:SavePosition()
end

function Window:SavePosition()
  local point, _, relativePoint, x, y = self.frame:GetPoint(1)
  if point then
    ns.db.positions[self.kind] = { point = point, relativePoint = relativePoint, x = x, y = y }
  end
end

-- Olvida el sitio guardado y vuelve al de serie.
function Window:ResetPosition()
  ns.db.positions[self.kind] = nil
  self:RestorePosition()
end

function Window:RestorePosition()
  local saved = ns.db.positions[self.kind]
  local frame = self.frame
  frame:ClearAllPoints()
  if saved then
    frame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
  elseif self.kind == "bank" and self.options.anchor then
    frame:SetPoint("TOPRIGHT", self.options.anchor, "TOPLEFT", -12, 0)
  else
    frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
  end
end

function Window:Open()
  self.frame:Show()
end

function Window:Close()
  self.frame:Hide()
end

function Window:IsOpen()
  return self.frame:IsShown() == true
end

function Window:SetOpen(open)
  if open ~= self:IsOpen() then
    self.frame:SetShown(open)
  end
end

function Window:Toggle()
  self:SetOpen(not self:IsOpen())
end

-- Cerrada a mitad de arrastre (Esc), se suelta donde esté. Si mostraba otro personaje, al abrirse
-- vuelve al actual.
function Window:OnClosed()
  if self.moving then
    self:StopMoving()
  end
  self:ReleaseBagSlots()
  if self.characterKey ~= nil then
    self.dirty = true
  end
  self.characterKey = nil
  if self.options.onClosed then
    self.options.onClosed(self)
  end
end

-- Algo cambió que afecta a todas las ventanas (apartados a mano, personajes borrados).
function Window:Changed()
  if self.options.onChanged then
    self.options.onChanged()
  else
    self:Refresh()
  end
end

-- key: clave de un personaje guardado; la del actual (o nil) vuelve a lo que lleva ahora.
function Window:ShowCharacter(key)
  if key == ns.Core.CharacterKey() then
    key = nil
  end
  self.characterKey = key
  self:Refresh()
end

-- Lo de ahora mismo: las bolsas del personaje actual, o su banco mientras habla con el banquero.
function Window:IsLive()
  if self.characterKey ~= nil then
    return false
  end
  if self.kind == "bank" then
    return ns.bankOpen == true
  end
  return true
end

function Window:TitleText()
  local base = self.kind == "bank" and L.BANK_TITLE or L.BAGS_TITLE
  if self.characterKey then
    return string.format(L.TITLE_OTHER, base, ns.CharacterStore.DisplayName(self.characterKey))
  end
  return base
end

-- Oro del pie: el tuyo de ahora o el guardado del personaje que se muestra.
function Window:Money()
  if self:IsLive() then
    return GetMoney()
  end
  local character = ns.db.characters[self.characterKey or ns.Core.CharacterKey()]
  return character and character.money or 0
end

-- read: lo que ya leyó Inventory.Read de estas bolsas (Bags:Update lo lee una vez para guardar y pintar);
-- sin él, se leen aquí.
-- Devuelve { live, items, bagIDs, total, freeCount, firstFree, money } de lo de ahora, o
-- { live = false, items, money, key, missing } de lo guardado (missing: ese banco no se ha guardado).
function Window:ReadData(read)
  if self:IsLive() then
    local bagIDs = self.kind == "bank" and ns.Inventory.BankIDs() or ns.Inventory.BagIDs()
    read = read or ns.Inventory.Read(bagIDs)
    return {
      live = true, bagIDs = bagIDs, items = read.items, total = read.total, freeCount = read.freeCount,
      firstFree = read.firstFree, money = GetMoney(),
    }
  end
  local key = self.characterKey or ns.Core.CharacterKey()
  local character = ns.db.characters[key]
  local saved = character and character[self.kind]
  local money = self:Money()
  if saved == nil then
    return { live = false, items = {}, money = money, key = key, missing = true }
  end
  return { live = false, items = ns.Inventory.FromSaved(saved), money = money, key = key }
end

-- read: opcional, el de ReadData.
function Window:Refresh(read)
  if not ns.db then
    return
  end
  self.dirty = false
  local data = self:ReadData(read)
  self.title:SetText(self:TitleText())
  if InCombatLockdown() and (data.live or self.showingLive) then
    if data.live then
      self:RepaintInPlace()
    end
    self:UpdateFooter(data)
    ns.Core.CombatQueue:Run("BagsLayout:" .. self.kind, function()
      self:Refresh()
    end)
    return
  end
  self:Layout(data)
end

-- En combate: cada botón a la vista se repinta con lo que haya ahora en su hueco, sin moverse.
function Window:RepaintInPlace()
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(button.healsilusBag, button:GetID()))
    end
  end
  self:UpdateBagSlots()
  self:ApplySearch()
end

-- Solo esos huecos (claves "bolsa:hueco"), sin mover nada: un objeto cogido o soltado (candado).
function Window:RepaintSlots(keys)
  for key in pairs(keys) do
    local button = self.liveButtons[key]
    if button and button:IsShown() then
      ns.ItemButton.UpdateLive(button, ns.Inventory.ReadSlot(button.healsilusBag, button:GetID()))
      ns.ItemButton.SetMatched(button, self:Matches(button.healsilusItem))
    end
  end
end

-- Solo los enfriamientos de los botones a la vista.
function Window:RefreshCooldowns()
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.UpdateCooldown(button)
    end
  end
end

-- Los huecos del pie van detrás de las bolsas equipadas cuando se ven.
function Window:PlaceFooterText(withBagSlots)
  local left = BagWindow.PADDING
  if withBagSlots and self.bagSlots then
    left = left + self.bagSlots:Width() + BagWindow.FOOTER_GAP
  end
  self.footerSlots:ClearAllPoints()
  self.footerSlots:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", left, BagWindow.FOOTER_TEXT_BOTTOM)
end

-- Huecos de bolsa del pie (bolsas equipadas o del banco): solo con lo de ahora.
function Window:ShowBagSlots(live)
  if not self.bagSlots then
    return
  end
  self.bagSlots:SetShown(live)
  if live then
    self.bagSlots:Update()
  end
  self:PlaceFooterText(live)
end

-- Solo los huecos de bolsa (una cogida o soltada, o el oro para comprar uno del banco).
function Window:UpdateBagSlots()
  if self.bagSlots and self.bagSlots.shown then
    self.bagSlots:Update()
  end
end

-- Lo que va encima de los huecos (el botón de comprar del banco): al abrirse y al salir de combate.
function Window:ArrangeBagSlots()
  if self.bagSlots then
    self.bagSlots:Arrange()
  end
end

-- Lo quita al cerrarse y justo antes de entrar en combate.
function Window:ReleaseBagSlots()
  if self.bagSlots then
    self.bagSlots:Release()
  end
end

-- bag: con el ratón encima de esa bolsa del pie, solo sus objetos encendidos; nil vuelve al buscador.
function Window:FocusBag(bag)
  if bag == nil then
    self:ApplySearch()
    return
  end
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.SetMatched(button, button.healsilusBag == bag)
    end
  end
end

-- Solo el oro del pie.
function Window:UpdateMoney()
  self.footerMoney:SetText(BagWindow.MoneyText(self:Money()))
end

function Window:Holder(bag)
  local holder = self.holders[bag]
  if not holder then
    holder = CreateFrame("Frame", nil, self.frame)
    holder:SetID(bag)
    holder:SetAllPoints(self.frame)
    self.holders[bag] = holder
  end
  return holder
end

-- Botón fijo del hueco (bag, slot); se crea si falta (solo fuera de combate).
function Window:LiveButton(bag, slot)
  local key = bag .. ":" .. slot
  local button = self.liveButtons[key]
  if not button then
    button = ns.ItemButton.CreateLive(self:Holder(bag), slot, ns.db.settings.itemSize)
    ns.ItemButton.HookMove(button, function(clicked)
      self:OpenMoveMenu(clicked)
    end)
    button:Hide()
    self.liveButtons[key] = button
    self.liveCount = self.liveCount + 1
  end
  return button
end

-- Un botón para cada hueco de esas bolsas. Solo fuera de combate.
function Window:EnsureButtons(bagIDs)
  for _, bag in ipairs(bagIDs) do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      self:LiveButton(bag, slot)
    end
  end
end

function Window:SavedButton(position)
  local button = self.savedButtons[position]
  if not button then
    button = ns.ItemButton.CreateSaved(self.frame, ns.db.settings.itemSize, function(clicked)
      self:OpenMoveMenu(clicked)
    end)
    self.savedButtons[position] = button
  end
  return button
end

function Window:Place(button, x, y, size)
  button:SetSize(size, size)
  button:ClearAllPoints()
  button:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
  button:Show()
end

function Window:PlaceTitles(titles)
  local Widgets = ns.Core.Widgets
  for position, title in ipairs(titles) do
    local labels = self.sectionTitles[position]
    if not labels then
      labels = {
        name = Widgets.Label(self.frame, "", "GameFontNormal"),
        count = Widgets.Label(self.frame, "", "GameFontHighlightSmall"),
      }
      self.sectionTitles[position] = labels
    end
    labels.name:ClearAllPoints()
    labels.name:SetPoint("TOPLEFT", self.frame, "TOPLEFT", title.x, -(title.y + 4))
    labels.name:SetText(ns.Categories.Label(title.key))
    labels.name:Show()
    labels.count:ClearAllPoints()
    labels.count:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -BagWindow.PADDING, -(title.y + 5))
    labels.count:SetText(tostring(title.count))
    labels.count:Show()
  end
  for position = #titles + 1, #self.sectionTitles do
    self.sectionTitles[position].name:Hide()
    self.sectionTitles[position].count:Hide()
  end
end

-- Fuera de combate (o sin botones de Blizzard de por medio): reparte y coloca todo.
function Window:Layout(data)
  local settings = ns.db.settings
  local size = settings.itemSize
  if data.live then
    self:EnsureButtons(data.bagIDs)
  end
  local sections = ns.Inventory.Sections(data.items, ns.db.overrides)
  local freeCount = nil
  if data.live and data.firstFree then
    freeCount = data.freeCount
  end
  local layout = BagWindow.ComputeLayout(sections, freeCount, settings.columns, size)
  local height = layout.height
  if data.missing then
    height = height + BagWindow.MESSAGE_HEIGHT
  end
  self.frame:SetSize(math.max(BagWindow.MIN_WIDTH, layout.width), height)
  self:PlaceTitles(layout.titles)

  local used = {}
  for position, cell in ipairs(layout.cells) do
    local button
    if data.live then
      button = self:LiveButton(cell.item.bag, cell.item.slot)
      ns.ItemButton.UpdateLive(button, cell.item)
    else
      button = self:SavedButton(position)
      ns.ItemButton.UpdateSaved(button, cell.item)
    end
    self:Place(button, cell.x, cell.y, size)
    used[button] = true
  end
  if layout.free then
    local button = self:LiveButton(data.firstFree.bag, data.firstFree.slot)
    ns.ItemButton.UpdateLive(button, nil)
    self:Place(button, layout.free.x, layout.free.y, size)
    used[button] = true
    self.freeOverlay:ClearAllPoints()
    self.freeOverlay:SetAllPoints(button)
    self.freeLabel:SetText(tostring(data.freeCount))
    self.freeOverlay:Show()
  else
    self.freeOverlay:Hide()
  end
  for _, button in pairs(self.liveButtons) do
    if not used[button] then
      button:Hide()
    end
  end
  for _, button in ipairs(self.savedButtons) do
    if not used[button] then
      button:Hide()
    end
  end

  self.message:SetShown(data.missing == true)
  if data.missing then
    self.message:SetText(string.format(L.NO_BANK_SAVED, ns.CharacterStore.DisplayName(data.key)))
  end
  self.showingLive = data.live
  self:UpdateFooter(data)
  self:ShowBagSlots(data.live)
  self:ApplySearch()
end

function Window:UpdateFooter(data)
  if data.live then
    self.footerSlots:SetText(string.format(L.FOOTER_SLOTS, data.freeCount, data.total))
  else
    self.footerSlots:SetText(string.format(L.FOOTER_SAVED, #data.items))
  end
  self.footerMoney:SetText(BagWindow.MoneyText(data.money or 0))
end

function Window:SetSearch(text)
  self.query = ns.Search.Normalize(text)
  self:ApplySearch()
end

-- Sin búsqueda todo coincide (sin sacar ningún nombre); con búsqueda, un hueco vacío (Libres) no.
function Window:Matches(item)
  if self.query == "" then
    return true
  end
  if item == nil then
    return false
  end
  return ns.Search.Matches(self.query, ns.Search.ItemName(item))
end

function Window:ApplySearch()
  for _, button in pairs(self.liveButtons) do
    if button:IsShown() then
      ns.ItemButton.SetMatched(button, self:Matches(button.healsilusItem))
    end
  end
  for _, button in ipairs(self.savedButtons) do
    if button:IsShown() then
      ns.ItemButton.SetMatched(button, self:Matches(button.healsilusItem))
    end
  end
end

-- Alt + clic derecho: menú con los apartados y "Automático". Vale para todos los personajes.
function Window:OpenMoveMenu(button)
  local item = button.healsilusItem
  if not item or not item.itemID then
    return
  end
  local itemID = item.itemID
  local overrides = ns.db.overrides
  ns.Core.Widgets.OpenMenu(button, function(root)
    root:CreateTitle(L.MOVE_MENU_TITLE)
    for _, category in ipairs(ns.Categories.ORDER) do
      root:CreateRadio(ns.Categories.Label(category), function()
        return overrides[itemID] == category
      end, function()
        ns.Categories.SetOverride(overrides, itemID, category)
        self:Changed()
      end)
    end
    root:CreateDivider()
    root:CreateRadio(ns.Categories.Label(ns.Categories.AUTOMATIC), function()
      return overrides[itemID] == nil
    end, function()
      ns.Categories.SetOverride(overrides, itemID, ns.Categories.AUTOMATIC)
      self:Changed()
    end)
  end)
end

-- Menú del botón de personajes: cada personaje guardado (el actual primero) y "Borrar personaje…" con
-- los demás; borrar pide confirmación.
function Window:OpenCharacterMenu(owner)
  local characters = ns.db.characters
  local current = ns.Core.CharacterKey()
  local keys = ns.CharacterStore.Keys(characters, current)
  ns.Core.Widgets.OpenMenu(owner, function(root)
    for _, key in ipairs(keys) do
      root:CreateRadio(BagWindow.ColoredName(key, characters[key].class), function()
        return (self.characterKey or current) == key
      end, function()
        self:ShowCharacter(key)
      end)
    end
    local others = {}
    for _, key in ipairs(keys) do
      if key ~= current then
        others[#others + 1] = key
      end
    end
    if #others == 0 then
      return
    end
    root:CreateDivider()
    local delete = root:CreateButton(L.DELETE_CHARACTER)
    for _, key in ipairs(others) do
      delete:CreateButton(BagWindow.ColoredName(key, characters[key].class), function()
        local message = string.format(L.DELETE_CONFIRM, ns.CharacterStore.DisplayName(key))
        ns.Core.Widgets.Confirm(message, function()
          ns.CharacterStore.Delete(characters, key, current)
          if self.characterKey == key then
            self.characterKey = nil
          end
          self:Changed()
        end)
      end)
    end
  end)
end
```

TOC: añadir `Frames\BagWindow.lua` tras `Frames\ItemButton.lua`.

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_bag_window.lua tests/run.lua
git commit -m "feat(bags): bags and bank window with stacked sections, search, characters and moving items"
```


## Task 9: Sustituir las bolsas y el banco de Blizzard

**Files:**
- Create: `Healsilus_Bags/Frames/BlizzardBags.lua`
- Modify: TOC (tras `Frames\BagWindow.lua`: `Frames\BlizzardBags.lua`), `tests/run.lua`
- Test: `tests/bags/test_blizzard_bags.lua`

- [ ] **Step 1: Prueba que falla**

Sin la tarea 10 aún no hay arranque, así que la prueba crea la ventana y llama a `Initialize` a mano.

<!-- file: tests/bags/test_blizzard_bags.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local FILES = {
  "Healsilus_Bags/Core/Init.lua", "Healsilus_Bags/Locales/enUS.lua", "Healsilus_Bags/Core/Categories.lua",
  "Healsilus_Bags/Core/Database.lua", "Healsilus_Bags/Core/Inventory.lua", "Healsilus_Bags/Core/CharacterStore.lua",
  "Healsilus_Bags/Core/Search.lua", "Healsilus_Bags/Frames/ItemButton.lua", "Healsilus_Bags/Frames/BagSlots.lua",
  "Healsilus_Bags/Frames/BankSlots.lua",
  "Healsilus_Bags/Frames/BagWindow.lua",
  "Healsilus_Bags/Frames/BlizzardBags.lua",
}

local function Load(saved)
  local world = BagsWorld.New()
  local ns = world:LoadModule(FILES)
  ns.db = ns.Database.Normalize(saved)
  local window = ns.BagWindow.New("bags", {
    onClosed = function()
      ns.BlizzardBags:OwnWindowClosed()
    end,
  })
  ns.BlizzardBags:Initialize(window)
  return ns, world, window
end

describe("Bags replacing Blizzard's bags", function()
  it("keeps Blizzard's bag windows working inside a hidden frame and mirrors them", function()
    local ns, world, window = Load()
    local environment = world.environment
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    assertTrue(environment.ContainerFrame2:GetParent() == ns.BlizzardBags.hiddenParent)
    assertFalse(ns.BlizzardBags.hiddenParent:IsShown())
    environment.ToggleAllBags()
    assertTrue(window:IsOpen())
    environment.ToggleAllBags()
    assertFalse(window:IsOpen())
    environment.ToggleBackpack()
    assertTrue(window:IsOpen())
    environment.CloseAllBags()
    assertFalse(window:IsOpen())
  end)

  it("closes Blizzard's bags when ours closes", function()
    local _, world, window = Load()
    world.environment.OpenAllBags()
    assertTrue(window:IsOpen())
    window.closeButton:Click()
    assertFalse(world.environment.ContainerFrame1:IsShown())
    assertFalse(window:IsOpen())
  end)

  it("hides Blizzard's bank inside a tiny frame without the handler that ends the visit", function()
    local ns, world = Load()
    local bankFrame = world.environment.BankFrame
    assertTrue(bankFrame:GetParent() == ns.BlizzardBags.bankParent)
    assertEquals(bankFrame:GetScript("OnHide"), nil)
    bankFrame:Show()
    bankFrame:Hide()
    assertEquals(world.blizzardBankHidden, nil)
  end)

  it("gives Blizzard its bags and bank back when the option is turned off, and takes them again", function()
    local ns, world, window = Load()
    local environment = world.environment
    ns.db.settings.replaceBlizzard = false
    ns.BlizzardBags:Apply()
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    assertTrue(environment.BankFrame:GetParent() == environment.UIParent)
    assertTrue(environment.BankFrame:GetScript("OnHide") ~= nil)
    environment.ToggleAllBags()
    assertFalse(window:IsOpen())
    environment.CloseAllBags()
    ns.db.settings.replaceBlizzard = true
    ns.BlizzardBags:Apply()
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    environment.ToggleAllBags()
    assertTrue(window:IsOpen())
  end)

  it("waits for the end of combat to move Blizzard's windows", function()
    local ns, world = Load()
    local environment = world.environment
    world.state.inCombat = true
    ns.db.settings.replaceBlizzard = false
    ns.BlizzardBags:Apply()
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
  end)

  it("leaves everything alone when the option starts off", function()
    local _, world, window = Load({ settings = { replaceBlizzard = false } })
    local environment = world.environment
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    environment.OpenAllBags()
    assertFalse(window:IsOpen())
    window:Open()
    window:Close()
    assertTrue(environment.ContainerFrame1:IsShown())
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_blizzard_bags.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL ("cannot open Healsilus_Bags/Frames/BlizzardBags.lua").

- [ ] **Step 2: Implementación**

<!-- file: Healsilus_Bags/Frames/BlizzardBags.lua -->
```lua
-- Sustituye las bolsas y el banco de Blizzard (opción replaceBlizzard, activada de serie).
-- Las ventanas de bolsa de Blizzard siguen funcionando, pero dentro de un marco oculto: la B, el botón
-- de la mochila y "abrir todas las bolsas" las abren y cierran como siempre y la ventana del módulo copia
-- su estado (hooksecurefunc: no se reemplaza ninguna función). Cerrar la nuestra cierra las suyas.
-- La ventana de banco de Blizzard se esconde en un marco diminuto, abierta y sin su OnHide: cerrarla
-- terminaría la visita al banco. Todo vuelve a su sitio si se apaga la opción. Mover marcos de Blizzard
-- espera a salir de combate.
local _, ns = ...

local BlizzardBags = { installed = false, originalParents = {} }
ns.BlizzardBags = BlizzardBags

BlizzardBags.HOOKED_FUNCTIONS = {
  "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack", "ToggleBackpack", "OpenBag",
  "CloseBag", "ToggleBag",
}
BlizzardBags.DEFAULT_CONTAINER_FRAMES = 13
BlizzardBags.BANK_SCALE = 0.001

function BlizzardBags.IsReplacing()
  return ns.db ~= nil and ns.db.settings.replaceBlizzard == true
end

-- La ventana de bolsas combinadas (si el cliente la tiene) y las de cada bolsa.
function BlizzardBags.ContainerFrames()
  local frames = {}
  if ContainerFrameCombinedBags then
    frames[#frames + 1] = ContainerFrameCombinedBags
  end
  for index = 1, NUM_CONTAINER_FRAMES or BlizzardBags.DEFAULT_CONTAINER_FRAMES do
    local frame = _G["ContainerFrame" .. index]
    if frame then
      frames[#frames + 1] = frame
    end
  end
  return frames
end

function BlizzardBags.AnyOpen()
  for _, frame in ipairs(BlizzardBags.ContainerFrames()) do
    if frame:IsShown() then
      return true
    end
  end
  return false
end

-- bagsWindow: la ventana de bolsas del módulo. Una sola vez, al entrar.
function BlizzardBags:Initialize(bagsWindow)
  self.bagsWindow = bagsWindow
  self.hiddenParent = CreateFrame("Frame", nil, UIParent)
  self.hiddenParent:Hide()
  self.bankParent = CreateFrame("Frame", nil, UIParent)
  self.bankParent:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
  self.bankParent:SetSize(1, 1)
  self.bankParent:SetScale(BlizzardBags.BANK_SCALE)
  self.bankParent:SetAlpha(0)
  for _, name in ipairs(BlizzardBags.HOOKED_FUNCTIONS) do
    if type(_G[name]) == "function" then
      hooksecurefunc(name, function()
        ns.Protect("BlizzardBags:" .. name, BlizzardBags.Sync, BlizzardBags)
      end)
    end
  end
  if BankFrame then
    self.bankOnHide = BankFrame:GetScript("OnHide")
  end
  self:Apply()
end

-- Pone o quita la sustitución según la opción; en combate, al salir.
function BlizzardBags:Apply()
  ns.Core.CombatQueue:Run("BagsBlizzard", function()
    BlizzardBags:SetInstalled(BlizzardBags.IsReplacing())
  end)
end

-- parent nil: el marco vuelve al padre que tenía antes.
function BlizzardBags:Reparent(frame, parent)
  if parent then
    if self.originalParents[frame] == nil then
      self.originalParents[frame] = frame:GetParent() or UIParent
    end
    frame:SetParent(parent)
  elseif self.originalParents[frame] then
    frame:SetParent(self.originalParents[frame])
    self.originalParents[frame] = nil
  end
end

function BlizzardBags:SetInstalled(installed)
  for _, frame in ipairs(BlizzardBags.ContainerFrames()) do
    self:Reparent(frame, installed and self.hiddenParent or nil)
  end
  if BankFrame then
    self:Reparent(BankFrame, installed and self.bankParent or nil)
    if installed then
      BankFrame:SetScript("OnHide", nil)
    else
      BankFrame:SetScript("OnHide", self.bankOnHide)
    end
  end
  self.installed = installed
  self:Sync()
end

-- Nuestra ventana abierta si alguna de Blizzard lo está.
function BlizzardBags:Sync()
  if self.installed and self.bagsWindow then
    self.bagsWindow:SetOpen(BlizzardBags.AnyOpen())
  end
end

-- La nuestra se cerró (X o Esc): se cierran las de Blizzard para que la B siga en sincronía.
function BlizzardBags:OwnWindowClosed()
  if self.installed and BlizzardBags.AnyOpen() then
    CloseAllBags()
  end
end
```

TOC: añadir `Frames\BlizzardBags.lua` tras `Frames\BagWindow.lua`.

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_blizzard_bags.lua tests/run.lua
git commit -m "feat(bags): replace Blizzard's bags and bank while keeping them working out of sight"
```

---

## Task 10: Pestaña de opciones y arranque

**Files:**
- Create: `Healsilus_Bags/UI/TabBags.lua`, `Healsilus_Bags/Core/Bootstrap.lua`
- Modify: TOC (al final: `UI\TabBags.lua`, `Core\Bootstrap.lua`), `tests/run.lua`
- Test: `tests/bags/test_tab_bags.lua`, `tests/bags/test_bootstrap.lua`

TOC final del módulo:

<!-- file: Healsilus_Bags/Healsilus_Bags.toc -->
```
## Interface: 16001
## Title: Healsilus |cffff9900Bags|r
## Notes: Healsilus-style bags: every bag in one window by sections, the bank, your other characters and item counts in tooltips.
## Notes-esES: Bolsas al estilo de Healsilus: todas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.
## Notes-esMX: Bolsas al estilo de Healsilus: todas en una ventana por apartados, el banco, tus otros personajes y cuántos tienes en los tooltips.
## Author: jotagalindo
## Version: 0.0.5
## Dependencies: Healsilus
## SavedVariables: HealsilusBagsDB
## IconTexture: Interface\AddOns\Healsilus\Media\Logo

Core\Init.lua
Locales\enUS.lua
Locales\esES.lua
Core\Categories.lua
Core\Database.lua
Core\Inventory.lua
Core\CharacterStore.lua
Core\Search.lua
Frames\TooltipCounts.lua
Frames\ItemButton.lua
Frames\BagSlots.lua
Frames\BankSlots.lua
Frames\BagWindow.lua
Frames\BlizzardBags.lua
UI\TabBags.lua
Core\Bootstrap.lua
```

- [ ] **Step 1: Pruebas que fallan**

<!-- file: tests/bags/test_tab_bags.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local function Load()
  local world = BagsWorld.New()
  local ns = world:LoadModule()
  world:Login(nil)
  local panel = world.environment.CreateFrame("Frame", nil, world.environment.UIParent)
  ns.TabBags.Build(panel)
  ns.TabBags.Refresh()
  return ns, world, ns.TabBags.controls
end

describe("Bags options tab", function()
  it("is registered in Healsilus's options with its own icon", function()
    local ns, world = Load()
    local Config = world.core.Config
    assertEquals(Config.tabOrder[#Config.tabOrder], "bags")
    assertEquals(Config.tabs.bags.label, "Bags")
    assertEquals(Config.tabs.bags.icon, "Interface\\AddOns\\Healsilus_Bags\\Media\\Bags")
    assertEquals(ns.TabBags.ICON, Config.tabs.bags.icon)
  end)

  it("shows the saved settings", function()
    local _, _, controls = Load()
    assertTrue(controls.replace:GetChecked())
    assertEquals(controls.columns.slider:GetValue(), 10)
    assertEquals(controls.size.slider:GetValue(), 36)
    assertTrue(controls.tooltips:GetChecked())
  end)

  it("changes the items per row and the item size, and the window follows", function()
    local ns, world, controls = Load()
    ns.Bags.windows.bags:Open()
    controls.columns.slider:SetValue(12)
    world:RunTimers()
    assertEquals(ns.db.settings.columns, 12)
    assertEquals(world.environment.HealsilusBagsFrame:GetWidth(), 20 + 12 * 36 + 11 * 4)
    controls.size.slider:SetValue(40)
    world:RunTimers()
    assertEquals(ns.db.settings.itemSize, 40)
    assertEquals(world.environment.HealsilusBagsFrame:GetWidth(), 20 + 12 * 40 + 11 * 4)
  end)

  it("gives Blizzard's bags back and takes them again", function()
    local ns, world, controls = Load()
    local environment = world.environment
    controls.replace:SetChecked(false)
    controls.replace:Click()
    assertFalse(ns.db.settings.replaceBlizzard)
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
    controls.replace:SetChecked(true)
    controls.replace:Click()
    assertTrue(ns.db.settings.replaceBlizzard)
    assertTrue(environment.ContainerFrame1:GetParent() == ns.BlizzardBags.hiddenParent)
  end)

  it("turns the tooltip counts off", function()
    local ns, world, controls = Load()
    world:Put(0, 1, 2589, 4)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    controls.tooltips:SetChecked(false)
    controls.tooltips:Click()
    assertFalse(ns.db.settings.tooltipCounts)
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {})
  end)

  it("opens the bags from the tab", function()
    local _, world, controls = Load()
    controls.open:Click()
    assertTrue(world.environment.HealsilusBagsFrame:IsShown())
  end)

  it("puts both windows back in their default place", function()
    local ns, world, controls = Load()
    local UIParent = world.environment.UIParent
    local bags = ns.Bags.windows.bags
    bags.frame:ClearAllPoints()
    bags.frame:SetPoint("CENTER", UIParent, "CENTER", 1, 2)
    bags.frame:RunScript("OnDragStop")
    ns.Bags.windows.bank.frame:RunScript("OnDragStop")
    assertTrue(ns.db.positions.bags ~= nil)
    controls.resetPositions:Click()
    assertEquals(ns.db.positions, {})
    local point = bags.frame.points[1]
    assertEquals({ point.point, point.relativePoint, point.x, point.y }, { "BOTTOMRIGHT", "BOTTOMRIGHT", -60, 110 })
    assertTrue(ns.Bags.windows.bank.frame.points[1].relativeTo == bags.frame)
  end)
end)
```

<!-- file: tests/bags/test_bootstrap.lua -->
```lua
local Harness = require("harness")
local BagsWorld = require("bags_world")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue, assertFalse = Harness.assertEquals, Harness.assertTrue, Harness.assertFalse

local LINEN = BagsWorld.Link(2589)

local function Load(saved, prepare)
  local world = BagsWorld.New()
  if prepare then
    prepare(world)
  end
  local ns = world:LoadModule()
  world:Login(saved)
  return ns, world
end

local function Printed(world)
  return table.concat(world.state.printed, "\n")
end

describe("Bags start", function()
  it("loads the saved data and adds the command, the options tab, the tooltips and the diag line", function()
    local ns, world = Load({ settings = { columns = 12 } })
    assertEquals(ns.db.settings.columns, 12)
    assertTrue(world.environment.HealsilusBagsDB == ns.db)
    assertEquals(ns.db.characters["Arsilus-Bah"], { class = "DRUID", money = 12345, bags = {} })
    assertEquals(type(world.core.Commands.handlers.bags), "function")
    assertTrue(world.core.Config.tabs.bags ~= nil)
    assertEquals(type(world.tooltipCallback), "function")
    world.core.Diagnostics:RunProviders()
    local expected = "Bags: replaces Blizzard's yes, saved characters 1, items the client could not classify 0, "
      .. "item buttons 8 for 8 slots"
    assertTrue(string.find(Printed(world), expected, 1, true) ~= nil, Printed(world))
  end)

  it("opens and closes the bags with /hs bags", function()
    local _, world = Load()
    local frame = world.environment.HealsilusBagsFrame
    world.environment.SlashCmdList.HEALSILUS("bags")
    assertTrue(frame:IsShown())
    world.environment.SlashCmdList.HEALSILUS("bags")
    assertFalse(frame:IsShown())
  end)

  it("saves the bags and repaints at most once per frame after changes", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    world:Put(0, 1, 2589, 3)
    local timers = #world.state.timers
    world:Fire("BAG_UPDATE_DELAYED")
    world:Fire("ITEM_LOCK_CHANGED")
    world:Fire("PLAYER_MONEY")
    assertEquals(#world.state.timers, timers + 1)
    world:RunTimers()
    assertEquals(ns.db.characters["Arsilus-Bah"].bags, { { link = LINEN, count = 3 } })
    assertEquals(ns.Bags.windows.bags.sectionTitles[1].name.text, "Materials")
    world.tooltipCallback(world.environment.GameTooltip, { id = 2589 })
    assertEquals(world.tooltipLines, {
      { left = "Arsilus:", right = "3 (bags 3, bank 0)", color = { 1, 0.49, 0.04 } },
    })
  end)

  it("reads the bags once per change to save and paint them", function()
    local ns, world = Load()
    ns.Bags.windows.bags:Open()
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertEquals(reads, 1)
    assertTrue(ns.Bags.windows.bags.liveButtons["0:1"].healsilusItem ~= nil)
  end)

  it("repaints a locked slot, the cooldowns and the money without reading, saving or laying out", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    window:Open()
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    local version = ns.CharacterStore.version
    local reads = 0
    local read = ns.Inventory.Read
    ns.Inventory.Read = function(...)
      reads = reads + 1
      return read(...)
    end
    world:Put(0, 1, 2589, 3, { locked = true })
    world.cooldowns["0:1"] = { 10, 30, 1 }
    world.money = 500
    world.equipped[20] = { itemID = 14046, locked = true }
    world:Fire("ITEM_LOCK_CHANGED", 0, 1)
    world:Fire("ITEM_LOCK_CHANGED", 20)
    world:Fire("BAG_UPDATE_COOLDOWN")
    world:Fire("PLAYER_MONEY")
    world:RunTimers()
    local cloth = window.liveButtons["0:1"]
    assertEquals(cloth.desaturated, true)
    local bagSlot = window.bagSlots.buttons[1]
    assertEquals(bagSlot.icon.texture, 133654)
    assertEquals(bagSlot.icon.desaturated, true)
    assertEquals(cloth.Cooldown.cooldownSet, { 10, 30, 1 })
    assertEquals(window.footerMoney.text, "500c")
    assertEquals(ns.db.characters["Arsilus-Bah"].money, 500)
    assertEquals(reads, 0)
    assertEquals(ns.CharacterStore.version, version)
  end)

  it("only marks a closed window, and lays it out just before combat so it opens ready", function()
    local ns, world = Load()
    local window = ns.Bags.windows.bags
    assertFalse(window.dirty)
    world:Put(0, 1, 2589, 3)
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    assertTrue(window.dirty)
    assertTrue(window.liveButtons["0:1"].healsilusItem == nil)
    world:Fire("PLAYER_REGEN_DISABLED")
    assertFalse(window.dirty)
    assertEquals(window.liveButtons["0:1"].healsilusItem.itemID, 2589)
  end)

  it("follows Blizzard's bags, and closing ours closes theirs", function()
    local _, world = Load()
    local environment = world.environment
    environment.ToggleAllBags()
    assertTrue(environment.HealsilusBagsFrame:IsShown())
    environment.ToggleAllBags()
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    environment.OpenAllBags()
    environment.HealsilusBagsFrame:Hide()
    assertFalse(environment.ContainerFrame1:IsShown())
  end)

  it("leaves Blizzard's bags alone with the option off", function()
    local _, world = Load({ settings = { replaceBlizzard = false } })
    local environment = world.environment
    environment.ToggleAllBags()
    assertFalse(environment.HealsilusBagsFrame:IsShown())
    assertTrue(environment.ContainerFrame1:GetParent() == environment.UIParent)
  end)

  it("opens the bank at the banker, saves it, and closing ours ends the visit", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
      world:Put(5, 1, 2589)
    end)
    local environment = world.environment
    world:Fire("BANKFRAME_OPENED")
    assertTrue(ns.bankOpen)
    assertTrue(environment.HealsilusBankFrame:IsShown())
    assertEquals(ns.db.characters["Arsilus-Bah"].bank, { { link = LINEN, count = 1 } })
    assertTrue(ns.Bags.windows.bank.liveButtons["5:1"]:IsShown())
    assertTrue(environment.BankFrame:GetParent() == ns.BlizzardBags.bankParent)
    environment.HealsilusBankFrame:Hide()
    assertEquals(world.bankCloses, 1)
    world:Fire("BANKFRAME_CLOSED")
    assertFalse(ns.bankOpen)
    assertEquals(world.bankCloses, 1)
  end)

  it("moves the bank buy button after a purchase, and takes it away for combat until combat ends", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
      world.bankTabs = { max = 4, purchased = 2, cost = 100, bags = {} }
    end)
    local environment = world.environment
    world:Fire("BANKFRAME_OPENED")
    local slots = ns.Bags.windows.bank.bagSlots.buttons
    local overlay = environment.HealsilusBankPurchaseButton
    assertTrue(overlay:IsShown())
    assertTrue(overlay.points[1].relativeTo == slots[2])

    world.bankTabs.purchased = 3
    world:Fire("BANK_TABS_CHANGED", 0)
    world:RunTimers()
    assertTrue(overlay.points[1].relativeTo == slots[3])

    world:Fire("PLAYER_REGEN_DISABLED")
    assertFalse(overlay:IsShown())
    assertEquals(#overlay.points, 0)
    world.state.inCombat = true
    world:Fire("PLAYER_MONEY")
    world:RunTimers()
    assertFalse(overlay:IsShown())
    world.state.inCombat = false
    world:Fire("PLAYER_REGEN_ENABLED")
    assertTrue(overlay:IsShown())
    assertTrue(overlay.points[1].relativeTo == slots[3])

    world:Fire("BANKFRAME_CLOSED")
    assertFalse(overlay:IsShown())
  end)

  it("closes our bank when the visit ends, without asking to end it again", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
    end)
    world:Fire("BANKFRAME_OPENED")
    world:Fire("BANKFRAME_CLOSED")
    assertFalse(world.environment.HealsilusBankFrame:IsShown())
    assertFalse(ns.bankOpen)
    assertEquals(world.bankCloses, 0)
  end)

  it("shows your own bank away from the banker from the saved copy", function()
    local ns, world = Load(nil, function(world)
      world:SetBag(5, 4)
      world:Put(5, 1, 2589)
    end)
    world:Fire("BANKFRAME_OPENED")
    world:Fire("BANKFRAME_CLOSED")
    ns.Bags.windows.bags:Open()
    ns.Bags.windows.bags.bankButton:Click()
    local bank = ns.Bags.windows.bank
    assertTrue(bank:IsOpen())
    assertEquals(bank.title.text, "Bank")
    assertEquals(bank.savedButtons[1].healsilusItem.itemID, 2589)
    assertFalse(bank.liveButtons["5:1"]:IsShown())
    assertEquals(bank.footerSlots.text, "1 items (saved)")
  end)

  it("records a failing update instead of breaking, and keeps updating afterwards", function()
    local ns, world = Load()
    ns.Inventory.Read = function()
      error("broken")
    end
    world:Fire("BAG_UPDATE_DELAYED")
    world:RunTimers()
    local errors = world.core.Diagnostics.errors
    assertEquals(errors[#errors].context, "Bags:Update")
    local timers = #world.state.timers
    world:Fire("BAG_UPDATE_DELAYED")
    assertEquals(#world.state.timers, timers + 1)
  end)

  it("waits for the login before handling bag events", function()
    local world = BagsWorld.New()
    local ns = world:LoadModule()
    world:Fire("BAG_UPDATE_DELAYED")
    assertEquals(#world.state.timers, 0)
    assertFalse(ns.Bags.started)
  end)
end)
```

En `tests/run.lua`: `"tests/bags/test_tab_bags.lua",` y `"tests/bags/test_bootstrap.lua",`.

Run: `luajit tests/run.lua`
Expected: FAIL (ficheros sin crear).

- [ ] **Step 2: Implementación**

<!-- file: Healsilus_Bags/UI/TabBags.lua -->
```lua
-- Pestaña "Bolsas" de la ventana de opciones de Healsilus. Sus opciones son de la cuenta
-- (HealsilusBagsDB.settings), no del perfil de curación: sustituir las bolsas de Blizzard, objetos por
-- fila, tamaño de los objetos y recuentos en los tooltips. También abre las bolsas y devuelve las
-- ventanas a su sitio de serie.
local _, ns = ...
local L = ns.L

local TabBags = { controls = {} }
ns.TabBags = TabBags

TabBags.ICON = "Interface\\AddOns\\Healsilus_Bags\\Media\\Bags"
TabBags.SECTION_WIDTH = 360

local function Getter(key)
  return function()
    return ns.db.settings[key]
  end
end

local function Setter(key)
  return function(value)
    ns.db.settings[key] = value
    if TabBags.onChanged then
      TabBags.onChanged(key)
    end
  end
end

function TabBags.Build(panel)
  local Widgets = ns.Core.Widgets
  local limits = ns.Database.LIMITS
  local controls = TabBags.controls
  local column = Widgets.Column(panel, 16, -16)
  local section = column:Add(Widgets.Section(panel, L.TAB_SECTION, TabBags.SECTION_WIDTH))
  local frame = section.frame
  controls.replace = section:Add(Widgets.Checkbox(frame, L.OPTION_REPLACE, Getter("replaceBlizzard"), Setter("replaceBlizzard")), 28)
  controls.columns = section:Add(Widgets.Slider(frame, L.OPTION_COLUMNS, limits.columns[1], limits.columns[2], 1,
    Getter("columns"), Setter("columns")), 48)
  controls.size = section:Add(Widgets.Slider(frame, L.OPTION_SIZE, limits.itemSize[1], limits.itemSize[2], 1,
    Getter("itemSize"), Setter("itemSize")), 48)
  controls.tooltips = section:Add(Widgets.Checkbox(frame, L.OPTION_TOOLTIPS, Getter("tooltipCounts"), Setter("tooltipCounts")), 28)
  local help = Widgets.Label(frame, L.TAB_HELP, "GameFontHighlightSmall")
  help:SetWidth(TabBags.SECTION_WIDTH - 2 * Widgets.SECTION_PADDING)
  help:SetWordWrap(true)
  section:Add(help, 60)
  controls.open = section:Add(Widgets.Button(frame, L.OPEN_BAGS, 140, function()
    if TabBags.openBags then
      TabBags.openBags()
    end
  end), 30)
  controls.resetPositions = section:Add(Widgets.Button(frame, L.RESET_POSITIONS, 180, function()
    if TabBags.resetPositions then
      TabBags.resetPositions()
    end
  end), 30)
  TabBags.column = column
end

function TabBags.Refresh()
  if TabBags.column and ns.db then
    TabBags.column:Refresh()
  end
end

-- onChanged(clave de la opción) tras cada cambio; openBags() para el botón "Abrir las bolsas";
-- resetPositions() para "Recolocar las ventanas".
function TabBags.Register(onChanged, openBags, resetPositions)
  TabBags.onChanged = onChanged
  TabBags.openBags = openBags
  TabBags.resetPositions = resetPositions
  ns.Core.Config:RegisterTab("bags", L.TAB_LABEL, TabBags.Build, TabBags.Refresh, TabBags.ICON)
end
```

<!-- file: Healsilus_Bags/Core/Bootstrap.lua -->
```lua
-- Arranque del módulo de bolsas. ADDON_LOADED: datos guardados. PLAYER_LOGIN: ventanas, sustitución de
-- las bolsas de Blizzard, tooltips, pestaña de opciones, /hs bags y la línea de /hs diag. Guarda lo que
-- lleva el personaje cada vez que cambia (como mucho una vez por fotograma) y su banco mientras habla
-- con el banquero. Cada evento hace solo su parte (Bags.EVENT_WORK): un candado repinta su hueco, un
-- enfriamiento los enfriamientos y el oro el pie; solo los cambios de objetos leen, guardan y recolocan.
-- Las ventanas cerradas se rehacen al abrirse o al entrar en combate (PLAYER_REGEN_DISABLED llega
-- antes del bloqueo). Ese mismo evento quita el botón seguro de comprar huecos del banco
-- (BankSlots), que vuelve con PLAYER_REGEN_ENABLED. Tiene su propio marco de eventos y cada manejador
-- va protegido (ns.Protect).
local _, ns = ...
local L = ns.L

-- Lo que queda por hacer en el siguiente fotograma: todo (full), el oro, los enfriamientos, los huecos
-- ("bolsa:hueco") con el candado cambiado y las bolsas equipadas (una bolsa cogida o soltada).
local function NewPending()
  return { full = false, money = false, cooldowns = false, bagSlots = false, slots = {} }
end

local Bags = { windows = {}, started = false, updateScheduled = false, pending = NewPending() }
ns.Bags = Bags
ns.bankOpen = false

-- Trabajo de cada evento: full (leer, guardar y recolocar), slot (repintar ese hueco), cooldowns o money.
-- BANK_TABS_CHANGED: se compró un hueco de bolsa del banco.
Bags.EVENT_WORK = {
  BAG_UPDATE_DELAYED = "full", BAG_CONTAINER_UPDATE = "full", PLAYERBANKSLOTS_CHANGED = "full",
  GET_ITEM_INFO_RECEIVED = "full", BANK_TABS_CHANGED = "full", ITEM_LOCK_CHANGED = "slot",
  BAG_UPDATE_COOLDOWN = "cooldowns", PLAYER_MONEY = "money",
}

local function CloseBankVisit()
  if C_Bank and C_Bank.CloseBankFrame then
    C_Bank.CloseBankFrame()
  elseif CloseBankFrame then
    CloseBankFrame()
  end
end

function Bags.CharacterInfo()
  local _, class = UnitClass("player")
  return { class = class, money = GetMoney() }
end

-- Devuelven lo leído (Inventory.Read) para pintarlo sin volver a leer.
function Bags:SaveBags()
  local read = ns.Inventory.Read(ns.Inventory.BagIDs())
  ns.CharacterStore.Save(ns.db.characters, ns.Core.CharacterKey(), Bags.CharacterInfo(), "bags", read.items)
  return read
end

-- Solo mientras se habla con el banquero (lejos de él, el banco no se puede leer); nil si no.
function Bags:SaveBank()
  if not ns.bankOpen then
    return nil
  end
  local read = ns.Inventory.Read(ns.Inventory.BankIDs())
  ns.CharacterStore.Save(ns.db.characters, ns.Core.CharacterKey(), Bags.CharacterInfo(), "bank", read.items)
  return read
end

-- reads: { bags, bank } de SaveBags y SaveBank, opcional. Las ventanas cerradas solo se marcan.
function Bags:RefreshAll(reads)
  for _, window in pairs(self.windows) do
    if window:IsOpen() then
      window:Refresh(reads and reads[window.kind])
    else
      window.dirty = true
    end
  end
end

-- Rehace las ventanas cerradas que se quedaron atrás, para que se abran ya hechas (al entrar y justo
-- antes de entrar en combate, cuando aún se pueden crear y colocar botones).
function Bags:RefreshClosed()
  for _, window in pairs(self.windows) do
    if window.dirty and not window:IsOpen() then
      window:Refresh()
    end
  end
end

-- Justo antes del bloqueo de combate: las ventanas cerradas se rehacen y se quita lo protegido que
-- haya encima de los huecos de bolsa (el botón de comprar del banco), para mover y cerrar en combate.
function Bags:CombatStarting()
  self:RefreshClosed()
  for _, window in pairs(self.windows) do
    window:ReleaseBagSlots()
  end
end

function Bags:CombatEnded()
  for _, window in pairs(self.windows) do
    if window:IsOpen() then
      window:ArrangeBagSlots()
    end
  end
end

function Bags:Update()
  local reads = { bags = self:SaveBags(), bank = self:SaveBank() }
  self:RefreshAll(reads)
end

-- Lo que no mueve objetos: oro, enfriamientos y candados. Las ventanas cerradas solo se marcan. El oro
-- también repinta los huecos de bolsa (el precio de un hueco del banco que se pueda comprar).
function Bags:UpdateLight(pending)
  if pending.money then
    ns.CharacterStore.SaveInfo(ns.db.characters, ns.Core.CharacterKey(), Bags.CharacterInfo())
  end
  local hasSlots = next(pending.slots) ~= nil
  for _, window in pairs(self.windows) do
    if window:IsOpen() then
      if hasSlots then
        window:RepaintSlots(pending.slots)
      end
      if pending.cooldowns then
        window:RefreshCooldowns()
      end
      if pending.bagSlots or pending.money then
        window:UpdateBagSlots()
      end
      if pending.money then
        window:UpdateMoney()
      end
    else
      window.dirty = true
    end
  end
end

function Bags:RunPending()
  local pending = self.pending
  self.pending = NewPending()
  if pending.full then
    self:Update()
  else
    self:UpdateLight(pending)
  end
end

-- work: el de EVENT_WORK ("full" si no se dice). bag y slot: el hueco de un candado; con solo el primero
-- es un hueco de inventario (una bolsa equipada cogida o soltada, o equipo): se repintan las bolsas del
-- pie. Todo junto se hace una vez, en el siguiente fotograma.
function Bags:ScheduleUpdate(work, bag, slot)
  work = work or "full"
  if work == "slot" then
    if bag == nil then
      return
    end
    if slot == nil then
      self.pending.bagSlots = true
    else
      self.pending.slots[bag .. ":" .. slot] = true
    end
  else
    self.pending[work] = true
  end
  if self.updateScheduled then
    return
  end
  self.updateScheduled = true
  C_Timer.After(0, function()
    Bags.updateScheduled = false
    ns.Protect("Update", Bags.RunPending, Bags)
  end)
end

-- Todas las ventanas a su sitio de serie.
function Bags:ResetPositions()
  for _, window in pairs(self.windows) do
    window:ResetPosition()
  end
end

function Bags:ToggleBags()
  self.windows.bags:Toggle()
end

-- key: personaje guardado, o nil para el actual.
function Bags:ShowSavedBank(key)
  local bank = self.windows.bank
  bank:ShowCharacter(key)
  bank:Open()
end

function Bags:BankOpened()
  ns.bankOpen = true
  self:SaveBank()
  local bank = self.windows.bank
  if ns.BlizzardBags.IsReplacing() then
    bank:ShowCharacter(nil)
    bank:Open()
  else
    bank:Refresh()
  end
end

-- La visita ya terminó: cerrar la ventana no la vuelve a cerrar (ns.bankOpen ya es false).
function Bags:BankClosed()
  ns.bankOpen = false
  local bank = self.windows.bank
  bank:Close()
  bank.dirty = true
end

-- Cerrar nuestra ventana de banco junto al banquero termina la visita, como la de Blizzard.
function Bags:BankWindowClosed()
  if ns.bankOpen then
    CloseBankVisit()
  end
end

function Bags:SettingChanged(key)
  if key == "replaceBlizzard" then
    ns.BlizzardBags:Apply()
  end
  self:RefreshAll()
end

function Bags:DiagnosticLines()
  if not ns.db then
    return { L.DIAG_NOT_LOADED }
  end
  local characters = 0
  for _ in pairs(ns.db.characters) do
    characters = characters + 1
  end
  local read = ns.Inventory.Read(ns.Inventory.BagIDs())
  local unclassified = 0
  for _, item in ipairs(read.items) do
    if item.classID == nil then
      unclassified = unclassified + 1
    end
  end
  local buttons = self.windows.bags and self.windows.bags.liveCount or 0
  local replacing = ns.BlizzardBags.IsReplacing() and L.YES or L.NO
  return { string.format(L.DIAG_LINE, replacing, characters, unclassified, buttons, read.total) }
end

function Bags:Start()
  if not ns.db then
    ns.Database:Initialize()
  end
  local function RefreshAll()
    Bags:RefreshAll()
  end
  local bags = ns.BagWindow.New("bags", {
    onClosed = function()
      ns.BlizzardBags:OwnWindowClosed()
    end,
    onShowBank = function(key)
      Bags:ShowSavedBank(key)
    end,
    onChanged = RefreshAll,
  })
  local bank = ns.BagWindow.New("bank", {
    onClosed = function()
      Bags:BankWindowClosed()
    end,
    onChanged = RefreshAll,
    anchor = bags.frame,
  })
  self.windows.bags, self.windows.bank = bags, bank
  ns.TooltipCounts:Initialize()
  ns.BlizzardBags:Initialize(bags)
  ns.TabBags.Register(function(key)
    Bags:SettingChanged(key)
  end, function()
    Bags:ToggleBags()
  end, function()
    Bags:ResetPositions()
  end)
  ns.Core.Commands.Register("bags", function()
    Bags:ToggleBags()
  end, L.COMMAND_HELP)
  ns.Core.Diagnostics.AddLines(function()
    return Bags:DiagnosticLines()
  end)
  self.started = true
  self:Update()
  self:RefreshClosed()
end

function Bags:OnEvent(event, ...)
  if event == "ADDON_LOADED" then
    local loadedName = ...
    if loadedName == ns.name then
      ns.Database:Initialize()
    end
  elseif event == "PLAYER_LOGIN" then
    self:Start()
  elseif not self.started then
    return
  elseif event == "BANKFRAME_OPENED" then
    self:BankOpened()
  elseif event == "BANKFRAME_CLOSED" then
    self:BankClosed()
  elseif event == "PLAYER_REGEN_DISABLED" then
    self:CombatStarting()
  elseif event == "PLAYER_REGEN_ENABLED" then
    self:CombatEnded()
  elseif Bags.EVENT_WORK[event] then
    self:ScheduleUpdate(Bags.EVENT_WORK[event], ...)
  end
end

local eventFrame = CreateFrame("Frame")
Bags.eventFrame = eventFrame
local events = {
  "ADDON_LOADED", "PLAYER_LOGIN", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
}
for event in pairs(Bags.EVENT_WORK) do
  events[#events + 1] = event
end
for _, event in ipairs(events) do
  if ns.Core.IsEventValid(event) then
    eventFrame:RegisterEvent(event)
  end
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
  ns.Protect("Event:" .. event, Bags.OnEvent, Bags, event, ...)
end)
```

TOC: el bloque completo de arriba (añade `UI\TabBags.lua` y `Core\Bootstrap.lua` al final).

- [ ] **Step 3: Comprobar que pasan**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit**

```bash
git add Healsilus_Bags tests/bags/test_tab_bags.lua tests/bags/test_bootstrap.lua tests/run.lua
git commit -m "feat(bags): options tab, start-up, saving characters and the bank visit"
```

---

## Task 11: Icono, empaquetado e instalación de desarrollo

**Files:**
- Create: `tools/icons/bags.svg`, `Healsilus_Bags/Media/Bags.tga` (generado)
- Modify: `tools/icons/build.py`, `tools/package.sh`, `tools/package.ps1`, `tools/link-addon.ps1`, `tests/test_package.lua`

- [ ] **Step 1: Icono de la pestaña**

<!-- file: tools/icons/bags.svg -->
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="64" height="64" fill="none" stroke="#fff" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">
  <path d="M8.5 8.5V6.8a3.5 3.5 0 0 1 7 0v1.7"/>
  <path d="M4.8 8.5h14.4l-1.1 11.3a1.6 1.6 0 0 1-1.6 1.4H7.5a1.6 1.6 0 0 1-1.6-1.4z"/>
  <path d="M9.4 13h5.2"/>
</svg>
```

En `tools/icons/build.py`, tras `MEDIA = ...`:

```python
BAGS_MEDIA = HERE.parent.parent / "Healsilus_Bags" / "Media"
```

y en `main()`, antes del `print`:

```python
    render(HERE / "bags.svg", 64, BAGS_MEDIA / "Bags.tga")
```

con el `print` final:

```python
    print("Media/Icons: %d iconos, Media/Logo.tga, Healsilus_Bags/Media/Bags.tga" % len(TAB_ICONS))
```

Generar (cairosvg necesita la biblioteca cairo; si `python -c "import cairosvg"` falla en Windows, con Docker):

```powershell
docker run --rm -v "${PWD}:/work" -w /work python:3.12-slim sh -c "apt-get update -qq && apt-get install -y -qq libcairo2 >/dev/null && pip install -q cairosvg pillow && python tools/icons/build.py"
```

Expected: `Healsilus_Bags/Media/Bags.tga` de 64 × 64 (y los demás iconos, iguales a los de antes: `git status` no debe mostrarlos cambiados; si cambian por la versión de cairo, `git checkout -- Media` para dejarlos como estaban).

- [ ] **Step 2: Prueba del paquete que falla**

En `tests/test_package.lua`, la lista de la primera prueba pasa a ser:

```lua
    for _, expected in ipairs({ "Healsilus/Healsilus.toc", "Healsilus/README.md", "Healsilus/Core/Init.lua",
      "Healsilus/Core/BarLayouts.lua", "Healsilus/Media/Logo.tga", "Healsilus/Media/Icons/clicks.tga",
      "Healsilus_Bags/Healsilus_Bags.toc", "Healsilus_Bags/Core/Bootstrap.lua", "Healsilus_Bags/Frames/BagWindow.lua",
      "Healsilus_Bags/Media/Bags.tga" }) do
```

y tras las dos comprobaciones de `tests/` y `tools/`:

```lua
    assertTrue(string.find(listing, "Healsilus/Healsilus_Bags/", 1, true) == nil, "the module is not inside Healsilus")
```

El título de la prueba: `"builds Healsilus-<version>.zip with both addons: TOC, code and Media"`.

Run (con Docker, donde hay `zip`): `docker run --rm -v "${PWD}:/addon" healsilus-dev luajit tests/run.lua`
Expected: FAIL en `tools/package.sh` (falta `Healsilus_Bags/Healsilus_Bags.toc` en el zip).

- [ ] **Step 3: `tools/package.sh` con los dos addons**

<!-- file: tools/package.sh -->
```sh
#!/bin/sh
# Empaqueta los addons en <dist>/Healsilus-<versión>.zip con las carpetas Healsilus/ y Healsilus_Bags/
# dentro, listas para descomprimir en Interface\AddOns.
#
# Uso: tools/package.sh [versión esperada]
#   Si se pasa una versión (la etiqueta "v1.2.0" o "1.2.0"), debe coincidir con "## Version:" del TOC.
#   Healsilus_Bags.toc debe tener la misma versión que Healsilus.toc.
#
# Comprueba antes de empaquetar, para cada addon, que cada fichero del TOC existe y que no hay ficheros
# .lua fuera del TOC (el juego no los cargaría).
# Variables opcionales: DIST_DIRECTORY (carpeta de salida, por defecto dist/).
# Imprime en la salida estándar la ruta del zip creado; los errores van a la salida de error.
set -eu

root_directory=$(cd "$(dirname "$0")/.." && pwd)
dist_directory=${DIST_DIRECTORY:-"$root_directory/dist"}
toc_file="$root_directory/Healsilus.toc"
# Carpetas que forman el addon (las de código y Media, con el logo y los iconos).
addon_folders="Core Data Frames Auras UI Locales Media"
bags_directory="$root_directory/Healsilus_Bags"
bags_toc_file="$bags_directory/Healsilus_Bags.toc"
bags_folders="Core Frames UI Locales Media"

# Versión de "## Version:" de un TOC (vacía si no la tiene).
toc_version() {
  tr -d '\r' < "$1" | sed -n 's/^## Version:[[:space:]]*\([^[:space:]]*\).*$/\1/p'
}

for required_toc in "$toc_file" "$bags_toc_file"; do
  if [ ! -f "$required_toc" ]; then
    echo "error: TOC file not found: $required_toc" >&2
    exit 1
  fi
done

version=$(toc_version "$toc_file")
if [ -z "$version" ]; then
  echo "error: no '## Version:' line in $toc_file" >&2
  exit 1
fi

bags_version=$(toc_version "$bags_toc_file")
if [ "$bags_version" != "$version" ]; then
  echo "error: Healsilus_Bags.toc version '$bags_version' does not match Healsilus.toc version $version" >&2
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

# check_addon <carpeta del addon> <TOC> <carpetas>: ficheros del TOC que faltan, carpetas que faltan y
# ficheros .lua que el TOC no carga. Marca problems=1 si encuentra algo.
check_addon() {
  check_directory=$1
  check_toc=$2
  check_folders=$3
  # Ficheros que carga el TOC (líneas que no son comentarios ni están vacías), con "/" como separador
  # (\134 es la barra invertida en octal).
  toc_entries=$(tr -d '\r' < "$check_toc" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' | tr '\134' '/')
  if [ -z "$toc_entries" ]; then
    echo "error: $check_toc does not list any file" >&2
    problems=1
    return
  fi
  for entry in $toc_entries; do
    if [ ! -f "$check_directory/$entry" ]; then
      echo "error: listed in $check_toc but missing: $entry" >&2
      problems=1
    fi
  done
  for folder in $check_folders; do
    if [ ! -d "$check_directory/$folder" ]; then
      echo "error: addon folder missing: $check_directory/$folder" >&2
      problems=1
    fi
  done
  lua_files=$(cd "$check_directory" && for folder in $check_folders; do [ -d "$folder" ] && find "$folder" -type f -name '*.lua'; done | sort)
  for lua_file in $lua_files; do
    listed=0
    for entry in $toc_entries; do
      if [ "$entry" = "$lua_file" ]; then
        listed=1
      fi
    done
    if [ "$listed" -eq 0 ]; then
      echo "error: Lua file not listed in $check_toc (the game would never load it): $lua_file" >&2
      problems=1
    fi
  done
}

check_addon "$root_directory" "$toc_file" "$addon_folders"
check_addon "$bags_directory" "$bags_toc_file" "$bags_folders"

if [ "$problems" -ne 0 ]; then
  exit 1
fi

mkdir -p "$dist_directory"
dist_directory=$(cd "$dist_directory" && pwd)
archive="$dist_directory/Healsilus-$version.zip"
rm -f "$archive"

# El zip siempre contiene las carpetas "Healsilus/" y "Healsilus_Bags/", sea cual sea el nombre de la
# carpeta del repositorio.
staging_directory=$(mktemp -d)
trap 'rm -rf "$staging_directory"' EXIT
mkdir "$staging_directory/Healsilus" "$staging_directory/Healsilus_Bags"
cp "$toc_file" "$root_directory/README.md" "$staging_directory/Healsilus/"
for folder in $addon_folders; do
  cp -R "$root_directory/$folder" "$staging_directory/Healsilus/$folder"
done
cp "$bags_toc_file" "$staging_directory/Healsilus_Bags/"
for folder in $bags_folders; do
  cp -R "$bags_directory/$folder" "$staging_directory/Healsilus_Bags/$folder"
done
(cd "$staging_directory" && zip -r -X -q "$archive" Healsilus Healsilus_Bags -x '*.DS_Store')

echo "$archive"
```

- [ ] **Step 4: `tools/package.ps1` y `tools/link-addon.ps1`**

<!-- file: tools/package.ps1 -->
```powershell
# Empaqueta los addons para una release: dist/Healsilus-<versión>.zip con las carpetas Healsilus y
# Healsilus_Bags del juego.
$ErrorActionPreference = "Stop"
$repository = Split-Path -Parent $PSScriptRoot

function Get-TocVersion([string]$tocPath) {
  $versionLine = Select-String -Path $tocPath -Pattern "^## Version: (.+)$"
  if (-not $versionLine) {
    throw "$tocPath has no ## Version line"
  }
  return $versionLine.Matches[0].Groups[1].Value.Trim()
}

$tocPath = Join-Path $repository "Healsilus.toc"
$bagsDirectory = Join-Path $repository "Healsilus_Bags"
$bagsTocPath = Join-Path $bagsDirectory "Healsilus_Bags.toc"
$version = Get-TocVersion $tocPath
$bagsVersion = Get-TocVersion $bagsTocPath
if ($bagsVersion -ne $version) {
  throw "Healsilus_Bags.toc version $bagsVersion does not match Healsilus.toc version $version"
}

$distribution = Join-Path $repository "dist"
$staging = Join-Path $distribution "Healsilus"
$bagsStaging = Join-Path $distribution "Healsilus_Bags"
foreach ($folder in @($staging, $bagsStaging)) {
  if (Test-Path $folder) {
    Remove-Item -Recurse -Force $folder
  }
  New-Item -ItemType Directory -Force $folder | Out-Null
}

Copy-Item $tocPath $staging
foreach ($folder in @("Core", "Data", "Frames", "Auras", "UI", "Locales", "Media")) {
  Copy-Item -Recurse (Join-Path $repository $folder) (Join-Path $staging $folder)
}
Copy-Item (Join-Path $repository "README.md") $staging
Copy-Item $bagsTocPath $bagsStaging
foreach ($folder in @("Core", "Frames", "UI", "Locales", "Media")) {
  Copy-Item -Recurse (Join-Path $bagsDirectory $folder) (Join-Path $bagsStaging $folder)
}

$archive = Join-Path $distribution "Healsilus-$version.zip"
if (Test-Path $archive) {
  Remove-Item -Force $archive
}
# Entradas con "/" (Compress-Archive de PowerShell 5.1 usa "\" y algunos descompresores no lo entienden).
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($archive, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($folder in @($staging, $bagsStaging)) {
    foreach ($file in Get-ChildItem -Recurse -File $folder) {
      $relative = $file.FullName.Substring($distribution.Length + 1).Replace("\", "/")
      [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $relative) | Out-Null
    }
  }
}
finally {
  $zip.Dispose()
}
Remove-Item -Recurse -Force $staging
Remove-Item -Recurse -Force $bagsStaging
Write-Output $archive
```

<!-- file: tools/link-addon.ps1 -->
```powershell
# Enlaza el repositorio como addons de WoW Forever (junctions: no copia ficheros): la raíz como
# AddOns\Healsilus y la carpeta Healsilus_Bags como AddOns\Healsilus_Bags.
param(
  [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
)
$ErrorActionPreference = "Stop"
$repository = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $AddOnsPath)) {
  throw "AddOns folder not found: $AddOnsPath"
}

$links = @(
  @{ Name = "Healsilus"; Source = $repository },
  @{ Name = "Healsilus_Bags"; Source = (Join-Path $repository "Healsilus_Bags") }
)
foreach ($link in $links) {
  $target = Join-Path $AddOnsPath $link.Name
  if (Test-Path $target) {
    $item = Get-Item $target -Force
    if ($item.LinkType -eq "Junction") {
      Write-Output "Already linked: $target -> $($item.Target)"
      continue
    }
    throw "$target already exists and is not a junction. Move it away first."
  }
  New-Item -ItemType Junction -Path $target -Target $link.Source | Out-Null
  Write-Output "Linked $target -> $($link.Source)"
}
```

- [ ] **Step 5: Comprobar**

Run: `luajit tests/run.lua`, `luajit tools/check.lua` y, con Docker:

```powershell
docker build -t healsilus-dev tools
```

```powershell
docker run --rm -v "${PWD}:/addon" healsilus-dev sh -c "shellcheck tools/package.sh && luajit tools/check.lua && luajit tests/run.lua && sh tools/package.sh"
```

Expected: todo pasa; el zip de `dist/` tiene `Healsilus/` y `Healsilus_Bags/`. También
`powershell -ExecutionPolicy Bypass -File tools/package.ps1` crea el mismo zip.

- [ ] **Step 6: Commit**

```bash
git add tools tests/test_package.lua Healsilus_Bags/Media/Bags.tga
git commit -m "build(bags): tab icon, both addons in the release zip and the dev links"
```

---

## Task 12: Documentación, juego y PR

**Files:**
- Modify: `README.md`, `docs/testing/in-game-checklist.md`

- [ ] **Step 1: README**

En "Instalación", el paso 2 pasa a ser:

```markdown
2. Descomprímelo en `World of Warcraft\_forever_\Interface\AddOns` (deben quedar las carpetas `AddOns\Healsilus` y `AddOns\Healsilus_Bags`; la segunda son las bolsas y puedes desactivarla en la lista de AddOns del juego).
```

Al final de "Qué hace":

```markdown
- **Bolsas** (addon aparte, `Healsilus_Bags`): todas tus bolsas en una ventana al estilo de Healsilus, repartidas en apartados (Equipo, Consumibles, Materiales, Misión, Otros y Basura; Alt + clic derecho cambia un objeto de apartado), con buscador, huecos libres y oro. El banco se abre al lado en el banquero, y puedes ver las bolsas y el banco guardados de tus otros personajes. En los tooltips de objeto, cuántos tiene cada personaje. Pestaña **Bolsas** en `/hs`.
```

En "Comandos", tras `/hs toggle`:

```markdown
| `/hs bags` | Abre o cierra las bolsas |
```

En "Instalación (desarrollo)", tras el bloque: `tools/link-addon.ps1` enlaza las dos carpetas (Healsilus y Healsilus_Bags).

- [ ] **Step 2: Lista de comprobación en el juego**

Al final de `docs/testing/in-game-checklist.md`:

```markdown
## 40. Bolsas (Healsilus_Bags)
- [ ] La primera vez, tras cerrar y abrir el juego: "Healsilus Bags" sale en la lista de AddOns y se activa sin errores.
- [ ] La B, el botón de la mochila y "abrir todas las bolsas" abren y cierran la ventana de bolsas; las de Blizzard no se ven. Esc y la X la cierran, y la B la vuelve a abrir a la primera.
- [ ] Apartados en orden (Equipo, Consumibles, Materiales, Misión, Otros, Basura) con su número, y Libres al final con cuántos huecos quedan. Los grises van a Basura.
- [ ] Clic derecho usa o equipa; arrastrar mueve; Mayús + clic enlaza en el chat; Mayús + arrastrar parte un montón; en el vendedor, clic derecho vende. Enfriamientos y tooltips como en Blizzard.
- [ ] Soltar un objeto en el hueco de Libres lo deja en tus bolsas.
- [ ] Alt + clic derecho sobre un objeto: menú de apartados; al elegir otro, el objeto se cambia (en todos tus personajes); "Automático" lo devuelve.
- [ ] El buscador apaga lo que no coincide (sin mover nada) y Esc lo borra.
- [ ] En combate: usar objetos funciona; un objeto nuevo aparece en el hueco donde cae; al salir de combate se reordena. Ningún aviso de "acción bloqueada".
- [ ] Banquero: se abre el banco a la izquierda de las bolsas, con sus apartados; la ventana de Blizzard no se ve. Sacar y meter objetos funciona. Cerrar nuestra ventana de banco termina la visita; alejarse la cierra.
- [ ] Lejos del banquero, el botón "Banco" muestra tu banco guardado (solo lectura).
- [ ] Botón "Personajes": con un segundo personaje que ya entró una vez, se ven sus bolsas y su banco guardados (solo lectura, con tooltips). "Borrar personaje…" pide confirmación y lo quita; el actual no sale para borrar.
- [ ] Tooltip de un objeto que tienen dos personajes: una línea por personaje con el color de su clase ("12 (bolsas 10, banco 2)") y el total.
- [ ] Pestaña Bolsas en `/hs`: objetos por fila y tamaño cambian la ventana al momento; desmarcar "Usar estas bolsas en vez de las de Blizzard" devuelve las de Blizzard (la nuestra solo con `/hs bags`); desmarcar los tooltips los quita.
- [ ] `/hs diag` muestra la línea "Bolsas: …" sin errores de "Bags:".
```

- [ ] **Step 3: Comprobar todo**

Run: `luajit tests/run.lua` y `luajit tools/check.lua`
Expected: todas pasan; check OK.

- [ ] **Step 4: Commit y PR**

```bash
git add README.md docs/testing/in-game-checklist.md
git commit -m "docs(bags): README and in-game checklist for the bags module"
git push -u origin claude/bags-module
```

PR contra `main`, título en español ("Healsilus Bags: módulo de bolsas al estilo de Healsilus"), cuerpo con una línea en inglés y secciones en español (qué hace, cómo probarlo en el juego, instalación), terminado en `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.

- [ ] **Step 5: Instalar en el juego**

1. Copia de seguridad de la carpeta instalada `AddOns\Healsilus` (con fecha) antes de tocarla.
2. Copiar `Healsilus_Bags/` del repo a `AddOns\Healsilus_Bags` (carpeta nueva: hay que cerrar y abrir el juego).
3. En la copia combinada instalada de Healsilus, aplicar a mano solo los cambios de la tarea 1 en `UI/Config.lua`, `Core/Commands.lua` y `Core/Diagnostics.lua` (sin sustituir los ficheros enteros si la copia instalada tiene cambios de otras ramas: comparar primero con `git diff main -- <fichero>`).
4. Comprobar con `luac -p` (o `luajit -bl`) que los tres ficheros instalados tienen sintaxis válida.
