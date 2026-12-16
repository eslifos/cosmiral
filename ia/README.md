# Cosmiral IA

Lo que usa el DJ de Cosmiral para escribir y hablar, en tu propio equipo. Es **opcional**: el DJ también funciona sin instalar nada, escribiendo con Gemini (la clave del asistente) y leyendo con Piper, que ya viene con Cosmiral.

| Pieza | Para qué | Qué necesita |
| --- | --- | --- |
| Ollama con `qwen3:1.7b` | Escribe lo que dice el DJ, sin internet | 1.4 GB de disco y unos 3 GB de memoria |
| Voz natural (Chatterbox, español latino) | Una voz más humana que Piper | 6 GB de memoria; sin tarjeta de video tarda de 30 a 60 s por intervención |

## Instalar

Necesitas Docker. Copia esta carpeta al equipo y, dentro de ella:

```bash
docker compose up -d                 # solo Ollama y su modelo
docker compose --profile voz up -d   # Ollama y la voz natural
```

La primera vez descarga el modelo de Ollama (1.4 GB) y, con la voz, unos 3 GB más.

Si Cosmiral también corre en Docker, únelo una vez a la red de estas piezas:

```bash
docker network connect cosmiral-ia cosmiral
```

(`cosmiral` es el nombre del contenedor de Cosmiral; cámbialo si usas otro.)

Después, en Cosmiral: **Panel → DJ con IA → Configurar automáticamente**. Encuentra todo, guarda las direcciones y te deja probar al DJ.

## Sin Docker

- **Ollama:** instálalo desde [ollama.com](https://ollama.com) en el mismo equipo que Cosmiral. Luego pulsa **Configurar automáticamente**: si no tiene modelo, el panel te ofrece descargarlo.
- **Voz natural:** cualquier servidor con la API `/v1/audio/speech` de OpenAI sirve (por ejemplo Kokoro-FastAPI en el puerto 8880). Escribe su dirección en el panel.

## Voces

La voz natural imita la voz de una grabación corta (10 a 20 segundos, una sola persona, sin música). Pon archivos `.wav` en la carpeta `voces` y escribe su nombre sin extensión en **Voz natural** del panel. Usa solo grabaciones que tengas derecho a usar.

## Licencias

- Ollama: MIT. El modelo Qwen3: Apache-2.0.
- Chatterbox y su código de inferencia: MIT (Resemble AI). La voz de ejemplo `mx_mujer` es una muestra de las demostraciones de Resemble y se descarga al construir.
