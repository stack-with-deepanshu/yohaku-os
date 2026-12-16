# YohakuOS Desktop Environment (`yohaku-os`)

A complete, Wayland-native Linux Desktop Environment for **Ubuntu (24.04 LTS / 25.10 / 26.04)** and **Debian 13 (Trixie)**, fusing the fluid **Caelestia Shell** (Quickshell v0.3.2) aesthetics, **Ryoku**'s unified control-hub + live token theming architecture, and **Cutefish OS**'s Global Menu + polished Qt desktop ergonomics — powered by a **MangoWC (`wlroots` + `scenefx`)** compositor enhanced with **Mutter-style hybrid floating/tiling, edge snapping, touchpad gestures, and workspace overview**.

---

## Core Architecture

```
+-------------------------------------------------------------------------+
|                          YohakuOS Session (Wayland)                       |
|  /usr/share/wayland-sessions/yohaku.desktop  ->  yohaku-session             |
+-------------------------------------------------------------------------+
|                                                                         |
|  1. Compositor: Yohaku-Mango (wlroots + scenefx)                          |
|     - Hybrid Floating + Tiling per workspace (tile/scroller/dwindle/    |
|       grid/monocle + Free Float workspace mode + Mutter edge-snap)      |
|     - Native Workspace Overview (drag & drop across workspaces)         |
|     - org_kde_kwin_appmenu Wayland protocol + mmsg JSON IPC             |
|                                                                         |
|  2. Desktop Shell: Yohaku Shell (Quickshell v0.3.2 / Qt6 QML)             |
|     - Seamless Caelestia Frame (curved inner corners + LeftRail)         |
|     - TopBar (YohakuOS Menu + Cutefish Global Menu + Dynamic Island)     |
|     - Compact Concept Dock + Frosted macOS Launchpad App Drawer           |
|     - Control Center Popup, WlSessionLock screen, Polkit Agent, OSD     |
|                                                                         |
|  3. System & Global Menu Daemon: yohakud (C++20 / Qt6 DBus) + yohaku CLI    |
|     - com.canonical.AppMenu.Registrar + org.yohaku.AppMenu                |
|     - org.yohaku.ThemeEngine (Live Global Token Sync: Shell, Mango,       |
|       GTK3, GTK4/libadwaita, Qt5/Qt6, Foot, Fish, SDDM)                 |
|     - org.yohaku.SystemControl (Displays, Night Light, Btrfs Snapshots)   |
|                                                                         |
|  4. Standalone System Settings: yohaku-settings / yohaku-hub (Qt6 / QML)|
|     - macOS System Settings-style app unifying Control Center, Wallpapers,|
|       Animations & Blur, Windowing, Dock, Network, Bluetooth, Displays,   |
|       Sound, Power & Time Vault                                         |
|                                                                         |
|  5. Micro-Details & System Themes                                       |
|     - Custom Qt6 QProxyStyle plugin (libyohakuqt6.so): custom Sliders,    |
|       Switches, ProgressBars, Scrollbars, Mineral/Moss Palettes         |
|     - GTK3 / GTK4 / libadwaita CSS themes (custom sliders & widgets)    |
|     - Yohaku-Mineral & Yohaku-Moss SVG Icon themes + Yohaku-Cursor + Fonts    |
|       (Ubuntu Sans, Sora, Red Hat Mono) + SDDM Login Theme              |
+-------------------------------------------------------------------------+
```

---

## Directory Layout

| Directory | Purpose |
| :--- | :--- |
| `tokens/` | Single source of truth for **Daylight Mineral** & **Deep Moss** colors, fonts, radii, and motion curves (`yohaku-tokens.json`, `default-settings.json`). |
| `compositor/` | MangoWC C patches (`org_kde_kwin_appmenu`, hybrid float/tile mode, Mutter-like snapping), Yohaku compositor config, and build scripts. |
| `daemon/` | C++20/Qt6 `yohakud` daemon (`AppMenu.Registrar`, `ThemeEngine`, `SystemControl`), `yohaku` CLI, `libyohakuqt6` custom QStyle plugin, and CTest unit tests. |
| `shell/` | Quickshell v0.3.2 QML desktop shell (`shell.qml`, TopBar + GlobalMenu, Dynamic Island, 3-Zone Dock, AppDrawer, LockScreen, Polkit, OSD, Notifications). |
| `settings-hub/` | Unified Qt6/QML Control Hub (`yohaku-hub`) uniting OS settings and shell/WM customization. |
| `themes/` | GTK3/GTK4/libadwaita CSS, Yohaku SVG icon packs, XCursor builder, Fontconfig (`Ubuntu Sans` + `Sora` + `Red Hat Mono`), wallpapers, and SDDM greeter. |
| `session/` | Wayland `.desktop` session entry, `yohaku-session` launcher, systemd user targets/units, `xdg-desktop-portal` config, MIME defaults, Polkit rules. |
| `packaging/` | Debian/Ubuntu `debian/` packaging specs, `install-ubuntu-debian.sh` automated installer, and Docker Ubuntu build/verification harness. |

---

## Quick Start (Ubuntu / Debian)

```bash
git clone https://github.com/stack-with-deepanshu/yohaku-os.git
cd yohaku-os

# Automated setup (builds/installs dependencies, Quickshell v0.3.2, patched MangoWC,
# yohakud, yohaku-settings, themes, SDDM greeter, and Wayland session):
sudo ./packaging/installer/install-ubuntu-debian.sh

# Or build .deb packages:
./packaging/scripts/build-debs.sh

# Or verify C++/Qt6/QML/Packaging in Docker:
./packaging/scripts/verify-in-docker.sh
```

## Keybindings (Default)

| Shortcut | Action |
| :--- | :--- |
| `Super + Space` | Toggle Full App Drawer |
| `Super + Tab` | Workspace Overview (Mutter-style Expose + Drag & Drop) |
| `Super + ,` | Open Unified Control Hub (`yohaku-hub`) |
| `Super + Return` | Open Yohaku Terminal (`foot` + `fish`) |
| `Super + T` | Toggle Daylight Mineral / Deep Moss theme |
| `Super + W` | Toggle Workspace Mode (Hybrid Tile / Free Float) |
| `Alt + \` | Toggle focused window Floating / Tiled |
| `Super + Left/Right/Up` | Snap floating window left/right/maximize (or switch focus) |
| `Super + L` | Lock Screen (`WlSessionLock`) |
| `4-finger swipe Up/Down` | Enter / Leave Workspace Overview |
| `4-finger swipe Left/Right` | Switch Workspaces |
