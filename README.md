# Milian Music

**Cliente de escritorio para YouTube Music en Linux**, hecho con Flutter. Usa tu propia cuenta (biblioteca, "Me gusta", mixes, podcasts) con una interfaz tipo Spotify, temas personalizables, letras, videoclips y controles multimedia del sistema.

**[▶ Probar la demo en el navegador](https://milianriv.github.io/milian-music/)** · [Descargar para Linux](../../releases/latest)

![Inicio](docs/screenshots/inicio.png)

> Proyecto personal y sin fines comerciales. No está afiliado a Google ni a YouTube. Usa APIs no oficiales; consulta el [aviso](#aviso).

*[English summary below](#english)*

---

## Características

- **Tu cuenta de YouTube Music:** inicio personalizado, biblioteca (playlists, álbumes, artistas, podcasts), historial, "Me gusta" sincronizado y radio automática al terminar la cola.
- **Interfaz completa:** barra lateral con tu biblioteca, búsqueda con filtros, Explorar (géneros y estados de ánimo), páginas de álbum, artista y playlist con colores tomados de la portada.
- **Reproductor:** cola editable, aleatorio y repetir, panel "Reproduciendo" con la letra y la cola, y pantalla completa con portada difuminada.
- **Pantalla completa:** iconos para **Cola**, **Letra** y **Videoclip**, combinables. El videoclip oficial se reproduce hasta 1080p.
- **Navegación desde lo que suena:** el título lleva al álbum y cada artista a su página.
- **Temas:** 14 temas (incluido uno que sigue a [Omarchy](https://omarchy.org) en vivo y otro *dinámico* según la portada), color de acento, efecto cristal, esquinas y fuente.
- **4 interfaces:** Paneles, Clásica, Compacta e Inmersiva.
- **Integración con el escritorio:** MPRIS (teclas multimedia, `playerctl`, widgets de barra), atajos de teclado y ventana sin decoraciones.
- **Rápida:** el audio de las siguientes canciones se precarga, así que cambiar de canción tarda unos 50 ms.

| Álbum | Pantalla completa con letra |
|---|---|
| ![Álbum](docs/screenshots/album.png) | ![Pantalla completa](docs/screenshots/pantalla-completa.png) |

| Temas | Explorar |
|---|---|
| ![Temas](docs/screenshots/temas.png) | ![Explorar](docs/screenshots/explorar.png) |

## Requisitos

- Linux x86_64 con escritorio gráfico (Wayland o X11). Probado en Arch / Omarchy (Hyprland).
- **Python 3.10 o superior** con `venv`.
- **libmpv** (paquete `mpv` en Arch, `libmpv2` en Debian/Ubuntu, `mpv-libs` en Fedora).
- Recomendado: **deno** o **node**. `yt-dlp` los usa para resolver algunos retos de YouTube.
- Una cuenta de Google con sesión iniciada en `music.youtube.com` en tu navegador.

## Instalación

### Opción A: versión compilada (recomendada)

1. Descarga `milian-music-<versión>-linux-x64.tar.gz` desde [Releases](../../releases).
2. Descomprime e instala:
   ```bash
   tar -xzf milian-music-*-linux-x64.tar.gz
   cd milian-music-*-linux-x64
   ./install.sh
   ```
3. Abre **Milian Music** desde el menú de aplicaciones o con `./run.sh`.

`install.sh` no usa `sudo`. Comprueba las dependencias (y te dice qué instalar si falta algo), crea el entorno de Python del backend y añade la app al menú.

### Opción B: desde el código

Necesitas además [Flutter](https://docs.flutter.dev/get-started/install/linux) estable con soporte para escritorio Linux (probado con 3.47).

```bash
git clone https://github.com/MilianRiv/milian-music.git
cd milian-music
./install.sh      # crea backend/.venv y compila la app
./run.sh
```

## Conectar tu cuenta

La primera vez verás la pantalla **Conecta tu cuenta**:

![Conectar](docs/screenshots/conectar.png)

1. **Con tu navegador (automático).** Elige el navegador donde tienes la sesión de YouTube Music (se preselecciona el predeterminado del sistema) y pulsa **Conectar**. La app lee las cookies de esa sesión desde tu propio equipo.
   - Si no tienes sesión iniciada, se abre la página de Google en ese navegador y la app espera hasta 5 minutos a que entres; se conecta sola.
   - Compatibles: Firefox, Chromium, Google Chrome, Brave, Opera, Vivaldi y Edge. En navegadores tipo Chromium, las cookies cifradas se leen con GNOME Keyring o KWallet.
2. **Manual (si el automático no funciona).** Pulsa *"¿No funciona? Conectar pegando encabezados"*:
   1. En `music.youtube.com`, abre las herramientas de desarrollador (**F12**) y ve a la pestaña **Red** (*Network*).
   2. Recarga la página y elige una petición `browse`.
   3. Copia sus **encabezados de la solicitud** y pégalos en la app.

También puedes conectarte desde la terminal:

```bash
backend/.venv/bin/python backend/login.py --browser firefox   # o chromium, brave, chrome, opera…
backend/.venv/bin/python backend/login.py --paste             # pegar encabezados
```

### Privacidad

- Tus credenciales **solo se guardan en tu equipo**, en `backend/browser.json`, `backend/cookies.txt` y `backend/source.json`, con permisos `600`. Están en `.gitignore` y el script de empaquetado comprueba que no viajen en las versiones descargables.
- El backend solo escucha en `127.0.0.1`.
- Si te conectaste con el navegador, las cookies se refrescan desde él cada vez que se abre la app.
- Para desconectar, usa el avatar (arriba a la derecha) → **Desconectar cuenta**. Esto borra esos archivos.

## Uso

| Atajo | Acción |
|---|---|
| `Espacio` | Reproducir / pausar |
| `Ctrl + →` / `Ctrl + ←` | Siguiente / anterior |
| `Ctrl + ↑` / `Ctrl + ↓` | Volumen |
| `Ctrl + K` | Buscar |
| `Ctrl + L` | Me gusta |
| `Ctrl + S` / `Ctrl + R` | Aleatorio / repetir |
| `F11` | Pantalla completa (dentro: `Q` cola, `L` letra, `V` videoclip, `Esc` salir) |
| `Ctrl + ,` | Temas y ajustes |
| `Alt + ←` | Atrás |

Los ajustes se guardan en `~/.config/milian-music/settings.json` (se pueden editar a mano y se recargan solos). La sesión (cola y posición) va en `session.json`, en la misma carpeta.

**Omarchy / Hyprland:** el tema **Omarchy** sigue a `omarchy theme set` en tiempo real y la fuente se toma de `omarchy font current`. Por MPRIS, la app aparece en el widget de medios de la barra.

## Arquitectura

```
┌───────────────────────── Milian Music ─────────────────────────┐
│ app/  (Flutter, Linux)                                         │
│   UI · temas · navegación · cola                               │
│   media_kit (libmpv): audio y video ◄── URLs de googlevideo    │
│   MPRIS (D-Bus): teclas multimedia                             │
│        │ HTTP 127.0.0.1:8765                                   │
│        ▼                                                       │
│ backend/  (Python, FastAPI)  ← la app lo arranca y lo apaga    │
│   ytmusicapi: biblioteca, búsqueda, letras, likes, podcasts    │
│   yt-dlp: resuelve audio/video (precarga y caché)              │
│   auth.py: sesión desde el navegador o encabezados pegados     │
└────────────────────────────────────────────────────────────────┘
```

- La app arranca el backend si no está corriendo, lo reinicia si es de una versión antigua (`/version`) y lo levanta otra vez si deja de responder.
- El backend se apaga solo cuando no queda ninguna app abierta (`/attach`).
- Cada consulta a YouTube tiene un límite de tiempo y se reintenta automáticamente.

### Estructura

```
app/lib/
  main.dart        arranque, búsqueda y ciclo de vida del backend
  api.dart         cliente HTTP y modelos
  player.dart      cola, reproducción, precarga, modo videoclip, sesión
  settings.dart    ajustes persistentes y temas (incluido Omarchy)
  theme.dart       paletas y ThemeData
  mpris.dart       integración D-Bus
  ui/              shell, páginas, reproductor, ajustes, acerca de, animaciones
backend/
  server.py        API local (FastAPI)
  auth.py          conexión de la cuenta
  login.py         conexión desde la terminal
install.sh · run.sh · scripts/package.sh
```

## Desarrollo

```bash
cd app && flutter run -d linux          # recarga en caliente; el backend se arranca solo
cd app && flutter analyze
./scripts/package.sh                    # genera dist/milian-music-<versión>-linux-x64.tar.gz
./scripts/build-demo.sh                 # genera la demo web en dist/demo-web/
```

### Demo web

La [demo](https://milianriv.github.io/milian-music/) es la misma app compilada para la web (`kIsWeb`). En vez del backend de Python usa un backend simulado (`app/lib/demo/`) con un catálogo inventado. La música se sintetiza y las portadas se dibujan con los scripts de `scripts/demo/` (requieren Pillow y ffmpeg), así que no incluye contenido de YouTube ni de terceros. Se publica en la rama `gh-pages`.

Variables útiles:

| Variable | Para qué sirve |
|---|---|
| `YTM_BACKEND_DIR` | Carpeta del backend |
| `YTM_PORT` | Puerto del backend (pruebas aisladas) |
| `MILIAN_MUSIC_DEBUG` | Registra cada petición |
| `MILIAN_MUSIC_DEMO` | Oculta el nombre y la foto de la cuenta (capturas) |
| `MILIAN_MUSIC_START` | Abre una vista al arrancar: `settings`, `search:<texto>`, `album:<id>`, `playlist:<id>`, `full`… |

## Solución de problemas

| Problema | Solución |
|---|---|
| "No se encontró el backend" | Ejecuta `./install.sh` (crea `backend/.venv`). |
| No conecta con el navegador | Inicia sesión en `music.youtube.com` en ese navegador. En navegadores tipo Chromium hace falta un llavero (GNOME Keyring o KWallet) desbloqueado. Si sigue sin funcionar, usa el modo manual. |
| Varias cuentas de Google | `backend/login.py --browser <nav> --authuser 1` |
| Deja de sonar o falla el audio | Actualiza yt-dlp: `backend/.venv/bin/pip install -U "yt-dlp[default]" ytmusicapi` |
| Iconos extraños tras compilar | `rm -rf app/build/linux && ./run.sh --build` |
| Sin sonido | Revisa el volumen del sistema y que libmpv esté instalada. |

## Aviso

Milian Music es un proyecto personal y educativo. Usa [ytmusicapi](https://github.com/sigma67/ytmusicapi) y [yt-dlp](https://github.com/yt-dlp/yt-dlp), que no son APIs oficiales, y su uso puede ir contra los Términos de Servicio de YouTube. Úsalo con tu propia cuenta y bajo tu responsabilidad. "YouTube Music" es una marca de Google LLC.

## Créditos

Creado por **José de Jesús Milian Rivera**: [Portafolio](https://milianriv.github.io/) · [GitHub](https://github.com/MilianRiv) · [LinkedIn](https://www.linkedin.com/in/jose-de-jesus-milian-rivera-651914327/)

Animaciones de [LottieFiles](https://lottiefiles.com/) (Lottie Simple License). Bibliotecas: Flutter, media_kit, ytmusicapi, yt-dlp, FastAPI.

Licencia [MIT](LICENSE).

---

## English

**Milian Music** is a Linux desktop client for YouTube Music built with Flutter, with a local Python backend (ytmusicapi + yt-dlp). It uses your own account: home feed, library, likes, podcasts, lyrics and official music videos. The UI is Spotify-style, with 14 themes (including live [Omarchy](https://omarchy.org) theme sync), 4 layouts, MPRIS media keys and preloaded playback (about 50 ms track changes).

**Live demo:** https://milianriv.github.io/milian-music/ (same UI running in the browser with a made-up catalog and generated music).

**Install:** download the release tarball, then run `./install.sh` and `./run.sh`. To build from source, `./install.sh` also compiles the app with Flutter. You need Python 3.10+ and libmpv; deno or node is recommended.

**Sign in:** pick the browser where you're signed in to music.youtube.com and click *Connect* (cookies are read locally), or paste request headers copied from DevTools. Credentials never leave your machine and are git-ignored.

Personal, non-commercial project; not affiliated with Google/YouTube. MIT licensed.
