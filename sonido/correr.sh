#!/bin/bash
# Escucha las canciones que faltan (nuevas o cambiadas) durante unas horas como máximo (23 por omisión). Lo arranca
# vigilar.sh cuando hay música nueva; también se puede correr a mano.
# - Se pausa mientras Cosmiral o Plex convierten video para alguien. El ffmpeg de las tareas de fondo de Cosmiral
#   (intros, miniaturas) y el de la música no la pausan: corren horas y la dejarían parada toda la noche.
# - Exporta el mapa para Cosmiral cada 3 horas y al terminar, así lo nuevo llega pronto a radios y mezclas.
# - Escribe su avance en music-sound-status.json (estado.sh), que lee la tarea de Cosmiral.
# Uso: correr.sh [horas]
# Números con punto decimal aunque el sistema esté en español
export LC_ALL=C
HORAS=${1:-23}
DIR=$(cd "$(dirname "$0")" && pwd)
DATA=${COSMIRAL_DATA:-/home/esli/cosmiral-ssd/data}
LOG=$DIR/correr.log
NOMBRE=cosmiral-sonido

if docker ps -q -f name="^${NOMBRE}$" | grep -q .; then
    echo "$(date '+%F %T') ya está corriendo" >> "$LOG"
    exit 0
fi
docker rm -f "$NOMBRE" >/dev/null 2>&1

# El mapa que lee Cosmiral; lo vuelve a cargar solo cuando cambia
exportar() {
    docker run --rm --cpus 2 -v "$DIR/salida":/salida cosmiral-sonido --exportar 2>&1 | grep -E "exportadas|nada|Error" >> "$LOG"
    if [ -f "$DIR/salida/music-sound.json" ]; then
        cp "$DIR/salida/music-sound.json" "$DATA/music-sound.json.tmp" \
            && mv "$DATA/music-sound.json.tmp" "$DATA/music-sound.json"
    fi
}

echo "$(date '+%F %T') empieza por $HORAS horas" >> "$LOG"
fin=$(( $(date +%s) + $(awk "BEGIN { print int($HORAS * 3600) }") ))

if ! "$DIR/copiar-biblioteca.sh" "$DIR/biblioteca" 2>>"$LOG"; then
    echo "$(date '+%F %T') no se pudo copiar la lista de canciones de Cosmiral" >> "$LOG"
    exit 1
fi
"$DIR/estado.sh" analizando >/dev/null
exportado=$(date +%s)

# Si el programa se cae con una canción (queda marcada y no se repite), vuelve a arrancar con el tiempo que quede
while [ $(( fin - $(date +%s) )) -gt 300 ]; do
    quedan=$(awk "BEGIN { printf \"%.2f\", ($fin - $(date +%s)) / 3600 }")
    docker run -d --name "$NOMBRE" --cpus 3 --memory 2500m --cpu-shares 128 \
        -v /mnt:/mnt:ro -v "$DIR/biblioteca":/cosmiral:ro -v "$DIR/salida":/salida \
        cosmiral-sonido --horas "$quedan" >/dev/null

    pausado=0
    vueltas=0
    while docker ps -q -f name="^${NOMBRE}$" | grep -q .; do
        # Pausada, la cuenta de horas del análisis no avanza: aquí se cumple el plazo aunque siga en pausa
        if [ $(date +%s) -gt $(( fin + 600 )) ]; then
            docker unpause "$NOMBRE" >/dev/null 2>&1
            docker stop -t 60 "$NOMBRE" >/dev/null; docker rm "$NOMBRE" >/dev/null 2>&1
            echo "$(date '+%F %T') se acabó el tiempo" >> "$LOG"
            break 2
        fi
        if pgrep -f "ffmpeg.*codec:v.*/transcodes/" >/dev/null || pgrep -f "Plex Transcoder.*transcode/session" >/dev/null; then
            if [ $pausado = 0 ]; then
                docker pause "$NOMBRE" >/dev/null && pausado=1 && echo "$(date '+%F %T') pausa: se está viendo video" >> "$LOG"
                "$DIR/estado.sh" "en pausa" >/dev/null
            fi
        elif [ $pausado = 1 ]; then
            docker unpause "$NOMBRE" >/dev/null && pausado=0 && echo "$(date '+%F %T') sigue" >> "$LOG"
            "$DIR/estado.sh" analizando >/dev/null
        fi

        # El avance cada 5 minutos, y el mapa cada 3 horas mientras escucha
        vueltas=$(( vueltas + 1 ))
        if [ $pausado = 0 ] && [ $(( vueltas % 15 )) = 0 ]; then
            "$DIR/estado.sh" analizando >/dev/null
            if [ $(( $(date +%s) - exportado )) -gt 10800 ]; then
                exportar
                exportado=$(date +%s)
            fi
        fi
        sleep 20
    done

    docker logs --tail 3 "$NOMBRE" 2>&1 | grep -vE "tensorflow|^\s*$" >> "$LOG"
    salio=$(docker inspect -f '{{.State.ExitCode}}' "$NOMBRE" 2>/dev/null)
    docker rm "$NOMBRE" >/dev/null 2>&1
    # Terminó bien (se acabó el tiempo o no queda nada): vigilar.sh vuelve a empezar si aún faltan
    [ "$salio" = 0 ] && break
    echo "$(date '+%F %T') el análisis se cayó (código $salio): sigue con la siguiente canción" >> "$LOG"
    sleep 10
done
exportar
"$DIR/estado.sh" auto >/dev/null
echo "$(date '+%F %T') terminó" >> "$LOG"
