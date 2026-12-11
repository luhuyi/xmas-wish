#!/usr/bin/env bash
set -euo pipefail
ROOT="D:/Temp/xmas_gift"
CHROME="/c/Program Files/Google/Chrome/Application/chrome.exe"

run_case() {
  local query="$1"
  local out summary
  out="$("$CHROME" --headless=new --disable-gpu --hide-scrollbars \
    --user-data-dir="${ROOT}/.chrome" --autoplay-policy=no-user-gesture-required \
    --virtual-time-budget=2000 --dump-dom "file:///${ROOT}/index.html?${query}" \
    2>"${ROOT}/shots/chrome.log")"
  summary="$(echo "$out" | grep -o '<title>SELFTEST[^<]*' | sed 's/<title>//' | head -1 || true)"
  echo "[${query}] ${summary:-NO SELFTEST TITLE}"
  case "$summary" in
    "SELFTEST PASS "*) ;;
    *) echo "SELFTEST FAILED"; exit 1 ;;
  esac
  if grep -qE 'Uncaught|CONSOLE.*ERROR' "${ROOT}/shots/chrome.log"; then
    echo "CONSOLE ERRORS:"; grep -E 'Uncaught|CONSOLE.*ERROR' "${ROOT}/shots/chrome.log"; exit 1
  fi
}

run_case "selftest=1"
run_case "selftest=1&reduce=1"
echo OK
