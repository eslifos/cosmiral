#!/bin/bash
# Lo llama el cron cada 10 minutos. Si hay canciones nuevas o cambiadas (o Cosmiral pidió escuchar, con
# music-sound.request), arranca correr.sh; si ya corre, no hace nada. Así la música que se agrega entra sola al mapa,
# con el mismo esquema que el resto, y las radios y mezclas la usan en cuanto termina.
# Cron: */10 * * * * /home/esli/docker/cosmiral-sonido/vigilar.sh
export LC_ALL=C
DIR=$(cd "$(dirname "$0")" && pwd)
DATA=${COSMIRAL_DATA:-/home/esli/cosmiral-ssd/data}
PEDIDO="$DATA/music-sound.request"
NOMBRE=cosmiral-sonido


# Solo de noche: de día escuchar canciones deja al NAS sin disco (Cosmiral tardaba hasta 48 s en responder). Empieza
# entre las 23:00 y las 6:00 y siempre termina a las 7:00; lo que Cosmiral pida de día espera a la noche.
DESDE=${SONIDO_DESDE:-23}
HASTA=${SONIDO_HASTA:-7}
hora=$(date +%-H)
if [ "$hora" -lt "$DESDE" ] && [ "$hora" -ge $((HASTA - 1)) ]; then
    exit 0
fi
fin=$(date -d "$( [ "$hora" -ge "$DESDE" ] && echo tomorrow || echo today ) $HASTA:00" +%s)
HORAS=$(awk "BEGIN { printf \"%.2f\", ($fin - $(date +%s)) / 3600 }")

# Ya corre (o está entre un intento y el siguiente): correr.sh lleva el estado
if docker ps -q -f name="^${NOMBRE}$" | grep -q . || pgrep -f "correr\.sh" >/dev/null; then
    exit 0
fi

"$DIR/copiar-biblioteca.sh" "$DIR/biblioteca" 2>>"$DIR/correr.log" || exit 1
faltan=$("$DIR/estado.sh" auto) || exit 1

if [ "$faltan" -gt 0 ] || [ -f "$PEDIDO" ]; then
    rm -f "$PEDIDO"
    echo "$(date '+%F %T') vigilar: faltan $faltan canciones, empieza por $HORAS horas" >> "$DIR/correr.log"
    cd "$DIR" && setsid ./correr.sh "$HORAS" </dev/null >/dev/null 2>&1 &
fi
