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
