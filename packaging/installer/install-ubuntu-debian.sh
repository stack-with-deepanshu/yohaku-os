#!/usr/bin/env bash
set -euo pipefail

# YohakuOS Complete Desktop Environment Installer for Ubuntu & Debian
# Supports Ubuntu 24.04 / 25.10 / 26.04 and Debian 13 (Trixie) / Sid.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
NON_INTERACTIVE=0
SKIP_SDDM=0

for arg in "$@"; do
  case "${arg}" in
    --non-interactive|-y) NON_INTERACTIVE=1 ;;
    --skip-sddm) SKIP_SDDM=1 ;;
    *) echo "Unknown option: ${arg}"; exit 1 ;;
  esac
done

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (e.g., sudo $0)"
  exit 1
fi

source /etc/os-release
echo "=========================================="
echo " YohakuOS Desktop Environment Installer"
echo " Target: ${PRETTY_NAME:-Linux}"
echo "=========================================="

if [[ "${ID:-}" == "ubuntu" ]] && [[ -n "${VERSION_ID:-}" ]]; then
  if dpkg --compare-versions "${VERSION_ID}" lt "24.04"; then
    echo "[ERROR] Ubuntu ${VERSION_ID} is too old for Qt6 + wlroots-0.20."
    echo "Please upgrade to Ubuntu 25.10 / 26.04 (recommended) or Debian 13 (Trixie)."
    exit 1
  elif dpkg --compare-versions "${VERSION_ID}" lt "25.04"; then
    echo "[WARN] Ubuntu ${VERSION_ID} detected (Qt 6.4 / libwayland 1.22)."
    echo "       Quickshell will use ppa:avengemedia/danklinux; building MangoWC 0.19+ from source"
    echo "       requires libwayland >= 1.23.1 & libinput >= 1.27.1 (Ubuntu 25.10+/26.04 or Debian 13)."
  fi
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update

# 1. Core Build & Runtime Dependencies
apt-get install -y \
  git cmake ninja-build meson pkg-config build-essential \
  debhelper dpkg-dev curl ca-certificates software-properties-common \
  wayland-protocols libwayland-dev libinput-dev libxkbcommon-dev \
  libdrm-dev libpixman-1-dev libcjson-dev libpcre2-dev libpango1.0-dev libcairo2-dev \
  libgles-dev libegl-dev libxcb1-dev libxcb-icccm4-dev libxcb-randr0-dev \
  libxcb-ewmh-dev libxcb-res0-dev libxcb-errors-dev libxcb-render-util0-dev \
  libxcb-xinput-dev libxcb-composite0-dev liblcms2-dev xwayland \
  libx11-xcb-dev libseat-dev libgbm-dev libdisplay-info-dev libliftoff-dev \
  hwdata libudev-dev libvulkan-dev glslang-tools \
  qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-svg-dev qt6-shadertools-dev \
  qml6-module-qtquick-controls qml6-module-qtquick-layouts \
  pipewire wireplumber network-manager bluez \
  xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr \
  appmenu-gtk3-module foot fish grim slurp wl-clipboard wlr-randr \
  brightnessctl swayidle pulseaudio-utils sound-theme-freedesktop \
  fonts-ubuntu papirus-icon-theme librsvg2-bin x11-apps \
  policykit-1-gnome
for opt_pkg in gnome-sushi fastfetch chafa libchafa0t64 libmagickwand-7.q16-10 qt6ct qt6-gtk-platformtheme systemd-zram-generator earlyoom wvkbd matugen timeshift; do
  apt-get install -y "$opt_pkg" >/dev/null 2>&1 || true
done

if [[ "${SKIP_SDDM}" -eq 0 ]]; then
  apt-get install -y sddm
fi

# 2. Install Quickshell v0.3.2
install_quickshell() {
  if command -v quickshell >/dev/null 2>&1; then
    echo "[yohaku-install] Quickshell already installed: $(quickshell --version || true)"
    return
  fi

  if apt-cache show quickshell >/dev/null 2>&1; then
    apt-get install -y quickshell
    return
  fi

  if [[ "${ID:-}" == "ubuntu" ]] && command -v add-apt-repository >/dev/null 2>&1; then
    if add-apt-repository -y -n ppa:avengemedia/danklinux \
      && apt-get update \
      && apt-cache show quickshell >/dev/null 2>&1; then
      apt-get install -y quickshell
      return
    fi
    echo "[yohaku-install] ppa:avengemedia/danklinux unavailable for ${VERSION_CODENAME:-this Ubuntu release}; removing PPA and building Quickshell v0.3.2 from source."
    add-apt-repository -r -y -n ppa:avengemedia/danklinux || true
    rm -f /etc/apt/sources.list.d/avengemedia*danklinux* || true
    apt-get update || true
  fi

  echo "[yohaku-install] Building Quickshell v0.3.2 from source..."
  apt-get install -y \
    libcli11-dev spirv-tools libunwind-dev libdwarf-dev \
    libpipewire-0.3-dev libdbus-1-dev libjemalloc-dev libpam0g-dev libpolkit-gobject-1-dev \
    qt6-base-private-dev qt6-declarative-private-dev qt6-wayland-private-dev

  local qs_dir="/tmp/yohaku-quickshell-src"
  rm -rf "${qs_dir}"
  git clone --depth 1 --branch v0.3.2 https://github.com/quickshell-mirror/quickshell.git "${qs_dir}"
  cmake -S "${qs_dir}" -B "${qs_dir}/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCRASH_HANDLER=OFF \
    -DDISTRIBUTOR="YohakuOS (Ubuntu/Debian)"
  cmake --build "${qs_dir}/build"
  cmake --install "${qs_dir}/build"
}

install_quickshell

# 3. Build & Install Yohaku-Mango Compositor
bash "${REPO_ROOT}/compositor/scripts/build-compositor.sh"

# 4. Build .deb Packages & Install YohakuOS DE
bash "${REPO_ROOT}/packaging/scripts/build-debs.sh"
if [[ -n "${SUDO_USER:-}" ]]; then
  chown -R "${SUDO_USER}:${SUDO_USER}" "${REPO_ROOT}/dist" || true
  usermod -aG video "${SUDO_USER}" >/dev/null 2>&1 || true
fi
dpkg -i "${REPO_ROOT}"/dist/yohaku-daemon_*.deb \
        "${REPO_ROOT}"/dist/yohaku-hub_*.deb \
        "${REPO_ROOT}"/dist/yohaku-shell_*.deb \
        "${REPO_ROOT}"/dist/yohaku-themes_*.deb \
        "${REPO_ROOT}"/dist/yohaku-session_*.deb \
        "${REPO_ROOT}"/dist/yohaku-desktop_*.deb || apt-get install -f -y

# 5. Build Xcursors & Install Fonts (Sora, Ubuntu Sans, Red Hat Mono, Material Symbols)
bash "${REPO_ROOT}/themes/cursors/build-cursors.sh" /usr/share/icons/Yohaku-Cursor/cursors || true
bash "${REPO_ROOT}/themes/fonts/install-fonts.sh" /usr/share/fonts/truetype/yohaku || true

# 6. Configure SDDM Greeter Theme
if [[ "${SKIP_SDDM}" -eq 0 ]]; then
  bash "${REPO_ROOT}/packaging/installer/enable-yohaku-login.sh" --configure-only
fi

echo "=========================================="
echo " YohakuOS installed successfully!"
echo " Select 'YohakuOS' on your login screen (SDDM/GDM)"
echo " or run 'yohaku doctor' to verify services."
echo "=========================================="
