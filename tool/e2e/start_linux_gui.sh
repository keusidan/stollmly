#!/usr/bin/env bash
set -euo pipefail

DISPLAY_NUM="${DISPLAY_NUM:-:99}"
SCREEN_RES="${SCREEN_RES:-1280x800x24}"
NOVNC_PORT="${NOVNC_PORT:-6080}"
VNC_PORT="${VNC_PORT:-5900}"

export DISPLAY="${DISPLAY_NUM}"

if ! pgrep -f "Xvfb ${DISPLAY_NUM}" >/dev/null 2>&1; then
  echo "[gui] Starting Xvfb ${DISPLAY_NUM} -screen 0 ${SCREEN_RES}"
  Xvfb "${DISPLAY_NUM}" -screen 0 "${SCREEN_RES}" -ac +extension GLX +render -noreset >/tmp/xvfb.log 2>&1 &
fi

if ! pgrep -f "openbox" >/dev/null 2>&1; then
  echo "[gui] Starting openbox"
  openbox >/tmp/openbox.log 2>&1 &
fi

if ! pgrep -f "x11vnc.*${VNC_PORT}" >/dev/null 2>&1; then
  echo "[gui] Starting x11vnc on port ${VNC_PORT}"
  x11vnc -display "${DISPLAY_NUM}" -forever -shared -nopw -rfbport "${VNC_PORT}" -localhost >/tmp/x11vnc.log 2>&1 &
fi

NOVNC_WEB="${NOVNC_WEB:-/usr/share/novnc}"
if [ ! -d "${NOVNC_WEB}" ]; then
  NOVNC_WEB="/usr/share/novnc"
fi

if ! pgrep -f "websockify.*${NOVNC_PORT}" >/dev/null 2>&1; then
  echo "[gui] Starting noVNC on port ${NOVNC_PORT}"
  websockify --web="${NOVNC_WEB}" "${NOVNC_PORT}" "localhost:${VNC_PORT}" >/tmp/novnc.log 2>&1 &
fi

sleep 1
echo "[gui] Linux GUI ready on DISPLAY=${DISPLAY_NUM}, noVNC http://localhost:${NOVNC_PORT}/"

