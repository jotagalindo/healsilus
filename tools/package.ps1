# Empaqueta los addons para una release: dist/Arsilus-<versión>.zip con las ocho carpetas del juego (Healsilus,
# Arsilus, Arsilus_Healing, Arsilus_Tank, Arsilus_Bags, Arsilus_Power, Arsilus_Groups y Arsilus_GearScore). Todas las TOC deben tener la versión de Arsilus.toc.
# Es lo mismo que tools/package.sh, sin sus comprobaciones de ficheros del TOC (las hace también tools/check.lua).
$ErrorActionPreference = "Stop"
$repository = Split-Path -Parent $PSScriptRoot
$addons = @("Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags", "Arsilus_Power", "Arsilus_Groups", "Arsilus_GearScore")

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
# Entradas con "/" (Compress-Archive de PowerShell 5.1 usa "\" y algunos descompresores no lo entienden), sin
# ficheros ni carpetas ocultos: los que empiezan por "." (como tools/package.sh) y, sin -Force, los que Windows
# marca como ocultos (Thumbs.db, desktop.ini).
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($archive, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($file in Get-ChildItem -Recurse -File $staging) {
    $relative = $file.FullName.Substring($staging.Length + 1).Replace("\", "/")
    if (("/" + $relative).Contains("/.")) {
      continue
    }
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $relative) | Out-Null
  }
}
finally {
  $zip.Dispose()
}
Remove-Item -Recurse -Force $staging
Write-Output $archive
