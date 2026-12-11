-- Comprobaciones estáticas de los addons del repositorio: luajit tools/check.lua (desde la raíz).
-- Para Healsilus (addon de transición), Arsilus (núcleo) y sus módulos Arsilus_Healing, Arsilus_Tank, Arsilus_Bags,
-- Arsilus_Power, Arsilus_Groups y Arsilus_GearScore: 1) TOC y ficheros, 2) sintaxis, 3) globales, 4) patrones prohibidos, pcall solo en el núcleo y en
-- las funciones permitidas, contextos "Bags:" de las bolsas y abreviaturas,
-- 5) traducciones (paridad, claves usadas; los módulos caen en las del núcleo), 6) listas de pruebas de
-- tests/run.lua (tests/<parte>/test_*.lua), 7) la misma versión en todas las TOC y en el código del núcleo,
-- 8) fronteras: un módulo solo usa el núcleo, nunca otro módulo (ni su código ni sus pruebas).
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
  -- Sin ficheros (git falla, como en Docker desde un worktree cuyo .git apunta a una ruta de Windows) no se ha
  -- comprobado nada: no se da por bueno.
  if #files == 0 then
    error("git ls-files listed no files: run tools/check.lua from the root of a git checkout", 0)
  end
  return files
end

-- root: carpeta del addon. folders: subcarpetas con su Lua ("" = la carpeta entera). globals: las que puede
-- escribir (Arsilus_OnAddonCompartment* las busca el cliente por nombre: líneas AddonCompartmentFunc del TOC).
-- localeFallback: addon cuyos textos usa cuando le falta una clave (Arsilus.Share: los tres módulos caen en los
-- del núcleo). module: módulo del núcleo; tests: su carpeta de pruebas.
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
    localeFallback = "Arsilus", module = true, tests = "tests/bags/",
  },
  {
    name = "Arsilus_Power", toc = "Arsilus_Power/Arsilus_Power.toc", root = "Arsilus_Power/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" }, globals = {},
    localeFallback = "Arsilus", module = true, tests = "tests/power/",
  },
  {
    name = "Arsilus_Groups", toc = "Arsilus_Groups/Arsilus_Groups.toc", root = "Arsilus_Groups/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" }, globals = {},
    localeFallback = "Arsilus", module = true, tests = "tests/groups/",
  },
  {
    name = "Arsilus_GearScore", toc = "Arsilus_GearScore/Arsilus_GearScore.toc", root = "Arsilus_GearScore/",
    folders = { "Core/", "Frames/", "UI/", "Locales/" }, globals = {},
    localeFallback = "Arsilus", module = true, tests = "tests/gearscore/",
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

-- 4c) Llamadas protegidas. La única forma de proteger una llamada es ns.Protect / ns.ProtectOnce (anotan el fallo
-- en /ars diag): pcall y xpcall solo en Arsilus/Core/Init.lua, que las define, y en las funciones de PCALL_ALLOWED,
-- donde un fallo del cliente es una respuesta ("no es un recuadro pequeño", "cuenta como enemiga", "se da por
-- colocado") y no un error que anotar. Se lista por función (la de nivel superior que contiene la llamada) para no
-- depender de números de línea: la función empieza en su línea "function" sin sangría y acaba en la primera línea
-- "end" sin sangría, así que el código de nivel superior (y las funciones anónimas que empiezan en él) no cuenta
-- como suyo. Una entrada sin pcall también es un problema (la lista no se queda vieja).
local PCALL_FILE = "Arsilus/Core/Init.lua"
local PCALL_ALLOWED = {
  ["Arsilus_Tank/Frames/NamePlateThreat.lua"] = { IsSmallBox = true, MarkSeen = true, HasNoSpot = true },
}

-- Nombre de la función de nivel superior que empieza en esta línea ("local function X", "function T.X",
-- "function T:X"), o nil.
local function TopLevelFunctionName(line)
  return string.match(line, "^local%s+function%s+([%w_]+)")
    or string.match(line, "^function%s+[%w_%.:]-[%.:]([%w_]+)%s*%(")
    or string.match(line, "^function%s+([%w_]+)%s*%(")
end

local function CheckProtectedCalls(addonFiles)
  for _, path in ipairs(addonFiles) do
    if path ~= PCALL_FILE then
      local allowed = PCALL_ALLOWED[path] or {}
      local used = {}
      local current
      local lineNumber = 0
      for line in string.gmatch(ReadFile(path) .. "\n", "([^\n]*)\n") do
        lineNumber = lineNumber + 1
        current = TopLevelFunctionName(line) or current
        local code = string.gsub(line, "%-%-.*$", "")
        if string.find(code, "%f[%w_]x?pcall%s*%(") then
          if current and allowed[current] then
            used[current] = true
          else
            Problem(string.format("%s:%d: uses pcall or xpcall outside the allowed functions"
              .. " (use ns.Protect or ns.ProtectOnce)", path, lineNumber))
          end
        end
        if string.find(line, "^end%f[%W]") then
          current = nil
        end
      end
      for name in pairs(allowed) do
        if not used[name] then
          Problem(path .. ": allowed pcall function " .. name
            .. " has no pcall (update PCALL_ALLOWED in tools/check.lua)")
        end
      end
    end
  end
end

-- 4d) Contextos de las bolsas: lo que anotan en /ars diag empieza por "Bags:" (así se sabe de qué módulo es cada
-- error). Se comprueba el primer argumento de Protect, ProtectOnce y RecordError cuando es un texto literal.
local BAGS_ROOT = "Arsilus_Bags/"
local function CheckBagsContexts(addonFiles)
  for _, path in ipairs(addonFiles) do
    if string.sub(path, 1, #BAGS_ROOT) == BAGS_ROOT then
      local content = ReadFile(path)
      for _, call in ipairs({ "Protect", "ProtectOnce", "RecordError" }) do
        for _, context in string.gmatch(content, "%f[%w_]" .. call .. "%s*%(%s*([\"'])(.-)%1") do
          if string.sub(context, 1, 5) ~= "Bags:" then
            Problem(path .. ": " .. call .. " context '" .. context .. "' must start with 'Bags:'")
          end
        end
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

-- englishByAddon[nombre] = sus textos en inglés. El núcleo va antes que los módulos en ADDONS, así que sus textos
-- ya están cuando se comprueban los de un módulo.
local englishByAddon = {}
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
end

-- 7) La misma versión en todas las TOC y en el código del núcleo (ns.version de Arsilus/Core/Init.lua; los
-- módulos la toman de ahí).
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

-- 8) Fronteras. Nombres que unos ficheros ponen en la tabla tableName (tableName.Nombre = … o
-- function tableName.Nombre…).
local function DefinedNames(files, tableName)
  local names = {}
  for _, path in ipairs(files) do
    local content = ReadFile(path) or ""
    for name in string.gmatch(content, "%f[%w_]" .. tableName .. "%.(%u[%w_]*)%s*=[^=]") do
      names[name] = true
    end
    for name in string.gmatch(content, "function " .. tableName .. "%.(%u[%w_]*)") do
      names[name] = true
    end
  end
  return names
end

-- filesByAddon[nombre] = sus ficheros Lua. Un módulo no nombra la carpeta de otro módulo ni usa ns.Nombre que solo
-- define otro módulo (no él, ni el núcleo, ni Arsilus.Share); las pruebas de un módulo no cargan ficheros de otro.
local function CheckBoundaries(filesByAddon)
  local defined = {}
  for name, files in pairs(filesByAddon) do
    defined[name] = DefinedNames(files, "ns")
  end
  -- Lo que Arsilus.Share pone en la tabla de cada módulo (moduleNs.Nombre) además de los servicios de
  -- SHARED_NAMES, que el núcleo ya define con ns.Nombre: no son de otro módulo aunque cada módulo los use.
  local shareNames = DefinedNames({ "Arsilus/Core/Init.lua" }, "moduleNs")
  if next(shareNames) == nil then
    Problem("Arsilus/Core/Init.lua: no moduleNs.Name found in Arsilus.Share (tools/check.lua reads them from there)")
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
                and not shareNames[name] then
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

local addonFileCount = 0
local filesByAddon = {}
for _, addon in ipairs(ADDONS) do
  local addonFiles = CheckToc(addon)
  filesByAddon[addon.name] = addonFiles
  addonFileCount = addonFileCount + #addonFiles
  CheckGlobals(addon, addonFiles)
  CheckForbidden(addonFiles)
  CheckProtectedCalls(addonFiles)
  CheckBagsContexts(addonFiles)
  CheckLocales(addon, addonFiles)
end
CheckVersions()
CheckBoundaries(filesByAddon)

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

-- 6) Listas de pruebas: tests/core, tests/healing, tests/tank, tests/bags, tests/power, tests/groups y tests/gearscore (tests/lib son ayudantes).
local function IsTestFile(path)
  return string.match(path, "^tests/[%w_]+/test_[%w_]+%.lua$") ~= nil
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
