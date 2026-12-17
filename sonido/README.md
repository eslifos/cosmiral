# Cómo suena cada canción

Un contenedor que escucha la biblioteca de música y escribe `music-sound.json`, que Cosmiral lee para sus radios y mezclas. Si ese archivo no existe, Cosmiral funciona igual que antes.

## Qué guarda de cada canción

- **Huella de sonido.** Su lugar en un mapa de sonidos de 48 dimensiones (Discogs-EffNet). Dos canciones cercanas en el mapa suenan parecido, aunque sus etiquetas de género digan otra cosa.
- **Estilos.** Los 3 estilos de Discogs más probables, de entre 400.
- **Voz e idioma.** Si es cantada o instrumental y, si es cantada, en qué idioma, detectado con Whisper tiny.
- **Ánimo.** Fiesta, calma, alegría, tristeza y agresividad.
- **Mezcla.** Dónde termina la intro, dónde empieza el final y la rejilla de compases del final. El DJ usa esto para mezclar en el cambio de frase.

## Uso en el NAS

```bash
docker build -t cosmiral-sonido .
./vigilar.sh            # arranca correr.sh si hay canciones nuevas o cambiadas (el cron lo llama cada 10 minutos)
./correr.sh 23          # a mano: escucha hasta 23 horas, exporta el mapa cada 3 horas y al terminar
python3 revisar.py 30   # muestra lo que dijo de las primeras 30 canciones
```

En el cron: `*/10 * * * * /home/esli/docker/cosmiral-sonido/vigilar.sh`. Así la música que se agrega entra sola al mapa, con el mismo esquema que el resto. Solo arranca de noche (entre las 23:00 y las 6:00, `SONIDO_DESDE`/`SONIDO_HASTA`) y siempre termina a las 7:00: de día deja al NAS sin disco y Cosmiral tarda en responder.

Cosmiral y el análisis se hablan con dos archivos en la carpeta de datos de Cosmiral:
- `music-sound-status.json` (lo escribe `estado.sh`): cuántas canciones hay, cuántas ya se escucharon y si está analizando, en pausa, pendiente o listo.
- `music-sound.request`: lo deja la tarea **Escuchar cómo suena la música nueva** de Cosmiral para que empiece ya. Esa tarea arranca sola tras una búsqueda de archivos que encuentra canciones nuevas, muestra el avance y solo aparece donde existe el archivo de estado.

`correr.sh` funciona así:
- Copia la lista de canciones de Cosmiral a una base chica (`copiar-biblioteca.sh`): leer la base de Cosmiral mientras la escribe la ve dañada.
- Arranca el contenedor con 3 núcleos y prioridad baja.
- Lo pausa mientras Cosmiral o Plex convierten video para alguien. El ffmpeg de las tareas de fondo (intros, miniaturas) y el de la música no lo pausan.
- Lo detiene al cumplirse las horas, aunque esté en pausa.
- Exporta el mapa cada 3 horas mientras escucha, y escribe su avance para Cosmiral.
- Al terminar, copia `music-sound.json` a la carpeta de datos de Cosmiral.

Sus rutas son las del NAS de casa:
- La música está en `/mnt`.
- La base de Cosmiral está en `/home/esli/cosmiral-ssd/data`.

En ese NAS tarda unos 5.7 segundos por canción. El análisis retoma donde se quedó y vuelve a analizar las canciones que cambiaron.

## Licencias

- Los modelos de Essentia (MTG-UPF) son CC BY-NC-SA 4.0, es decir, solo para uso no comercial. Se descargan al construir la imagen y no se incluyen en este repositorio.
- Whisper (OpenAI) es MIT.
