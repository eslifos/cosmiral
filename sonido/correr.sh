#!/bin/bash
# Escucha la biblioteca unas horas (las que se pasen, 23 por omisión). Se pausa mientras algún servidor convierte video
# (ffmpeg de Cosmiral o el transcodificador de Plex) y sigue cuando acaban. Al terminar exporta el mapa para Cosmiral.
# Uso: correr.sh [horas]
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
docker run -d --name "$NOMBRE" --cpus 3 --memory 2500m --cpu-shares 128 \
    -v /mnt:/mnt:ro -v /home/esli/cosmiral-ssd/data:/cosmiral:ro -v "$DIR/salida":/salida \
    cosmiral-sonido --horas "$HORAS" >/dev/null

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
docker rm "$NOMBRE" >/dev/null 2>&1
docker run --rm --cpus 2 -v "$DIR/salida":/salida cosmiral-sonido --exportar 2>&1 | grep -E "exportadas|nada|Error" >> "$LOG"
# Cosmiral lo lee de su carpeta de datos y lo vuelve a cargar solo cuando cambia
if [ -f "$DIR/salida/music-sound.json" ]; then
    cp "$DIR/salida/music-sound.json" /home/esli/cosmiral-ssd/data/music-sound.json.tmp \
        && mv /home/esli/cosmiral-ssd/data/music-sound.json.tmp /home/esli/cosmiral-ssd/data/music-sound.json
fi
echo "$(date '+%F %T') terminó" >> "$LOG"
