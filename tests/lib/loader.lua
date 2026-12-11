-- Carga ficheros de los addons en un entorno falso, pasando (nombre del addon, ns) como hace el cliente.
local Loader = {}

-- Carpeta de cada addon del repositorio en orden de carga (el núcleo antes que sus módulos) y la clave con
-- la que LoadAddons devuelve su tabla.
Loader.ADDONS = { "Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags", "Arsilus_Power",
  "Arsilus_Groups", "Arsilus_GearScore" }
Loader.KEYS = {
  Healsilus = "stub", Arsilus = "core", Arsilus_Healing = "healing", Arsilus_Tank = "tank", Arsilus_Bags = "bags",
  Arsilus_Power = "power", Arsilus_Groups = "groups", Arsilus_GearScore = "gearscore",
}
-- Ficheros que cada módulo carga siempre antes que los demás (los primeros de su TOC).
Loader.PRELUDES = {
  Arsilus_Healing = { "Arsilus_Healing/Core/Init.lua", "Arsilus_Healing/Locales/enUS.lua", "Arsilus_Healing/Core/Extensions.lua" },
  Arsilus_Tank = { "Arsilus_Tank/Core/Init.lua", "Arsilus_Tank/Locales/enUS.lua" },
  Arsilus_Bags = { "Arsilus_Bags/Core/Init.lua", "Arsilus_Bags/Locales/enUS.lua" },
  Arsilus_Power = { "Arsilus_Power/Core/Init.lua", "Arsilus_Power/Locales/enUS.lua" },
  Arsilus_Groups = { "Arsilus_Groups/Core/Init.lua", "Arsilus_Groups/Locales/enUS.lua" },
  Arsilus_GearScore = { "Arsilus_GearScore/Core/Init.lua", "Arsilus_GearScore/Locales/enUS.lua" },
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

-- Líneas del TOC sin espacios a los lados, sin las vacías.
local function TocLines(tocPath)
  local handle = assert(io.open(tocPath, "rb"))
  local content = handle:read("*a")
  handle:close()
  local lines = {}
  for line in string.gmatch(content, "[^\r\n]+") do
    local trimmed = string.match(line, "^%s*(.-)%s*$")
    if trimmed ~= "" then
      lines[#lines + 1] = trimmed
    end
  end
  return lines
end

-- Lista de ficheros del TOC con barras normales, en orden de carga y con la carpeta del TOC delante.
function Loader.TocFiles(tocPath)
  local folder = string.match(tocPath, "^(.*/)") or ""
  local files = {}
  for _, line in ipairs(TocLines(tocPath)) do
    if string.sub(line, 1, 1) ~= "#" then
      files[#files + 1] = folder .. (string.gsub(line, "\\", "/"))
    end
  end
  return files
end

-- Campos "## Nombre: valor" del TOC (Dependencies, OptionalDeps, SavedVariables...): nombre → valor.
function Loader.TocFields(tocPath)
  local fields = {}
  for _, line in ipairs(TocLines(tocPath)) do
    local name, value = string.match(line, "^##%s*([%w%-]+)%s*:%s*(.-)$")
    if name then
      fields[name] = value
    end
  end
  return fields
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

-- Añade a la cola los ficheros que ni están ya en ella ni se ejecutaron antes en este entorno.
local function Enqueue(queue, queued, ran, paths)
  for _, path in ipairs(paths) do
    if not queued[path] and not ran[path] then
      queue[#queue + 1] = path
      queued[path] = true
    end
  end
end

-- Carga ficheros de varios addons: los reparte por su carpeta, carga el núcleo antes que los módulos y antes
-- de los ficheros pedidos de cada addon, sus ficheros de arranque. Cada fichero se ejecuta una sola vez por
-- entorno: otra llamada con el mismo entorno sigue con las mismas tablas y solo carga lo que falta (si antes
-- solo se pidió el núcleo y ahora un módulo, el resto del núcleo). La tabla de un addon se registra cuando
-- todos sus ficheros se han cargado bien. Devuelve { stub, core, healing, tank, bags, power, groups, gearscore } con las tablas de los
-- addons cargados hasta ahora.
function Loader.LoadAddons(environment, files)
  local loaded = rawget(environment, "__addons") or {}
  environment.__addons = loaded
  local ran = rawget(environment, "__ran") or {}
  environment.__ran = ran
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
      local prelude = folder == "Arsilus" and CorePrelude(withModules) or Loader.PRELUDES[folder] or {}
      Enqueue(queue, queued, ran, prelude)
      Enqueue(queue, queued, ran, listed)
      local ns = loaded[folder] or {}
      Loader.Load(environment, queue, ns, folder)
      for _, path in ipairs(queue) do
        ran[path] = true
      end
      loaded[folder] = ns
    end
  end
  local addons = {}
  for folder, ns in pairs(loaded) do
    addons[Loader.KEYS[folder]] = ns
  end
  return addons
end

return Loader
