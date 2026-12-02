#!/usr/bin/env bash
set -euo pipefail

TARGET="${1:-linux}"
if [ "${TARGET}" = "--target" ]; then
  TARGET="${2:-linux}"
fi

WORKSPACE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BASE_DIR="$(cd "${WORKSPACE_DIR}/.." && pwd)/stollmly-base"
MODEL="${STOLLMLY_DEMO_MODEL:-qwen2.5:0.5b}"
BRIDGE_PORT="${STOLLMLY_BRIDGE_PORT:-47320}"
OLLAMA_HOST="${OLLAMA_HOST:-127.0.0.1:11434}"

export OLLAMA_HOST

if ! command -v ollama >/dev/null 2>&1; then
  echo "[demo] ollama not found in PATH" >&2
  exit 1
fi

if ! pgrep -f "ollama serve" >/dev/null 2>&1; then
  echo "[demo] Starting ollama serve"
  ollama serve >/tmp/ollama.log 2>&1 &
  sleep 2
fi

echo "[demo] Pulling model ${MODEL}"
ollama pull "${MODEL}"

BRIDGE_BIN="${BASE_DIR}/bridge/bin/stollmly-bridge.js"
if [ ! -f "${BRIDGE_BIN}" ]; then
  echo "[demo] Bridge not found at ${BRIDGE_BIN}. Set up stollmly-base first." >&2
  exit 1
fi

if ! pgrep -f "stollmly-bridge.js" >/dev/null 2>&1; then
  echo "[demo] Starting stollmly-bridge on port ${BRIDGE_PORT}"
  (cd "${BASE_DIR}/bridge" && PORT="${BRIDGE_PORT}" node "${BRIDGE_BIN}") >/tmp/stollmly-bridge.log 2>&1 &
  sleep 1
fi

cd "${WORKSPACE_DIR}"
case "${TARGET}" in
  linux)
    export DISPLAY="${DISPLAY:-:99}"
    echo "[demo] Launching stollmly on Linux (DISPLAY=${DISPLAY})"
    flutter run -d linux
    ;;
  android)
    echo "[demo] Launching stollmly on Android AVD"
    adb reverse "tcp:${BRIDGE_PORT}" "tcp:${BRIDGE_PORT}" || true
    DEVICE_ID="$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}')"
    if [ -z "${DEVICE_ID}" ]; then
      echo "[demo] No Android device/emulator detected" >&2
      exit 1
    fi
    flutter run -d "${DEVICE_ID}"
    ;;
  *)
    echo "[demo] Unsupported target: ${TARGET} (use linux or android)" >&2
    exit 1
    ;;
esac

