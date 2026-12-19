#!/usr/bin/env bash
set -euo pipefail

# YohakuOS System Installer Backend
# Emits structured lines to stdout for yohaku-installer QML progress UI:
#   PROGRESS:<0..100>:<stage>:<human message>
#   ERROR:<message>
# Supports --dry-run to safely simulate every phase without touching any disk.

DISK=""
FULL_NAME=""
USERNAME=""
HOSTNAME_NEW="yohaku-pc"
PASSWORD=""
KEYBOARD="us"
TIMEZONE="UTC"
THEME_MODE="twilight"
AUTOLOGIN=0
OPT_ARTCRAFT=1
OPT_OPENCODE=1
OPT_RUST_TOOLS=1
OPT_FIREFOX=1
OPT_RUSTYFILES=0
OPT_ZED=0
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --disk) DISK="${2:-}"; shift 2 ;;
    --full-name) FULL_NAME="${2:-}"; shift 2 ;;
    --username) USERNAME="${2:-}"; shift 2 ;;
    --hostname) HOSTNAME_NEW="${2:-}"; shift 2 ;;
    --password-stdin) IFS= read -r PASSWORD; shift ;;
    --keyboard) KEYBOARD="${2:-us}"; shift 2 ;;
    --timezone) TIMEZONE="${2:-UTC}"; shift 2 ;;
    --theme) THEME_MODE="${2:-twilight}"; shift 2 ;;
    --autologin) AUTOLOGIN="${2:-0}"; shift 2 ;;
    --opt-artcraft) OPT_ARTCRAFT="${2:-1}"; shift 2 ;;
    --opt-opencode) OPT_OPENCODE="${2:-1}"; shift 2 ;;
    --opt-rust-tools) OPT_RUST_TOOLS="${2:-1}"; shift 2 ;;
    --opt-firefox) OPT_FIREFOX="${2:-1}"; shift 2 ;;
    --opt-rustyfiles) OPT_RUSTYFILES="${2:-0}"; shift 2 ;;
    --opt-zed) OPT_ZED="${2:-0}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      echo "Usage: $0 --disk /dev/sdX --username user --hostname host --password-stdin [--dry-run] ..."
      exit 0
      ;;
    *) echo "ERROR:Unknown argument $1"; exit 1 ;;
  esac
done

emit() {
  echo "PROGRESS:$1:$2:$3"
}

fail() {
  echo "ERROR:$1"
  exit 1
}

if [[ -z "${DISK}" || ! "${DISK}" =~ ^/dev/[a-zA-Z0-9_-]+$ ]]; then
  fail "Invalid target disk path: '${DISK}'"
fi
if [[ -z "${USERNAME}" || ! "${USERNAME}" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
  fail "Invalid Linux username: '${USERNAME}'"
fi
if [[ -z "${HOSTNAME_NEW}" || ! "${HOSTNAME_NEW}" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]]; then
  fail "Invalid hostname: '${HOSTNAME_NEW}'"
fi
if [[ -z "${PASSWORD}" ]]; then
  fail "Password cannot be empty"
fi

if [[ "${DRY_RUN}" -eq 1 ]]; then
  emit 5 "validate" "Validated target ${DISK}, user '${USERNAME}', hostname '${HOSTNAME_NEW}' (Dry-Run)."
  sleep 0.25
  emit 18 "partition" "[Dry-Run] Would write GPT table on ${DISK}: 512M EFI FAT32 + ext4 root."
  sleep 0.25
  emit 42 "unpack" "[Dry-Run] Would extract Live squashfs image into target rootfs."
  sleep 0.25
  emit 64 "configure" "[Dry-Run] Would configure locale, timezone (${TIMEZONE}), keyboard (${KEYBOARD}), user '${USERNAME}', and theme '${THEME_MODE}'."
  sleep 0.25
  emit 80 "apps" "[Dry-Run] Apps selection: artcraft=${OPT_ARTCRAFT}, opencode=${OPT_OPENCODE}, rust=${OPT_RUST_TOOLS}, firefox=${OPT_FIREFOX}, rustyfiles=${OPT_RUSTYFILES}, zed-deferred=${OPT_ZED}."
  sleep 0.25
  emit 94 "bootloader" "[Dry-Run] Would install GRUB (UEFI/BIOS) and regenerate initramfs."
  sleep 0.2
  emit 100 "done" "Dry-run simulation finished cleanly! No disk was modified."
  exit 0
fi

# Real install safety guards (never touch live medium or mounted host root)
if [[ "$(id -u)" -ne 0 ]]; then
  fail "Real installation requires root privileges (pkexec)."
fi
if [[ ! -b "${DISK}" ]]; then
  fail "Target block device does not exist: ${DISK}"
fi

LIVE_SRC_DEV="$(findmnt -n -o SOURCE / /cdrom /run/live/medium 2>/dev/null || true)"
if echo "${LIVE_SRC_DEV}" | grep -qF "${DISK}"; then
  fail "Safety stop: ${DISK} appears to host the active root or live medium."
fi

emit 4 "validate" "Preparing target disk ${DISK}..."
TARGET_ROOT="/mnt/yohaku-install"
mkdir -p "${TARGET_ROOT}"
cleanup() {
  for m in dev/pts dev proc sys run boot/efi ""; do
    if [[ -n "${m}" ]]; then
      umount -lf "${TARGET_ROOT}/${m}" 2>/dev/null || true
    else
      umount -lf "${TARGET_ROOT}" 2>/dev/null || true
    fi
  done
}
trap cleanup EXIT

# Partition naming (nvme0n1p1 vs sda1)
if [[ "${DISK}" =~ (nvme|mmcblk|loop) ]]; then
  EFI_PART="${DISK}p1"
  ROOT_PART="${DISK}p2"
else
  EFI_PART="${DISK}1"
  ROOT_PART="${DISK}2"
fi

emit 12 "partition" "Creating GPT partition table (EFI 512 MiB + ext4 root)..."
wipefs -a "${DISK}"
parted -s "${DISK}" mklabel gpt
parted -s "${DISK}" mkpart ESP fat32 1MiB 513MiB
parted -s "${DISK}" set 1 esp on
parted -s "${DISK}" mkpart primary ext4 513MiB 100%
partprobe "${DISK}" || true
udevadm settle || sleep 2

emit 22 "partition" "Formatting EFI and Root filesystems..."
mkfs.vfat -F32 -n YOHAKU_EFI "${EFI_PART}"
mkfs.ext4 -F -L YOHAKU_ROOT "${ROOT_PART}"

mount "${ROOT_PART}" "${TARGET_ROOT}"
mkdir -p "${TARGET_ROOT}/boot/efi"
mount "${EFI_PART}" "${TARGET_ROOT}/boot/efi"

emit 32 "unpack" "Copying YohakuOS system image onto ${ROOT_PART}..."
SQUASHFS=""
for cand in /cdrom/casper/filesystem.squashfs /run/live/medium/casper/filesystem.squashfs /lib/live/mount/medium/casper/filesystem.squashfs; do
  if [[ -f "${cand}" ]]; then
    SQUASHFS="${cand}"
    break
  fi
done
if [[ -n "${SQUASHFS}" ]]; then
  unsquashfs -f -d "${TARGET_ROOT}" "${SQUASHFS}"
else
  fail "Live squashfs image not found under /cdrom/casper/filesystem.squashfs."
fi

emit 58 "configure" "Binding virtual filesystems and generating /etc/fstab..."
EFI_UUID="$(blkid -s UUID -o value "${EFI_PART}")"
ROOT_UUID="$(blkid -s UUID -o value "${ROOT_PART}")"
cat > "${TARGET_ROOT}/etc/fstab" <<FSTAB
UUID=${ROOT_UUID} / ext4 errors=remount-ro 0 1
UUID=${EFI_UUID} /boot/efi vfat umask=0077 0 1
FSTAB

for dir in dev dev/pts proc sys run; do
  mount --bind "/${dir}" "${TARGET_ROOT}/${dir}"
done

emit 66 "configure" "Configuring hostname, timezone (${TIMEZONE}), keyboard (${KEYBOARD}), and user '${USERNAME}'..."
echo "${HOSTNAME_NEW}" > "${TARGET_ROOT}/etc/hostname"
cat > "${TARGET_ROOT}/etc/hosts" <<HOSTS
127.0.0.1 localhost
127.0.1.1 ${HOSTNAME_NEW}
::1 ip6-localhost ip6-loopback
HOSTS

chroot "${TARGET_ROOT}" ln -sf "/usr/share/zoneinfo/${TIMEZONE}" /etc/localtime
echo "${TIMEZONE}" > "${TARGET_ROOT}/etc/timezone"
cat > "${TARGET_ROOT}/etc/default/keyboard" <<KBD
XKBMODEL="pc105"
XKBLAYOUT="${KEYBOARD}"
XKBVARIANT=""
XKBOPTIONS=""
KBD

# Remove live user if present and create real user account
chroot "${TARGET_ROOT}" bash -c "
  if id -u yohaku >/dev/null 2>&1; then userdel -r yohaku 2>/dev/null || true; fi
  useradd -m -s /usr/bin/fish -G sudo,adm,audio,video,netdev,plugdev,render,input -c '${FULL_NAME}' '${USERNAME}' || \
  useradd -m -s /bin/bash -G sudo,adm,audio,video,netdev,plugdev,render,input -c '${FULL_NAME}' '${USERNAME}'
"
printf '%s:%s\n' "${USERNAME}" "${PASSWORD}" | chroot "${TARGET_ROOT}" chpasswd

# Persist chosen default theme & autologin into SDDM + user settings
mkdir -p "${TARGET_ROOT}/home/${USERNAME}/.config/yohaku"
cat > "${TARGET_ROOT}/home/${USERNAME}/.config/yohaku/settings.json" <<SET
{
  "version": 4,
  "appearance": { "themeMode": "${THEME_MODE}" },
  "windowing": { "keyboardLayout": "${KEYBOARD}" },
  "shell": { "userName": "${FULL_NAME:-$USERNAME}" }
}
SET
chroot "${TARGET_ROOT}" chown -R "${USERNAME}:${USERNAME}" "/home/${USERNAME}/.config"

if [[ "${AUTOLOGIN}" -eq 1 ]]; then
  mkdir -p "${TARGET_ROOT}/etc/sddm.conf.d"
  cat > "${TARGET_ROOT}/etc/sddm.conf.d/98-yohaku-autologin.conf" <<AUTO
[Autologin]
User=${USERNAME}
Session=yohaku
AUTO
fi

if [[ -f "${TARGET_ROOT}/usr/share/sddm/themes/yohaku-sddm/theme.conf.user" ]]; then
  sed -i "s/^themeMode=.*/themeMode=${THEME_MODE}/" "${TARGET_ROOT}/usr/share/sddm/themes/yohaku-sddm/theme.conf.user" || true
fi

emit 78 "apps" "Applying selected app preferences & optional first-boot hooks..."
# Option A for Zed: NEVER copy prebuilt Zed binary from ISO; schedule opt-in user prompt/script!
if [[ "${OPT_ZED}" -eq 1 ]]; then
  mkdir -p "${TARGET_ROOT}/home/${USERNAME}/.config/autostart"
  cat > "${TARGET_ROOT}/home/${USERNAME}/.config/autostart/yohaku-install-zed.desktop" <<ZED
[Desktop Entry]
Type=Application
Name=Install Zed Editor (from zed.dev)
Exec=bash -c 'yohaku install-zed; rm -f "\$HOME/.config/autostart/yohaku-install-zed.desktop"'
Terminal=true
OnlyShowIn=Yohaku;
ZED
  chroot "${TARGET_ROOT}" chown -R "${USERNAME}:${USERNAME}" "/home/${USERNAME}/.config/autostart"
fi

# Strip deselected optional app packages cleanly inside target rootfs if installed in base ISO
if [[ "${OPT_ARTCRAFT}" -eq 0 ]]; then
  chroot "${TARGET_ROOT}" apt-get purge -y yohaku-docs yohaku-slides yohaku-sheets yohaku-pdf yohaku-photo yohaku-film 2>/dev/null || true
fi
if [[ "${OPT_OPENCODE}" -eq 0 ]]; then
  chroot "${TARGET_ROOT}" apt-get purge -y opencode 2>/dev/null || true
fi
if [[ "${OPT_FIREFOX}" -eq 0 ]]; then
  chroot "${TARGET_ROOT}" apt-get purge -y firefox 2>/dev/null || true
fi
if [[ "${OPT_RUSTYFILES}" -eq 0 ]]; then
  chroot "${TARGET_ROOT}" apt-get purge -y rustyfiles 2>/dev/null || true
fi

emit 88 "bootloader" "Installing GRUB bootloader and regenerating initramfs..."
chroot "${TARGET_ROOT}" update-initramfs -u -k all
if [[ -d /sys/firmware/efi ]]; then
  chroot "${TARGET_ROOT}" grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=YohakuOS --recheck
else
  chroot "${TARGET_ROOT}" grub-install --target=i386-pc "${DISK}"
fi
chroot "${TARGET_ROOT}" update-grub

# Remove Live Installer desktop shortcut from installed system
rm -f "${TARGET_ROOT}/home/${USERNAME}/Desktop/install-yohaku.desktop" \
      "${TARGET_ROOT}/etc/skel/Desktop/install-yohaku.desktop"

emit 100 "done" "YohakuOS has been installed to ${DISK}. Ready to reboot!"
