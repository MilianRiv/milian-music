#!/usr/bin/env bash
# Instala Milian Music para el usuario actual (sin sudo):
#   1) comprueba dependencias del sistema
#   2) crea el entorno Python del backend (backend/.venv)
#   3) compila la app si estás en el código fuente y no hay binario
#   4) añade "Milian Music" al menú de aplicaciones
set -euo pipefail
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
ok()   { printf '  \033[32m✔\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }
fail() { printf '  \033[31m✘\033[0m %s\n' "$*"; exit 1; }

hint() {
  if command -v pacman >/dev/null; then echo "     sudo pacman -S $1"
  elif command -v apt >/dev/null;  then echo "     sudo apt install $2"
  elif command -v dnf >/dev/null;  then echo "     sudo dnf install $3"
  fi
}

echo "▸ Dependencias del sistema"
command -v python3 >/dev/null || { hint python python3-venv python3; fail "Falta python3 (3.10 o superior)"; }
python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)' || fail "Se necesita Python 3.10 o superior"
python3 -c 'import venv' 2>/dev/null || { hint python python3-venv python3; fail "Falta el módulo venv de Python"; }
ok "python3 $(python3 -c 'import platform; print(platform.python_version())')"
has_libmpv() {
  # (sin grep -q: con pipefail cortaría la tubería y daría un falso negativo)
  ldconfig -p 2>/dev/null | grep 'libmpv\.so\.2' >/dev/null && return 0
  ls /usr/lib/libmpv.so.2* /usr/lib64/libmpv.so.2* /usr/lib/*-linux-gnu/libmpv.so.2* >/dev/null 2>&1
}
if has_libmpv; then ok "libmpv"
else hint mpv libmpv2 mpv-libs; fail "Falta libmpv (reproductor de audio/video)"; fi
if command -v deno >/dev/null || command -v node >/dev/null || command -v bun >/dev/null; then
  ok "motor JavaScript ($(basename "$(command -v deno || command -v node || command -v bun)"))"
else
  warn "No hay deno/node/bun: yt-dlp los usa para algunos retos de YouTube. Recomendado:"; hint deno nodejs nodejs
fi
command -v xdg-open >/dev/null && ok "xdg-open" || warn "Sin xdg-open: los enlaces externos no se abrirán"

echo "▸ Backend (Python)"
python3 -m venv "$DIR/backend/.venv"
"$DIR/backend/.venv/bin/pip" install -q --upgrade pip
"$DIR/backend/.venv/bin/pip" install -q -r "$DIR/backend/requirements.txt"
ok "dependencias instaladas en backend/.venv"

echo "▸ Aplicación"
if [ -x "$DIR/bundle/milian-music" ]; then
  ok "binario incluido (versión descargada)"
elif [ -x "$DIR/app/build/linux/x64/release/bundle/milian-music" ]; then
  ok "binario ya compilado"
elif command -v flutter >/dev/null; then
  (cd "$DIR/app" && flutter build linux --release) && ok "compilada"
else
  fail "No hay binario ni Flutter. Descarga la versión compilada desde Releases o instala Flutter."
fi

echo "▸ Menú de aplicaciones"
mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
cp "$DIR/assets/milian-music.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/milian-music.svg"
cat > "$HOME/.local/share/applications/dev.milianriv.ytmusic_app.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Milian Music
GenericName=Reproductor de música
Comment=Cliente de escritorio para YouTube Music
Exec=$DIR/run.sh
Icon=milian-music
Categories=AudioVideo;Audio;Player;
StartupWMClass=dev.milianriv.ytmusic_app
DESK
command -v update-desktop-database >/dev/null && update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
ok "\"Milian Music\" añadido al menú"

echo
echo "Listo. Abre \"Milian Music\" desde el menú o ejecuta: $DIR/run.sh"
echo "La primera vez, pulsa \"Conectar\" con el navegador donde tengas sesión en music.youtube.com."
