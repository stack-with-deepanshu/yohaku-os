# YohakuOS Third-Party Notices & Open-Source Attributions

YohakuOS is an independent desktop environment and Ubuntu-based distribution.
**Trademark disclaimer:** YohakuOS is not affiliated with, sponsored by, or endorsed by
Mozilla Foundation, Zed Industries, ArtCraft (`storytold`), Alacritty, Rustyard,
OpenCode / Anomaly, or any other upstream project listed below. All third-party
trademarks belong to their respective owners.

---

## 1. Yohaku Office & Creative Suite (Forked & Rebranded from ArtCraft)

YohakuOS rebrands the core ArtCraft productivity & creative suite (and removes
upstream "ArtCraft" / "*Craft" trademarks in compliance with upstream branding rules).
Original copyright notices, `LICENSE`, and `NOTICE` files are preserved inside each
package's `/usr/share/doc/yohaku-<app>/` directory alongside `MODIFIED-BY-YOHAKU.txt`.

| YohakuOS App | Upstream Repository | License | CLI Binary |
|---|---|---|---|
| **Yohaku Docs** (`yohaku-docs`) | https://github.com/storytold/wordcraft | MIT OR Apache-2.0 | `yohaku-docs-cli` |
| **Yohaku Slides** (`yohaku-slides`) | https://github.com/storytold/deckcraft | MIT OR Apache-2.0 | `yohaku-slides-cli` |
| **Yohaku Sheets** (`yohaku-sheets`) | https://github.com/storytold/gridcraft | MIT OR Apache-2.0 | `yohaku-sheets-cli` |
| **Yohaku PDF** (`yohaku-pdf`) | https://github.com/storytold/pdfcraft | MIT OR Apache-2.0 | `yohaku-pdf-cli` |
| **Yohaku Photo** (`yohaku-photo`) | https://github.com/storytold/photocraft | MIT OR Apache-2.0 | `yohaku-photo-cli` |
| **Yohaku Film** (`yohaku-film`) | https://github.com/storytold/filmcraft | MIT OR Apache-2.0 | `yohaku-film-cli` |

Modifications by YohakuOS: desktop metadata (`.desktop`), application display names,
wrapper binary names, and Yohaku squircle SVG icons. Optional upstream cloud AI
services are excluded.

---

## 2. Terminal, AI Agent, File Manager & Rust Utilities

| Application | Upstream Repository | License | Integration Notes |
|---|---|---|---|
| **Alacritty** | https://github.com/alacritty/alacritty | Apache-2.0 OR MIT | Default terminal; themed dynamically via `~/.config/alacritty/yohaku-theme.toml` (Foot retained as lightweight rescue fallback). |
| **OpenCode** | https://github.com/anomalyco/opencode | MIT | Open-source AI coding agent (model-agnostic; local Ollama or BYO cloud APIs). |
| **RustyFiles** | https://github.com/gelenmedya/rustyfiles | MIT | Optional/experimental GPU-accelerated file manager; GNOME Files (`nautilus`) retained as safe fallback until Linux Wayland parity is validated. |
| **Rustyard** | https://github.com/rustyardorg/rustyard | MIT | Native Rust app registry and package manager (`rustyard.store`). |
| **Curated Rust CLI / System Tools** | `bottom`, `dysk`, `dust`, `ripgrep`, `eza`, `bat`, `fd`, `kmon`, `systemctl-tui`, `sniffnet`, `herdr` | Per-package (MIT / Apache-2.0 / GPL — see `/usr/share/doc/<pkg>/copyright`) | Installed unmodified from Ubuntu repos or verified upstream release archives. |

---

## 3. Web Browser (Unmodified Official Distribution)

| Application | Source | License & Policy |
|---|---|---|
| **Mozilla Firefox** | https://packages.mozilla.org/apt (`mozilla main`) | **MPL-2.0** + Mozilla Unaltered Software Distribution Policy. Installed completely **unmodified** (no branding, default settings, search code, or extension changes; no fee; no telemetry added by YohakuOS). |

---

## 4. Optional External Developer Tool (NOT Bundled / NOT Redistributed)

| Application | Official Source | Distribution Method |
|---|---|---|
| **Zed Editor** | https://zed.dev/ | **NOT included in YohakuOS ISO images or `.deb` packages.** Because official prebuilt binaries from `zed.dev` are governed by Zed's Terms of Service prohibiting third-party redistribution, YohakuOS only provides an optional user-triggered button (`yohaku install-zed`) that fetches the official installer directly from `https://zed.dev/install.sh` onto the user's machine. |

---

## 5. Core Desktop Environment Stack

- **MangoWC** (`mangowm/mango` + YohakuOS patches `0001`–`0009`) — Wayland compositor (wlroots + SceneFX)
- **Quickshell** (`quickshell-mirror/quickshell`) — QML Wayland shell framework
- **Qt6** — Settings Hub, Installer, Notes, Quick Look, Theme Engine & QProxyStyle plugin
- **SDDM** — Wayland/X11 display manager with `yohaku-sddm` greeter theme
- **Fonts:** Ubuntu Sans, Sora, Red Hat Mono, Material Symbols Outlined
- **Fallback Icons & Sounds:** Papirus, Adwaita, freedesktop sound theme
