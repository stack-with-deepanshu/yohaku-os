#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
DIST_DIR="${REPO_ROOT}/dist"
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGE_DIR}"' EXIT

mkdir -p "${DIST_DIR}"
rm -f "${DIST_DIR}"/*.deb

PKG_VER="1.8.0"
echo "[yohaku-pkg] Staging clean source tree in ${STAGE_DIR}/yohaku-desktop-${PKG_VER}..."
mkdir -p "${STAGE_DIR}/yohaku-desktop-${PKG_VER}"
cp -a "${REPO_ROOT}/tokens" \
      "${REPO_ROOT}/compositor" \
      "${REPO_ROOT}/daemon" \
      "${REPO_ROOT}/shell" \
      "${REPO_ROOT}/settings-hub" \
      "${REPO_ROOT}/themes" \
      "${REPO_ROOT}/session" \
      "${REPO_ROOT}/apps" \
      "${REPO_ROOT}/installer" \
      "${REPO_ROOT}/THIRD-PARTY-NOTICES.md" \
      "${STAGE_DIR}/yohaku-desktop-${PKG_VER}/"

cp -a "${REPO_ROOT}/packaging/debian" "${STAGE_DIR}/yohaku-desktop-${PKG_VER}/debian"
chmod +x "${STAGE_DIR}/yohaku-desktop-${PKG_VER}/debian/rules"
chmod +x "${STAGE_DIR}/yohaku-desktop-${PKG_VER}/debian/yohaku-themes.postinst"
chmod +x "${STAGE_DIR}/yohaku-desktop-${PKG_VER}/debian/yohaku-session.postinst"

pushd "${STAGE_DIR}/yohaku-desktop-${PKG_VER}" >/dev/null
dpkg-buildpackage -us -uc -b
popd >/dev/null

cp -v "${STAGE_DIR}"/*.deb "${DIST_DIR}/"
echo "[yohaku-pkg] Built packages in ${DIST_DIR}:"
ls -lh "${DIST_DIR}"/*.deb
