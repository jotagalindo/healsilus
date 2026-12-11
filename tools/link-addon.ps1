# Enlaza cada carpeta de addon del repositorio (Healsilus, Arsilus, Arsilus_Healing, Arsilus_Tank, Arsilus_Bags,
# Arsilus_Power, Arsilus_Groups y Arsilus_GearScore)
# en AddOns con una junction (no copia ficheros).
# Una carpeta de verdad (una copia instalada) no se toca: el script se para antes de enlazar nada y pide apartarla.
# Una junction que apunta a otro sitio (la de Healsilus apuntaba a la raíz del repositorio antes de Arsilus) se
# cambia: quitar una junction no borra nada de su destino.
param(
  [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns"
)
$ErrorActionPreference = "Stop"
$repository = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $AddOnsPath)) {
  throw "AddOns folder not found: $AddOnsPath"
}

$links = foreach ($name in @("Healsilus", "Arsilus", "Arsilus_Healing", "Arsilus_Tank", "Arsilus_Bags", "Arsilus_Power",
  "Arsilus_Groups", "Arsilus_GearScore")) {
  @{ Name = $name; Source = (Join-Path $repository $name) }
}

# Primero se buscan las carpetas de verdad, para no dejar la mitad enlazada.
$realFolders = foreach ($link in $links) {
  $target = Join-Path $AddOnsPath $link.Name
  if ((Test-Path $target) -and ((Get-Item $target -Force).LinkType -ne "Junction")) {
    $target
  }
}
if ($realFolders) {
  throw "These folders already exist and are not junctions (installed copies?). Move them away first:`n$($realFolders -join "`n")"
}

foreach ($link in $links) {
  $target = Join-Path $AddOnsPath $link.Name
  if (Test-Path $target) {
    $linkedTo = ([string](Get-Item $target -Force).Target).TrimEnd("\")
    if ($linkedTo -eq $link.Source) {
      Write-Output "Already linked: $target -> $linkedTo"
      continue
    }
    # Sin recursión, en una junction solo se quita el enlace.
    [System.IO.Directory]::Delete($target)
    Write-Output "Unlinked $target (it pointed to $linkedTo)"
  }
  New-Item -ItemType Junction -Path $target -Target $link.Source | Out-Null
  Write-Output "Linked $target -> $($link.Source)"
}

# El módulo de bolsas de antes de Arsilus: con Arsilus_Bags sobra, y su dependencia (Healsilus) ya no es el núcleo.
$oldBags = Join-Path $AddOnsPath "Healsilus_Bags"
if (Test-Path $oldBags) {
  Write-Warning "$oldBags is the bags module from before Arsilus (now Arsilus_Bags): remove it from AddOns."
}
