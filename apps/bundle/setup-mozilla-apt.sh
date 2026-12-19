#!/usr/bin/env bash
set -euo pipefail

# Configures Mozilla's official APT repository so YohakuOS installs 100% unmodified
# official Firefox .deb builds (no Snap, no branding/settings alterations), fully
# compliant with Mozilla's Unaltered Software Distribution Policy.

ROOT_DIR="${1:-}"
DRY_RUN=0
if [[ "${ROOT_DIR}" == "--dry-run" ]]; then
  DRY_RUN=1
  ROOT_DIR=""
fi

if [[ "${DRY_RUN}" -eq 1 ]]; then
  echo "[mozilla-apt] [dry-run] Would configure https://packages.mozilla.org/apt (Pin-Priority: 1001) and install unmodified 'firefox' .deb"
  exit 0
fi

KEYRING_DIR="${ROOT_DIR}/etc/apt/keyrings"
SOURCES_FILE="${ROOT_DIR}/etc/apt/sources.list.d/packages.mozilla.list"
PREFS_FILE="${ROOT_DIR}/etc/apt/preferences.d/mozilla"

install -d -m 0755 "${KEYRING_DIR}" "${ROOT_DIR}/etc/apt/sources.list.d" "${ROOT_DIR}/etc/apt/preferences.d"

if command -v wget >/dev/null 2>&1; then
  wget -qO "${KEYRING_DIR}/packages.mozilla.org.asc" https://packages.mozilla.org/apt/repo-signing-key.gpg
elif command -v curl >/dev/null 2>&1; then
  curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg -o "${KEYRING_DIR}/packages.mozilla.org.asc"
else
  echo "[mozilla-apt] ERROR: Need curl or wget to fetch Mozilla GPG signing key." >&2
  exit 1
fi

echo "deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main" > "${SOURCES_FILE}"

cat > "${PREFS_FILE}" <<'PREFS'
Package: *
Pin: origin packages.mozilla.org
Pin-Priority: 1001
PREFS

if [[ -z "${ROOT_DIR}" ]]; then
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends firefox
  echo "[mozilla-apt] Installed unmodified official Mozilla Firefox .deb."
else
  echo "[mozilla-apt] Staged Mozilla APT repo under ${ROOT_DIR}. Run chroot apt-get update && apt-get install firefox."
fi
