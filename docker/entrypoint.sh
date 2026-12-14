#!/bin/sh
# Starts Cosmiral in Docker.
#
# Versions: the image brings one, and the control panel can download a newer one into /config/cosmiral-app
# (it survives the container being recreated). The newest of the two is started. When the server stops with
# code 75 it installed a new version from the control panel: it is started again here, with no need for Docker,
# Watchtower or a restart policy. A newer image (docker compose pull, Watchtower) wins over a downloaded copy.
#
# Web: the image is replaced on every update, so the web that is served lives in /config/web: there the hashed
# files of the previous version are kept, and pages opened before the update keep loading their screens
# (informe 2026-11-30, X1). If /config cannot be written, the web of the version is served directly.
# COSMIRAL_WEB_DIR_FIJA=<folder> serves that folder as it is instead (a web published there by hand, changed
# without restarting), whatever version of the server runs.
set -u

image=/opt/cosmiral
app=/config/cosmiral-app
system_path="$PATH"
pid=0

# The server can install versions from the control panel because this launcher starts them
export COSMIRAL_SELF_UPDATE=1

# Docker stop / Ctrl+C reach the server, which closes its database cleanly
trap 'kill -TERM "$pid" 2>/dev/null' TERM INT

version_of() {
    cat "$1/server/cosmiral-version.txt" 2>/dev/null | tr -d ' \r\n' | sed 's/^v//'
}

# Sets $base to the folder of the newest version: the image's or the one downloaded from the control panel
choose_version() {
    base=$image
    [ -f "$app/actual" ] || return 0
    wanted=$(tr -d ' \r\n' < "$app/actual")
    candidate="$app/versiones/$wanted"
    from_image=$(version_of "$image")
    if [ -x "$candidate/server/jellyfin" ] && [ "$(version_of "$candidate")" = "$wanted" ] \
        && [ "$wanted" != "$from_image" ] \
        && [ "$(printf '%s\n%s\n' "$from_image" "$wanted" | sort -V | tail -n 1)" = "$wanted" ]; then
        base=$candidate
    else
        # The image is as new or newer: the downloaded copy is not needed any more
        echo "Se usa la versión de la imagen ($from_image); se borra la descargada ($wanted)" >&2
        rm -rf "$app"
    fi
}

while :; do
    choose_version
    echo "Cosmiral $(version_of "$base") desde $base" >&2

    webdir="$base/web"
    if [ -n "${COSMIRAL_WEB_DIR_FIJA:-}" ]; then
        webdir="$COSMIRAL_WEB_DIR_FIJA"
    elif "$base/scripts/actualizar-web.sh" "$base/web" /config/web/versiones /config/web/actual; then
        webdir=/config/web/actual
    else
        echo "No se pudo preparar /config/web; se sirve la web de la versión" >&2
    fi
    export JELLYFIN_WEB_DIR="$webdir"
    export PATH="$base/tools:$system_path"

    "$base/server/jellyfin" \
        --datadir /config \
        --cachedir /cache \
        --logdir /config/log \
        --webdir "$webdir" \
        --ffmpeg /usr/bin/ffmpeg \
        "$@" &
    pid=$!

    # wait returns early when a signal arrives: keep waiting until the server has really stopped
    code=0
    wait "$pid" || code=$?
    while kill -0 "$pid" 2>/dev/null; do
        code=0
        wait "$pid" || code=$?
    done

    if [ "$code" -ne 75 ]; then
        exit "$code"
    fi
    echo "Se instaló una versión nueva desde el panel de control; arrancando" >&2
done
