#!/usr/bin/env bash
set -euo pipefail

# Safely switches display manager to YohakuOS SDDM greeter (or reverts to GDM).
# Usage:
#   sudo ./enable-yohaku-login.sh
#   sudo ./enable-yohaku-login.sh --configure-only
#   sudo ./enable-yohaku-login.sh --revert-gdm

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (e.g., sudo $0)"
  exit 1
fi

REVERT_GDM=0
CONFIGURE_ONLY=0
for arg in "$@"; do
  case "${arg}" in
    --revert-gdm) REVERT_GDM=1 ;;
    --configure-only) CONFIGURE_ONLY=1 ;;
    *) echo "Unknown option: ${arg}"; exit 1 ;;
  esac
done

if [[ "${REVERT_GDM}" -eq 1 ]]; then
  if [[ -x /usr/sbin/gdm3 ]]; then
    echo "/usr/sbin/gdm3" > /etc/X11/default-display-manager
  elif [[ -x /usr/sbin/gdm ]]; then
    echo "/usr/sbin/gdm" > /etc/X11/default-display-manager
  fi
  systemctl disable sddm || true
  systemctl enable gdm || systemctl enable gdm3 || true
  echo "[yohaku-login] Reverted display manager back to GDM. Reboot or restart display-manager to apply."
  exit 0
fi

if [[ "${CONFIGURE_ONLY}" -eq 0 ]]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update
  if command -v debconf-set-selections >/dev/null 2>&1; then
    echo "sddm shared/default-x-display-manager select sddm" | debconf-set-selections
    echo "gdm3 shared/default-x-display-manager select sddm" | debconf-set-selections
  fi
  apt-get install -y sddm qml6-module-qtquick-layouts libqt6svg6
fi

mkdir -p /etc/sddm.conf.d /var/lib/yohaku/greeter
if [[ -d /usr/share/sddm/themes/yohaku-sddm ]]; then
  touch /usr/share/sddm/themes/yohaku-sddm/theme.conf.user
  if getent group sudo >/dev/null 2>&1; then
    chgrp sudo /var/lib/yohaku/greeter /usr/share/sddm/themes/yohaku-sddm/theme.conf.user || true
    chmod 2775 /var/lib/yohaku/greeter || true
    chmod 0664 /usr/share/sddm/themes/yohaku-sddm/theme.conf.user || true
  fi
fi
rm -f /etc/sddm.conf.d/10-yohaku.conf /etc/sddm.conf.d/10-vayu.conf /etc/sddm.conf.d/99-vayu.conf

# Override any pre-existing theme selection (e.g. Layan in /etc/sddm.conf or kde_settings.conf)
for cfg in /etc/sddm.conf /etc/sddm.conf.d/*.conf; do
  [[ -f "${cfg}" ]] || continue
  [[ "${cfg}" == "/etc/sddm.conf.d/99-yohaku.conf" ]] && continue
  if grep -qE '^[[:space:]]*Current=' "${cfg}"; then
    sed -i -E 's|^[[:space:]]*Current=.*|Current=yohaku-sddm|' "${cfg}"
  fi
done

cat > /etc/sddm.conf.d/99-yohaku.conf <<'SDDM'
[Theme]
Current=yohaku-sddm
CursorTheme=Yohaku-Cursor

[General]
DisplayServer=x11
SDDM

if [[ -x /usr/bin/sddm ]]; then
  echo "/usr/bin/sddm" > /etc/X11/default-display-manager
fi

systemctl disable gdm gdm3 >/dev/null 2>&1 || true
systemctl enable --force sddm || {
  ln -sf /usr/lib/systemd/system/sddm.service /etc/systemd/system/display-manager.service
  systemctl daemon-reload
}

echo "[yohaku-login] YohakuOS SDDM login screen enabled (yohaku-sddm)."
echo "Reboot to see YohakuOS SDDM (or revert anytime with: sudo $0 --revert-gdm)."
