#!/usr/bin/env bash
# Genera dist/milian-music-linux-x64.tar.gz (binario + backend + instalador).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(grep -m1 '^version:' "$ROOT/app/pubspec.yaml" | sed 's/version: *//; s/+.*//')"
NAME="milian-music-$VERSION-linux-x64"
OUT="$ROOT/dist/$NAME"
(cd "$ROOT/app" && flutter build linux --release)
rm -rf "$OUT" && mkdir -p "$OUT/backend" "$OUT/assets"
cp -r "$ROOT/app/build/linux/x64/release/bundle" "$OUT/bundle"
cp "$ROOT"/backend/{server.py,auth.py,login.py,requirements.txt} "$OUT/backend/"
cp "$ROOT"/{install.sh,run.sh,README.md,LICENSE} "$OUT/"
cp "$ROOT/assets/milian-music.svg" "$OUT/assets/"
# Nada personal debe viajar en el paquete
if find "$OUT" \( -name 'browser.json' -o -name 'cookies.txt' -o -name 'source.json' -o -name '.venv' \) | grep -q .; then
  echo "ERROR: el paquete contiene credenciales o el entorno virtual"; exit 1
fi
tar -C "$ROOT/dist" -czf "$ROOT/dist/$NAME.tar.gz" "$NAME"
echo "Paquete: dist/$NAME.tar.gz ($(du -h "$ROOT/dist/$NAME.tar.gz" | cut -f1))"
