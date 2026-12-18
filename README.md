<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="themes/brand/logos/yohaku-logo-fullcolor.png">
    <img src="themes/brand/logos/yohaku-logo-fullcolor-light.png" alt="YohakuOS — 余白 Wayland Desktop Environment" width="420">
  </picture>
</p>

<p align="center"><sub><em>Yohaku (余白) — the craft of intentional negative space, built into a Wayland desktop.</em></sub></p>

<h1 align="center">YohakuOS</h1>

<p align="center"><strong>A complete, Wayland-native Linux Desktop Environment powered by MangoWC, Quickshell, and Global Token Sync.</strong></p>

<p align="center">
  <a href="#quick-start"><img src="https://img.shields.io/badge/Ubuntu%2024.04%2B%20%7C%20Debian%2013-Quick%20Start-00652C?style=for-the-badge" alt="Ubuntu & Debian Quick Start"></a>
</p>

<p align="center">
  <a href="#visual-identity--4k-wallpapers">Gallery</a> &nbsp;·&nbsp;
  <a href="#quick-start">Quick Start</a> &nbsp;·&nbsp;
  <a href="#one-token-source-every-toolkit-in-sync">Token Sync</a> &nbsp;·&nbsp;
  <a href="#how-it-works">How It Works</a> &nbsp;·&nbsp;
  <a href="#architecture">Architecture</a> &nbsp;·&nbsp;
  <a href="#components--capabilities">Components</a> &nbsp;·&nbsp;
  <a href="#design-system--token-profiles">Design System</a> &nbsp;·&nbsp;
  <a href="#keybindings--trackpad-gestures">Keybindings</a>
</p>

<p align="center">
  <a href="packaging/debian/copyright"><img src="https://img.shields.io/badge/license-MIT-00652C.svg" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/release-v1.5.0-1a1533.svg" alt="Release v1.5.0">
  <img src="https://img.shields.io/badge/display-Wayland%20Native-642ab5.svg" alt="Wayland Native">
</p>

<p align="center"><strong>Core Stack</strong></p>

<p align="center">
  <a href="#components--capabilities"><img src="https://img.shields.io/badge/Compositor-MangoWC%20%2B%20SceneFX-1a1533?style=for-the-badge" alt="MangoWC + SceneFX"></a>
  <a href="#components--capabilities"><img src="https://img.shields.io/badge/Shell-Quickshell%20v0.3.2-00652C?style=for-the-badge" alt="Quickshell v0.3.2"></a>
  <a href="#components--capabilities"><img src="https://img.shields.io/badge/Daemon%20%26%20Hub-Qt6%20%2F%20C%2B%2B20-41CD52?style=for-the-badge&logo=qt&logoColor=white" alt="Qt6 / C++20"></a>
  <a href="https://github.com/stack-with-deepanshu/yohaku-os/issues"><img src="https://img.shields.io/badge/Issues-GitHub-0b1220?style=for-the-badge&logo=github&logoColor=white" alt="GitHub Issues"></a>
</p>

---

Turn Ubuntu or Debian into a unified, Wayland-native desktop where every pixel speaks one visual language. **YohakuOS** (`yohaku-os`) fuses the fluid framed chrome of **Caelestia Shell** (Quickshell v0.3.2), the live single-token architecture of **Ryoku**, the **Global Menu** ergonomics of **Cutefish OS**, and a patched **MangoWC (`wlroots-0.20` + `scenefx-0.5`)** compositor featuring hybrid tiling/floating modes, Mutter-style edge snapping, trackpad gestures, and an Expose workspace overview.

The fastest way to try it is with the automated installer on Ubuntu or Debian (`sudo ./packaging/installer/install-ubuntu-debian.sh`), or by building clean `.deb` packages via [Quick Start](#quick-start).

## Visual Identity & 4K Wallpapers

Every theme packs curated **4K (`3840 × 2160`) artwork**, lightweight SVG sculptural backdrops, modular brand marks, and squircle OS icons under [`themes/`](themes/).

<table>
  <tr>
    <td align="center" valign="top" width="33%"><strong>Sakura Moonrise</strong><br><img src="themes/wallpapers/yohaku-sakura-moonrise.png" alt="YohakuOS Sakura Moonrise 4K Wallpaper" width="100%"></td>
    <td align="center" valign="top" width="33%"><strong>Fuji Horizon</strong><br><img src="themes/wallpapers/yohaku-fuji-horizon.png" alt="YohakuOS Fuji Horizon 4K Wallpaper" width="100%"></td>
    <td align="center" valign="top" width="33%"><strong>Fuji Dusk</strong><br><img src="themes/wallpapers/yohaku-fuji-dusk.png" alt="YohakuOS Fuji Dusk 4K Wallpaper" width="100%"></td>
  </tr>
  <tr>
    <td align="center" valign="top" width="33%"><strong>Sakura Dawn</strong><br><img src="themes/wallpapers/yohaku-sakura-dawn.png" alt="YohakuOS Sakura Dawn 4K Wallpaper" width="100%"></td>
    <td align="center" valign="top" width="33%"><strong>Sakura Pine Peaks</strong><br><img src="themes/wallpapers/yohaku-sakura-pine-peaks.png" alt="YohakuOS Sakura Pine Peaks 4K Wallpaper" width="100%"></td>
    <td align="center" valign="top" width="33%"><strong>Dusk Waves (Pure Vector)</strong><br><img src="themes/wallpapers/yohaku-dusk-waves.png" alt="YohakuOS Dusk Waves 4K Wallpaper" width="100%"></td>
  </tr>
</table>

Alongside the 4K scenes above, YohakuOS ships four resolution-independent SVG sculptural wallpapers ([`mineral-sculptural.svg`](themes/wallpapers/mineral-sculptural.svg), [`moss-sculptural.svg`](themes/wallpapers/moss-sculptural.svg), [`alpine-mist.svg`](themes/wallpapers/alpine-mist.svg), [`emerald-aurora.svg`](themes/wallpapers/emerald-aurora.svg)) plus a full logo and squircle icon suite:

<table>
  <tr>
    <td align="center" valign="top" width="25%"><strong>Scenic</strong><br><img src="themes/brand/icons/yohaku-icon-scenic.png" alt="YohakuOS Scenic Squircle Icon" width="160"></td>
    <td align="center" valign="top" width="25%"><strong>Daylight Mineral</strong><br><img src="themes/brand/icons/yohaku-icon-mineral.png" alt="YohakuOS Daylight Mineral Icon" width="160"></td>
    <td align="center" valign="top" width="25%"><strong>Deep Moss</strong><br><img src="themes/brand/icons/yohaku-icon-moss.png" alt="YohakuOS Deep Moss Icon" width="160"></td>
    <td align="center" valign="top" width="25%"><strong>Midnight Glass</strong><br><img src="themes/brand/icons/yohaku-icon-glass.png" alt="YohakuOS Midnight Glass Icon" width="160"></td>
  </tr>
</table>

<p align="center">
  Explore pure-vector SVGs (full-color, twilight emblem, monochrome, and minimal outline) in <a href="themes/brand/logos/"><code>themes/brand/logos/</code></a> and <a href="themes/brand/icons/"><code>themes/brand/icons/</code></a>.
</p>

---

## One Token Source. Every Toolkit In Sync.

Most Linux desktops leave you editing separate configs for your compositor, panel, GTK theme, Qt apps, and terminal. **YohakuOS treats appearance as a single transactional state** driven from [`tokens/yohaku-tokens.json`](tokens/yohaku-tokens.json) and [`tokens/default-settings.json`](tokens/default-settings.json).

Switch once via **`Super + T`**, the **Unified Control Hub**, or the CLI — and `yohakud` (`TokenSync`) writes every downstream target atomically and reloads the compositor live:

1. **Quickshell Shell** → `~/.config/yohaku/shell-tokens.json` (bezel, TopBar, Dock, App Drawer, LockScreen, OSD)
2. **Yohaku-Mango Compositor** → `~/.config/mango/yohaku-theme.conf` + live `mmsg dispatch reload_config`
3. **GTK 3 & GTK 4 / libadwaita** → `~/.config/gtk-3.0/gtk.css`, `~/.config/gtk-4.0/gtk.css`, and `gsettings` (`color-scheme`, icons, cursor, fonts)
4. **Qt 5 & Qt 6 + Custom Style** → `~/.config/yohaku/qt-palette.json`, `qt6ct.conf`, `qt5ct.conf`, powered by `libyohakuqt6.so` (`YohakuProxyStyle`)
5. **Foot Terminal, Fish Shell & Fastfetch** → `~/.config/foot/yohaku.ini`, `~/.config/fish/conf.d/yohaku.fish`, & `~/.config/fastfetch/config.jsonc` (crispy Sixel/Chafa/ASCII Yohaku logo via `fastfetch` / `yohaku fetch`)
6. **Wayland ScreenCast Portal** → `~/.config/xdg-desktop-portal-wlr/config` (`chooser_type=dmenu`, `yohaku-screencast-picker`)

```bash
yohaku theme mineral            # Switch the entire DE to Daylight Mineral (Light)
yohaku theme moss               # Switch the entire DE to Deep Moss (Dark)
yohaku theme toggle             # Instant Mineral <-> Moss flip across all toolkits
yohaku theme wallpaper <path>   # Set wallpaper & extract palette when matugen is installed
```

Works consistently across native Qt6 apps, GTK4/libadwaita apps, `foot` + `fish`, Wayland layers, and the `yohaku-sddm` login greeter.

---

## Hybrid Floating + Tiling, Done Properly

YohakuOS ships a custom-patched **MangoWC (`wlroots-0.20` + `scenefx-0.5`)** compositor built for users who want keyboard-driven tiling speed *and* intuitive mouse/trackpad polish:

- **Per-Workspace Hybrid Modes (`Super + W`)** — Flip cleanly between **Hybrid Tiling** (`tile`, `dwindle`, `scroller`, `grid`, `monocle`) and **Free Float** mode per workspace, or toggle a single window with `Alt + \`.
- **Six Pre-Configured Workspaces** — Out of the box, workspaces tune themselves by workflow: **1: Focus** (`tile`), **2: Code** (`dwindle`), **3: Media** (`scroller`), **4: Design** (`tile`, `open_as_floating:1`), **5: Docs** (`tile`), and **6: Lab** (`grid`).
- **Mutter-Style Ergonomics** — Edge-snap floating windows within `28px`, resize with `Super + Left/Right Click`, use **3- and 4-finger trackpad gestures**, and open the native **Workspace Overview (`Super + Tab`)** to drag and drop windows across tags.
- **Smart Decorations & Wayland Global Menu** — Floating server-side titlebars (`floating_titlebar=1`) render native Minimize / Maximize / Close controls where needed while respecting CSD on Firefox, Chromium/Chrome/Brave, Vivaldi, GNOME apps, and Ghostty — paired with `org_kde_kwin_appmenu` (`0001-yohaku-appmenu-protocol.patch`) so active application menus stream directly into the Top Bar.

---

## Quick Start

### Prerequisites

- **Ubuntu 25.10 / 26.04** *(recommended)* or **Debian 13 (Trixie) / Sid**
  > *Ubuntu 24.04 LTS note:* The installer runs on `24.04+`, installs Quickshell via `ppa:avengemedia/danklinux` where available, and notes that building MangoWC `0.19+` from source expects `libwayland >= 1.23.1` & `libinput >= 1.27.1` (`25.10+` / Debian `13`).
- **Wayland GPU driver** with EGL / DRM / GBM support (`wlroots-0.20` + `scenefx-0.5`)
- **Build tooling & Qt6** (`cmake >= 3.22`, `ninja-build`, `meson`, `qt6-base-dev`, `qt6-declarative-dev`, `qt6-wayland-dev` — automatically installed by the setup script)

### 1. Automated Full Installation (Ubuntu / Debian)

```bash
git clone https://github.com/stack-with-deepanshu/yohaku-os.git
cd yohaku-os

# Builds & installs dependencies, Quickshell v0.3.2, patched Yohaku-Mango,
# yohakud, yohaku CLI, yohaku-hub, themes, Xcursors, fonts, and SDDM greeter:
sudo ./packaging/installer/install-ubuntu-debian.sh
```

Useful installer flags:
```bash
sudo ./packaging/installer/install-ubuntu-debian.sh --non-interactive --skip-sddm
```

After installation, select **YohakuOS** on your login screen (SDDM / GDM) — or run `yohaku doctor` to verify compositor, shell, daemon, and helper binaries.

### 2. Build Modular `.deb` Packages

```bash
./packaging/scripts/build-debs.sh
# Outputs 6 .deb packages into ./dist/:
# yohaku-daemon, yohaku-hub, yohaku-shell, yohaku-themes, yohaku-session, yohaku-desktop
```

### 3. Essential `yohaku` CLI Commands

```bash
yohaku status                   # Inspect active DE mode, compositor, theme & fonts
yohaku fetch                    # Crisp theme-synced Fastfetch (Sixel in Foot, Chafa/ASCII fallback)
yohaku welcome                  # Launch First-Boot Welcome & Onboarding Wizard
yohaku sound <login|screenshot|volume|notify|test>
yohaku doctor                   # Verify mango, mmsg, quickshell, yohakud, yohaku-hub & tools
yohaku mode <hybrid|float|toggle>
yohaku layout <tile|scroller|dwindle|grid|monocle>
yohaku settings                 # Launch Unified Control Hub (yohaku-hub)
yohaku drawer                   # Toggle Full App Drawer
yohaku overview                 # Toggle Mutter-style Workspace Overview
yohaku lock                     # Lock Wayland session (WlSessionLock)
yohaku snapshot [list|create <desc>]
```

---

## Why YohakuOS?

Most Wayland setups leave you stitching together a tiling WM, an unstyled panel, half-broken GTK/Qt themes, and scattered config files. YohakuOS is engineered as one cohesive desktop environment:

- **One token contract across the entire OS** — [`tokens/yohaku-tokens.json`](tokens/yohaku-tokens.json) keeps Shell QML, MangoWC colors/radii/curves, GTK3/GTK4/libadwaita CSS, Qt6 QProxyStyle widgets, Foot, Fish, and SDDM visually locked together.
- **Native Wayland Global Menu** — Combines a custom `org_kde_kwin_appmenu` compositor patch (`0001`), `appmenu-gtk3-module`, `DBusMenuParser`, and `com.canonical.AppMenu.Registrar` inside `yohakud` so the Top Bar displays live **File / Edit / View** menus with mnemonic cleanup.
- **macOS-grade Unified Control Hub (`yohaku-hub`)** — Replaces split OS-vs-WM settings panels with a single native Qt6/QML app (`System Settings`) spanning Appearance, SceneFX Animations/Blur, Dock/TopBar, MangoWC Windowing, Wi-Fi/Bluetooth, PipeWire Audio/Displays, Night Light, and Time Vault snapshots.
- **Cutefish + Caelestia Surface Ergonomics** — Combines a `36px` Morphing Top Bar (Global Menu + Dynamic Island MPRIS/clock pill + status trigger) with a framed `46px` Left Rail workspace switcher, `8px` Caelestia outer bezel, 3-zone Futuristic Dock, and blurred Launchpad App Drawer.
- **Hardware-accelerated SceneFX Compositing** — 3-pass layered blur (`blur_params_num_passes=3`), `16px` rounded corners, calibrated elevation shadows, and spring/ease motion timings (`260ms` surface enter, `180ms` dock lift, `120ms` state transitions).
- **Clean System Integration & `.deb` Packaging** — Ships native systemd user services (`yohaku-session.target`, `yohakud.service`, `yohaku-shell.service`), XDG portals, MIME defaults, Polkit agent/rules, and reproducible Docker build checks.

---

## How It Works

```
Login Manager (yohaku-sddm / GDM)
 |  /usr/share/wayland-sessions/yohaku.desktop
 v
Session Bootstrap (session/yohaku-session)
 |  exports XDG_CURRENT_DESKTOP="Yohaku:wlroots:mango", QT_STYLE_OVERRIDE="yohaku",
 |  GTK_MODULES="appmenu-gtk-module"; migrates defaults & runs `yohaku sync-initial`
 v
Compositor (Yohaku-Mango: wlroots-0.20 + scenefx-0.5)
 |  loads /etc/xdg or ~/.config/mango/config.conf + live yohaku-theme.conf
 |  launches systemd user target -> yohakud.service + yohaku-shell.service
 v
+------------------------------------------------------------------------------+
| Runtime Control Plane                                                        |
|                                                                              |
|  yohakud (org.yohaku.Daemon + com.canonical.AppMenu.Registrar)               |
|   ├── Watches Mango IPC (`mmsg`) + active DBusMenu -> TopBar Global Menu     |
|   ├── TokenSync writes Shell/Mango/GTK/Qt/Foot/Fish -> `mmsg reload_config`  |
|   └── SystemControl drives wlr-randr displays, wlsunset Night Light, Btrfs   |
|                                                                              |
|  Yohaku Shell (Quickshell v0.3.2) <── IPC / JSON ──> yohaku-hub (Qt6 App)   |
+------------------------------------------------------------------------------+
```

---

## Architecture

```
yohaku-os/
├── tokens/                  # Single source of truth for palette, fonts, radii & motion
│   ├── yohaku-tokens.json   # Daylight Mineral & Deep Moss hex palettes + motion curves
│   └── default-settings.json# Default DE schema (appearance, windowing, shell, power)
│
├── compositor/              # Yohaku-Mango compositor build & patches
│   ├── patches/             # 0001 appmenu protocol, 0002 hybrid float/overview, 0003 titlebars
│   ├── config/              # mango.conf (rules, gestures, binds) + yohaku-theme.default.conf
│   └── scripts/             # apply-patches.sh + build-compositor.sh (wlroots 0.20.2 + scenefx 0.5)
│
├── daemon/                  # C++20 / Qt6 core services & tests
│   ├── src/yohakud/         # yohakud binary (YohakuDaemon + AppMenuRegistrar on D-Bus)
│   ├── src/cli/             # `yohaku` CLI (status, theme, mode, layout, doctor, snapshot)
│   ├── src/common/          # SettingsStore, TokenSync, DBusMenuParser
│   ├── src/qtstyle/         # libyohakuqt6.so QProxyStyle plugin (sliders, switches, palettes)
│   └── tests/               # Qt6 Test / CTest unit tests (`yohaku_common_tests`)
│
├── shell/                   # Quickshell v0.3.2 QML desktop shell (`shell.qml`)
│   ├── components/          # TopBar, LeftRail, CaelestiaFrame, Dock, AppDrawer, LockScreen, OSD...
│   ├── components/widgets/  # YohakuChip, YohakuGlyph, YohakuSlider, YohakuSwitch
│   └── services/            # Theme, ShellState, MangoIpc, GlobalMenuService
│
├── settings-hub/            # Unified Control Hub (`yohaku-hub` C++ / Qt6 / QML app)
│   ├── src/                 # HubBackend (D-Bus, NetworkManager, BlueZ, PipeWire, wlr-randr bridge)
│   └── qml/pages/           # 9 pages: Overview, ControlCenter, Appearance, Animations, Dock, Windowing...
│
├── themes/                  # Visual identity, toolkits & media assets
│   ├── gtk/                 # generate-gtk-themes.py + Yohaku-Mineral / Yohaku-Moss
│   ├── icons/ & cursors/    # SVG icon packs + Yohaku-Cursor XCursor builder
│   ├── fonts/               # 60-yohaku-fonts.conf + Sora / Ubuntu Sans / Red Hat Mono installer
│   ├── sddm/                # yohaku-sddm QML greeter synced to theme mode
│   └── wallpapers/ & brand/ # 6x 4K PNG artworks, 4x SVG wallpapers, vector logos & squircle icons
│
├── session/                 # Wayland `.desktop`, launcher, systemd user units, portals, MIME & Polkit
└── packaging/               # Debian specs (`6` packages), Ubuntu/Debian installer & Docker CI verifier
```

### Three-Layer Architecture

```
Layer 1: tokens/                        "What looks right" — colors, fonts, radii, timing curves
Layer 2: daemon/ + compositor/          "How it runs"    — D-Bus state, TokenSync, Qt QStyle, MangoWC IPC
Layer 3: shell/ + settings-hub/ + themes/ "How it feels" — Quickshell surfaces, Control Hub, GTK/Icons/SDDM
```

---

## Components & Capabilities

<details>
<summary><strong>Compositor & Patches — Yohaku-Mango (wlroots 0.20.2 + SceneFX 0.5)</strong></summary>

Built automatically by [`compositor/scripts/build-compositor.sh`](compositor/scripts/build-compositor.sh), upstream `mangowm/mango` receives three YohakuOS patches:

| Component / Patch | What It Adds |
|---|---|
| [`0001-yohaku-appmenu-protocol.patch`](compositor/patches/0001-yohaku-appmenu-protocol.patch) | Implements KDE's `org_kde_kwin_appmenu_manager` Wayland protocol (`protocols/appmenu.xml`) so native Wayland windows announce `(service_name, object_path)` directly to `yohakud`. |
| [`0002-yohaku-hybrid-float-tile-overview.patch`](compositor/patches/0002-yohaku-hybrid-float-tile-overview.patch) | Adds `set_workspace_mode` (Hybrid Tile vs Free Float), `snap_client` (`left`, `right`, `maximize`, `center`), and Mutter-style Workspace Overview window dragging. |
| [`0003-yohaku-floating-titlebar.patch`](compositor/patches/0003-yohaku-floating-titlebar.patch) | Adds `floating_titlebar=1` server-side decoration bars with hoverable Minimize / Maximize / Close buttons while honoring `allow_csd:1` for CSD browsers/apps. |
| [`mango.conf`](compositor/config/mango.conf) | Configures 3-pass SceneFX blur (`blur_params_num_passes=3`), `16px` window radii, `260ms` open / `160ms` close animations, 6 workspace layout rules, and auto-reloaded `yohaku-theme.conf`. |

</details>

<details>
<summary><strong>Desktop Shell — Yohaku Shell (Quickshell v0.3.2 / Qt6 QML)</strong></summary>

Per-monitor Wayland Layer Shell surfaces & global modals defined in [`shell/shell.qml`](shell/shell.qml):

| Component / Service | Role |
|---|---|
| `TopBar.qml` | `36px` seamless top bar combining YohakuOS Menu, **Cutefish-style Global Menu**, active app actions, **Dynamic Island** (MPRIS / clock / workspace pill), and Control Center trigger. |
| `LeftRail.qml` & `CaelestiaFrame.qml` | `46px` vertical workspace rail + `8px` outer bezel frame creating Caelestia-inspired inner curved monitor corners. |
| `Dock.qml` | 3-zone Futuristic Bottom Dock with pinned launchers, running app indicators, zoom-lift hover, and trash/drawer triggers. |
| `AppDrawer.qml` | Blurred macOS Launchpad-style full-screen launcher (`Super + Space`). |
| `ControlPopup.qml` & `NotificationCenter.qml` | Quick toggles (Wi-Fi, Bluetooth, Volume, Brightness, Mineral/Moss theme, Hybrid/Float mode) and grouped notification drawer. |
| `LockScreen.qml`, `PolkitDialog.qml`, `OsdOverlay.qml`, `PowerMenu.qml` | Native `WlSessionLock` screen, Polkit authentication prompt, pill OSD slider feedback, and session power overlay. |
| **QML Services** | `Theme.qml`, `ShellState.qml`, `MangoIpc.qml`, `GlobalMenuService.qml` |
| **IPC Endpoint (`qs ipc call yohaku`)** | `toggleDrawer`, `toggleControlCenter`, `toggleNotifications`, `togglePowerMenu`, `lock`, `showOsd(iconName, label, value)` |

</details>

<details>
<summary><strong>System Daemon, CLI & Custom QStyle — yohakud, yohaku CLI & libyohakuqt6.so</strong></summary>

Built in C++20 with Qt6 (`Core`, `Gui`, `Widgets`, `DBus`) from [`daemon/CMakeLists.txt`](daemon/CMakeLists.txt):

| Artifact | Purpose |
|---|---|
| `yohakud` | Exposes `org.yohaku.Daemon` (`/org/yohaku/Daemon`) and `com.canonical.AppMenu.Registrar` on the session D-Bus; streams focused MangoWC window + DBusMenu layout JSON, syncs theme tokens, drives `wlr-randr`, `wlsunset` Night Light, power profiles, and `timeshift` Btrfs snapshots. |
| `yohaku` CLI | Terminal companion for `status`, `doctor`, `theme`, `mode`, `layout`, `settings`, `drawer`, `overview`, `lock`, `snapshot`, and `sync-initial`. |
| `libyohakuqt6.so` | Custom Qt6 `QProxyStyle` plugin (`QT_STYLE_OVERRIDE=yohaku`) styling pill sliders, rounded checkboxes/radios, crisp pill buttons, overlay scrollbars, and live Mineral/Moss `QPalette` roles. |
| `yohaku_common` | Shared library housing `SettingsStore`, atomic `TokenSync`, and `DBusMenuParser`. |

</details>

<details>
<summary><strong>Unified Control Hub — yohaku-hub (System Settings)</strong></summary>

A single standalone Qt6/QML application (`1020 × 680`, searchable sidebar, [`settings-hub/qml/Main.qml`](settings-hub/qml/Main.qml)) uniting OS hardware controls with compositor and shell customization:

| Section | QML Pages Included |
|---|---|
| **Control Center** | `ControlCenterPage.qml` & `OverviewPage.qml` — live quick controls + 60-second interactive desktop tour & system telemetry |
| **Appearance & Wallpaper** | `AppearancePage.qml` — Daylight Mineral / Deep Moss mode, custom accent color, live wallpaper browser, `matugen` extraction, fonts & icon packs |
| **Animations & Effects** | `AnimationsPage.qml` — SceneFX blur passes/radius, drop shadows, corner radius (`border_radius`), open/close zoom & animation speed scale |
| **Desktop, Dock & Menu** | `ShellDockPage.qml` — Dock position/auto-hide/icon size, TopBar Global Menu, Dynamic Island, greeting banner & workspace names |
| **Windowing & Trackpad** | `WindowingPage.qml` — Hybrid Tile vs Free Float, tiling layout (`tile`, `scroller`, `dwindle`, `grid`, `monocle`), inner/outer gaps, snapping distance, natural scroll & tap-to-click |
| **Network & Bluetooth** | `NetworkBluetoothPage.qml` — Wi-Fi scanning/connection via NetworkManager & Bluetooth pairing via BlueZ |
| **Sound & Displays** | `SoundDisplayPage.qml` — PipeWire/WirePlumber volume control, monitor resolution/scale/transform (`wlr-randr`), and Night Light Kelvin curve |
| **Power, Vault & About** | `PowerVaultPage.qml` — Power profiles, lock/suspend timers, and `timeshift` Btrfs snapshot creation & restore |

</details>

<details>
<summary><strong>Themes, Icons, Cursors, Typography & SDDM Greeter</strong></summary>

- **GTK 3 / GTK 4 / libadwaita**: Static & dynamically synced CSS (`themes/gtk/generate-gtk-themes.py`) for both **Yohaku-Mineral** and **Yohaku-Moss**.
- **SVG Icon Packs & Cursors**: Dedicated [`themes/icons/Yohaku-Mineral`](themes/icons/Yohaku-Mineral) and [`themes/icons/Yohaku-Moss`](themes/icons/Yohaku-Moss) icon themes + custom XCursor generator ([`themes/cursors/build-cursors.sh`](themes/cursors/build-cursors.sh)) building **Yohaku-Cursor**.
- **Typography**: Fontconfig rules ([`themes/fonts/60-yohaku-fonts.conf`](themes/fonts/60-yohaku-fonts.conf)) mapping `sans-serif` → **Sora**, `system-ui` → **Ubuntu Sans**, and `monospace` → **Red Hat Mono** with `hintslight` subpixel antialiasing.
- **SDDM Greeter**: QML login screen ([`themes/sddm/yohaku-sddm/`](themes/sddm/yohaku-sddm)) configured automatically by `enable-yohaku-login.sh`.

</details>

<details>
<summary><strong>Debian / Ubuntu Packaging — 6 Modular .deb Packages</strong></summary>

Defined in [`packaging/debian/control`](packaging/debian/control) and built via `dpkg-buildpackage` (`./packaging/scripts/build-debs.sh`):

| Package | Arch | Contents |
|---|---|---|
| `yohaku-daemon` | `any` | `yohakud`, `yohaku` CLI, and `libyohakuqt6.so` (`Qt6` styles plugin) |
| `yohaku-hub` | `any` | `yohaku-hub` Unified Control Hub application & desktop entry |
| `yohaku-shell` | `all` | Quickshell v0.3.2 QML shell deployed to `/usr/share/yohaku/shell/` |
| `yohaku-themes` | `all` | GTK Mineral/Moss themes, icon packs, cursor theme, Fontconfig, wallpapers & SDDM theme |
| `yohaku-session` | `all` | `/usr/share/wayland-sessions/yohaku.desktop`, `yohaku-session`, portals, MIME defaults, Polkit rules & systemd user units |
| `yohaku-desktop` | `all` | Complete metapackage pulling all YohakuOS packages + `pipewire`, `wireplumber`, `network-manager`, `bluez` |

</details>

---

## Design System & Token Profiles

Sourced directly from [`tokens/yohaku-tokens.json`](tokens/yohaku-tokens.json):

### Two Signature Palettes

| Role | Daylight Mineral (`mineral` — Light) | Deep Moss (`moss` — Dark) |
|---|---|---|
| **Primary / Accent** | `#00652C` (Container `#15803D`) | `#79DB8D` (Container `#15803D`) |
| **Secondary** | `#805600` (Container `#FEB63C`) | `#FFBA46` (Container `#C68700`) |
| **Tertiary** | `#97344A` (Container `#B64C62`) | `#FFB2BD` (Container `#B64C62`) |
| **Background / Surface** | `#F7FAF8` | `#101413` |
| **Surface Low / Container** | `#F1F4F2` / `#EBEFED` | `#181C1B` / `#1C201F` |
| **On Surface** | `#181C1B` (Variant `#3F493F`) | `#E0E3E1` (Variant `#BECABC`) |
| **Icon Theme** | `Yohaku-Mineral` | `Yohaku-Moss` |

### Typography, Geometry & Motion

| Token Group | Specification |
|---|---|
| **Typefaces** | Display: `Ubuntu Sans` · UI: `Sora` · Monospace: `Red Hat Mono` |
| **Corner Radii** | `sm: 8px` · `default: 12px` · `md: 16px` *(default window radius)* · `lg: 20px` · `xl: 24px` · `pill: 9999px` |
| **Spacing Grid** | `xs: 4px` · `sm: 8px` · `md: 16px` · `lg: 24px` · `xl: 32px` · `section: 48px` · `pageMargin: 20px` |
| **Motion Curves** | `stateChange: 120ms` · `dockLift: 180ms` (`[0.22, 1.0, 0.36, 1.0]`) · `surfaceEnter: 260ms` (`[0.2, 0.0, 0.0, 1.0]`) · `surfaceExit: 160ms` (`[0.3, 0.0, 1.0, 1.0]`) |

---

## Keybindings & Trackpad Gestures

Defined in [`compositor/config/mango.conf`](compositor/config/mango.conf):

### Keyboard & Mouse

| Shortcut | Action |
|---|---|
| `Super + Space` | Toggle Full App Drawer (`yohaku drawer`) |
| `Super + Tab` | Toggle Workspace Overview Expose (`all` tags with drag & drop) |
| `Alt + Tab` | Cycle open windows (`overcircle next`) |
| `Super + ,` | Launch Unified Control Hub (`yohaku-hub`) |
| `Super + Return` | Open Terminal (`foot` + `fish`) |
| `Super + T` | Toggle Daylight Mineral / Deep Moss theme across entire DE |
| `Super + W` | Toggle Workspace Mode (`Hybrid Tile` ↔ `Free Float`) |
| `Super + N` | Cycle tiling layout (`tile`, `dwindle`, `scroller`, `grid`, `monocle`) |
| `Alt + \` | Toggle focused window Floating / Tiled |
| `Super + Shift + Left/Right/Up/Down` | Mutter-style snap (`left`, `right`, `maximize`, `center`) |
| `Super + Left/Right/Up/Down` | Move focus directionally |
| `Super + F` / `Super + M` | Toggle Fullscreen / Toggle Maximize |
| `Super + 1..6` / `Super + Ctrl + 1..6` | Switch to Workspace 1–6 / Move window to Workspace 1–6 |
| `Super + Q` / `Super + R` | Kill focused window / Reload compositor config |
| `Super + L` or `Ctrl + Alt + L` | Lock Wayland Session (`WlSessionLock`) |
| `Super + Left Drag` / `Super + Right Drag` | Move / Resize window smoothly |

### Multi-Touch Trackpad Gestures

| Gesture | Action |
|---|---|
| `4-finger swipe Up / Down` | Enter / Leave Workspace Overview |
| `4-finger swipe Left / Right` | Switch Next / Previous Workspace |
| `3-finger swipe Left / Right` | Focus window Left / Right |
| `3-finger swipe Up / Down` | Toggle Maximize / Toggle Floating |

---

## Testing & Verification

Run the Qt6 / CTest unit suite locally (verifies `SettingsStore` palette resolution, atomic `TokenSync` generation across all 8 target files, `DBusMenuParser`, and custom wallpaper preservation):

```bash
cmake -S daemon -B build-daemon -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build-daemon
ctest --test-dir build-daemon --output-on-failure
```

Or run the full containerized **Ubuntu 25.10** CI verification pipeline ([`packaging/scripts/verify-in-docker.sh`](packaging/scripts/verify-in-docker.sh)) covering theme generation, C++20 builds, CTest, `qmllint` on Shell & Hub QML, `wayland-scanner` validation on `appmenu.xml`, and `.deb` packaging:

```bash
./packaging/scripts/verify-in-docker.sh
```

---

## Contributing

Contributions are welcome across every layer of YohakuOS:

1. **Design Tokens & Themes** — Extend [`tokens/yohaku-tokens.json`](tokens/yohaku-tokens.json), regenerate GTK styles with [`themes/gtk/generate-gtk-themes.py`](themes/gtk/generate-gtk-themes.py), or add icon/wallpaper assets under [`themes/`](themes/).
2. **Compositor Patches** — Update or add patches under [`compositor/patches/`](compositor/patches/) and test via [`compositor/scripts/apply-patches.sh`](compositor/scripts/apply-patches.sh).
3. **Daemon, Hub & Shell** — Add DBus endpoints in `daemon/src/yohakud/`, sidebar pages in `settings-hub/qml/pages/`, or Quickshell surfaces in `shell/components/`, then run `./packaging/scripts/verify-in-docker.sh` before opening a PR.

Bug reports, hardware/GPU compositor compatibility notes, and feature ideas belong in [GitHub Issues](https://github.com/stack-with-deepanshu/yohaku-os/issues).

---

## Star History

<a href="https://star-history.com/#stack-with-deepanshu/yohaku-os&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=stack-with-deepanshu/yohaku-os&type=Date&theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=stack-with-deepanshu/yohaku-os&type=Date" />
    <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=stack-with-deepanshu/yohaku-os&type=Date" />
  </picture>
</a>

---

## License

Released under the [MIT License](packaging/debian/copyright).

---

**YohakuOS** — A unified, Wayland-native Linux Desktop Environment where minimalism meets engineering discipline.

If YohakuOS earns a place on your machine, a ⭐ on the repo helps more Linux builders discover it.
