#!/bin/sh
# Installs the version of Cosmiral asked for from the control panel. Runs as root (cosmiral-update.service) when
# the server writes /var/lib/cosmiral/update/solicitud. Only the version number is taken from that file (the
# folder belongs to the server's user): the package is downloaded here from the GitHub release and checked
# against its SHA256SUMS, and nothing is written into that folder. The result is in the journal:
#   journalctl -u cosmiral-update
set -eu

request=/var/lib/cosmiral/update/solicitud
[ -f "$request" ] || exit 0
version=$(head -c 32 "$request" | tr -d '\r\n\t ')
rm -f "$request"

if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+-[0-9]+$'; then
    echo "Versión no válida: $version" >&2
    exit 1
fi

installed=$(dpkg-query -W -f '${Version}' cosmiral 2>/dev/null || true)
if [ "$installed" = "$version" ]; then
    echo "Cosmiral $version ya está instalado"
    exit 0
fi

arch=$(dpkg --print-architecture)
package="cosmiral_${version}_${arch}.deb"
base="https://github.com/eslifos/cosmiral/releases/download/v${version}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# apt reads the package as its own user
chmod 755 "$work"

echo "Descargando Cosmiral $version ($arch)"
curl -fsSL --retry 3 --max-time 900 -o "$work/$package" "$base/$package"
curl -fsSL --retry 3 --max-time 60 -o "$work/SHA256SUMS" "$base/SHA256SUMS"

expected=$(awk -v f="$package" '{ name = $2; sub(/^\*/, "", name); if (name == f) print tolower($1) }' "$work/SHA256SUMS")
actual=$(sha256sum "$work/$package" | cut -d' ' -f1)
if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
    echo "La suma de verificación de $package no coincide; no se instala" >&2
    exit 1
fi
chmod 644 "$work/$package"

echo "Instalando Cosmiral $version"
DEBIAN_FRONTEND=noninteractive apt-get install -y -o Dpkg::Options::=--force-confold "$work/$package"
echo "Cosmiral $version instalado"
