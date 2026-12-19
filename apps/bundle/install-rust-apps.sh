#!/usr/bin/env bash
set -euo pipefail

# Installs YohakuOS's curated Rust terminal, utility & system tools from apt and
# GitHub releases listed in apps/bundle/rust-apps.json.
# RustyFiles (gelenmedya/rustyfiles) is opt-in (--with-rustyfiles) and keeps
# GNOME Files (nautilus) intact as safe Wayland fallback.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="${SCRIPT_DIR}/rust-apps.json"
WITH_RUSTYFILES=0
DRY_RUN=0
DOWNLOAD_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --with-rustyfiles) WITH_RUSTYFILES=1; shift ;;
    --download-only) DOWNLOAD_DIR="${2:-.}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    *) echo "[rust-apps] Unknown flag: $1" >&2; exit 1 ;;
  esac
done

ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')"
if [[ "${ARCH}" == "amd64" ]]; then
  DEB_RE="(amd64|x86_64).*\.deb$"
else
  DEB_RE="(arm64|aarch64).*\.deb$"
fi

if [[ "${DRY_RUN}" -eq 1 ]]; then
  echo "[rust-apps] [dry-run] apt packages: $(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["aptPackages"]))' "${MANIFEST}")"
  python3 - "${MANIFEST}" "${WITH_RUSTYFILES}" <<'PY'
import json, sys
with_rf = sys.argv[2] == "1"
data = json.load(open(sys.argv[1], "r", encoding="utf-8"))
for r in data["upstreamReleases"]:
    name = r["name"]
    repo = r["repo"]
    lic = r["license"]
    if name == "rustyfiles" and not with_rf:
        print(f"  [skip] {name} ({repo}) — pass --with-rustyfiles to opt in (Nautilus stays fallback)")
        continue
    print(f"  [fetch] {name} ({repo}, license: {lic})")
PY
  exit 0
fi

if [[ -z "${DOWNLOAD_DIR}" ]]; then
  mapfile -t APT_PKGS < <(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))["aptPackages"]))' "${MANIFEST}")
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${APT_PKGS[@]}" || true
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

python3 - "${MANIFEST}" "${WITH_RUSTYFILES}" <<'PY' | while IFS=$'\t' read -r name repo license; do
import json, sys
with_rf = sys.argv[2] == "1"
for r in json.load(open(sys.argv[1]))["upstreamReleases"]:
    if r["name"] == "rustyfiles" and not with_rf:
        continue
    print(f"{r['name']}\t{r['repo']}\t{r.get('license', 'CHECK')}")
PY
  echo "[rust-apps] Checking latest release for ${name} (${repo}, ${license})..."
  url="$(curl -fsSL "https://api.github.com/repos/${repo}/releases/latest" 2>/dev/null | python3 -c '
import json, re, sys
pat = re.compile(sys.argv[1], re.I)
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for a in data.get("assets", []):
    n = a.get("name", "")
    if pat.search(n):
        print(a.get("browser_download_url", ""))
        break
' "${DEB_RE}" || true)"
  if [[ -z "${url}" ]]; then
    echo "  [rust-apps] No prebuilt ${ARCH} .deb found for ${name}; install later via: rustyard install ${name}"
    continue
  fi
  deb_file="${TMP_DIR}/${name}.deb"
  curl -fL "${url}" -o "${deb_file}" || continue
  if [[ -n "${DOWNLOAD_DIR}" ]]; then
    mkdir -p "${DOWNLOAD_DIR}"
    cp -v "${deb_file}" "${DOWNLOAD_DIR}/"
  else
    DEBIAN_FRONTEND=noninteractive apt-get install -y "${deb_file}" || true
  fi
done
echo "[rust-apps] Completed curated Rust bundle."
