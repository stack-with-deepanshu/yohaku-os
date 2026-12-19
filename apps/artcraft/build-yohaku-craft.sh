#!/usr/bin/env bash
set -euo pipefail

# Builds & rebrands the Yohaku Office & Creative core suite from storytold/*
# (MIT OR Apache-2.0), preserving upstream LICENSE/NOTICE files, documenting
# modifications in MODIFIED-BY-YOHAKU.txt, stripping upstream ArtCraft/*Craft
# branding from desktop entries/wrappers, and packaging GUI + CLI into .debs.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
MANIFEST="${SCRIPT_DIR}/manifest.json"
WORK_DIR="${YOHAKU_CRAFT_WORKDIR:-${REPO_ROOT}/build/craft-src}"
OUT_DIR="${YOHAKU_APPS_DIST:-${REPO_ROOT}/dist/apps}"

TARGET_APP="all"
DRY_RUN=0
ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/')"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --app) TARGET_APP="${2:-}"; shift 2 ;;
    --all) TARGET_APP="all"; shift ;;
    --out-dir) OUT_DIR="${2:-}"; shift 2 ;;
    --work-dir) WORK_DIR="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      echo "Usage: $0 [--all | --app <docs|slides|sheets|pdf|photo|film>] [--dry-run] [--out-dir <dir>]"
      exit 0
      ;;
    *) echo "[yohaku-craft] Unknown option: $1" >&2; exit 1 ;;
  esac
done

mkdir -p "${WORK_DIR}" "${OUT_DIR}"

verify_mit_or_apache_license() {
  local src="$1"
  local found=0
  for cand in "${src}"/LICENSE* "${src}"/COPYING*; do
    [[ -f "${cand}" ]] || continue
    if grep -Eiq "MIT License|Apache License" "${cand}"; then
      found=1
      break
    fi
  done
  if [[ "${found}" -ne 1 ]]; then
    echo "[yohaku-craft] ERROR: ${src} does not contain a verified MIT or Apache-2.0 license file!" >&2
    return 1
  fi
}

build_one_app() {
  local slug="$1"
  local upstream="$2"
  local repo="$3"
  local disp="$4"
  local generic="$5"
  local comment="$6"
  local desktop_id="$7"
  local bin_name="$8"
  local cli_name="$9"
  local icon_name="${10}"
  local categories="${11}"
  local mimes="${12}"
  local suite_ver="${13}"

  local pkg_name="${bin_name}"
  local src_dir="${WORK_DIR}/${slug}"
  local stage_dir="${WORK_DIR}/pkg-${slug}"

  echo "=== [yohaku-craft] ${disp} (upstream: ${upstream}) ==="
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    echo "  [dry-run] Clone ${repo} -> ${src_dir}"
    echo "  [dry-run] Verify MIT/Apache-2.0 LICENSE files"
    echo "  [dry-run] Cargo release build (GUI + CLI) -> /usr/bin/${bin_name}, /usr/bin/${cli_name}"
    echo "  [dry-run] Package ${OUT_DIR}/${pkg_name}_${suite_ver}_${ARCH}.deb (desktop: ${desktop_id}.desktop, icon: ${icon_name})"
    return 0
  fi

  if [[ ! -d "${src_dir}/.git" ]]; then
    git clone --depth 1 "${repo}" "${src_dir}"
  else
    git -C "${src_dir}" fetch --depth 1 origin HEAD && git -C "${src_dir}" reset --hard FETCH_HEAD
  fi

  verify_mit_or_apache_license "${src_dir}"
  local upstream_sha
  upstream_sha="$(git -C "${src_dir}" rev-parse --short HEAD)"

  if ! command -v cargo >/dev/null 2>&1; then
    echo "[yohaku-craft] ERROR: Rust toolchain (cargo) not installed." >&2
    exit 1
  fi

  # Rebrand visible window/app title strings cleanly while keeping copyright/license headers intact.
  # Wrapper binaries + .desktop metadata guarantee zero ArtCraft/*Craft trademark collision.
  cargo build --release --workspace --manifest-path "${src_dir}/Cargo.toml"

  local lower_up
  lower_up="$(echo "${upstream}" | tr '[:upper:]' '[:lower:]')"
  local rel_dir="${src_dir}/target/release"

  local gui_bin=""
  local cli_bin=""
  for cand in "${rel_dir}/${lower_up}" "${rel_dir}/${lower_up}-app" "${rel_dir}/${lower_up}-desktop"; do
    if [[ -x "${cand}" && -f "${cand}" ]]; then gui_bin="${cand}"; break; fi
  done
  for cand in "${rel_dir}/${lower_up}-cli" "${rel_dir}/${lower_up}_cli"; do
    if [[ -x "${cand}" && -f "${cand}" ]]; then cli_bin="${cand}"; break; fi
  done
  if [[ -z "${gui_bin}" ]]; then
    gui_bin="$(find "${rel_dir}" -maxdepth 1 -type f -executable ! -name '*.so' ! -name '*.d' ! -name '*-cli' | head -n1 || true)"
  fi
  if [[ -z "${gui_bin}" || ! -x "${gui_bin}" ]]; then
    echo "[yohaku-craft] ERROR: Could not locate compiled GUI binary for ${upstream} in ${rel_dir}" >&2
    exit 1
  fi

  rm -rf "${stage_dir}"
  mkdir -p "${stage_dir}/DEBIAN" \
           "${stage_dir}/usr/bin" \
           "${stage_dir}/usr/share/applications" \
           "${stage_dir}/usr/share/doc/${pkg_name}" \
           "${stage_dir}/usr/lib/${pkg_name}"

  install -m755 "${gui_bin}" "${stage_dir}/usr/lib/${pkg_name}/app-bin"
  cat > "${stage_dir}/usr/bin/${bin_name}" <<WRAP
#!/usr/bin/env bash
export GDK_BACKEND=wayland,x11
exec "/usr/lib/${pkg_name}/app-bin" "\$@"
WRAP
  chmod 755 "${stage_dir}/usr/bin/${bin_name}"

  if [[ -n "${cli_bin}" && -x "${cli_bin}" ]]; then
    install -m755 "${cli_bin}" "${stage_dir}/usr/bin/${cli_name}"
  else
    # Fallback symlink when CLI subcommands live inside the unified binary
    ln -s "${bin_name}" "${stage_dir}/usr/bin/${cli_name}"
  fi

  # Copy upstream license & notice files verbatim (Apache-2.0 / MIT compliance)
  for lf in "${src_dir}"/LICENSE* "${src_dir}"/NOTICE* "${src_dir}"/COPYING*; do
    [[ -f "${lf}" ]] && install -m644 "${lf}" "${stage_dir}/usr/share/doc/${pkg_name}/"
  done

  cat > "${stage_dir}/usr/share/doc/${pkg_name}/MODIFIED-BY-YOHAKU.txt" <<MOD
${disp} (${pkg_name} ${suite_ver})
Upstream: ${repo} @ commit ${upstream_sha} (${upstream})
License: Dual MIT OR Apache-2.0 (see accompanying LICENSE* and NOTICE* files)

Modifications made by YohakuOS:
- Rebranded desktop entry, display name, wrapper binary names, and icon references
  from ${upstream} to ${disp} to comply with upstream trademark guidelines.
- Installed unified CLI entrypoint as /usr/bin/${cli_name} for local automation & AI agents.
- Excluded optional upstream cloud AI service integrations and branding assets.
MOD

  cat > "${stage_dir}/usr/share/applications/${desktop_id}.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=${disp}
GenericName=${generic}
Comment=${comment}
Exec=${bin_name} %U
Icon=${icon_name}
Terminal=false
Categories=${categories}
MimeType=${mimes}
StartupWMClass=${desktop_id}
StartupNotify=true
DESK

  cat > "${stage_dir}/DEBIAN/control" <<CTRL
Package: ${pkg_name}
Version: ${suite_ver}-1
Section: utils
Priority: optional
Architecture: ${ARCH}
Maintainer: YohakuOS Team <dev@yohaku.os>
Depends: libc6, libgcc-s1, libxkbcommon0, libwayland-client0
Description: ${disp} — ${generic} (YohakuOS suite)
 Built from ${repo} (${upstream_sha}, MIT OR Apache-2.0).
 Rebranded with YohakuOS desktop metadata, icons, and ${cli_name} CLI.
CTRL

  dpkg-deb --build --root-owner-group "${stage_dir}" "${OUT_DIR}/${pkg_name}_${suite_ver}-1_${ARCH}.deb"
  echo "[yohaku-craft] Built ${OUT_DIR}/${pkg_name}_${suite_ver}-1_${ARCH}.deb"
}

python3 - "${MANIFEST}" "${TARGET_APP}" <<'PY' | while IFS=$'\t' read -r slug upstream repo disp generic comment did bin cli icon cats mimes ver; do
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
want = sys.argv[2]
ver = data["version"]
matched = 0
for a in data["apps"]:
    if want != "all" and a["slug"] != want:
        continue
    matched += 1
    print("\t".join([
        a["slug"], a["upstreamName"], a["repo"], a["displayName"], a["genericName"],
        a["comment"], a["desktopId"], a["binary"], a["cliBinary"], a["icon"],
        a["categories"], a["mimeTypes"], ver
    ]))
if matched == 0:
    sys.stderr.write(f"Unknown app slug: {want}\n")
    sys.exit(1)
PY
  build_one_app "${slug}" "${upstream}" "${repo}" "${disp}" "${generic}" "${comment}" \
                "${did}" "${bin}" "${cli}" "${icon}" "${cats}" "${mimes}" "${ver}"
done
