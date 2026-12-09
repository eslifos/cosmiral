#!/usr/bin/env bash
# Builds the .deb package.
# Usage: build-deb.sh <version> <amd64|arm64> <payload folder> <web folder> <output folder>
set -euo pipefail

version="$1"
arch="$2"
payload="$3"
web="$4"
out="$5"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT

install -d "$root/DEBIAN" "$root/opt/cosmiral" "$root/lib/systemd/system" "$root/usr/share/doc/cosmiral"
cp -a "$payload/." "$root/opt/cosmiral/"
# The package only brings the web: postinst switches what is served (/opt/cosmiral/web) with actualizar-web.sh
mkdir -p "$root/opt/cosmiral/web-dist" "$root/opt/cosmiral/scripts"
cp -a "$web/." "$root/opt/cosmiral/web-dist/"
install -m 755 "$here/../scripts/actualizar-web.sh" "$root/opt/cosmiral/scripts/actualizar-web.sh"
chmod 755 "$root/opt/cosmiral/server/jellyfin"
install -m 644 "$here/cosmiral.service" "$root/lib/systemd/system/cosmiral.service"
# Updates asked for from the control panel: a root service installs the version the server asks for
install -m 644 "$here/cosmiral-update.path" "$root/lib/systemd/system/cosmiral-update.path"
install -m 644 "$here/cosmiral-update.service" "$root/lib/systemd/system/cosmiral-update.service"
install -m 755 "$here/instalar-actualizacion.sh" "$root/opt/cosmiral/scripts/instalar-actualizacion.sh"
install -m 644 "$here/../LICENSE" "$root/usr/share/doc/cosmiral/copyright"
install -m 644 "$here/../NOTICE.md" "$root/usr/share/doc/cosmiral/NOTICE.md"
for script in preinst postinst prerm postrm; do
    install -m 755 "$here/$script" "$root/DEBIAN/$script"
done

size=$(du -sk "$root" | cut -f1)
cat > "$root/DEBIAN/control" <<EOF
Package: cosmiral
Version: $version
Architecture: $arch
Maintainer: Cosmiral <soportecosmiral@cosmiral.com>
Installed-Size: $size
Depends: adduser, ca-certificates, curl, ffmpeg, libfontconfig1, libfreetype6, libssl3 | libssl3t64, libicu78 | libicu76 | libicu74 | libicu72 | libicu70
Recommends: mkvtoolnix, fonts-dejavu-core
Conflicts: jellyfin, jellyfin-server, jellyfin-cosmic
Replaces: jellyfin-cosmic
Provides: jellyfin-cosmic
Section: video
Priority: optional
Homepage: https://github.com/eslifos/cosmiral
Description: Servidor multimedia basado en Jellyfin
 Cosmiral es una versión modificada de Jellyfin, no afiliada al proyecto
 oficial. Reemplaza al paquete jellyfin-cosmic (su nombre anterior) y conserva
 sus datos.
EOF

mkdir -p "$out"
dpkg-deb --root-owner-group -Zxz --build "$root" "$out/cosmiral_${version}_${arch}.deb"
