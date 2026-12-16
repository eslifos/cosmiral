# Analiza cómo suena cada canción de Cosmiral (huella de sonido, estilos, ánimo, voz, idioma, compases y frases).
FROM python:3.11-slim

RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg curl ca-certificates sqlite3 \
    && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir "numpy<2" essentia-tensorflow faster-whisper==1.1.1 requests

# Modelos de Essentia (MTG-UPF, CC BY-NC-SA 4.0): la huella de Discogs-EffNet y las cabezas que leen de ella
WORKDIR /modelos
RUN set -e; B=https://essentia.upf.edu/models; \
    curl -fsSLO $B/feature-extractors/discogs-effnet/discogs-effnet-bs64-1.pb; \
    curl -fsSLO $B/classification-heads/genre_discogs400/genre_discogs400-discogs-effnet-1.pb; \
    curl -fsSLO $B/classification-heads/genre_discogs400/genre_discogs400-discogs-effnet-1.json; \
    curl -fsSLO $B/classification-heads/voice_instrumental/voice_instrumental-discogs-effnet-1.pb; \
    for m in mood_happy mood_sad mood_relaxed mood_aggressive mood_party danceability; do \
      curl -fsSLO $B/classification-heads/$m/$m-discogs-effnet-1.pb; \
      curl -fsSLO $B/classification-heads/$m/$m-discogs-effnet-1.json; done; \
    curl -fsSLO $B/classification-heads/voice_instrumental/voice_instrumental-discogs-effnet-1.json

# Whisper tiny, solo para saber el idioma de lo que se canta
RUN python -c "from faster_whisper import WhisperModel; WhisperModel('tiny', device='cpu', compute_type='int8', download_root='/modelos/whisper')"

WORKDIR /app
COPY analizar.py /app/
ENTRYPOINT ["python", "-u", "/app/analizar.py"]
