#!/usr/bin/env bash
set -euo pipefail

# Builds wlroots-0.20, scenefx-0.5, and patched Yohaku-Mango compositor into PREFIX.
# Designed for Ubuntu 24.04/25.10/26.04 and Debian 13 (Trixie).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMP_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORK_DIR="${YOHAKU_BUILD_WORK:-/tmp/yohaku-compositor-build}"
PREFIX="${PREFIX:-/usr}"
DESTDIR="${DESTDIR:-}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 4)}"

mkdir -p "${WORK_DIR}"

clone_if_needed() {
  local url="$1"
  local ref="$2"
  local dest="$3"
  if [[ ! -d "${dest}/.git" ]]; then
    git clone --depth 1 --branch "${ref}" "${url}" "${dest}"
  fi
}

echo "[yohaku-compositor] Checking wlroots-0.20..."
if ! pkg-config --exists wlroots-0.20; then
  clone_if_needed "https://gitlab.freedesktop.org/wlroots/wlroots.git" "0.20.2" "${WORK_DIR}/wlroots"
  meson setup "${WORK_DIR}/wlroots/build" "${WORK_DIR}/wlroots" \
    --prefix="${PREFIX}" --buildtype=release -Dexamples=false --wipe || \
  meson setup "${WORK_DIR}/wlroots/build" "${WORK_DIR}/wlroots" \
    --prefix="${PREFIX}" --buildtype=release -Dexamples=false
  ninja -C "${WORK_DIR}/wlroots/build" -j"${JOBS}"
  DESTDIR="${DESTDIR}" ninja -C "${WORK_DIR}/wlroots/build" install
  [[ -z "${DESTDIR}" ]] && ldconfig || true
fi

echo "[yohaku-compositor] Checking scenefx-0.5..."
if ! pkg-config --exists scenefx-0.5; then
  clone_if_needed "https://github.com/wlrfx/scenefx.git" "0.5" "${WORK_DIR}/scenefx"
  meson setup "${WORK_DIR}/scenefx/build" "${WORK_DIR}/scenefx" \
    --prefix="${PREFIX}" --buildtype=release -Dexamples=false --wipe || \
  meson setup "${WORK_DIR}/scenefx/build" "${WORK_DIR}/scenefx" \
    --prefix="${PREFIX}" --buildtype=release -Dexamples=false
  ninja -C "${WORK_DIR}/scenefx/build" -j"${JOBS}"
  DESTDIR="${DESTDIR}" ninja -C "${WORK_DIR}/scenefx/build" install
  [[ -z "${DESTDIR}" ]] && ldconfig || true
fi

echo "[yohaku-compositor] Fetching & patching mangowm/mango..."
if [[ ! -d "${WORK_DIR}/mango/.git" ]]; then
  git clone --depth 1 "https://github.com/mangowm/mango.git" "${WORK_DIR}/mango"
else
  git -c safe.directory='*' -C "${WORK_DIR}/mango" reset --hard HEAD
  git -c safe.directory='*' -C "${WORK_DIR}/mango" clean -fd
fi

bash "${SCRIPT_DIR}/apply-patches.sh" "${WORK_DIR}/mango"

meson setup "${WORK_DIR}/mango/build" "${WORK_DIR}/mango" \
  --prefix="${PREFIX}" --sysconfdir=/etc --buildtype=release --wipe || \
meson setup "${WORK_DIR}/mango/build" "${WORK_DIR}/mango" \
  --prefix="${PREFIX}" --sysconfdir=/etc --buildtype=release

ninja -C "${WORK_DIR}/mango/build" -j"${JOBS}"
DESTDIR="${DESTDIR}" ninja -C "${WORK_DIR}/mango/build" install
[[ -z "${DESTDIR}" ]] && ldconfig || true

# Install YohakuOS default mango configuration
install -Dm644 "${COMP_DIR}/config/mango.conf" "${DESTDIR}/etc/yohaku/mango.conf"
install -Dm644 "${COMP_DIR}/config/yohaku-theme.default.conf" "${DESTDIR}/etc/yohaku/yohaku-theme.default.conf"

echo "[yohaku-compositor] Build and installation complete."
