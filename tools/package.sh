#!/bin/sh
# Empaqueta los addons en <dist>/Healsilus-<versión>.zip con las carpetas Healsilus/ y Healsilus_Bags/
# dentro, listas para descomprimir en Interface\AddOns.
#
# Uso: tools/package.sh [versión esperada]
#   Si se pasa una versión (la etiqueta "v1.2.0" o "1.2.0"), debe coincidir con "## Version:" del TOC.
#   Healsilus_Bags.toc debe tener la misma versión que Healsilus.toc.
#
# Comprueba antes de empaquetar, para cada addon, que cada fichero del TOC existe y que no hay ficheros
# .lua fuera del TOC (el juego no los cargaría).
# Variables opcionales: DIST_DIRECTORY (carpeta de salida, por defecto dist/).
# Imprime en la salida estándar la ruta del zip creado; los errores van a la salida de error.
set -eu

root_directory=$(cd "$(dirname "$0")/.." && pwd)
dist_directory=${DIST_DIRECTORY:-"$root_directory/dist"}
toc_file="$root_directory/Healsilus.toc"
# Carpetas que forman el addon (las de código y Media, con el logo y los iconos).
addon_folders="Core Data Frames Auras UI Locales Media"
bags_directory="$root_directory/Healsilus_Bags"
bags_toc_file="$bags_directory/Healsilus_Bags.toc"
bags_folders="Core Frames UI Locales Media"

# Versión de "## Version:" de un TOC (vacía si no la tiene).
toc_version() {
  tr -d '\r' < "$1" | sed -n 's/^## Version:[[:space:]]*\([^[:space:]]*\).*$/\1/p'
}

for required_toc in "$toc_file" "$bags_toc_file"; do
  if [ ! -f "$required_toc" ]; then
    echo "error: TOC file not found: $required_toc" >&2
    exit 1
  fi
done

version=$(toc_version "$toc_file")
if [ -z "$version" ]; then
  echo "error: no '## Version:' line in $toc_file" >&2
  exit 1
fi

bags_version=$(toc_version "$bags_toc_file")
if [ "$bags_version" != "$version" ]; then
  echo "error: Healsilus_Bags.toc version '$bags_version' does not match Healsilus.toc version $version" >&2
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

# check_addon <carpeta del addon> <TOC> <carpetas>: ficheros del TOC que faltan, carpetas que faltan y
# ficheros .lua que el TOC no carga. Marca problems=1 si encuentra algo.
check_addon() {
  check_directory=$1
  check_toc=$2
  check_folders=$3
  # Ficheros que carga el TOC (líneas que no son comentarios ni están vacías), con "/" como separador
  # (\134 es la barra invertida en octal).
  toc_entries=$(tr -d '\r' < "$check_toc" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' | tr '\134' '/')
  if [ -z "$toc_entries" ]; then
    echo "error: $check_toc does not list any file" >&2
    problems=1
    return
  fi
  for entry in $toc_entries; do
    if [ ! -f "$check_directory/$entry" ]; then
      echo "error: listed in $check_toc but missing: $entry" >&2
      problems=1
    fi
  done
  for folder in $check_folders; do
    if [ ! -d "$check_directory/$folder" ]; then
      echo "error: addon folder missing: $check_directory/$folder" >&2
      problems=1
    fi
  done
  lua_files=$(cd "$check_directory" && for folder in $check_folders; do [ -d "$folder" ] && find "$folder" -type f -name '*.lua'; done | sort)
  for lua_file in $lua_files; do
    listed=0
    for entry in $toc_entries; do
      if [ "$entry" = "$lua_file" ]; then
        listed=1
      fi
    done
    if [ "$listed" -eq 0 ]; then
      echo "error: Lua file not listed in $check_toc (the game would never load it): $lua_file" >&2
      problems=1
    fi
  done
}

check_addon "$root_directory" "$toc_file" "$addon_folders"
check_addon "$bags_directory" "$bags_toc_file" "$bags_folders"

if [ "$problems" -ne 0 ]; then
  exit 1
fi

mkdir -p "$dist_directory"
dist_directory=$(cd "$dist_directory" && pwd)
archive="$dist_directory/Healsilus-$version.zip"
rm -f "$archive"

# El zip siempre contiene las carpetas "Healsilus/" y "Healsilus_Bags/", sea cual sea el nombre de la
# carpeta del repositorio.
staging_directory=$(mktemp -d)
trap 'rm -rf "$staging_directory"' EXIT
mkdir "$staging_directory/Healsilus" "$staging_directory/Healsilus_Bags"
cp "$toc_file" "$root_directory/README.md" "$staging_directory/Healsilus/"
for folder in $addon_folders; do
  cp -R "$root_directory/$folder" "$staging_directory/Healsilus/$folder"
done
cp "$bags_toc_file" "$staging_directory/Healsilus_Bags/"
for folder in $bags_folders; do
  cp -R "$bags_directory/$folder" "$staging_directory/Healsilus_Bags/$folder"
done
(cd "$staging_directory" && zip -r -X -q "$archive" Healsilus Healsilus_Bags -x '*.DS_Store')

echo "$archive"
