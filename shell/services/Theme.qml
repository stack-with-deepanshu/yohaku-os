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

    readonly property bool isDark: palette.isDark === true
    readonly property string themeId: palette.id || "mineral"
    readonly property string themeLabel: palette.label || (isDark ? "Deep Moss" : "Daylight Mineral")
    readonly property string themeShortLabel: palette.shortLabel || (isDark ? "Deep Moss" : "Mineral")

    function tokColor(val: var, fallback: string): string {
        return (typeof val === "string" && val.length > 0) ? val : fallback;
    }

    // Exact YohakuOS HTML Mineral / Deep Moss Token Defaults
    // Note: foreground properties use `fgOn*` prefix because Qt 6 QML collides `onFoo` with `foo`'s property handler.
    readonly property color primary: tokColor(palette.primary, isDark ? "#79DB8D" : "#00652C")
    readonly property color fgOnPrimary: tokColor(palette.onPrimary, isDark ? "#003916" : "#FFFFFF")
    readonly property color primaryContainer: tokColor(palette.primaryContainer, "#15803D")
    readonly property color fgOnPrimaryContainer: tokColor(palette.onPrimaryContainer, "#D3FFD5")
    readonly property color secondary: tokColor(palette.secondary, isDark ? "#FFBA46" : "#805600")
    readonly property color fgOnSecondary: tokColor(palette.onSecondary, isDark ? "#442C00" : "#FFFFFF")
    readonly property color tertiary: tokColor(palette.tertiary, isDark ? "#FFB2BD" : "#97344A")
    readonly property color error: tokColor(palette.error, isDark ? "#FFB4AB" : "#BA1A1A")
    readonly property color errorContainer: tokColor(palette.errorContainer, isDark ? "#93000A" : "#FFDAD6")
    readonly property color fgOnError: tokColor(palette.onError, isDark ? "#690005" : "#FFFFFF")

    readonly property color background: tokColor(palette.background, isDark ? "#101413" : "#F7FAF8")
    readonly property color surface: tokColor(palette.surface, background)
    readonly property color surfaceLowest: tokColor(palette.surfaceLowest, isDark ? "#0B0F0E" : "#FFFFFF")
    readonly property color surfaceLow: tokColor(palette.surfaceLow, isDark ? "#181C1B" : "#F1F4F2")
    readonly property color surfaceContainer: tokColor(palette.surfaceContainer, isDark ? "#1C201F" : "#EBEFED")
    readonly property color surfaceHigh: tokColor(palette.surfaceHigh, isDark ? "#272B2A" : "#E6E9E7")
    readonly property color surfaceHighest: tokColor(palette.surfaceHighest, isDark ? "#313635" : "#E0E3E1")
    readonly property color surfaceVariant: tokColor(palette.surfaceVariant, isDark ? "#3F493F" : "#DAE6D7")

    readonly property color fgOnSurface: tokColor(palette.onSurface, isDark ? "#E0E3E1" : "#181C1B")
    readonly property color fgOnSurfaceVariant: tokColor(palette.onSurfaceVariant, isDark ? "#BECABC" : "#3F493F")
    readonly property color outline: tokColor(palette.outline, isDark ? "#889487" : "#6F7A6E")
    readonly property color outlineVariant: tokColor(palette.outlineVariant, isDark ? "#3F493F" : "#BECABC")
    readonly property color inverseSurface: tokColor(palette.inverseSurface, isDark ? "#E0E3E1" : "#2D3130")
    readonly property color fgOnInverseSurface: tokColor(palette.inverseOnSurface, isDark ? "#2D3130" : "#EEF1EF")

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
    readonly property real animScale: animationsEnabled ? Math.max(0.25, Math.min(2.5, Number(appearance.animationScale || 1.0))) : 0.0
    readonly property int animFast: Math.round(120 * animScale)
    readonly property int animDock: Math.round(180 * animScale)
    readonly property int animEnter: Math.round(260 * animScale)
    readonly property int animExit: Math.round(160 * animScale)

    readonly property string wallpaperPath: appearance.wallpaperPath || "/usr/share/backgrounds/yohaku/mineral-sculptural.svg"
    readonly property bool showGlobalMenu: shellCfg.topBarGlobalMenu !== false
    readonly property bool showDynamicIsland: shellCfg.topBarDynamicIsland !== false
    readonly property bool showWorkspaces: shellCfg.topBarWorkspaces !== false
    readonly property bool dockAutoHide: shellCfg.dockAutoHide === true
    readonly property int dockIconSize: shellCfg.dockIconSize || 34
    readonly property var pinnedApps: shellCfg.pinnedApps || ["org.gnome.Nautilus", "firefox", "foot"]
    readonly property var workspaceNames: shellCfg.workspaceNames || ["Focus", "Code", "Media", "Design", "Docs", "Lab"]

    function toggleTheme(): void {
        Quickshell.execDetached(["yohaku", "theme", "toggle"]);
    }

    function openSettingsHub(): void {
        Quickshell.execDetached(["yohaku-hub"]);
    }

    function colorWithAlpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
}
