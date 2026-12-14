#!/bin/sh
# Starts Cosmiral from this folder, with its data in ./data
#
# The control panel can download a newer version into ./data/cosmiral-app: the newest of that one and this
# folder's is started. When the server stops with code 75 it installed a new version from the control panel,
# and it is started again here with it.
set -u

here="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
app="$here/data/cosmiral-app"
system_path="$PATH"
pid=0

export MALLOC_TRIM_THRESHOLD_=131072 MALLOC_ARENA_MAX=2 DOTNET_GCConserveMemory=5
# The server can install versions from the control panel because this launcher starts them
export COSMIRAL_SELF_UPDATE=1

if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "Falta ffmpeg. Instálalo con el gestor de paquetes de tu sistema." >&2
    exit 1
fi
ffmpeg_path="$(command -v ffmpeg)"

# Ctrl+C or a service manager stopping this script reach the server, which closes its database cleanly
trap 'kill -TERM "$pid" 2>/dev/null' TERM INT

version_of() {
    cat "$1/server/cosmiral-version.txt" 2>/dev/null | tr -d ' \r\n' | sed 's/^v//'
}

# Sets $base to the folder of the newest version: this one or the one downloaded from the control panel
choose_version() {
    base=$here
    [ -f "$app/actual" ] || return 0
    wanted=$(tr -d ' \r\n' < "$app/actual")
    candidate="$app/versiones/$wanted"
    own=$(version_of "$here")
    if [ -x "$candidate/server/jellyfin" ] && [ "$(version_of "$candidate")" = "$wanted" ] \
        && [ "$wanted" != "$own" ] \
        && [ "$(printf '%s\n%s\n' "$own" "$wanted" | sort -V | tail -n 1)" = "$wanted" ]; then
        base=$candidate
    else
        # This folder is as new or newer: the downloaded copy is not needed any more
        rm -rf "$app"
    fi
}

while :; do
    choose_version
    export PATH="$base/tools:$system_path"

    "$base/server/jellyfin" \
        --datadir "$here/data" \
        --cachedir "$here/data/cache" \
        --logdir "$here/data/log" \
        --webdir "$base/web" \
        --ffmpeg "$ffmpeg_path" \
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
