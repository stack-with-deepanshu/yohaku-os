#!/usr/bin/env bash
set -euo pipefail

# Builds Xcursor binaries from clean SVG artwork when rsvg-convert & xcursorgen are present.
OUT_DIR="${1:-/usr/share/icons/Yohaku-Cursor/cursors}"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

mkdir -p "${OUT_DIR}"

cat > "${WORK_DIR}/left_ptr.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
  <path d="M5 3 L5 26 L11 20 L16 28 L19 26.5 L14 18.5 L23 18 Z"
        fill="#181C1B" stroke="#F7FAF8" stroke-width="2" stroke-linejoin="round"/>
  <circle cx="9.5" cy="11.5" r="1.6" fill="#79DB8D"/>
</svg>
SVG

if command -v rsvg-convert >/dev/null 2>&1 && command -v xcursorgen >/dev/null 2>&1; then
  rsvg-convert -w 24 -h 24 "${WORK_DIR}/left_ptr.svg" -o "${WORK_DIR}/left_ptr_24.png"
  rsvg-convert -w 32 -h 32 "${WORK_DIR}/left_ptr.svg" -o "${WORK_DIR}/left_ptr_32.png"
  cat > "${WORK_DIR}/left_ptr.cfg" <<CFG
24 5 3 ${WORK_DIR}/left_ptr_24.png
32 7 4 ${WORK_DIR}/left_ptr_32.png
CFG
  xcursorgen "${WORK_DIR}/left_ptr.cfg" "${OUT_DIR}/left_ptr"
  ln -sf left_ptr "${OUT_DIR}/default"
  ln -sf left_ptr "${OUT_DIR}/arrow"
  echo "[yohaku-cursor] Built Xcursor theme into ${OUT_DIR}"
else
  echo "[yohaku-cursor] rsvg-convert or xcursorgen missing; skipping binary build (fallback Inherits=Adwaita active)"
fi
