#!/usr/bin/env bash
set -euo pipefail
ROOT="D:/Temp/xmas_gift"
CHROME="/c/Program Files/Google/Chrome/Application/chrome.exe"
NAME="${1:-frame}"
QUERY="${2:-}"
W="${3:-390}"
H="${4:-844}"
mkdir -p "$ROOT/shots"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars \
  --user-data-dir="${ROOT}/.chrome-shot" \
  --window-size="${W},${H}" --force-device-scale-factor=2 \
  --virtual-time-budget=3400 \
  --screenshot="$ROOT/shots/${NAME}.png" \
  "file:///${ROOT}/index.html${QUERY}" 2>"$ROOT/shots/shot.log"
echo "shots/${NAME}.png"
