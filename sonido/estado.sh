#!/bin/bash
# Escribe music-sound-status.json en la carpeta de datos de Cosmiral: cuántas canciones hay, cuántas ya se escucharon con
# su versión actual y qué está haciendo el análisis. La tarea "Escuchar cómo suena la música nueva" de Cosmiral lo lee.
# Uso: estado.sh <analizando|en pausa|listo|pendiente|auto>   (auto: listo o pendiente, según falten canciones)
# Imprime cuántas canciones faltan.
export LC_ALL=C
DIR=$(cd "$(dirname "$0")" && pwd)
DATA=${COSMIRAL_DATA:-/home/esli/cosmiral-ssd/data}
ESTADO=$1

[ -f "$DIR/biblioteca/jellyfin.db" ] || exit 1
cuenta=$(sqlite3 -cmd ".timeout 15000" "$DIR/biblioteca/jellyfin.db" \
    "attach '$DIR/salida/sonido.sqlite' as s;
     select count(*), coalesce(sum(case when x.stamp = coalesce(b.DateModified, '') then 1 else 0 end), 0)
     from BaseItems b left join s.sonido x on x.id = lower(replace(b.Id, '-', ''));") || exit 1
total=${cuenta%%|*}
hechas=${cuenta##*|}
faltan=$(( total - hechas ))

if [ "$ESTADO" = auto ]; then
    if [ "$faltan" -gt 0 ]; then ESTADO=pendiente; else ESTADO=listo; fi
fi

case "$ESTADO" in
    analizando) en=Running ;;
    "en pausa") en=Paused ;;
    pendiente) en=Pending ;;
    *) en=Idle ;;
esac

printf '{"State":"%s","Songs":%d,"Analyzed":%d,"Updated":"%s"}\n' "$en" "$total" "$hechas" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    > "$DATA/music-sound-status.json.tmp" && mv "$DATA/music-sound-status.json.tmp" "$DATA/music-sound-status.json"
echo "$faltan"
