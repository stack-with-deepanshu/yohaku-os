#!/usr/bin/env bash
set -euo pipefail

# Downloads & installs OpenCode (MIT License, https://github.com/anomalyco/opencode)
# as YohakuOS's default open-source AI coding agent. Preserves upstream MIT notice.

OUT_DIR=""
INSTALL_SYSTEM=1
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --download-only) INSTALL_SYSTEM=0; OUT_DIR="${2:-.}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) echo "[opencode] Unknown flag: $1" >&2; exit 1 ;;
  esac
done

ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')"
if [[ "${ARCH}" == "amd64" ]]; then
  ASSET_PAT="(amd64|x86_64).*\.deb$"
elif [[ "${ARCH}" == "arm64" ]]; then
  ASSET_PAT="(arm64|aarch64).*\.deb$"
else
  echo "[opencode] Unsupported architecture: ${ARCH}" >&2
  exit 1
fi

if [[ "${DRY_RUN}" -eq 1 ]]; then
  echo "[opencode] [dry-run] Would fetch latest Linux ${ARCH} .deb from https://api.github.com/repos/anomalyco/opencode/releases/latest matching ${ASSET_PAT}"
  exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

URL="$(curl -fsSL "https://api.github.com/repos/anomalyco/opencode/releases/latest" | python3 -c '
import json, re, sys
pat = re.compile(sys.argv[1], re.I)
data = json.load(sys.stdin)
for a in data.get("assets", []):
    name = a.get("name", "")
    if pat.search(name):
        print(a.get("browser_download_url", ""))
        break
' "${ASSET_PAT}")"

if [[ -z "${URL}" ]]; then
  echo "[opencode] WARNING: No matching .deb asset found for ${ARCH}; falling back to OpenCode official install note (check github.com/anomalyco/opencode/releases)." >&2
  exit 1
fi

DEB_PATH="${TMP_DIR}/$(basename "${URL}")"
curl -fL "${URL}" -o "${DEB_PATH}"

if [[ "${INSTALL_SYSTEM}" -eq 0 ]]; then
  mkdir -p "${OUT_DIR}"
  cp -v "${DEB_PATH}" "${OUT_DIR}/"
else
  DEBIAN_FRONTEND=noninteractive apt-get install -y "${DEB_PATH}"
fi
echo "[opencode] Done (${URL}). License: MIT (anomalyco/opencode)."
