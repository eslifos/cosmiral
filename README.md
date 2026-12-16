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
