#!/bin/sh
# Switches the web that the server serves to a new version without breaking pages that are already open
# (informe 2026-11-30, X1).
# Usage: actualizar-web.sh <new web> <versions folder> <link the server uses as --webdir>
#
#  1. The new web is copied into its own folder (versions/<id>), never over the one being served.
#  2. The hashed files (*.<hash>.bundle.js, *.chunk.js, *.css, fonts...) of the version being served that the new
#     one no longer has are added to it, and kept for at least $COSMIC_WEB_DIAS days (7) after they stop being
#     used, so a page opened before the update still loads its screens.
#  3. index.html and serviceworker.js are the last files written.
#  4. The link is switched in one step (rename), so nobody gets half of a version.
set -eu

nueva="${1%/}"
versiones="${2%/}"
enlace="${3%/}"
dias="${COSMIC_WEB_DIAS:-7}"
manifiesto=".cosmic-heredados"

[ -f "$nueva/index.html" ] || { echo "No hay index.html en $nueva" >&2; exit 1; }
mkdir -p "$versiones"

id=$(cd "$nueva" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16)
destino="$versiones/$id"

# The version being served now
anterior=""
if [ -L "$enlace" ]; then
    anterior=$(readlink -f "$enlace" || true)
    [ -d "$anterior" ] || anterior=""
elif [ -d "$versiones/anterior" ]; then
    # Left by the .deb preinst when the previous package installed the web straight into the link's path
    anterior="$versiones/anterior"
elif [ -d "$enlace" ]; then
    mv "$enlace" "$versiones/anterior"
    anterior="$versiones/anterior"
fi

if [ "$anterior" = "$(readlink -f "$destino" 2>/dev/null || true)" ] && [ -f "$destino/index.html" ]; then
    echo "La web $id ya está activa"
    exit 0
fi

tmp="$versiones/.$id.tmp"
listas="$versiones/.listas.$$"
trap 'rm -rf "$tmp" "$listas"' EXIT
rm -rf "$tmp" "$listas"
mkdir -p "$listas"

# 1. The new web, without its entry pages. Hard links when it is on the same disk
if ! cp -al "$nueva" "$tmp" 2>/dev/null; then
    rm -rf "$tmp"
    cp -a "$nueva" "$tmp"
fi
rm -f "$tmp/index.html" "$tmp/serviceworker.js"

# 2. What the version being served still needs
: > "$tmp/$manifiesto"
if [ -n "$anterior" ]; then
    (cd "$anterior" && find . -type f ! -name '.cosmic-*') | sed 's#^\./##' > "$listas/anterior"
    (cd "$tmp" && find . -type f) | sed 's#^\./##' > "$listas/nueva"
    [ -f "$anterior/$manifiesto" ] && cp "$anterior/$manifiesto" "$listas/heredados" || : > "$listas/heredados"
    h='[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]'
    ahora=$(date +%s)
    awk -v ahora="$ahora" -v limite="$((ahora - dias * 86400))" -v hash="\\.$h$h[0-9a-f]*\\." '
        FILENAME == ARGV[1] { desde[substr($0, index($0, " ") + 1)] = $1; next }
        FILENAME == ARGV[2] { nueva[$0] = 1; next }
        ($0 in nueva) || $0 == "index.html" || $0 == "serviceworker.js" { next }
        $0 ~ hash || $0 ~ /\.chunk\.js$/ || $0 ~ /\.css$/ {
            t = ($0 in desde) ? desde[$0] : ahora
            if (t >= limite) print t " " $0
        }' "$listas/heredados" "$listas/nueva" "$listas/anterior" > "$tmp/$manifiesto"

    while IFS=' ' read -r desde archivo; do
        case "$archivo" in */*) mkdir -p "$tmp/${archivo%/*}" ;; esac
        ln "$anterior/$archivo" "$tmp/$archivo" 2>/dev/null || cp -p "$anterior/$archivo" "$tmp/$archivo"
    done < "$tmp/$manifiesto"
fi

# 3. The entry pages, now that everything they ask for is in place
cp -p "$nueva/index.html" "$tmp/index.html"
[ ! -f "$nueva/serviceworker.js" ] || cp -p "$nueva/serviceworker.js" "$tmp/serviceworker.js"

rm -rf "$destino"
mv "$tmp" "$destino"

# 4. The switch: rename over the old link is a single step
if [ -d "$enlace" ] && [ ! -L "$enlace" ]; then
    # Leftovers of the old layout that dpkg could not delete
    rm -rf "$versiones/.descartar"
    mv "$enlace" "$versiones/.descartar"
fi
ln -sfn "$destino" "$enlace.nuevo"
mv -T "$enlace.nuevo" "$enlace"

# Older versions are no longer served: what is still needed was linked or copied into the new one.
# The one that was being served stays until the next update, for requests that were already under way
for v in "$versiones"/* "$versiones"/.[!.]*; do
    [ -e "$v" ] || continue
    [ "$v" = "$destino" ] && continue
    [ -n "$anterior" ] && [ "$(readlink -f "$v")" = "$anterior" ] && continue
    case "$v" in "$listas") continue ;; esac
    rm -rf "$v"
done

echo "Web $id activa ($(wc -l < "$destino/$manifiesto") archivos de versiones anteriores conservados)"
