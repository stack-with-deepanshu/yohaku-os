pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/yohaku"
    readonly property string tokensFile: configDir + "/shell-tokens.json"

    property var parsedData: ({})

    FileView {
        id: tokenView
        path: root.tokensFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.parsedData = JSON.parse(text());
            } catch (e) {
                console.warn("YohakuOS Theme: failed to parse shell-tokens.json", e);
            }
        }
    }

    readonly property var palette: parsedData.palette || ({})
    readonly property var settings: parsedData.settings || ({})
    readonly property var appearance: settings.appearance || ({})
    readonly property var windowing: settings.windowing || ({})
    readonly property var shellCfg: settings.shell || ({})
    readonly property var powerCfg: settings.power || ({})

    readonly property string themeId: palette.id || appearance.themeMode || "twilight"
    readonly property bool isDark: palette.isDark !== undefined ? (palette.isDark === true) : (themeId === "twilight" || themeId === "moss")
    readonly property string themeLabel: palette.label || (isDark ? "Twilight Dusk" : "Sakura Dawn")
    readonly property string themeShortLabel: palette.shortLabel || (isDark ? "Twilight" : "Sakura")

    readonly property string brandDir: parsedData.brandDir || "/usr/share/yohaku/brand"
    readonly property string iconsDir: parsedData.iconsDir || "/usr/share/icons"
    readonly property string effectiveGraphicsProfile: parsedData.effectiveGraphicsProfile || "balanced"
    readonly property string gpuVendor: parsedData.gpuVendor || ""
    readonly property bool isLowPerfMode: effectiveGraphicsProfile === "igpu" || effectiveGraphicsProfile === "low-mem"
    readonly property string iconTheme: {
        if (appearance.iconTheme && String(appearance.iconTheme).length > 0) {
            return String(appearance.iconTheme);
        }
        if (themeId === "mineral") return "Yohaku-Mineral";
        if (themeId === "moss") return "Yohaku-Moss";
        if (themeId === "sakura") return "Yohaku-Sakura";
        return "Yohaku-Twilight";
    }

    property var iconLookup: ({})

    FileView {
        id: iconManifestView
        path: root.iconsDir + "/yohaku-icons.json"
        onLoaded: {
            try {
                const raw = JSON.parse(text());
                const map = {};
                const cats = ["apps", "places", "mimetypes", "devices", "actions", "status", "categories"];
                for (let c = 0; c < cats.length; ++c) {
                    const cat = cats[c];
                    const arr = raw[cat] || [];
                    const set = {};
                    for (let i = 0; i < arr.length; ++i) {
                        set[arr[i]] = true;
                    }
                    map[cat] = set;
                }
                root.iconLookup = map;
            } catch (e) {
                console.warn("YohakuOS Theme: failed to parse yohaku-icons.json", e);
            }
        }
    }

    function resolveIconUrl(iconName: string, category: string): string {
        if (!iconName || iconName.length === 0) return "";
        const cat = (category && category.length > 0) ? category : "apps";
        const catMap = iconLookup[cat];
        let base = String(iconName);
        if (base.indexOf("/") !== -1) {
            const parts = base.split("/");
            base = parts[parts.length - 1];
        }
        base = base.replace(/\.(svg|png|xpm|ico)$/i, "");
        if (catMap) {
            if (catMap[base]) {
                return "file://" + iconsDir + "/" + iconTheme + "/scalable/" + cat + "/" + base + ".svg";
            }
            const lower = base.toLowerCase();
            if (catMap[lower]) {
                return "file://" + iconsDir + "/" + iconTheme + "/scalable/" + cat + "/" + lower + ".svg";
            }
        }
        if (String(iconName).startsWith("/")) {
            return "file://" + iconName;
        }
        return Quickshell.iconPath(iconName, true);
    }

    function resolveMimeIconName(ext: string): string {
        const e = (ext || "").toLowerCase();
        if (e === ".pdf") return "application-pdf";
        if (e === ".md" || e === ".markdown") return "text-x-markdown";
        if (e === ".html" || e === ".htm") return "text-html";
        if (e === ".py") return "text-x-python";
        if (e === ".c" || e === ".cpp" || e === ".cc" || e === ".h" || e === ".hpp") return "text-x-csrc";
        if (e === ".sh" || e === ".bash" || e === ".zsh" || e === ".fish") return "text-x-script";
        if (e === ".json" || e === ".jsonc" || e === ".yaml" || e === ".yml" || e === ".toml") return "application-json";
        if (e === ".zip" || e === ".7z" || e === ".rar" || e === ".tar" || e === ".gz" || e === ".xz" || e === ".zst") return "application-zip";
        if (e === ".deb") return "application-x-deb";
        if (e === ".mp3" || e === ".wav" || e === ".flac" || e === ".ogg" || e === ".m4a") return "audio-x-generic";
        if (e === ".mp4" || e === ".mkv" || e === ".webm" || e === ".avi" || e === ".mov") return "video-x-generic";
        if (e === ".txt" || e === ".log" || e === ".csv" || e === ".tsv" || e === ".ini" || e === ".conf") return "text-x-generic";
        return "unknown";
    }
    readonly property string brandEmblem: "file://" + brandDir + "/logos/yohaku-logo-twilight-emblem.png"
    readonly property string brandMonoMark: "file://" + brandDir + "/logos/" + (
        isDark ? "yohaku-mark-mono-white.svg" : "yohaku-mark-mono-dark.svg"
    )
    readonly property string brandMonoSplash: "file://" + brandDir + "/logos/" + (
        isDark ? "yohaku-logo-mono-white.svg" : "yohaku-logo-mono-dark.svg"
    )
    readonly property string brandIcon: "file://" + brandDir + "/icons/" + (
        (themeId === "sakura" || themeId === "mineral")
            ? "yohaku-icon-mineral.png"
            : (themeId === "moss" ? "yohaku-icon-moss.png" : "yohaku-icon-scenic.png")
    )
    readonly property string brandWordmark: "file://" + brandDir + "/logos/" + (
        isDark ? "yohaku-logo-fullcolor.png" : "yohaku-logo-fullcolor-light.png"
    )

    function tokColor(val: var, fallback: string): string {
        return (typeof val === "string" && val.length > 0) ? val : fallback;
    }

    // Active Design Tokens (defaulting to Twilight Dusk / Sakura Dawn)
    // Note: foreground properties use `fgOn*` prefix because Qt 6 QML collides `onFoo` with `foo`'s property handler.
    readonly property color primary: tokColor(palette.primary, isDark ? "#C48BFF" : "#B82E6F")
    readonly property color fgOnPrimary: tokColor(palette.onPrimary, isDark ? "#220B45" : "#FFFFFF")
    readonly property color primaryContainer: tokColor(palette.primaryContainer, isDark ? "#642AB5" : "#D9427B")
    readonly property color fgOnPrimaryContainer: tokColor(palette.onPrimaryContainer, "#F2E6FF")
    readonly property color secondary: tokColor(palette.secondary, isDark ? "#FF947A" : "#B84E39")
    readonly property color fgOnSecondary: tokColor(palette.onSecondary, isDark ? "#4A1407" : "#FFFFFF")
    readonly property color tertiary: tokColor(palette.tertiary, isDark ? "#FF85B8" : "#5E3FA3")
    readonly property color error: tokColor(palette.error, isDark ? "#FF7B89" : "#BA1A1A")
    readonly property color errorContainer: tokColor(palette.errorContainer, isDark ? "#A81D34" : "#FFDAD6")
    readonly property color fgOnError: "#FFFFFF"

    readonly property color background: tokColor(palette.background, isDark ? "#100C22" : "#FAF7FD")
    readonly property color surface: tokColor(palette.surface, background)
    readonly property color surfaceLowest: tokColor(palette.surfaceLowest, isDark ? "#0B0819" : "#FFFFFF")
    readonly property color surfaceLow: tokColor(palette.surfaceLow, isDark ? "#171230" : "#F3EDF9")
    readonly property color surfaceContainer: tokColor(palette.surfaceContainer, isDark ? "#211A42" : "#EBE2F5")
    readonly property color surfaceHigh: tokColor(palette.surfaceHigh, isDark ? "#2B2254" : "#E3D7F0")
    readonly property color surfaceHighest: tokColor(palette.surfaceHighest, isDark ? "#362B66" : "#D9CAE9")
    readonly property color surfaceVariant: tokColor(palette.surfaceVariant, isDark ? "#43337A" : "#F5DFEA")

    readonly property color fgOnSurface: tokColor(palette.onSurface, isDark ? "#F3EEF9" : "#1E163B")
    readonly property color fgOnSurfaceVariant: tokColor(palette.onSurfaceVariant, isDark ? "#C9BBE3" : "#4D3E6B")
    readonly property color outline: highContrast ? fgOnSurface : tokColor(palette.outline, isDark ? "#8D7CAE" : "#796899")
    readonly property color outlineVariant: highContrast ? fgOnSurfaceVariant : tokColor(palette.outlineVariant, isDark ? "#3F3168" : "#CCBAE8")
    readonly property color inverseSurface: tokColor(palette.inverseSurface, isDark ? "#F3EEF9" : "#221845")
    readonly property color fgOnInverseSurface: tokColor(palette.inverseOnSurface, isDark ? "#1A1433" : "#F5EFFB")

    // Typography Tokens
    readonly property string fontDisplay: appearance.fontDisplay || "Ubuntu Sans"
    readonly property string fontUi: appearance.fontUi || "Sora"
    readonly property string fontMono: appearance.fontMono || "Red Hat Mono"
    readonly property string fontIcons: "Material Symbols Outlined"

    // Radii & Motion Tokens
    readonly property int radiusSm: 8
    readonly property int radiusMd: 16
    readonly property int radiusLg: 20
    readonly property int radiusXl: 24
    readonly property int radiusPill: 9999

    readonly property bool animationsEnabled: appearance.animationsEnabled !== false
    readonly property bool highContrast: appearance.highContrast === true
    readonly property real animScale: animationsEnabled ? Math.max(0.25, Math.min(2.5, Number(appearance.animationScale || 1.0))) : 0.0
    readonly property int animFast: Math.round(120 * animScale)
    readonly property int animDock: Math.round(180 * animScale)
    readonly property int animEnter: Math.round(260 * animScale)
    readonly property int animExit: Math.round(160 * animScale)

    readonly property string wallpaperPath: appearance.wallpaperPath || "/usr/share/backgrounds/yohaku/yohaku-fuji-dusk.png"
    readonly property bool showGlobalMenu: shellCfg.topBarGlobalMenu !== false
    readonly property bool showDynamicIsland: shellCfg.topBarDynamicIsland !== false
    readonly property bool showWorkspaces: shellCfg.topBarWorkspaces !== false
    readonly property int workspaceCount: Math.max(1, Math.min(9, Number(
        shellCfg.workspaceCount !== undefined ? shellCfg.workspaceCount
        : (windowing.workspaceCount !== undefined ? windowing.workspaceCount : 1))))
    readonly property string dockPosition: shellCfg.dockPosition === "left" ? "left" : "bottom"
    readonly property int leftRailWidth: dockPosition === "left" ? 52 : 46
    readonly property bool dockAutoHide: shellCfg.dockAutoHide === true
    readonly property int dockIconSize: shellCfg.dockIconSize || 34
    readonly property var pinnedApps: shellCfg.pinnedApps || ["org.gnome.Nautilus", "firefox", "foot"]
    readonly property var workspaceNames: windowing.workspaceNames || shellCfg.workspaceNames || ["1 · Focus", "2 · Code", "3 · Web", "4 · Media", "5 · Notes", "6 · Misc"]

    readonly property bool showGreeting: shellCfg.showGreeting !== false
    readonly property bool clock24h: shellCfg.clock24h !== false
    readonly property bool showDateInBar: shellCfg.showDateInBar !== false
    readonly property bool showBatteryPercent: shellCfg.showBatteryPercent !== false
    readonly property bool showTelemetryInBar: shellCfg.showTelemetryInBar !== false
    readonly property bool dndEnabled: shellCfg.dndEnabled === true
    readonly property int notifTimeoutSec: shellCfg.notifTimeoutSec !== undefined ? shellCfg.notifTimeoutSec : 6
    readonly property bool notifOnLockScreen: shellCfg.notifOnLockScreen !== false
    readonly property bool soundFeedback: shellCfg.soundFeedback !== false
    readonly property bool oskEnabled: shellCfg.oskEnabled === true
    readonly property string screenshotDir: shellCfg.screenshotDir || "~/Pictures/Screenshots"
    readonly property bool screenshotCopyClipboard: shellCfg.screenshotCopyClipboard !== false
    readonly property bool screenshotIncludeCursor: shellCfg.screenshotIncludeCursor === true
    readonly property int screenLockTimeoutSec: powerCfg.screenLockTimeoutSec !== undefined ? powerCfg.screenLockTimeoutSec : 300
    readonly property int autoSuspendSec: powerCfg.autoSuspendSec !== undefined ? powerCfg.autoSuspendSec : 0
    readonly property bool lockOnSuspend: powerCfg.lockOnSuspend !== false
    readonly property bool showUserOnLockScreen: powerCfg.showUserOnLockScreen !== false
    readonly property string railGreetingMode: shellCfg.railGreetingMode || "auto"
    readonly property string railGreetingCustom: shellCfg.railGreetingCustom || ""
    readonly property bool showSystemMonitor: shellCfg.showSystemMonitor !== false
    readonly property bool showDesktopIcons: shellCfg.showDesktopIcons !== false
    readonly property real sysmonX: shellCfg.sysmonX !== undefined ? Number(shellCfg.sysmonX) : -1
    readonly property real sysmonY: shellCfg.sysmonY !== undefined ? Number(shellCfg.sysmonY) : -1
    readonly property var desktopIconPositions: shellCfg.desktopIconPositions || ({})

    function toggleTheme(): void {
        Quickshell.execDetached(["yohaku", "theme", "toggle"]);
    }

    function setSetting(dottedKey: string, val: var): void {
        Quickshell.execDetached(["yohaku", "set", dottedKey, JSON.stringify(val)]);
    }

    function toggleDockPosition(): void {
        setSetting("shell.dockPosition", dockPosition === "left" ? "bottom" : "left");
    }

    function openSettingsHub(section: string): void {
        if (section && section.length > 0) {
            Quickshell.execDetached(["yohaku-hub", "--section", section]);
        } else {
            Quickshell.execDetached(["yohaku-hub"]);
        }
    }

    function colorWithAlpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
}
