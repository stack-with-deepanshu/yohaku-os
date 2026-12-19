#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
IMAGE_NAME="yohaku-ubuntu-verify:25.10"

echo "[verify] Building verification container (${IMAGE_NAME})..."
docker build -t "${IMAGE_NAME}" -f "${REPO_ROOT}/packaging/docker/Dockerfile.ubuntu-verify" "${REPO_ROOT}"

echo "[verify] Running C++/Qt6 builds, CTest, QML linting, and .deb packaging inside container..."
docker run --rm -v "${REPO_ROOT}:/src:ro" "${IMAGE_NAME}" bash -c '
  set -euo pipefail
  cp -a /src /tmp/yohaku-src
  cd /tmp/yohaku-src

  echo "=== 1. Generate GTK & Icon themes & verify tokens ==="
  python3 themes/gtk/generate-gtk-themes.py
  python3 themes/icons/generate-icon-themes.py

  echo "=== 2. Build daemon, yohaku CLI, libyohakuqt6.so & run CTest ==="
  cmake -S daemon -B /tmp/build-daemon -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
  cmake --build /tmp/build-daemon
  ctest --test-dir /tmp/build-daemon --output-on-failure

  echo "=== 3. Build Unified Control Hub (yohaku-hub) ==="
  cmake -S settings-hub -B /tmp/build-hub -G Ninja -DCMAKE_BUILD_TYPE=Release
  cmake --build /tmp/build-hub

  echo "=== 4. Lint QML files (settings-hub + shell) ==="
  QMLLINT=$(command -v qmllint6 || find /usr/lib/qt6 /usr/bin -type f -name qmllint 2>/dev/null | head -n1 || true)
  if [ -n "$QMLLINT" ]; then
    echo "Using qmllint: $QMLLINT"
    "$QMLLINT" settings-hub/qml/Main.qml settings-hub/qml/WelcomeWizard.qml settings-hub/qml/InstallerWizard.qml settings-hub/qml/ScreenCastPicker.qml settings-hub/qml/NotesApp.qml settings-hub/qml/QuickLook.qml settings-hub/qml/components/*.qml settings-hub/qml/pages/*.qml
    "$QMLLINT" shell/shell.qml shell/services/*.qml shell/components/*.qml shell/components/widgets/*.qml || true
  fi

  echo "=== 5. Verify wayland-scanner on appmenu.xml & build .deb packages ==="
  python3 -c "
p = open(\"compositor/patches/0001-yohaku-appmenu-protocol.patch\").read()
lines = [l[1:] for l in p.splitlines() if l.startswith(\"+\") and not l.startswith(\"+++\")]
xml_lines = []
in_xml = False
for l in lines:
    if \"<?xml\" in l: in_xml = True
    if in_xml: xml_lines.append(l)
    if \"</protocol>\" in l: break
open(\"/tmp/appmenu.xml\", \"w\").write(\"\\n\".join(xml_lines) + \"\\n\")
"
  wayland-scanner server-header /tmp/appmenu.xml /tmp/appmenu-protocol.h
  wayland-scanner private-code /tmp/appmenu.xml /tmp/appmenu-protocol.c
  test -s /tmp/appmenu-protocol.h
  test -s /tmp/appmenu-protocol.c

  bash packaging/scripts/build-debs.sh
  for deb in dist/*.deb; do
    echo "--- $deb ---"
    dpkg -I "$deb" | grep -E "Package:|Architecture:|Depends:"
    dpkg -c "$deb" | sed -n "1,20p"
  done

  echo "=== ALL VERIFICATION CHECKS PASSED ==="
'
