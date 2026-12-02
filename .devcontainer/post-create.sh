#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BASE_DIR="$(cd "${WORKSPACE_DIR}/.." && pwd)/stollmly-base"
BASE_URL="${STOLLMLY_BASE_URL:-https://github.com/keusidan/stollmly-base.git}"

if [ ! -d "${BASE_DIR}/.git" ]; then
  echo "[post-create] Cloning stollmly-base into ${BASE_DIR}"
  git clone "${BASE_URL}" "${BASE_DIR}"
else
  echo "[post-create] stollmly-base already present at ${BASE_DIR}"
fi

cd "${WORKSPACE_DIR}"
echo "[post-create] Running flutter pub get"
flutter pub get

echo "[post-create] Done"

