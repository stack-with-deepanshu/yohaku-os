#!/usr/bin/env bash
set -euo pipefail

# YohakuOS Live ISO Builder (Ubuntu 26.04 LTS base, GNOME stripped, YohakuOS patched in)
#
# Licensing guarantees:
# - ArtCraft core 6 apps (if built via --with-artcraft) are rebranded to Yohaku names
#   with upstream MIT/Apache-2.0 LICENSE/NOTICE files preserved.
# - Mozilla Firefox is installed unmodified from official packages.mozilla.org APT repo.
# - OpenCode (MIT) and Rustyard/Rust utilities are installed per apps/bundle/rust-apps.json.
# - Zed Editor is NEVER bundled in the ISO (Option A: user-triggered download from zed.dev).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${REPO_ROOT}/dist"
WORK_DIR="${YOHAKU_ISO_WORKDIR:-/tmp/yohaku-iso-work}"

BASE_ISO=""
WITH_ARTCRAFT=0
WITH_BUNDLE=0
WITH_RUSTYFILES=0
DRY_RUN=0
ISO_VER="1.8.0"
ISO_NAME="yohaku-os-${ISO_VER}-ubuntu26.04-amd64.iso"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base-iso) BASE_ISO="${2:-}"; shift 2 ;;
    --with-artcraft) WITH_ARTCRAFT=1; shift ;;
    --with-bundle) WITH_BUNDLE=1; shift ;;
    --with-rustyfiles) WITH_RUSTYFILES=1; shift ;;
    --work-dir) WORK_DIR="${2:-}"; shift 2 ;;
    --out-dir) OUT_DIR="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      echo "Usage: sudo $0 --base-iso <ubuntu-26.04-desktop-amd64.iso> [--with-artcraft] [--with-bundle] [--with-rustyfiles] [--dry-run]"
      exit 0
      ;;
    *) echo "[yohaku-iso] Unknown option: $1" >&2; exit 1 ;;
  esac
done

read_pkg_list() {
  grep -vE '^\s*(#|$)' "$1" | tr '\n' ' '
}

if [[ "${DRY_RUN}" -eq 1 ]]; then
  echo "[yohaku-iso] [dry-run] Output ISO: ${OUT_DIR}/${ISO_NAME}"
  echo "[yohaku-iso] [dry-run] Base ISO: ${BASE_ISO:-<required for real build>}"
  echo "[yohaku-iso] [dry-run] Would remove GNOME packages: $(read_pkg_list "${SCRIPT_DIR}/config/packages-remove.list")"
  echo "[yohaku-iso] [dry-run] Would install base packages: $(read_pkg_list "${SCRIPT_DIR}/config/packages-add.list")"
  echo "[yohaku-iso] [dry-run] Would configure Mozilla official APT repo (unmodified Firefox .deb, no Snap)"
  echo "[yohaku-iso] [dry-run] Would build/install yohaku-*.deb + MangoWC (0001-0009) + Quickshell + SDDM (yohaku-sddm)"
  echo "[yohaku-iso] [dry-run] Optional ArtCraft 6-app build: ${WITH_ARTCRAFT} | Bundle (OpenCode + Rustyard/CLI): ${WITH_BUNDLE} | RustyFiles: ${WITH_RUSTYFILES}"
  echo "[yohaku-iso] [dry-run] Zed Editor policy: NEVER bundled (Option A — fetched directly from zed.dev on user click)."
  echo "[yohaku-iso] [dry-run] Would pack zstd squashfs + hybrid UEFI/BIOS ISO via xorriso + SHA256SUMS."
  exit 0
fi

if [[ "$(id -u)" -ne 0 ]]; then
  echo "[yohaku-iso] ERROR: Must run as root (chroot, mount, unsquashfs, xorriso)." >&2
  exit 1
fi
if [[ -z "${BASE_ISO}" || ! -f "${BASE_ISO}" ]]; then
  echo "[yohaku-iso] ERROR: Provide an Ubuntu 26.04 LTS desktop ISO via --base-iso <file.iso>" >&2
  exit 1
fi

for tool in unsquashfs mksquashfs xorriso chroot dpkg-deb rsync; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "[yohaku-iso] ERROR: Missing required tool '${tool}'." >&2
    exit 1
  fi
done

mkdir -p "${OUT_DIR}" "${WORK_DIR}/iso" "${WORK_DIR}/squashfs-mnt" "${WORK_DIR}/iso-mnt"
ROOTFS="${WORK_DIR}/edit"
rm -rf "${ROOTFS}" "${WORK_DIR}/iso"
mkdir -p "${WORK_DIR}/iso"

cleanup() {
  for mp in dev/pts proc sys run ""; do
    if [[ -n "${mp}" ]]; then
      umount -lf "${ROOTFS}/${mp}" 2>/dev/null || true
    fi
  done
  umount -lf "${WORK_DIR}/iso-mnt" 2>/dev/null || true
}
trap cleanup EXIT

echo "=== 1. Extracting Ubuntu 26.04 base ISO ==="
mount -o loop,ro "${BASE_ISO}" "${WORK_DIR}/iso-mnt"
rsync -a --exclude=/casper/filesystem.squashfs "${WORK_DIR}/iso-mnt/" "${WORK_DIR}/iso/"
BASE_SQUASH="$(find "${WORK_DIR}/iso-mnt/casper" -maxdepth 1 -name '*.squashfs' | head -n1)"
if [[ -z "${BASE_SQUASH}" ]]; then
  echo "[yohaku-iso] ERROR: No squashfs found under /casper inside ${BASE_ISO}" >&2
  exit 1
fi
unsquashfs -d "${ROOTFS}" "${BASE_SQUASH}"
umount "${WORK_DIR}/iso-mnt"

echo "=== 2. Staging YohakuOS packages, notices & optional app .debs ==="
bash "${REPO_ROOT}/packaging/scripts/build-debs.sh"
if [[ "${WITH_ARTCRAFT}" -eq 1 ]]; then
  bash "${REPO_ROOT}/apps/artcraft/build-yohaku-craft.sh" --all --out-dir "${REPO_ROOT}/dist/apps"
fi
if [[ "${WITH_BUNDLE}" -eq 1 ]]; then
  bash "${REPO_ROOT}/apps/bundle/install-opencode.sh" --download-only "${REPO_ROOT}/dist/apps" || true
  if [[ "${WITH_RUSTYFILES}" -eq 1 ]]; then
    bash "${REPO_ROOT}/apps/bundle/install-rust-apps.sh" --with-rustyfiles --download-only "${REPO_ROOT}/dist/apps" || true
  else
    bash "${REPO_ROOT}/apps/bundle/install-rust-apps.sh" --download-only "${REPO_ROOT}/dist/apps" || true
  fi
fi

mkdir -p "${ROOTFS}/tmp/yohaku-debs" "${ROOTFS}/tmp/yohaku-src"
cp -v "${REPO_ROOT}/dist"/yohaku-*.deb "${ROOTFS}/tmp/yohaku-debs/"
if [[ -d "${REPO_ROOT}/dist/apps" ]]; then
  cp -v "${REPO_ROOT}/dist/apps"/*.deb "${ROOTFS}/tmp/yohaku-debs/" 2>/dev/null || true
fi
cp -a "${REPO_ROOT}/compositor" "${ROOTFS}/tmp/yohaku-src/"
bash "${REPO_ROOT}/apps/bundle/setup-mozilla-apt.sh" "${ROOTFS}"

echo "=== 3. Entering chroot: remove GNOME, install YohakuOS, Firefox & apps ==="
cp -L /etc/resolv.conf "${ROOTFS}/etc/resolv.conf" || true
for dir in dev dev/pts proc sys run; do
  mount --bind "/${dir}" "${ROOTFS}/${dir}"
done

REMOVE_PKGS="$(read_pkg_list "${SCRIPT_DIR}/config/packages-remove.list")"
ADD_PKGS="$(read_pkg_list "${SCRIPT_DIR}/config/packages-add.list")"

chroot "${ROOTFS}" env DEBIAN_FRONTEND=noninteractive bash -s -- "${REMOVE_PKGS}" "${ADD_PKGS}" <<'CHROOT'
set -euo pipefail
REMOVE_PKGS="$1"
ADD_PKGS="$2"

apt-get update
apt-get purge -y ${REMOVE_PKGS} || true
apt-get autoremove -y || true
apt-get install -y --no-install-recommends ${ADD_PKGS} firefox

# Build & install patched MangoWC compositor (0001-0009)
if [ -x /tmp/yohaku-src/compositor/scripts/build-compositor.sh ]; then
  bash /tmp/yohaku-src/compositor/scripts/build-compositor.sh || true
fi

# Install YohakuOS DE + bundled app .debs
apt-get install -y /tmp/yohaku-debs/*.deb || (dpkg -i /tmp/yohaku-debs/*.deb || true; apt-get install -f -y)

# Configure SDDM as default display manager with yohaku-sddm theme + live autologin
mkdir -p /etc/sddm.conf.d
cat > /etc/sddm.conf.d/99-yohaku.conf <<'SDDM'
[Theme]
Current=yohaku-sddm

[Autologin]
User=yohaku
Session=yohaku
SDDM
systemctl enable sddm.service || true
systemctl set-default graphical.target || true

# Create live user & place Install YohakuOS desktop launcher
if ! id -u yohaku >/dev/null 2>&1; then
  useradd -m -s /usr/bin/fish -G sudo,adm,audio,video,netdev,plugdev,render,input yohaku || \
  useradd -m -s /bin/bash -G sudo,adm,audio,video,netdev,plugdev,render,input yohaku
  passwd -d yohaku || true
fi
mkdir -p /home/yohaku/Desktop /etc/skel/Desktop
cp -f /usr/share/applications/yohaku-installer.desktop /home/yohaku/Desktop/install-yohaku.desktop
cp -f /usr/share/applications/yohaku-installer.desktop /etc/skel/Desktop/install-yohaku.desktop
chmod +x /home/yohaku/Desktop/install-yohaku.desktop /etc/skel/Desktop/install-yohaku.desktop
chown -R yohaku:yohaku /home/yohaku

# Hard compliance check: ensure NO prebuilt Zed binary was accidentally baked into ISO
if [ -e /usr/bin/zed ] || [ -e /usr/local/bin/zed ] || [ -e /home/yohaku/.local/bin/zed ]; then
  echo "[yohaku-iso] ERROR: Zed binary detected inside ISO rootfs! Violates Option A (zero redistribution)." >&2
  exit 1
fi

apt-get clean
rm -rf /tmp/yohaku-debs /tmp/yohaku-src /var/lib/apt/lists/*
CHROOT

for dir in dev/pts proc sys run dev; do
  umount -lf "${ROOTFS}/${dir}" 2>/dev/null || true
done

echo "=== 4. Rebuilding squashfs (zstd) & GRUB ISO ==="
mkdir -p "${WORK_DIR}/iso/casper" "${WORK_DIR}/iso/boot/grub"
cp -f "${SCRIPT_DIR}/config/grub.cfg" "${WORK_DIR}/iso/boot/grub/grub.cfg"

chroot "${ROOTFS}" dpkg-query -W --showformat='${Package} ${Version}\n' > "${WORK_DIR}/iso/casper/filesystem.manifest"
du -sx --block-size=1 "${ROOTFS}" | cut -f1 > "${WORK_DIR}/iso/casper/filesystem.size"
mksquashfs "${ROOTFS}" "${WORK_DIR}/iso/casper/filesystem.squashfs" -comp zstd -Xcompression-level 15 -noappend

(cd "${WORK_DIR}/iso" && find . -type f ! -name SHA256SUMS -print0 | xargs -0 sha256sum > SHA256SUMS)

if [[ -f "${WORK_DIR}/iso/boot/grub/efi.img" ]]; then
  xorriso -as mkisofs \
    -iso-level 3 \
    -full-iso9660-filenames \
    -volid "YOHAKUOS_1_8" \
    -eltorito-alt-boot \
    -e boot/grub/efi.img \
    -no-emul-boot \
    -isohybrid-gpt-basdat \
    -output "${OUT_DIR}/${ISO_NAME}" \
    "${WORK_DIR}/iso"
elif command -v grub-mkrescue >/dev/null 2>&1; then
  grub-mkrescue -o "${OUT_DIR}/${ISO_NAME}" "${WORK_DIR}/iso" -- -volid "YOHAKUOS_1_8"
else
  xorriso -as mkisofs \
    -iso-level 3 \
    -full-iso9660-filenames \
    -volid "YOHAKUOS_1_8" \
    -output "${OUT_DIR}/${ISO_NAME}" \
    "${WORK_DIR}/iso"
fi

(cd "${OUT_DIR}" && sha256sum "${ISO_NAME}" > "${ISO_NAME}.sha256")
echo "[yohaku-iso] SUCCESS: ${OUT_DIR}/${ISO_NAME}"
