#!/bin/sh
# The image is replaced on every update, so the web that is served lives in /config/web: there the hashed files
# of the previous version are kept, and pages opened before the update keep loading their screens
# (informe 2026-11-30, X1). If /config cannot be written, the image's web is served directly.
set -eu

webdir=/opt/jellyfin-cosmic/web
if /opt/jellyfin-cosmic/scripts/actualizar-web.sh "$webdir" /config/web/versiones /config/web/actual; then
    webdir=/config/web/actual
else
    echo "No se pudo preparar /config/web; se sirve la web de la imagen" >&2
fi
export JELLYFIN_WEB_DIR="$webdir"

exec /opt/jellyfin-cosmic/server/jellyfin \
    --datadir /config \
    --cachedir /cache \
    --logdir /config/log \
    --webdir "$webdir" \
    --ffmpeg /usr/bin/ffmpeg \
    "$@"
