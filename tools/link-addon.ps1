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
