#!/usr/bin/env bash
# Lanza Milian Music. La app arranca sola el backend local (backend/.venv).
# Funciona desde el código fuente (compila si hace falta) y desde la versión descargada.
set -e
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
export YTM_BACKEND_DIR="${YTM_BACKEND_DIR:-$DIR/backend}"

if [ -x "$DIR/bundle/milian-music" ]; then            # versión descargada
  exec "$DIR/bundle/milian-music" "$@"
fi

BIN="$DIR/app/build/linux/x64/release/bundle/milian-music"   # código fuente
if [ ! -x "$BIN" ] || [ "${1:-}" = "--build" ]; then
  command -v flutter >/dev/null || { echo "Falta Flutter para compilar (o descarga la versión ya compilada)."; exit 1; }
  (cd "$DIR/app" && flutter build linux --release)
fi
exec "$BIN"
