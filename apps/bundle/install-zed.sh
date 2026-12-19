#!/usr/bin/env bash
set -euo pipefail

# Option A (Zero Redistribution):
# Zed official prebuilt binaries are governed by Zed Industries' Terms of Service,
# which prohibits third-party redistribution. YohakuOS does NOT bundle Zed inside
# its ISO or .deb packages; instead, this script runs only when the user clicks
# "Install Zed Editor" in Welcome Wizard / Installer or runs `yohaku install-zed`.

if [[ "${1:-}" == "--check" ]]; then
  command -v zed >/dev/null 2>&1 || [[ -x "${HOME}/.local/bin/zed" ]]
  exit $?
fi

if [[ "${1:-}" == "--dry-run" ]]; then
  echo "[yohaku-zed] [dry-run] Would download and execute official https://zed.dev/install.sh directly as the current user."
  exit 0
fi

echo "[yohaku-zed] Fetching official Zed installer directly from https://zed.dev/install.sh..."
echo "[yohaku-zed] Note: Zed is governed by Zed Industries' Terms of Service (https://zed.dev/terms)."
curl -fL https://zed.dev/install.sh | sh
echo "[yohaku-zed] Finished. Launch Zed from App Drawer or run 'zed'."
