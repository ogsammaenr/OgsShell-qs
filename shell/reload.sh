#!/usr/bin/env bash

# ==============================================================================
# ogsShell-qs Shell Reload Script
# Ensures Go backend daemon is active and restarts Quickshell Dynamic Island
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CORE_BIN="${REPO_ROOT}/bin/ogsshell-core"
SOCK_PATH="${XDG_RUNTIME_DIR:-/tmp}/ogs_shell.sock"

# 1. Stop conflicting notification servers so Quickshell claims org.freedesktop.Notifications
killall swaync 2>/dev/null || true
killall dunst 2>/dev/null || true
killall mako 2>/dev/null || true

# 2. Ensure Go daemon is running
if ! pgrep -x "ogsshell-core" > /dev/null; then
  echo "[ogsShell] Go backend daemon is not running. Starting..."
  if [ ! -f "${CORE_BIN}" ]; then
    export CGO_CFLAGS="${CGO_CFLAGS:-} -Wno-deprecated-declarations"
    (cd "${REPO_ROOT}/core" && go build -o "${CORE_BIN}" .)
  fi
  GOGC="${GOGC:-40}" GOMEMLIMIT="${GOMEMLIMIT:-32MiB}" "${CORE_BIN}" > /tmp/ogsshell-core.log 2>&1 &
  
  # Wait for socket
  for i in {1..20}; do
    if [ -S "${SOCK_PATH}" ]; then
      break
    fi
    sleep 0.1
  done
fi

# 3. Kill existing quickshell instances
killall -9 quickshell 2>/dev/null || true

echo "[ogsShell] Reloading Quickshell Dynamic Island from: ${SCRIPT_DIR}"
QS_ENV_ARGS=(
  "QSG_RENDER_LOOP=${QSG_RENDER_LOOP:-basic}"
  "QSG_ATLAS_WIDTH=${QSG_ATLAS_WIDTH:-1024}"
  "QSG_ATLAS_HEIGHT=${QSG_ATLAS_HEIGHT:-1024}"
  "MALLOC_ARENA_MAX=${MALLOC_ARENA_MAX:-2}"
  "MALLOC_TRIM_THRESHOLD_=${MALLOC_TRIM_THRESHOLD_:-65536}"
  "QT_IMAGEIO_MAXALLOC=64"
)
for vf in /sys/class/drm/renderD*/device/vendor; do
  if [ -r "${vf}" ]; then
    v="$(cat "${vf}" 2>/dev/null || true)"
    if [ "${v}" = "0x8086" ] || [ "${v}" = "0x1002" ]; then
      if [ -r "/usr/share/glvnd/egl_vendor.d/50_mesa.json" ]; then
        QS_ENV_ARGS=("__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json" "${QS_ENV_ARGS[@]}")
      fi
      QS_ENV_ARGS=("-u" "GBM_BACKEND" "-u" "__GLX_VENDOR_LIBRARY_NAME" "-u" "LIBVA_DRIVER_NAME" "${QS_ENV_ARGS[@]}")
      break
    fi
  fi
done
exec env "${QS_ENV_ARGS[@]}" quickshell -p "${SCRIPT_DIR}"
