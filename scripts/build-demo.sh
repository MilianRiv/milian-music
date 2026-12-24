#!/usr/bin/env bash
# Genera la demo web (catálogo ficticio) en dist/demo-web/milian-music/.
# Requisitos: Flutter, Python 3 con Pillow y ffmpeg.
# Publicación: el contenido de dist/demo-web/milian-music va a la rama gh-pages
# (https://milianriv.github.io/milian-music/).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEMO="$ROOT/scripts/demo"
OUT="$ROOT/dist/demo-web/milian-music"
WORK="$ROOT/dist/demo-work"
mkdir -p "$WORK" "$OUT/demo"

echo "==> Catálogo (lib/demo/demo_data.dart)"
(cd "$DEMO" && python3 gen_dart.py "$ROOT/app/lib/demo/demo_data.dart")

if [[ ! -d "$WORK/audio" || "${REGEN:-0}" == 1 ]]; then
  echo "==> Música sintetizada (tarda ~1-2 min)"
  (cd "$WORK" && PYTHONPATH="$DEMO" python3 "$DEMO/build_audio.py" "$WORK/audio")
fi
if [[ ! -d "$WORK/img" || "${REGEN:-0}" == 1 ]]; then
  echo "==> Portadas generativas"
  (cd "$DEMO" && python3 covers.py "$WORK/img")
fi

echo "==> Flutter web"
(cd "$ROOT/app" && flutter build web --release --base-href /milian-music/ --no-wasm-dry-run)
cp -r "$ROOT/app/build/web/." "$OUT/"
cp -r "$WORK/audio" "$WORK/img" "$OUT/demo/"
touch "$OUT/.nojekyll"
du -sh "$OUT"
echo "Listo: $OUT  (prueba: cd dist/demo-web && python3 -m http.server, abre /milian-music/)"
