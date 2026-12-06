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
-- ("Arsilus_Bags/Core/Init.lua" para el TOC del módulo).
function Loader.TocFiles(tocPath)
  tocPath = tocPath or "Arsilus/Arsilus.toc"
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

return Loader
