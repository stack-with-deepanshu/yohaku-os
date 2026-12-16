#!/usr/bin/env bash
set -euo pipefail

# Applies YohakuOS patches cleanly onto an upstream mangowm/mango checkout.
# Usage: ./apply-patches.sh /path/to/mango

MANGO_SRC="${1:?Usage: apply-patches.sh <mango-src-dir>}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_DIR="${SCRIPT_DIR}/../patches"

for patch in "${PATCH_DIR}"/*.patch; do
  echo "[yohaku-compositor] Applying $(basename "${patch}")..."
  if [[ -d "${MANGO_SRC}/.git" ]] && command -v git >/dev/null 2>&1; then
    git -c safe.directory='*' -C "${MANGO_SRC}" apply --check "${patch}"
    git -c safe.directory='*' -C "${MANGO_SRC}" apply "${patch}"
  else
    patch -d "${MANGO_SRC}" -p1 --dry-run < "${patch}"
    patch -d "${MANGO_SRC}" -p1 < "${patch}"
  fi
done

echo "[yohaku-compositor] All patches applied cleanly."
