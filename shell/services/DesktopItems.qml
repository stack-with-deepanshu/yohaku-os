pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
    readonly property string desktopDir: homeDir + "/Desktop"
    property var entries: []

    readonly property string listScript:
        "import json, os; " +
        "d = os.path.expanduser('~/Desktop'); " +
        "os.makedirs(d, exist_ok=True); " +
        "out = []; " +
        "for name in os.listdir(d): " +
        "  if name.startswith('.'): continue; " +
        "  p = os.path.join(d, name); " +
        "  is_dir = os.path.isdir(p); " +
        "  ext = '' if is_dir else os.path.splitext(name)[1].lower(); " +
        "  out.append({'name': name, 'path': p, 'isDir': is_dir, 'ext': ext}); " +
        "out.sort(key=lambda e: (0 if e['isDir'] else 1, e['name'].lower())); " +
        "print(json.dumps(out))"

    function refresh(): void {
        if (!listProc.running) {
            listProc.running = true;
        }
    }

    function openEntry(path: string): void {
        if (!path) return;
        Quickshell.execDetached(["xdg-open", path]);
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

    function trashEntry(name: string): void {
        if (!name) return;
        runFsAction(["trash", name, ""]);
    }

    function runFsAction(args: var): void {
        const pyScript =
            "import os, shutil, subprocess, sys, time\n" +
            "op, a, b = sys.argv[1], sys.argv[2], sys.argv[3]\n" +
            "d = os.path.expanduser('~/Desktop')\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "a = os.path.basename(a); b = os.path.basename(b)\n" +
            "def unique_path(base):\n" +
            "  cand = os.path.join(d, base)\n" +
            "  if not os.path.exists(cand): return cand\n" +
            "  stem, ext = os.path.splitext(base)\n" +
            "  i = 2\n" +
            "  while os.path.exists(os.path.join(d, f'{stem} ({i}){ext}')): i += 1\n" +
            "  return os.path.join(d, f'{stem} ({i}){ext}')\n" +
            "if op == 'create_folder' and a: os.makedirs(unique_path(a), exist_ok=True)\n" +
            "elif op == 'create_file' and a:\n" +
            "  with open(unique_path(a), 'a', encoding='utf-8'): pass\n" +
            "elif op == 'rename' and a and b:\n" +
            "  src = os.path.join(d, a); dst = unique_path(b)\n" +
            "  if os.path.exists(src): os.rename(src, dst)\n" +
            "elif op == 'trash' and a:\n" +
            "  src = os.path.join(d, a)\n" +
            "  if os.path.exists(src):\n" +
            "    gio = shutil.which('gio')\n" +
            "    if gio and subprocess.run([gio, 'trash', src], check=False).returncode == 0: pass\n" +
            "    else:\n" +
            "      td = os.path.expanduser('~/.local/share/Trash/files'); os.makedirs(td, exist_ok=True)\n" +
            "      shutil.move(src, os.path.join(td, f'{int(time.time())}_{a}'))\n";
        if (!actionProc.running) {
            actionProc.command = ["python3", "-c", pyScript, args[0], args[1], args[2]];
            actionProc.running = true;
        }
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
                    if (Array.isArray(parsed)) {
                        root.entries = parsed;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        onExited: (exitCode, exitStatus) => {
            root.refresh();
        }
    }
}
