# Cosmiral

Servidor multimedia basado en [Jellyfin](https://jellyfin.org), con una interfaz rediseñada, Universos, un Inicio preparado en segundo plano, reproductor nuevo, notificaciones y control remoto de dispositivos. Antes se llamaba **Jellyfin Cosmic**.

> Es una versión modificada y **no está afiliada al proyecto oficial de Jellyfin**. Haz una copia de tus datos antes de usarla sobre una instalación existente.

Después de instalar, abre `http://localhost:8096` o `http://IP-DEL-EQUIPO:8096` y sigue el asistente.

Soporte: soportecosmiral@cosmiral.com

## Docker

```sh
docker run -d --name cosmiral --restart unless-stopped \
  -p 8096:8096 \
  -v cosmiral-config:/config \
  -v cosmiral-cache:/cache \
  -v /ruta/a/tus/medios:/media:ro \
  ghcr.io/eslifos/cosmiral:latest
```

También puedes usar [docker-compose.yml](docker/docker-compose.yml). Funciona en equipos x86-64 y ARM64.

**Si venías de Jellyfin Cosmic:** cambia la imagen a `ghcr.io/eslifos/cosmiral:latest` y conserva tus volúmenes (`jellyfin-cosmic-config` y `jellyfin-cosmic-cache`) para no perder tus datos. La imagen anterior, `ghcr.io/eslifos/jellyfin-cosmic`, sigue recibiendo las mismas versiones por ahora.

## Ubuntu y Debian

Descarga el `.deb` de tu equipo desde [Versiones](https://github.com/eslifos/cosmiral/releases) e instálalo:

```sh
sudo apt install ./cosmiral_VERSION_amd64.deb
```

Queda como servicio y arranca con el equipo. Dale permiso de lectura sobre tus carpetas al usuario `cosmiral`.

Si tenías el paquete `jellyfin-cosmic`, este lo reemplaza: el usuario `jellyfin-cosmic` pasa a llamarse `cosmiral` (conserva sus permisos) y tus datos pasan a `/var/lib/cosmiral`.

## Otras distribuciones de Linux

Descarga el `.tar.gz`, instala `ffmpeg` con tu gestor de paquetes y ejecuta:

```sh
tar -xzf cosmiral-VERSION-linux-amd64.tar.gz
cd cosmiral-VERSION-linux-amd64
./start.sh
```

## Windows

Descarga `cosmiral-VERSION-windows-x64-setup.exe` desde [Versiones](https://github.com/eslifos/cosmiral/releases) y ábrelo. Queda como servicio de Windows y arranca con el equipo. Al desinstalar se conservan tus datos en `C:\ProgramData\Cosmiral`.

Si tenías Jellyfin Cosmic, el instalador lo reemplaza y mueve tus datos de `C:\ProgramData\JellyfinCosmic` a `C:\ProgramData\Cosmiral`.

## Android: celular, tableta y TV

Descarga `cosmiral-VERSION-android.apk` desde [Versiones](https://github.com/eslifos/cosmiral/releases) e instálalo; es la misma app para el celular y para Android TV. Al abrirla, escribe la dirección de tu servidor. Su código está en [cosmiral-app](https://github.com/eslifos/cosmiral-app).

La app Cosmiral es nueva (`com.cosmiral.app`): no reemplaza a la de Jellyfin Cosmic (`org.jellyfin.cosmic`). Instálala, inicia sesión y luego desinstala la anterior.

## iPhone y iPad

iOS no puede ejecutar el servidor. Conéctate a él con la app de Jellyfin o abre su dirección en Safari y usa **Compartir → Agregar a inicio**.

## DJ y asistente con IA

Cosmiral trae dos funciones con inteligencia artificial. Las dos se activan desde el **Panel** y son opcionales.

### Asistente con IA

Recomienda títulos de tu servidor a partir de lo que cada usuario le pide con sus palabras.

1. Abre **Panel → Asistente con IA** y elige el proveedor: Claude, Gemini o ChatGPT.
2. Pulsa **Crear una clave** (abre la página del proveedor), crea la clave, cópiala y pégala en el panel.
3. Pulsa **Probar conexión** y elige qué usuarios lo pueden usar.

Gemini tiene uso gratis con límites, y su clave también le sirve al DJ. Lo que se use se le paga al proveedor con tu clave.

### DJ con IA

Habla entre las canciones de las radios. Necesita algo que escriba lo que dice y una voz que lo lea. **Piper, la voz, ya viene con Cosmiral**, así que hay tres caminos:

| Tu equipo | Qué hacer |
| --- | --- |
| Cualquiera, hasta un NAS | Guarda una clave de Gemini en el asistente y pulsa **Panel → DJ con IA → Configurar automáticamente**. No instalas nada. |
| 8 GB de memoria o más | Instala [Ollama](https://ollama.com), pulsa **Configurar automáticamente** y descarga el modelo que te sugiere (1.4 GB). Nada sale a internet. |
| Equipo potente, voz más natural | Levanta el paquete [Cosmiral IA](ia/) con Docker (Ollama y una voz natural en español) y pulsa **Configurar automáticamente**. |

### Requisitos de las IA

| Pieza | Sistema operativo | Procesador y memoria | Disco | Otros |
| --- | --- | --- | --- | --- |
| **Asistente** (Claude, Gemini o ChatGPT) | El mismo de Cosmiral | Nada extra: piensa el proveedor | Nada extra | Internet y una clave del proveedor |
| **DJ con Gemini** | El mismo de Cosmiral | Nada extra | Nada extra | Internet y una clave de Gemini |
| **Piper** (voz incluida) | Windows 10 u 11 de 64 bits, Linux de 64 bits (x86-64 o ARM64, como Raspberry Pi 4 o 5 con sistema de 64 bits) o Docker | Cualquier procesador de esos; unos 200 MB de memoria mientras lee | 120 MB, ya incluidos en el paquete | Nada |
| **Ollama** con `qwen3:1.7b` | Windows 10 22H2 u 11, macOS 14 o posterior, o Linux de 64 bits (x86-64 o ARM64) | 8 GB de memoria en el equipo (el modelo usa unos 3 GB); 4 núcleos. Con tarjeta de video NVIDIA o AMD, o un Mac con chip Apple, escribe mucho más rápido | Unos 5 GB (Ollama y el modelo) | Internet solo para descargar el modelo la primera vez |
| **Voz natural** (paquete [Cosmiral IA](ia/)) | Linux con Docker, o Windows y macOS con Docker Desktop; procesador x86-64 | 8 GB de memoria libre y 4 núcleos o más. Sin tarjeta de video tarda de 30 segundos a 2 minutos por intervención | Unos 10 GB (programa y modelo) | Internet para descargar el modelo la primera vez |

- Ollama y la voz natural pueden estar en otro equipo de tu red: Cosmiral solo necesita llegar a sus direcciones (puertos 11434 y 8880). En ese caso escribe la dirección en el panel; la búsqueda automática solo mira el mismo equipo y Docker.
- Un NAS o una computadora con 4 GB de memoria o menos: usa Gemini y Piper.
- Si Cosmiral corre en Docker y Ollama en el mismo equipo pero fuera de Docker, Ollama debe escuchar en la red de Docker: inicia Ollama con `OLLAMA_HOST=0.0.0.0`.

**Configurar automáticamente** busca Ollama, la voz natural y Piper en el mismo equipo y en Docker, guarda lo que encuentra y te deja descargar el modelo que falte. Después pulsa **Probar el DJ** y elige quién lo escucha.

## Publicar una versión

```sh
git tag v12.4.0-1
git push origin v12.4.0-1
```

GitHub compila, prueba y publica la imagen de Docker y los paquetes.

## Privacidad

La app no recopila datos para nosotros: habla con tu servidor. Consulta la [política de privacidad](PRIVACIDAD.md).

## Licencia

GPL-2.0. Consulta [LICENSE](LICENSE) y [NOTICE.md](NOTICE.md).
