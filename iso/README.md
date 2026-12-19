# YohakuOS Live ISO Builder (Ubuntu 26.04 LTS)

Builds a bootable **Ubuntu 26.04 LTS (`resolute`)** Live ISO with GNOME Shell removed,
YohakuOS (`1.8.0-1`) + MangoWC (`0001`–`0009`) + `yohaku-sddm` + `yohaku-installer`
patched in, unmodified official Mozilla Firefox `.deb`, Alacritty, OpenCode,
Rustyard utilities, and optional Yohaku-rebranded ArtCraft core 6 apps.

> **Zed Policy (Option A):** Zed prebuilt binaries are **never** baked into the ISO.
> `iso/build-iso.sh` explicitly aborts if `/usr/bin/zed` or `/usr/local/bin/zed`
> exists in the chroot. Users opt in via `yohaku-installer`, Welcome Wizard, or
> `yohaku install-zed` (which fetches directly from `https://zed.dev/install.sh`).

## Prerequisites (on an Ubuntu 26.04 x86_64 host)

```bash
sudo apt install squashfs-tools xorriso rsync parted dosfstools e2fsprogs \
  debhelper dpkg-dev curl wget python3 cargo
```

## Build Commands

### 1. Dry-Run Preview
```bash
bash iso/build-iso.sh --dry-run --with-artcraft --with-bundle
```

### 2. Full Live ISO Build
Download `ubuntu-26.04-desktop-amd64.iso` first, then run:

```bash
sudo bash iso/build-iso.sh \
  --base-iso ~/Downloads/ubuntu-26.04-desktop-amd64.iso \
  --with-artcraft \
  --with-bundle
```

Add `--with-rustyfiles` to opt in to experimental `gelenmedya/rustyfiles`
(GNOME Files / `nautilus` stays installed as a safe fallback).

Output lands in `dist/yohaku-os-1.8.0-ubuntu26.04-amd64.iso` with `.sha256`.

## Preview the Graphical Installer Safely (No Disk Writes)

```bash
yohaku-installer --dry-run
```

## Test ISO in QEMU

```bash
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 \
  -cdrom dist/yohaku-os-1.8.0-ubuntu26.04-amd64.iso \
  -vga virtio -display gtk,gl=on
```
