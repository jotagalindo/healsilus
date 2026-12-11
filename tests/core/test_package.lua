local Harness = require("harness")
local Loader = require("loader")
local describe, it = Harness.describe, Harness.it
local assertEquals, assertTrue = Harness.assertEquals, Harness.assertTrue

-- Pruebas de tools/package.sh. Necesitan sh (con cp, sed, find y mktemp); la que construye el zip, además zip y
-- unzip. La imagen de tools/Dockerfile los trae todos; en Windows, Git Bash trae sh y unzip pero no zip. Si falta
-- alguno, se dice en la salida y esas pruebas no se registran.
local ADDONS = { "Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags", "Arsilus_Power",
  "Arsilus_Groups", "Arsilus_GearScore" }
local WINDOWS = string.sub(package.config, 1, 1) == "\\"

-- Si un programa está en el PATH, sin que la consulta escriba nada: io.popen usa cmd en Windows ("where") y sh en
-- el resto ("command -v").
local function Available(program)
  local probe = WINDOWS and ("where " .. program .. " >nul 2>nul && echo found")
    or ("command -v " .. program .. " >/dev/null 2>&1 && echo found")
  local handle = assert(io.popen(probe))
  local output = handle:read("*a")
  handle:close()
  return string.find(output, "found", 1, true) ~= nil
end

-- Ejecuta una orden de sh y devuelve su código de salida y lo que escribió (salida y errores juntos). En Windows la
-- orden va entera a sh entre comillas dobles, para que cmd no interprete ";" ni "2>&1": por eso las órdenes de
-- estas pruebas solo usan comillas simples.
local function Run(command)
  assert(not string.find(command, '"', 1, true), "the commands of these tests only use single quotes: " .. command)
  local script = command .. " 2>&1; echo exit:$?"
  local handle = assert(io.popen(WINDOWS and ('sh -c "' .. script .. '"') or script))
  local output = handle:read("*a")
  handle:close()
  local status = tonumber(string.match(output, "exit:(%d+)%s*$"))
  return status, (string.gsub(output, "exit:%d+%s*$", ""))
end

local function TemporaryDirectory()
  local status, path = Run("mktemp -d")
  assertEquals(status, 0, path)
  return string.match(path, "^%s*(.-)%s*$")
end

-- Copia de las ocho carpetas, README.md y tools/ en una carpeta temporal, para estropearla sin tocar el
-- repositorio. Devuelve su ruta.
local function CopyRepository()
  local copy = TemporaryDirectory()
  local status, output = Run("cp -R README.md tools " .. table.concat(ADDONS, " ") .. " " .. copy)
  assertEquals(status, 0, output)
  return copy
end

local shellAvailable = Available("sh")
local zipAvailable = shellAvailable and Available("zip") and Available("unzip")

describe("tools/package.sh", function()
  if not shellAvailable then
    print("tools/package.sh tests not run: no sh in the PATH (the image of tools/Dockerfile has it)")
    return
  end

  if zipAvailable then
    it("builds Arsilus-<version>.zip with only the eight addon folders: TOC, code and Media", function()
      local temporary = TemporaryDirectory()
      local version = Loader.TocFields("Arsilus/Arsilus.toc").Version
      local built, output = Run("DIST_DIRECTORY=" .. temporary .. " sh tools/package.sh v" .. version)
      assertEquals(built, 0, output)
      local archive = temporary .. "/Arsilus-" .. version .. ".zip"
      assertEquals(string.match(output, "^%s*(.-)%s*$"), archive)
      local listed, listing = Run("unzip -Z1 " .. archive)
      assertEquals(listed, 0, listing)
      for _, expected in ipairs({
        "Healsilus/Healsilus.toc", "Healsilus/Handover.lua",
        "Arsilus/Arsilus.toc", "Arsilus/README.md", "Arsilus/Core/Init.lua", "Arsilus/Media/Logo.tga",
        "Arsilus/Media/Icons/profiles.tga", "Arsilus/Media/Icons/modules.tga",
        "Arsilus_Healing/Arsilus_Healing.toc", "Arsilus_Healing/Core/BarLayouts.lua",
        "Arsilus_Healing/Media/Icons/clicks.tga", "Arsilus_Healing/Media/Transparent.tga",
        "Arsilus_Tank/Arsilus_Tank.toc", "Arsilus_Tank/Frames/NamePlateThreat.lua", "Arsilus_Tank/Media/Icons/plates.tga",
        "Arsilus_Bags/Arsilus_Bags.toc", "Arsilus_Bags/Core/Bootstrap.lua", "Arsilus_Bags/Media/Bags.tga",
        "Arsilus_Power/Arsilus_Power.toc", "Arsilus_Power/Frames/PowerBars.lua", "Arsilus_Power/Media/Icons/power.tga",
        "Arsilus_Groups/Arsilus_Groups.toc", "Arsilus_Groups/Frames/GroupFinder.lua",
        "Arsilus_Groups/Media/Icons/groups.tga",
        "Arsilus_GearScore/Arsilus_GearScore.toc", "Arsilus_GearScore/Core/Score.lua",
        "Arsilus_GearScore/Media/Icons/gearscore.tga",
      }) do
        assertTrue(string.find(listing, expected, 1, true) ~= nil, expected)
      end
      -- En la raíz del zip solo las ocho carpetas, y dentro nada del desarrollo ni ficheros ocultos.
      local expectedFolders, folders = {}, {}
      for _, addon in ipairs(ADDONS) do
        expectedFolders[addon] = true
      end
      for entry in string.gmatch(listing, "[^\r\n]+") do
        folders[string.match(entry, "^[^/]+")] = true
        assertTrue(string.find("/" .. entry, "/.", 1, true) == nil, "no hidden file in the package: " .. entry)
      end
      assertEquals(folders, expectedFolders)
      for _, unwanted in ipairs({ "tests/", "tools/", "docs/", ".github/" }) do
        assertTrue(string.find(listing, unwanted, 1, true) == nil, "no " .. unwanted .. " in the package")
      end
      Run("rm -rf " .. temporary)
    end)

    it("leaves hidden files and folders out of the zip", function()
      local copy = CopyRepository()
      local created, createOutput = Run("touch " .. copy .. "/Arsilus/.editorconfig " .. copy .. "/Arsilus_Bags/Core/.DS_Store"
        .. " && mkdir " .. copy .. "/Arsilus_Tank/.vscode && touch " .. copy .. "/Arsilus_Tank/.vscode/settings.json")
      assertEquals(created, 0, createOutput)
      local built, output = Run("DIST_DIRECTORY=" .. copy .. "/dist sh " .. copy .. "/tools/package.sh")
      assertEquals(built, 0, output)
      local listed, listing = Run("unzip -Z1 " .. string.match(output, "^%s*(.-)%s*$"))
      assertEquals(listed, 0, listing)
      assertTrue(string.find(listing, "Arsilus/Core/Init.lua", 1, true) ~= nil, listing)
      assertTrue(string.find(listing, "/.", 1, true) == nil, listing)
      Run("rm -rf " .. copy)
    end)
  else
    print("tools/package.sh: the tests that build the zip are not run (no zip or unzip in the PATH; the image of"
      .. " tools/Dockerfile has them)")
  end

  it("refuses a tag that does not match the TOC version", function()
    local temporary = TemporaryDirectory()
    local status, output = Run("DIST_DIRECTORY=" .. temporary .. " sh tools/package.sh v99.0.0")
    assertTrue(status ~= 0, output)
    assertTrue(string.find(output, "does not match the TOC version", 1, true) ~= nil, output)
    Run("rm -rf " .. temporary)
  end)

  it("refuses a module whose TOC has another version", function()
    local copy = CopyRepository()
    local edited, editOutput = Run("sed -i 's/^## Version: .*/## Version: 0.0.9/' " .. copy .. "/Arsilus_Tank/Arsilus_Tank.toc")
    assertEquals(edited, 0, editOutput)
    local status, output = Run("DIST_DIRECTORY=" .. copy .. "/dist sh " .. copy .. "/tools/package.sh")
    assertTrue(status ~= 0, output)
    assertTrue(string.find(output, "Arsilus_Tank.toc version '0.0.9' does not match", 1, true) ~= nil, output)
    Run("rm -rf " .. copy)
  end)

  it("refuses a Lua file that no TOC loads", function()
    local copy = CopyRepository()
    local touched, touchOutput = Run("touch " .. copy .. "/Arsilus_Bags/Core/Stray.lua")
    assertEquals(touched, 0, touchOutput)
    local status, output = Run("DIST_DIRECTORY=" .. copy .. "/dist sh " .. copy .. "/tools/package.sh")
    assertTrue(status ~= 0, output)
    assertTrue(string.find(output, "not listed in Arsilus_Bags.toc", 1, true) ~= nil, output)
    assertTrue(string.find(output, "Core/Stray.lua", 1, true) ~= nil, output)
    Run("rm -rf " .. copy)
  end)
end)
