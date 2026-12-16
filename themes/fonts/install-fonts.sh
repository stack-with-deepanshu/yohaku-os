#!/usr/bin/env bash
set -euo pipefail

# Installs YohakuOS typography (Ubuntu Sans, Sora, Red Hat Mono, Material Symbols Outlined)
FONT_DIR="${1:-/usr/share/fonts/truetype/yohaku}"
mkdir -p "${FONT_DIR}"

fetch_font() {
  local name="$1"
  local url="$2"
  local dest="${FONT_DIR}/${name}"
  if [[ ! -f "${dest}" ]]; then
    echo "[yohaku-fonts] Downloading ${name}..."
    curl -fsSL "${url}" -o "${dest}" || echo "[yohaku-fonts] Warning: could not download ${name}"
  fi
}

if command -v curl >/dev/null 2>&1; then
  fetch_font "Sora-Variable.ttf" "https://github.com/google/fonts/raw/main/ofl/sora/Sora%5Bwght%5D.ttf"
  fetch_font "RedHatMono-Variable.ttf" "https://github.com/google/fonts/raw/main/ofl/redhatmono/RedHatMono%5Bwght%5D.ttf"
  fetch_font "UbuntuSans-Variable.ttf" "https://github.com/google/fonts/raw/main/ufl/ubuntusans/UbuntuSans%5Bwdth%2Cwght%5D.ttf"
  fetch_font "MaterialSymbolsOutlined.ttf" "https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsOutlined%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf"
fi

if command -v fc-cache >/dev/null 2>&1; then
  fc-cache -f "${FONT_DIR}" || true
fi
