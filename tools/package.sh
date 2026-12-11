#!/bin/sh
# Empaqueta los addons en <dist>/Arsilus-<versión>.zip con sus ocho carpetas (Healsilus, Arsilus,
# Arsilus_Healing, Arsilus_Tank, Arsilus_Bags, Arsilus_Power, Arsilus_Groups y Arsilus_GearScore), listas para descomprimir en Interface\AddOns.
#
# Uso: tools/package.sh [versión esperada]
#   Si se pasa una versión (la etiqueta "v1.2.0" o "1.2.0"), debe coincidir con "## Version:" de Arsilus.toc.
#   Todas las TOC deben tener la misma versión.
#
# Comprueba antes de empaquetar, para cada addon, que cada fichero de su TOC existe y que no hay ficheros .lua
# fuera del TOC (el juego no los cargaría).
# Variables opcionales: DIST_DIRECTORY (carpeta de salida, por defecto dist/).
# Imprime en la salida estándar la ruta del zip creado; los errores van a la salida de error.
set -eu

root_directory=$(cd "$(dirname "$0")/.." && pwd)
dist_directory=${DIST_DIRECTORY:-"$root_directory/dist"}
# Cada addon es una carpeta con su <carpeta>.toc dentro, en el orden en que los carga el cliente.
addons="Healsilus Arsilus Arsilus_Healing Arsilus_Tank Arsilus_Bags Arsilus_Power Arsilus_Groups Arsilus_GearScore"
core_toc="$root_directory/Arsilus/Arsilus.toc"

# Versión de "## Version:" de un TOC (vacía si no la tiene).
toc_version() {
  tr -d '\r' < "$1" | sed -n 's/^## Version:[[:space:]]*\([^[:space:]]*\).*$/\1/p'
}

if [ ! -f "$core_toc" ]; then
  echo "error: TOC file not found: $core_toc" >&2
  exit 1
fi
version=$(toc_version "$core_toc")
if [ -z "$version" ]; then
  echo "error: no '## Version:' line in $core_toc" >&2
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

# check_addon <carpeta>: su TOC existe y tiene la versión del núcleo, cada fichero que lista existe y cada .lua de
# la carpeta está en él. Marca problems=1 si encuentra algo.
check_addon() {
  addon_directory="$root_directory/$1"
  addon_toc="$addon_directory/$1.toc"
  if [ ! -f "$addon_toc" ]; then
    echo "error: TOC file not found: $addon_toc" >&2
    problems=1
    return
  fi
  addon_version=$(toc_version "$addon_toc")
  if [ "$addon_version" != "$version" ]; then
    echo "error: $1.toc version '$addon_version' does not match Arsilus.toc version $version" >&2
    problems=1
  fi
  # Ficheros que carga el TOC (líneas que no son comentarios ni están vacías), con "/" como separador
  # (\134 es la barra invertida en octal).
  toc_entries=$(tr -d '\r' < "$addon_toc" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' | tr '\134' '/')
  if [ -z "$toc_entries" ]; then
    echo "error: $addon_toc does not list any file" >&2
    problems=1
    return
  fi
  for entry in $toc_entries; do
    if [ ! -f "$addon_directory/$entry" ]; then
      echo "error: listed in $1.toc but missing: $entry" >&2
      problems=1
    fi
  done
  lua_files=$(cd "$addon_directory" && find . -type f -name '*.lua' | sed 's|^\./||' | sort)
  for lua_file in $lua_files; do
    listed=0
    for entry in $toc_entries; do
      if [ "$entry" = "$lua_file" ]; then
        listed=1
      fi
    done
    if [ "$listed" -eq 0 ]; then
      echo "error: Lua file not listed in $1.toc (the game would never load it): $lua_file" >&2
      problems=1
    fi
  done
}

for addon in $addons; do
  check_addon "$addon"
done
if [ "$problems" -ne 0 ]; then
  exit 1
fi

mkdir -p "$dist_directory"
dist_directory=$(cd "$dist_directory" && pwd)
archive="$dist_directory/Arsilus-$version.zip"
rm -f "$archive"

staging_directory=$(mktemp -d)
trap 'rm -rf "$staging_directory"' EXIT
for addon in $addons; do
  cp -R "$root_directory/$addon" "$staging_directory/$addon"
done
cp "$root_directory/README.md" "$staging_directory/Arsilus/"
# Sin ficheros ni carpetas ocultos (.DS_Store, restos de editores): en zip, "*" también abarca "/".
# shellcheck disable=SC2086 # addons is a list of folder names without spaces, split on purpose
(cd "$staging_directory" && zip -r -X -q "$archive" $addons -x '*/.*')

echo "$archive"
