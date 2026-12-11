#!/usr/bin/env bash
set -euo pipefail
ROOT="D:/Temp/xmas_gift"
CHROME="/c/Program Files/Google/Chrome/Application/chrome.exe"
URL="file:///${ROOT}/index.html?selftest=1"
OUT="$("$CHROME" --headless=new --disable-gpu --hide-scrollbars \
  --user-data-dir="${ROOT}/.chrome" --autoplay-policy=no-user-gesture-required \
  --virtual-time-budget=2000 --dump-dom "$URL" 2>"${ROOT}/shots/chrome.log")"
SUMMARY="$(echo "$OUT" | grep -o '<title>SELFTEST[^<]*' | sed 's/<title>//' | head -1 || true)"
echo "${SUMMARY:-NO SELFTEST TITLE}"
case "$SUMMARY" in
  "SELFTEST PASS "*) ;;
  *) echo "SELFTEST FAILED"; exit 1 ;;
esac
if grep -qE 'Uncaught|CONSOLE.*ERROR' "${ROOT}/shots/chrome.log"; then
  echo "CONSOLE ERRORS:"; grep -E 'Uncaught|CONSOLE.*ERROR' "${ROOT}/shots/chrome.log"; exit 1
fi
echo OK
