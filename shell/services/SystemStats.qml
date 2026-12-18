pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property real cpuPct: 4
    property real memPct: 24
    property real memUsedGb: 2.1
    property real memTotalGb: 8.0
    property real swapUsedGb: 0.0
    property real swapTotalGb: 0.0
    property int tempC: 0
    property int diskPct: 0
    property string diskUsedStr: "--"
    property string diskTotalStr: "--"
    property real netDownKbps: 0
    property real netUpKbps: 0
    property string uptimeText: "0m"
    property string loadText: "0.00"
    property string cpuModel: "System CPU"
    property var topProcesses: []
    property var cpuHistory: [4, 5, 4, 6, 5, 4, 7, 5, 4, 6, 5, 4]
    property var memHistory: [24, 24, 24, 25, 25, 24, 24, 24, 25, 24, 24, 24]

    property bool paused: false
    property string sortKey: "pcpu" // "pcpu" or "pmem"

    property double prevCpuTotal: 0
    property double prevCpuIdle: 0
    property double prevRxBytes: 0
    property double prevTxBytes: 0
    property double prevTimestampMs: 0

    signal historyUpdated()

    function pushSample(arr: var, val: real): var {
        const next = (arr || []).slice(-27);
        next.push(Math.round(val));
        return next;
    }

    function formatSpeed(kbps: real): string {
        if (kbps >= 1024) {
            return (kbps / 1024).toFixed(1) + " MB/s";
        }
        return Math.round(kbps) + " KB/s";
    }

    function togglePause(): void {
        paused = !paused;
        if (!paused) {
            refreshNow();
        }
    }

    function setSortKey(key: string): void {
        sortKey = key === "pmem" ? "pmem" : "pcpu";
        refreshNow();
    }

    function refreshNow(): void {
        if (!pollProc.running) {
            pollProc.running = true;
        }
    }

    function killProcess(pid: string): void {
        if (!pid) return;
        Quickshell.execDetached(["kill", "-TERM", String(pid)]);
        killRefreshTimer.restart();
    }

    function openTerminalMonitor(): void {
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v btop >/dev/null 2>&1; then exec foot btop; elif command -v htop >/dev/null 2>&1; then exec foot htop; else exec foot top; fi"
        ]);
    }

    Timer {
        id: killRefreshTimer
        interval: 450
        repeat: false
        onTriggered: root.refreshNow()
    }

    Timer {
        interval: Theme.isLowPerfMode ? 3500 : 2200
        running: !root.paused && !ShellState.locked && (Theme.showSystemMonitor || Theme.showTelemetryInBar || ShellState.monitorOpen)
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshNow()
    }

    Process {
        id: pollProc
        command: [
            "sh", "-c",
            "awk '/^cpu /{t=0;for(i=2;i<=NF;i++)t+=$i;idle=$5+$6;print \"CPU\",t,idle;exit}' /proc/stat; " +
            "awk '/MemTotal/{mt=$2}/MemAvailable/{ma=$2}/SwapTotal/{st=$2}/SwapFree/{sf=$2}END{printf \"MEM %.0f %.0f %.0f %.0f\\n\",mt,mt-ma,st,st-sf}' /proc/meminfo; " +
            "awk '{up=int($1);h=int(up/3600);m=int((up%3600)/60);printf \"UP %dh %dm\\n\",h,m}' /proc/uptime; " +
            "awk '{print \"LOAD\",$1}' /proc/loadavg; " +
            "df -BG --output=pcent,used,size / 2>/dev/null | awk 'NR==2{gsub(/%|G/,\"\",$0);print \"DISK\",$1,$2\"G\",$3\"G\"}'; " +
            "awk 'NR>2 && $1!~/^lo:/{rx+=$2;tx+=$10}END{printf \"NET %.0f %.0f\\n\",rx,tx}' /proc/net/dev; " +
            "T=0; for z in /sys/class/thermal/thermal_zone*/temp; do v=$(cat \"$z\" 2>/dev/null || echo 0); c=$((v/1000)); if [ \"$c\" -gt \"$T\" ] && [ \"$c\" -lt 130 ]; then T=$c; fi; done; echo \"TEMP $T\"; " +
            ((Theme.showSystemMonitor || ShellState.monitorOpen)
                ? ("ps -eo pid=,pcpu=,pmem=,comm= --sort=-" + root.sortKey + " | head -n 5 | awk '{printf \"PROC %s %s %s %s\\n\",$1,$2,$3,$4}'")
                : "true")
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const nowMs = Date.now();
                const lines = text.trim().split("\n");
                const procs = [];

                for (let i = 0; i < lines.length; ++i) {
                    const parts = lines[i].trim().split(/\s+/);
                    if (parts.length === 0) continue;
                    const tag = parts[0];

                    if (tag === "CPU" && parts.length >= 3) {
                        const total = Number(parts[1]);
                        const idle = Number(parts[2]);
                        if (root.prevCpuTotal > 0 && total > root.prevCpuTotal) {
                            const dt = total - root.prevCpuTotal;
                            const di = idle - root.prevCpuIdle;
                            root.cpuPct = Math.max(0, Math.min(100, Math.round(((dt - di) / dt) * 100)));
                        }
                        root.prevCpuTotal = total;
                        root.prevCpuIdle = idle;
                    } else if (tag === "MEM" && parts.length >= 5) {
                        const mt = Number(parts[1]);
                        const mu = Number(parts[2]);
                        const st = Number(parts[3]);
                        const su = Number(parts[4]);
                        if (mt > 0) {
                            root.memTotalGb = Math.round((mt / 1048576) * 10) / 10;
                            root.memUsedGb = Math.round((mu / 1048576) * 10) / 10;
                            root.memPct = Math.max(0, Math.min(100, Math.round((mu / mt) * 100)));
                        }
                        root.swapTotalGb = Math.round((st / 1048576) * 10) / 10;
                        root.swapUsedGb = Math.round((su / 1048576) * 10) / 10;
                    } else if (tag === "UP" && parts.length >= 3) {
                        root.uptimeText = parts.slice(1).join(" ");
                    } else if (tag === "LOAD" && parts.length >= 2) {
                        root.loadText = parts[1];
                    } else if (tag === "DISK" && parts.length >= 4) {
                        root.diskPct = Number(parts[1]) || 0;
                        root.diskUsedStr = parts[2];
                        root.diskTotalStr = parts[3];
                    } else if (tag === "NET" && parts.length >= 3) {
                        const rx = Number(parts[1]);
                        const tx = Number(parts[2]);
                        if (root.prevTimestampMs > 0 && nowMs > root.prevTimestampMs && rx >= root.prevRxBytes && tx >= root.prevTxBytes) {
                            const sec = (nowMs - root.prevTimestampMs) / 1000.0;
                            root.netDownKbps = Math.max(0, (rx - root.prevRxBytes) / 1024.0 / sec);
                            root.netUpKbps = Math.max(0, (tx - root.prevTxBytes) / 1024.0 / sec);
                        }
                        root.prevRxBytes = rx;
                        root.prevTxBytes = tx;
                        root.prevTimestampMs = nowMs;
                    } else if (tag === "TEMP" && parts.length >= 2) {
                        root.tempC = Number(parts[1]) || 0;
                    } else if (tag === "PROC" && parts.length >= 5) {
                        procs.push({
                            pid: parts[1],
                            cpu: parts[2],
                            mem: parts[3],
                            name: parts.slice(4).join(" ")
                        });
                    }
                }

                root.topProcesses = procs;
                root.cpuHistory = root.pushSample(root.cpuHistory, root.cpuPct);
                root.memHistory = root.pushSample(root.memHistory, root.memPct);
                root.historyUpdated();
            }
        }
    }
}
