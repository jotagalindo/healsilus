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
