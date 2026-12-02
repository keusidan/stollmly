#!/usr/bin/env bash
set -euo pipefail

AVD_NAME="${STOLLMLY_AVD_NAME:-stollmly_avd}"
API_LEVEL="${STOLLMLY_ANDROID_API:-35}"
ABI="${STOLLMLY_ANDROID_ABI:-x86_64}"
SYSTEM_IMAGE="system-images;android-${API_LEVEL};google_apis;${ABI}"

echo "[avd] Using AVD=${AVD_NAME} image=${SYSTEM_IMAGE}"

if ! command -v avdmanager >/dev/null 2>&1; then
  echo "[avd] avdmanager not found in PATH" >&2
  exit 1
fi
if ! command -v emulator >/dev/null 2>&1; then
  echo "[avd] emulator not found in PATH" >&2
  exit 1
fi
if ! command -v adb >/dev/null 2>&1; then
  echo "[avd] adb not found in PATH" >&2
  exit 1
fi

if ! sdkmanager --list_installed 2>/dev/null | grep -q "${SYSTEM_IMAGE}"; then
  echo "[avd] Installing ${SYSTEM_IMAGE}"
  yes | sdkmanager --install "${SYSTEM_IMAGE}"
fi

if ! avdmanager list avd -c 2>/dev/null | grep -qx "${AVD_NAME}"; then
  echo "[avd] Creating AVD ${AVD_NAME}"
  echo "no" | avdmanager create avd -n "${AVD_NAME}" -k "${SYSTEM_IMAGE}" --device "pixel_6" --force
fi

GPU_MODE="host"
EXTRA_EMU_ARGS=()
if [ ! -e /dev/kvm ]; then
  echo "[avd] /dev/kvm not detected, falling back to software rendering"
  GPU_MODE="swiftshader_indirect"
  EXTRA_EMU_ARGS+=("-no-audio")
else
  echo "[avd] /dev/kvm detected, using hardware acceleration"
fi

if adb devices | awk 'NR>1 && $2=="device" {print $1}' | grep -q "^emulator-"; then
  echo "[avd] Emulator already running"
else
  echo "[avd] Starting emulator (gpu=${GPU_MODE})"
  emulator -avd "${AVD_NAME}" -gpu "${GPU_MODE}" "${EXTRA_EMU_ARGS[@]}" -no-boot-anim -no-snapshot-save -netdelay none -netspeed full >/tmp/emulator.log 2>&1 &
fi

echo "[avd] Waiting for device..."
adb wait-for-device
until adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' | grep -q '^1$'; do
  sleep 2
done

echo "[avd] Setting up adb reverse tcp:47320 tcp:47320"
adb reverse tcp:47320 tcp:47320 || true

echo "[avd] Android AVD ready: ${AVD_NAME}"

