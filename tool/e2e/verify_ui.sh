#!/usr/bin/env bash
set -euo pipefail

WORKSPACE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BRIDGE_PORT="${STOLLMLY_BRIDGE_PORT:-47320}"
BRIDGE_URL="http://127.0.0.1:${BRIDGE_PORT}"
SCREENSHOT_DIR="${WORKSPACE_DIR}/build/e2e_screenshots"
LOG_DIR="${WORKSPACE_DIR}/build/e2e_logs"

mkdir -p "${SCREENSHOT_DIR}" "${LOG_DIR}"
export DISPLAY="${DISPLAY:-:99}"

echo "[verify] DISPLAY=${DISPLAY}"
if ! xdpyinfo -display "${DISPLAY}" >/dev/null 2>&1; then
  echo "[verify] Display ${DISPLAY} not available. Start GUI first." >&2
  exit 1
fi

cd "${WORKSPACE_DIR}"

echo "[verify] Running flutter test"
flutter test 2>&1 | tee "${LOG_DIR}/flutter_test.log"

echo "[verify] Checking bridge health at ${BRIDGE_URL}/api/v1/health"
health_code="$(curl -sS -o "${LOG_DIR}/bridge_health.json" -w "%{http_code}" "${BRIDGE_URL}/api/v1/health" || true)"
if [ "${health_code}" != "200" ]; then
  echo "[verify] Bridge health check failed with HTTP ${health_code}" >&2
  cat "${LOG_DIR}/bridge_health.json" >&2 || true
  exit 1
fi
cat "${LOG_DIR}/bridge_health.json"

echo "[verify] Running bridge chat round-trip"
chat_payload='{"messages":[{"role":"user","content":"ping"}],"stream":false}'
chat_code="$(curl -sS -o "${LOG_DIR}/bridge_chat.json" -w "%{http_code}" \
  -H "Content-Type: application/json" \
  -X POST "${BRIDGE_URL}/api/v1/chat" \
  -d "${chat_payload}" || true)"
if [ "${chat_code}" != "200" ]; then
  echo "[verify] Bridge chat round-trip failed with HTTP ${chat_code}" >&2
  cat "${LOG_DIR}/bridge_chat.json" >&2 || true
  exit 1
fi
cat "${LOG_DIR}/bridge_chat.json"

timestamp="$(date +%Y%m%d_%H%M%S)"
screenshot_path="${SCREENSHOT_DIR}/ui_${timestamp}.png"
echo "[verify] Capturing screenshot to ${screenshot_path}"
import -display "${DISPLAY}" -window root "${screenshot_path}"

echo "[verify] Verification complete"

