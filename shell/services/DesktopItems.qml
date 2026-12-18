pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
    property string desktopDir: homeDir + "/Desktop"
    property var entries: []
    property var clipboardPaths: []
    property bool clipboardCut: false
    property var pendingActions: []

    readonly property string pyDesktopHelper:
        "def resolve_desktop():\n" +
        "  import subprocess\n" +
        "  env_d = os.environ.get('XDG_DESKTOP_DIR', '').strip()\n" +
        "  if env_d:\n" +
        "    return os.path.expanduser(env_d.replace('$HOME', os.path.expanduser('~')))\n" +
        "  cfg = os.path.expanduser('~/.config/user-dirs.dirs')\n" +
        "  if os.path.exists(cfg):\n" +
        "    try:\n" +
        "      for ln in open(cfg, 'r', encoding='utf-8', errors='ignore'):\n" +
        "        ln = ln.strip()\n" +
        "        if ln.startswith('XDG_DESKTOP_DIR='):\n" +
        "          val = ln.split('=', 1)[1].strip().strip('\"').strip(\"'\")\n" +
        "          val = val.replace('$HOME', os.path.expanduser('~'))\n" +
        "          if val:\n" +
        "            return os.path.expanduser(val)\n" +
        "    except Exception:\n" +
        "      pass\n" +
        "  xdg = shutil.which('xdg-user-dir')\n" +
        "  if xdg:\n" +
        "    try:\n" +
        "      out = subprocess.check_output([xdg, 'DESKTOP'], text=True, stderr=subprocess.DEVNULL).strip()\n" +
        "      if out:\n" +
        "        return out\n" +
        "    except Exception:\n" +
        "      pass\n" +
        "  return os.path.expanduser('~/Desktop')\n"

    readonly property string listScript:
        "import json, os, shutil\n" +
        pyDesktopHelper +
        "d = resolve_desktop()\n" +
        "os.makedirs(d, exist_ok=True)\n" +
        "out = []\n" +
        "for name in os.listdir(d):\n" +
        "  if name.startswith('.'): continue\n" +
        "  p = os.path.join(d, name)\n" +
        "  is_dir = os.path.isdir(p)\n" +
        "  ext = '' if is_dir else os.path.splitext(name)[1].lower()\n" +
        "  out.append({'name': name, 'path': p, 'isDir': is_dir, 'ext': ext})\n" +
        "out.sort(key=lambda e: (0 if e['isDir'] else 1, e['name'].lower()))\n" +
        "print(json.dumps({'dir': d, 'entries': out}))\n"

    function refresh(): void {
        if (!listProc.running) {
            listProc.running = true;
        }
    }

    function openEntry(path: string): void {
        if (!path) return;
        Quickshell.execDetached(["xdg-open", path]);
    }

    function previewEntry(path: string): void {
        if (!path) return;
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v yohaku-preview >/dev/null 2>&1; then exec yohaku-preview --toggle \"$1\"; " +
            "elif command -v yohaku-hub >/dev/null 2>&1; then exec yohaku-hub --preview --toggle \"$1\"; " +
            "elif command -v sushi >/dev/null 2>&1; then exec sushi \"$1\"; " +
            "else exec xdg-open \"$1\"; fi",
            "sh", path
        ]);
    }

    function openDesktopInFiles(): void {
        Quickshell.execDetached(["xdg-open", desktopDir]);
    }

    function openTerminalHere(dirPath: string): void {
        const target = (dirPath && dirPath.length > 0) ? dirPath : desktopDir;
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v foot >/dev/null 2>&1; then exec foot --working-directory \"$1\"; " +
            "elif command -v x-terminal-emulator >/dev/null 2>&1; then cd \"$1\" && exec x-terminal-emulator; " +
            "else cd \"$1\" && exec gnome-terminal; fi",
            "sh", target
        ]);
    }

    function createFolder(folderName: string): void {
        const clean = (folderName || "").trim() || "New Folder";
        runFsAction(["create_folder", clean, ""]);
    }

    function createTextFile(fileName: string): void {
        const clean = (fileName || "").trim() || "Untitled.txt";
        runFsAction(["create_file", clean, ""]);
    }

    function renameEntry(oldName: string, newName: string): void {
        const nextClean = (newName || "").trim();
        if (!oldName || !nextClean || oldName === nextClean) return;
        runFsAction(["rename", oldName, nextClean]);
    }

    function trashEntries(names: var): void {
        const arr = Array.isArray(names) ? names.filter(Boolean) : [];
        if (arr.length === 0) return;
        runFsAction(["trash_batch", JSON.stringify(arr), ""]);
    }

    function trashEntry(name: string): void {
        if (!name) return;
        trashEntries([name]);
    }

    function transferEntriesToClipboard(paths: var, isCut: bool, label: string, iconName: string): void {
        const arr = Array.isArray(paths) ? paths.filter(Boolean) : [];
        if (arr.length === 0) return;
        clipboardPaths = arr;
        clipboardCut = isCut;
        runFsAction(["copy_wl_batch", JSON.stringify(arr), isCut ? "cut" : "copy"]);
        ShellState.showOsd(iconName, label, 1.0, false);
    }

    function copyEntries(paths: var): void {
        const n = Array.isArray(paths) ? paths.length : 0;
        transferEntriesToClipboard(paths, false, n > 1 ? `Copied ${n} Items` : "Copied to Clipboard", "content_copy");
    }

    function cutEntries(paths: var): void {
        const n = Array.isArray(paths) ? paths.length : 0;
        transferEntriesToClipboard(paths, true, n > 1 ? `${n} Items Ready to Move` : "Ready to Move", "content_cut");
    }

    function copyEntry(path: string): void {
        if (!path) return;
        copyEntries([path]);
    }

    function cutEntry(path: string): void {
        if (!path) return;
        cutEntries([path]);
    }

    function duplicateEntry(name: string): void {
        if (!name) return;
        runFsAction(["duplicate", name, ""]);
    }

    function pasteToDesktop(): void {
        const payload = JSON.stringify({
            cut: clipboardCut,
            paths: clipboardPaths || []
        });
        runFsAction(["paste", payload, ""]);
    }

    function runFsAction(args: var): void {
        if (actionProc.running) {
            const q = pendingActions.slice();
            q.push(args);
            pendingActions = q;
            return;
        }
        startFsAction(args);
    }

    function startFsAction(args: var): void {
        const pyScript =
            "import json, os, shutil, subprocess, sys, time, urllib.parse\n" +
            pyDesktopHelper +
            "op, a, b = sys.argv[1], sys.argv[2], sys.argv[3]\n" +
            "d = resolve_desktop()\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "def unique_path(base):\n" +
            "  cand = os.path.join(d, base)\n" +
            "  if not os.path.exists(cand): return cand\n" +
            "  stem, ext = os.path.splitext(base)\n" +
            "  i = 2\n" +
            "  while os.path.exists(os.path.join(d, f'{stem} ({i}){ext}')): i += 1\n" +
            "  return os.path.join(d, f'{stem} ({i}){ext}')\n" +
            "def transfer(src_p, is_cut):\n" +
            "  if not src_p or not os.path.exists(src_p): return False\n" +
            "  base = os.path.basename(src_p.rstrip('/'))\n" +
            "  if not base: return False\n" +
            "  dst = unique_path(base)\n" +
            "  if is_cut and os.path.dirname(os.path.abspath(src_p)) == os.path.abspath(d):\n" +
            "    return False\n" +
            "  if is_cut:\n" +
            "    shutil.move(src_p, dst)\n" +
            "  elif os.path.isdir(src_p):\n" +
            "    shutil.copytree(src_p, dst, symlinks=True)\n" +
            "  else:\n" +
            "    shutil.copy2(src_p, dst)\n" +
            "  return True\n" +
            "if op == 'create_folder':\n" +
            "  clean = os.path.basename(a) or 'New Folder'\n" +
            "  os.makedirs(unique_path(clean), exist_ok=True)\n" +
            "  print('Created folder ' + clean)\n" +
            "elif op == 'create_file':\n" +
            "  clean = os.path.basename(a) or 'Notes.txt'\n" +
            "  with open(unique_path(clean), 'a', encoding='utf-8'): pass\n" +
            "  print('Created file ' + clean)\n" +
            "elif op == 'rename' and a and b:\n" +
            "  src = os.path.join(d, os.path.basename(a)); dst = unique_path(os.path.basename(b))\n" +
            "  if os.path.exists(src): os.rename(src, dst)\n" +
            "  print('Renamed')\n" +
            "elif op == 'duplicate' and a:\n" +
            "  src = os.path.join(d, os.path.basename(a))\n" +
            "  if os.path.exists(src): transfer(src, False)\n" +
            "  print('Duplicated')\n" +
            "elif op == 'trash_batch' and a:\n" +
            "  try: names = json.loads(a)\n" +
            "  except Exception: names = []\n" +
            "  gio = shutil.which('gio')\n" +
            "  td = os.path.expanduser('~/.local/share/Trash/files')\n" +
            "  for nm in names:\n" +
            "    src = os.path.join(d, os.path.basename(nm))\n" +
            "    if os.path.exists(src):\n" +
            "      if gio and subprocess.run([gio, 'trash', src], check=False).returncode == 0: pass\n" +
            "      else:\n" +
            "        os.makedirs(td, exist_ok=True)\n" +
            "        shutil.move(src, os.path.join(td, f'{int(time.time())}_{os.path.basename(nm)}'))\n" +
            "  print(f'Trashed {len(names)} item(s)')\n" +
            "elif op == 'copy_wl_batch' and a:\n" +
            "  wc = shutil.which('wl-copy')\n" +
            "  try: paths = [p for p in json.loads(a) if p and os.path.exists(p)]\n" +
            "  except Exception: paths = []\n" +
            "  if wc and paths:\n" +
            "    uris = ['file://' + urllib.parse.quote(os.path.abspath(p)) for p in paths]\n" +
            "    payload = (\"\\n\".join([b or 'copy'] + uris)).encode('utf-8')\n" +
            "    subprocess.run([wc, '-t', 'x-special/gnome-copied-files'], input=payload, check=False)\n" +
            "elif op == 'paste':\n" +
            "  wp = shutil.which('wl-paste')\n" +
            "  is_cut = False\n" +
            "  srcs = []\n" +
            "  if wp:\n" +
            "    r = subprocess.run([wp, '-t', 'x-special/gnome-copied-files'], capture_output=True, text=True, check=False)\n" +
            "    if r.returncode == 0 and r.stdout.strip():\n" +
            "      lines = [ln.strip() for ln in r.stdout.splitlines() if ln.strip()]\n" +
            "      if lines and lines[0] in ('copy', 'cut'):\n" +
            "        is_cut = (lines[0] == 'cut')\n" +
            "        lines = lines[1:]\n" +
            "      for ln in lines:\n" +
            "        if ln.startswith('file://'):\n" +
            "          srcs.append(urllib.parse.unquote(ln[7:]))\n" +
            "        elif os.path.exists(ln):\n" +
            "          srcs.append(ln)\n" +
            "    if not srcs:\n" +
            "      r2 = subprocess.run([wp, '-t', 'text/uri-list'], capture_output=True, text=True, check=False)\n" +
            "      if r2.returncode == 0 and r2.stdout.strip():\n" +
            "        for ln in r2.stdout.splitlines():\n" +
            "          ln = ln.strip()\n" +
            "          if ln.startswith('#') or not ln: continue\n" +
            "          if ln.startswith('file://'): srcs.append(urllib.parse.unquote(ln[7:]))\n" +
            "  if not srcs and a:\n" +
            "    try:\n" +
            "      fb = json.loads(a)\n" +
            "      is_cut = bool(fb.get('cut', False))\n" +
            "      srcs = [p for p in fb.get('paths', []) if p]\n" +
            "    except Exception:\n" +
            "      pass\n" +
            "  count = 0\n" +
            "  for s in srcs:\n" +
            "    if transfer(s, is_cut): count += 1\n" +
            "  print(f'Pasted {count} item(s)' if count > 0 else 'NO_ITEMS')\n";
        actionProc.command = ["python3", "-c", pyScript, args[0], args[1], args[2]];
        actionProc.running = true;
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: listProc
        command: ["python3", "-c", root.listScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed.dir === "string" && parsed.dir.length > 0) {
                        root.desktopDir = parsed.dir;
                    }
                    if (parsed && Array.isArray(parsed.entries)) {
                        root.entries = parsed.entries;
                    } else if (Array.isArray(parsed)) {
                        root.entries = parsed;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        stdout: StdioCollector {
            onStreamFinished: {
                const msg = (text || "").trim();
                if (msg === "NO_ITEMS") {
                    ShellState.showOsd("content_paste_off", "Nothing to paste", 1.0, false);
                } else if (msg.startsWith("Pasted")) {
                    DesktopItems.clipboardCut = false;
                    ShellState.showOsd("content_paste", msg, 1.0, false);
                } else if (msg.length > 0 && msg.startsWith("Created")) {
                    ShellState.showOsd("create_new_folder", msg, 1.0, false);
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.refresh();
            if (root.pendingActions.length > 0) {
                const q = root.pendingActions.slice();
                const nextArgs = q.shift();
                root.pendingActions = q;
                root.startFsAction(nextArgs);
            }
        }
    }
}
