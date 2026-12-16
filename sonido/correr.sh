#!/bin/bash
# Escucha la biblioteca unas horas (las que se pasen, 23 por omisión). Se pausa mientras algún servidor convierte video
# (ffmpeg de Cosmiral o el transcodificador de Plex) y sigue cuando acaban. Al terminar exporta el mapa para Cosmiral.
# Uso: correr.sh [horas]
# Números con punto decimal aunque el sistema esté en español
export LC_ALL=C
HORAS=${1:-23}
DIR=/home/esli/docker/cosmiral-sonido
LOG=$DIR/correr.log
NOMBRE=cosmiral-sonido

if docker ps -q -f name="^${NOMBRE}$" | grep -q .; then
    echo "$(date '+%F %T') ya está corriendo" >> "$LOG"
    exit 0
fi
docker rm -f "$NOMBRE" >/dev/null 2>&1

echo "$(date '+%F %T') empieza por $HORAS horas" >> "$LOG"
fin=$(( $(date +%s) + $(awk "BEGIN { print int($HORAS * 3600) }") ))

# Si el programa se cae con una canción (queda marcada y no se repite), vuelve a arrancar con el tiempo que quede
while [ $(( fin - $(date +%s) )) -gt 300 ]; do
    quedan=$(awk "BEGIN { printf \"%.2f\", ($fin - $(date +%s)) / 3600 }")
    docker run -d --name "$NOMBRE" --cpus 3 --memory 2500m --cpu-shares 128 \
        -v /mnt:/mnt:ro -v /home/esli/cosmiral-ssd/data:/cosmiral:ro -v "$DIR/salida":/salida \
        cosmiral-sonido --horas "$quedan" >/dev/null

    pausado=0
    while docker ps -q -f name="^${NOMBRE}$" | grep -q .; do
        if pgrep -x ffmpeg >/dev/null || pgrep -f "Plex Transcoder" >/dev/null; then
            if [ $pausado = 0 ]; then docker pause "$NOMBRE" >/dev/null && pausado=1 && echo "$(date '+%F %T') pausa: se está viendo video" >> "$LOG"; fi
        elif [ $pausado = 1 ]; then
            docker unpause "$NOMBRE" >/dev/null && pausado=0 && echo "$(date '+%F %T') sigue" >> "$LOG"
        fi
        sleep 20
    done

    docker logs --tail 3 "$NOMBRE" 2>&1 | grep -vE "tensorflow|^\s*$" >> "$LOG"
    salio=$(docker inspect -f '{{.State.ExitCode}}' "$NOMBRE" 2>/dev/null)
    docker rm "$NOMBRE" >/dev/null 2>&1
    # Terminó bien (se acabó el tiempo o la biblioteca): no hay más que hacer hoy
    [ "$salio" = 0 ] && break
    echo "$(date '+%F %T') el análisis se cayó (código $salio): sigue con la siguiente canción" >> "$LOG"
    sleep 10
done
docker run --rm --cpus 2 -v "$DIR/salida":/salida cosmiral-sonido --exportar 2>&1 | grep -E "exportadas|nada|Error" >> "$LOG"
# Cosmiral lo lee de su carpeta de datos y lo vuelve a cargar solo cuando cambia
if [ -f "$DIR/salida/music-sound.json" ]; then
    cp "$DIR/salida/music-sound.json" /home/esli/cosmiral-ssd/data/music-sound.json.tmp \
        && mv /home/esli/cosmiral-ssd/data/music-sound.json.tmp /home/esli/cosmiral-ssd/data/music-sound.json
fi
echo "$(date '+%F %T') terminó" >> "$LOG"
