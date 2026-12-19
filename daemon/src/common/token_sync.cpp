#include "token_sync.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QMap>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>

namespace yohaku {

namespace {

bool writeTextAtomic(const QString& path, const QByteArray& content) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    file.write(content);
    return file.commit();
}

QString detectAutoGraphicsProfile() {
    bool isIntel = false;
    bool hasVendor = false;
    QDir drmDir(QStringLiteral("/sys/class/drm"));
    for (const QString& card : drmDir.entryList({QStringLiteral("card*")}, QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (card.contains(QLatin1Char('-'))) {
            continue;
        }
        QFile vf(drmDir.filePath(card + QStringLiteral("/device/vendor")));
        if (!vf.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QString ven = QString::fromUtf8(vf.readAll()).trimmed().toLower();
        if (ven == QStringLiteral("0x8086")) {
            isIntel = true;
            hasVendor = true;
            break;
        }
        if (ven == QStringLiteral("0x1002") || ven == QStringLiteral("0x10de")) {
            hasVendor = true;
        }
    }

    qulonglong totalRamKb = 0;
    QFile memF(QStringLiteral("/proc/meminfo"));
    if (memF.open(QIODevice::ReadOnly)) {
        while (!memF.atEnd()) {
            const QByteArray line = memF.readLine();
            if (line.startsWith("MemTotal:")) {
                const QList<QByteArray> parts = line.simplified().split(' ');
                if (parts.size() >= 2) {
                    totalRamKb = parts.at(1).toULongLong();
                }
                break;
            }
        }
    }

    if (totalRamKb > 0 && totalRamKb <= 4400ULL * 1024ULL) {
        return QStringLiteral("low-mem");
    }
    if (isIntel) {
        return QStringLiteral("igpu");
    }
    if (totalRamKb > 0 && totalRamKb <= 8600ULL * 1024ULL) {
        return QStringLiteral("balanced");
    }
    return hasVendor ? QStringLiteral("ultra") : QStringLiteral("balanced");
}

void ensureMangoConfigSynced(const QString& cfgDir) {
    const QString confPath = cfgDir + QStringLiteral("/mango/config.conf");
    QFile f(confPath);
    if (!f.exists() || !f.open(QIODevice::ReadOnly)) {
        return;
    }
    QString text = QString::fromUtf8(f.readAll());
    f.close();
    if (text.contains(QStringLiteral("yohaku-config-v1.8.0"))) {
        return;
    }

    // Normalize legacy always_show_group_bar / floating_titlebar / tag_num defaults:
    // Yohaku SSD only applies when allow_csd==0 (patch 0004), so always_show_group_bar=1 gives
    // consistent Yohaku frames to SSD apps (including foot) without doubling CSD apps.
    text.replace(QRegularExpression(QStringLiteral("(?m)^always_show_group_bar=0$")), QStringLiteral("always_show_group_bar=1"));
    text.replace(QRegularExpression(QStringLiteral("(?m)^floating_titlebar=0$")), QStringLiteral("floating_titlebar=1"));
    text.replace(QRegularExpression(QStringLiteral("(?m)^tag_num=6$")), QStringLiteral("tag_num=1"));

    // Strip stale rules/shortcuts we are replacing cleanly (prevents conflict_check nag banners)
    QStringList kept;
    const QStringList lines = text.split(QLatin1Char('\n'));
    for (const QString& line : lines) {
        const QString t = line.trimmed();
        if (t.startsWith(QStringLiteral("bind=NONE,Print,spawn,yohaku screenshot")) ||
            t.startsWith(QStringLiteral("bind=SUPER+SHIFT,s,spawn,yohaku screenshot")) ||
            t.startsWith(QStringLiteral("bind=SUPER+SHIFT,3,spawn,yohaku screenshot")) ||
            t.startsWith(QStringLiteral("bind=SUPER+SHIFT,4,spawn,yohaku screenshot")) ||
            t.startsWith(QStringLiteral("bind=SUPER,v,spawn,yohaku clipboard")) ||
            t.startsWith(QStringLiteral("bind=NONE,XF86Audio")) ||
            t.startsWith(QStringLiteral("bind=NONE,XF86MonBrightness")) ||
            t.startsWith(QStringLiteral("gesturebind=none,up,3,")) ||
            t.startsWith(QStringLiteral("gesturebind=none,down,3,")) ||
            t.contains(QStringLiteral("layer_name:yohaku-screenshot")) ||
            t.contains(QStringLiteral("layer_name:yohaku-dismiss")) ||
            t.contains(QStringLiteral("layer_name:yohaku-clipboard")) ||
            t.contains(QStringLiteral("layer_name:yohaku-mission-control")) ||
            t.contains(QStringLiteral("layer_name:yohaku-startup-splash")) ||
            (t.startsWith(QStringLiteral("window_rule=")) &&
             (t.contains(QStringLiteral("allow_csd:1")) || t.contains(QStringLiteral("allow_csd:0")) ||
              t.contains(QStringLiteral("yohaku-hub")) || t.contains(QStringLiteral("org\\.yohaku\\.Hub")) ||
              t.contains(QStringLiteral("yohaku-welcome")) || t.contains(QStringLiteral("ScreenCastPicker")) ||
              t.contains(QStringLiteral("yohaku-notes")) || t.contains(QStringLiteral("yohaku-preview")) ||
              t.contains(QStringLiteral("NautilusPreviewer")) || t.contains(QStringLiteral("footclient")))) ||
            (t.startsWith(QStringLiteral("source_optional=")) && t.contains(QStringLiteral("yohaku-theme.conf"))) ||
            t.startsWith(QStringLiteral("# YohakuOS 1.3")) ||
            t.startsWith(QStringLiteral("# yohaku-config-v1.3")) ||
            t.startsWith(QStringLiteral("# yohaku-config-v1.4")) ||
            t.startsWith(QStringLiteral("# yohaku-config-v1.5")) ||
            t.startsWith(QStringLiteral("# yohaku-config-v1.6")) ||
            t.startsWith(QStringLiteral("# yohaku-config-v1.7")) ||
            t.startsWith(QStringLiteral("# yohaku-config-v1.8"))) {
            continue;
        }
        kept.append(line);
    }

    QString out = kept.join(QLatin1Char('\n')).trimmed();
    out += QStringLiteral(
        "\n\n# yohaku-config-v1.8.0 — Unified Yohaku Rules, Installer, Alacritty SSD, Notes/Preview/Clipboard & Theme Hook\n"
        "window_rule=app_id:^(yohaku-hub|org\\.yohaku\\.Hub|yohaku-welcome|org\\.yohaku\\.Welcome|yohaku-installer|org\\.yohaku\\.Installer|yohaku-notes|org\\.yohaku\\.Notes|yohaku-preview|org\\.yohaku\\.Preview)$,is_floating:1,allow_csd:1,ignore_maximize:0,ignore_minimize:0\n"
        "window_rule=app_id:^(yohaku-screencast-picker|org\\.yohaku\\.ScreenCastPicker)$,is_floating:1,allow_csd:1,ignore_maximize:1,ignore_minimize:1\n"
        "window_rule=app_id:^(org\\.gnome\\.NautilusPreviewer|sushi)$,is_floating:1,allow_csd:1,ignore_maximize:0,ignore_minimize:0\n"
        "window_rule=app_id:^(foot|footclient|Alacritty|alacritty)$,allow_csd:0,ignore_maximize:0,ignore_minimize:0\n"
        "window_rule=app_id:^(firefox.*|Navigator|org\\.mozilla\\..*|org\\.gnome\\..*|vivaldi.*|google-chrome.*|chromium.*|brave.*|code.*|Code|org\\.kde\\..*|electron.*|discord|Spotify|spotify|com\\.mitchellh\\.ghostty)$,allow_csd:1,ignore_maximize:0,ignore_minimize:0\n"
        "bind=NONE,Print,spawn,yohaku screenshot\n"
        "bind=SUPER+SHIFT,s,spawn,yohaku screenshot\n"
        "bind=SUPER+SHIFT,3,spawn,yohaku screenshot full\n"
        "bind=SUPER+SHIFT,4,spawn,yohaku screenshot region\n"
        "bind=SUPER,v,spawn,yohaku clipboard\n"
        "bind=NONE,XF86AudioRaiseVolume,spawn,yohaku osd vol-up\n"
        "bind=NONE,XF86AudioLowerVolume,spawn,yohaku osd vol-down\n"
        "bind=NONE,XF86AudioMute,spawn,yohaku osd vol-mute\n"
        "bind=NONE,XF86AudioMicMute,spawn,yohaku osd mic-mute\n"
        "bind=NONE,XF86MonBrightnessUp,spawn,yohaku osd bright-up\n"
        "bind=NONE,XF86MonBrightnessDown,spawn,yohaku osd bright-down\n"
        "gesturebind=none,up,3,spawn,yohaku mission\n"
        "gesturebind=none,down,3,spawn,yohaku expose\n"
        "layer_rule=animation_type_open:fade,animation_type_close:fade,no_shadow:1,no_blur:1,layer_name:yohaku-screenshot\n"
        "layer_rule=animation_type_open:fade,animation_type_close:fade,no_shadow:1,no_blur:0,layer_name:yohaku-clipboard\n"
        "layer_rule=animation_type_open:fade,animation_type_close:fade,no_shadow:1,no_blur:0,layer_name:yohaku-mission-control\n"
        "layer_rule=no_shadow:1,no_blur:1,no_animation:1,layer_name:yohaku-dismiss\n"
        "layer_rule=no_shadow:1,no_blur:1,no_animation:1,layer_name:yohaku-startup-splash\n"
        "\nsource_optional=~/.config/mango/yohaku-theme.conf\n");
    writeTextAtomic(confPath, out.toUtf8());
}

} // namespace

QString TokenSync::detectGpuVendorLabel() {
    QDir drmDir(QStringLiteral("/sys/class/drm"));
    for (const QString& card : drmDir.entryList({QStringLiteral("card*")}, QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (card.contains(QLatin1Char('-'))) {
            continue;
        }
        QFile vf(drmDir.filePath(card + QStringLiteral("/device/vendor")));
        if (!vf.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QString ven = QString::fromUtf8(vf.readAll()).trimmed().toLower();
        if (ven == QStringLiteral("0x8086")) return QStringLiteral("Intel Integrated Graphics (UHD / Iris)");
        if (ven == QStringLiteral("0x1002")) return QStringLiteral("AMD Radeon Graphics");
        if (ven == QStringLiteral("0x10de")) return QStringLiteral("NVIDIA Graphics");
    }
    return QStringLiteral("Wayland DRM / Virtual GPU");
}

QString TokenSync::resolveEffectiveGraphicsProfile(const QJsonObject& settings) {
    const QString req = settings.value(QStringLiteral("appearance")).toObject()
                            .value(QStringLiteral("graphicsProfile")).toString(QStringLiteral("auto")).trimmed().toLower();
    if (req == QStringLiteral("ultra") || req == QStringLiteral("balanced") ||
        req == QStringLiteral("igpu") || req == QStringLiteral("low-mem")) {
        return req;
    }
    return detectAutoGraphicsProfile();
}

TokenSync::TokenSync(const SettingsStore& store, QString homeDir)
    : m_store(store), m_homeDir(homeDir.isEmpty() ? QDir::homePath() : std::move(homeDir)) {}

QString TokenSync::xdgConfigHome() const {
    if (m_homeDir != QDir::homePath()) {
        return m_homeDir + QStringLiteral("/.config");
    }
    const QString env = qEnvironmentVariable("XDG_CONFIG_HOME");
    return env.isEmpty() ? (m_homeDir + QStringLiteral("/.config")) : env;
}

QString TokenSync::toHexRgbaMango(const QString& cssHex, const QString& alpha) {
    QString clean = cssHex.trimmed();
    if (clean.startsWith(QLatin1Char('#'))) {
        clean = clean.mid(1);
    }
    if (clean.size() == 8) {
        return QStringLiteral("0x") + clean;
    }
    if (clean.size() == 6) {
        return QStringLiteral("0x") + clean + alpha;
    }
    return QStringLiteral("0x00652Cff");
}

static QString gtkWindowControlsCss(bool forGtk4) {
    QString css = forGtk4 ? QStringLiteral(R"(/* YohakuOS Unified Headerbar Window Controls (GTK4 / libadwaita) */
headerbar windowcontrols > button,
windowcontrols > button,
headerbar button.titlebutton {
  min-width: 18px;
  min-height: 18px;
  padding: 0;
  margin: 8px 3px;
  border-radius: 9999px;
  border: none;
  box-shadow: none;
  background-image: none;
  color: #FFFFFF;
  -gtk-icon-size: 10px;
  transition: all 120ms ease-out;
}

headerbar windowcontrols > button > image,
windowcontrols > button > image,
headerbar button.titlebutton > image {
  min-width: 10px;
  min-height: 10px;
  background: none;
  background-color: transparent;
  background-image: none;
  border-radius: 0;
  box-shadow: none;
  color: #FFFFFF;
  -gtk-icon-size: 10px;
  margin: 0;
  padding: 0;
})") : QStringLiteral(R"(/* YohakuOS Unified Headerbar Window Controls (GTK3) */
headerbar windowcontrols > button,
headerbar button.titlebutton {
  min-width: 18px;
  min-height: 18px;
  padding: 0;
  margin: 6px 3px;
  border-radius: 9999px;
  border: none;
  box-shadow: none;
  background-image: none;
  color: #FFFFFF;
  transition: all 120ms ease-out;
}

headerbar windowcontrols > button > image,
headerbar button.titlebutton > image {
  background: none;
  background-color: transparent;
  background-image: none;
  color: #FFFFFF;
  -gtk-icon-transform: scale(0.75);
  margin: 0;
  padding: 0;
})");

    struct ControlColor {
        const char* cls;
        const char* baseHex;
        const char* hoverHex;
    };
    static constexpr ControlColor kControls[] = {
        {"minimize", "#F59E0B", "#FBBF24"},
        {"maximize", "#10B981", "#34D399"},
        {"close",    "#F43F5E", "#FB7185"},
    };
    for (const ControlColor& c : kControls) {
        const QString cls = QString::fromLatin1(c.cls);
        const QString selectors = forGtk4
            ? QStringLiteral("headerbar windowcontrols > button.%1,\nwindowcontrols > button.%1,\nheaderbar button.titlebutton.%1").arg(cls)
            : QStringLiteral("headerbar windowcontrols > button.%1,\nheaderbar button.titlebutton.%1").arg(cls);
        const QString hoverSelectors = forGtk4
            ? QStringLiteral("headerbar windowcontrols > button.%1:hover,\nwindowcontrols > button.%1:hover,\nheaderbar button.titlebutton.%1:hover").arg(cls)
            : QStringLiteral("headerbar windowcontrols > button.%1:hover,\nheaderbar button.titlebutton.%1:hover").arg(cls);
        css += QStringLiteral("\n\n%1 {\n  background-color: %2;\n}\n%3 {\n  background-color: %4;\n  box-shadow: 0 0 0 1px rgba(255, 255, 255, 0.42);\n}")
                   .arg(selectors, QString::fromLatin1(c.baseHex), hoverSelectors, QString::fromLatin1(c.hoverHex));
    }
    return css;
}

QString TokenSync::generateGtkCss(const QJsonObject& settings, const YohakuPalette& pal, bool forGtk4) {
    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    const int radius = app.value(QStringLiteral("windowRadius")).toInt(14);
    const QString uiFont = app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora"));
    const int fontSize = app.value(QStringLiteral("fontSize")).toInt(10);
    const bool highContrast = app.value(QStringLiteral("highContrast")).toBool(false);
    const QString borderCol = highContrast ? pal.onSurface : pal.outlineVariant;

    return QStringLiteral(R"(/* Auto-generated by YohakuOS TokenSync — Unified Mineral/Moss GTK3 & GTK4/libadwaita tokens */
@define-color accent_bg_color %1;
@define-color accent_fg_color %2;
@define-color accent_color %1;
@define-color window_bg_color %3;
@define-color window_fg_color %4;
@define-color view_bg_color %5;
@define-color view_fg_color %4;
@define-color headerbar_bg_color %6;
@define-color headerbar_fg_color %4;
@define-color card_bg_color %6;
@define-color card_fg_color %4;
@define-color popover_bg_color %5;
@define-color popover_fg_color %4;
@define-color sidebar_bg_color %6;
@define-color sidebar_fg_color %4;
@define-color destructive_bg_color %7;
@define-color destructive_fg_color %8;

* {
  font-family: "%9", "Ubuntu Sans", sans-serif;
  font-size: %10pt;
}

window, .background {
  background-color: %3;
  color: %4;
  border-radius: %11px;
}

headerbar {
  background-color: %6;
  color: %4;
  border-bottom: 1px solid %12;
  box-shadow: none;
}

button {
  border-radius: 9999px;
  background-color: %13;
  color: %4;
  border: 1px solid %12;
  transition: all 120ms ease-out;
}

button:hover {
  background-color: %14;
}

button.suggested-action {
  background-color: %1;
  color: %2;
  border-color: %1;
}

/* @YOHAKU_WINDOW_CONTROLS@ */

/* Custom YohakuOS Pill Sliders (GtkScale) */
scale trough {
  min-height: 8px;
  border-radius: 9999px;
  background-color: %14;
}

scale highlight {
  min-height: 8px;
  border-radius: 9999px;
  background-color: %1;
}

scale slider {
  min-width: 18px;
  min-height: 18px;
  margin: -5px 0;
  border-radius: 9999px;
  background-color: %5;
  border: 2px solid %1;
  box-shadow: 0 2px 6px rgba(0, 0, 0, 0.18);
}

/* Custom YohakuOS Switches */
switch {
  min-width: 44px;
  min-height: 24px;
  border-radius: 9999px;
  background-color: %14;
  border: 1px solid %12;
}

switch:checked {
  background-color: %1;
  border-color: %1;
}

switch slider {
  min-width: 18px;
  min-height: 18px;
  margin: 2px;
  border-radius: 9999px;
  background-color: %2;
}

scrollbar slider {
  min-width: 6px;
  min-height: 6px;
  border-radius: 9999px;
  background-color: %15;
}
)")
        .arg(pal.primary, pal.onPrimary, pal.background, pal.onSurface,
             pal.surfaceLowest, pal.surfaceLow, pal.error, pal.onError,
             uiFont)
        .arg(fontSize)
        .arg(radius)
        .arg(borderCol, pal.surfaceContainer, pal.surfaceHighest, pal.outline)
        .replace(QStringLiteral("/* @YOHAKU_WINDOW_CONTROLS@ */"), gtkWindowControlsCss(forGtk4));
}

bool TokenSync::writeShellTokens(const QJsonObject& settings, const YohakuPalette& pal) const {
    QString iconsDir = QStringLiteral("/usr/share/icons");
    const QString siblingIcons = QFileInfo(m_store.dataDir() + QStringLiteral("/../icons")).canonicalFilePath();
    const QStringList candidates{
        m_store.dataDir() + QStringLiteral("/icons"),
        siblingIcons,
        QStringLiteral("/usr/share/icons"),
    };
    for (const QString& c : candidates) {
        if (!c.isEmpty() && QFileInfo::exists(c + QStringLiteral("/yohaku-icons.json"))) {
            iconsDir = c;
            break;
        }
    }
    const QString gfxProfile = resolveEffectiveGraphicsProfile(settings);
    const QJsonObject root{
        {QStringLiteral("palette"), pal.toJson()},
        {QStringLiteral("settings"), settings},
        {QStringLiteral("brandDir"), m_store.dataDir() + QStringLiteral("/brand")},
        {QStringLiteral("iconsDir"), iconsDir},
        {QStringLiteral("effectiveGraphicsProfile"), gfxProfile},
        {QStringLiteral("gpuVendor"), detectGpuVendorLabel()},
    };
    return writeTextAtomic(
        m_store.configDir() + QStringLiteral("/shell-tokens.json"),
        QJsonDocument(root).toJson(QJsonDocument::Indented));
}

bool TokenSync::writeMangoThemeConf(const QJsonObject& settings, const YohakuPalette& pal) const {
    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    const QJsonObject win = settings.value(QStringLiteral("windowing")).toObject();

    auto safeAnimType = [](const QString& raw) -> QString {
        const QString v = raw.trimmed().toLower();
        if (v == QStringLiteral("zoom") || v == QStringLiteral("slide") ||
            v == QStringLiteral("fade") || v == QStringLiteral("none")) {
            return v;
        }
        return QStringLiteral("zoom");
    };

    const bool animOn = app.value(QStringLiteral("animationsEnabled")).toBool(true);
    const double animScale = qBound(0.4, app.value(QStringLiteral("animationScale")).toDouble(1.0), 2.5);
    const int durMove = qMax(40, qRound(220.0 * animScale));
    const int durOpen = qMax(40, qRound(260.0 * animScale));
    const int durTag = qMax(40, qRound(260.0 * animScale));
    const int durClose = qMax(40, qRound(160.0 * animScale));
    const int durFocus = qMax(30, qRound(120.0 * animScale));

    QString content = QStringLiteral(
        "# Auto-generated by yohakud TokenSync\n"
        "root_color=%1\n"
        "border_color=%2\n"
        "focus_color=%3\n"
        "maximized_screen_color=%4\n"
        "urgent_color=%5\n"
        "scratchpad_color=%6\n"
        "global_color=%7\n"
        "overlay_color=%8\n"
        "drop_color=%9\n"
        "split_color=%8\n"
        "shadows_color=%10\n"
        "border_radius=%11\n"
        "border_px=%12\n"
        "gap_inner_horizontal=%13\n"
        "gap_inner_vertical=%13\n"
        "gap_outer_horizontal=%14\n"
        "gap_outer_vertical=%14\n"
        "blur=%15\n"
        "blur_layer=%15\n"
        "blur_params_radius=%16\n"
        "shadows=%17\n"
        "animations=%18\n"
        "layer_animations=%18\n"
        "cursor_theme=%19\n"
        "cursor_size=%20\n"
        "xkb_rules_layout=%21\n"
        "repeat_rate=%22\n"
        "repeat_delay=%23\n"
        "tap_to_click=%24\n"
        "trackpad_natural_scrolling=%25\n"
        "enable_floating_snap=%26\n"
        "snap_distance=%27\n"
        "sloppy_focus=%28\n"
        "floating_titlebar=1\n"
        "always_show_group_bar=%34\n"
        "enable_border_resize=1\n"
        "border_resize_size=12\n"
        "group_bar_height=34\n"
        "group_bar_close_button_enable=1\n"
        "group_bar_button_size=18\n"
        "group_bar_button_margin=12\n"
        "group_bar_button_color=0xF43F5Eff\n"
        "group_bar_decorate_font_desc=%29 10\n"
        "group_bar_decorate_fg_color=%30\n"
        "group_bar_decorate_bg_color=%31\n"
        "group_bar_decorate_focus_fg_color=%32\n"
        "group_bar_decorate_focus_bg_color=%33\n"
        "group_bar_decorate_border_color=%2\n"
        "group_bar_decorate_border_width=0\n"
        "group_bar_decorate_corner_radius=%11\n"
        "group_bar_decorate_padding_x=10\n"
        "group_bar_decorate_padding_y=4\n")
        .arg(toHexRgbaMango(pal.background),
             toHexRgbaMango(pal.outlineVariant),
             toHexRgbaMango(pal.primary),
             toHexRgbaMango(pal.primaryContainer),
             toHexRgbaMango(pal.error),
             toHexRgbaMango(pal.secondary),
             toHexRgbaMango(pal.tertiary),
             toHexRgbaMango(pal.secondaryContainer),
             toHexRgbaMango(pal.primary, QStringLiteral("44")),
             pal.isDark ? QStringLiteral("0x00000066") : QStringLiteral("0x0000002e"))
        .arg(app.value(QStringLiteral("windowRadius")).toInt(16))
        .arg(app.value(QStringLiteral("highContrast")).toBool(false)
                 ? qMax(3, win.value(QStringLiteral("borderWidth")).toInt(2))
                 : win.value(QStringLiteral("borderWidth")).toInt(2))
        .arg(win.value(QStringLiteral("gapsInner")).toInt(8))
        .arg(win.value(QStringLiteral("gapsOuter")).toInt(10))
        .arg(app.value(QStringLiteral("blurEnabled")).toBool(true) ? 1 : 0)
        .arg(qBound(1,
                    (resolveEffectiveGraphicsProfile(settings) == QStringLiteral("low-mem"))
                        ? qMin(app.value(QStringLiteral("blurRadius")).toInt(8), 4)
                        : ((resolveEffectiveGraphicsProfile(settings) == QStringLiteral("igpu"))
                               ? qMin(app.value(QStringLiteral("blurRadius")).toInt(8), 6)
                               : ((resolveEffectiveGraphicsProfile(settings) == QStringLiteral("balanced"))
                                      ? qMin(app.value(QStringLiteral("blurRadius")).toInt(8), 7)
                                      : app.value(QStringLiteral("blurRadius")).toInt(8))),
                    14))
        .arg(app.value(QStringLiteral("shadowsEnabled")).toBool(true) ? 1 : 0)
        .arg(animOn ? 1 : 0)
        .arg(app.value(QStringLiteral("cursorTheme")).toString(QStringLiteral("Yohaku-Cursor")))
        .arg(app.value(QStringLiteral("cursorSize")).toInt(24))
        .arg(win.value(QStringLiteral("keyboardLayout")).toString(QStringLiteral("us")))
        .arg(win.value(QStringLiteral("repeatRate")).toInt(30))
        .arg(win.value(QStringLiteral("repeatDelay")).toInt(400))
        .arg(win.value(QStringLiteral("tapToClick")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("naturalScroll")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("floatingSnap")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("snapDistance")).toInt(32))
        .arg(win.value(QStringLiteral("sloppyFocus")).toBool(false) ? 1 : 0)
        .arg(app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora")),
             toHexRgbaMango(pal.onSurfaceVariant),
             toHexRgbaMango(pal.surfaceLow),
             toHexRgbaMango(pal.onSurface),
             toHexRgbaMango(pal.surfaceContainer))
        .arg(win.value(QStringLiteral("alwaysShowTitlebars")).toBool(true) ? 1 : 0);

    const QString gfxProfile = resolveEffectiveGraphicsProfile(settings);
    const bool shadowsOn = app.value(QStringLiteral("shadowsEnabled")).toBool(true);
    int blurOpt = 1;
    int blurPasses = 2;
    QString blurNoise = QStringLiteral("0.00");
    int layerShadows = shadowsOn ? 1 : 0;
    int shadowSize = 10;
    int shadowBlur = 14;
    if (gfxProfile == QStringLiteral("ultra")) {
        blurOpt = 0;
        blurPasses = 3;
        blurNoise = QStringLiteral("0.02");
        shadowSize = 14;
        shadowBlur = 24;
    } else if (gfxProfile == QStringLiteral("balanced")) {
        blurOpt = 1;
        blurPasses = 2;
        blurNoise = QStringLiteral("0.01");
        shadowSize = 12;
        shadowBlur = 18;
    } else if (gfxProfile == QStringLiteral("low-mem")) {
        blurOpt = 1;
        blurPasses = 1;
        blurNoise = QStringLiteral("0.00");
        layerShadows = 0;
        shadowSize = 8;
        shadowBlur = 8;
    }

    content += QStringLiteral(
        "\n# SceneFX Smoothness Profile (%1)\n"
        "blur_optimized=%2\n"
        "blur_params_num_passes=%3\n"
        "blur_params_noise=%4\n"
        "layer_shadows=%5\n"
        "shadows_size=%6\n"
        "shadows_blur=%7\n")
        .arg(gfxProfile)
        .arg(blurOpt)
        .arg(blurPasses)
        .arg(blurNoise)
        .arg(layerShadows)
        .arg(shadowSize)
        .arg(shadowBlur);

    content += QStringLiteral(
        "animation_type_open=%1\n"
        "animation_type_close=%2\n"
        "animation_duration_move=%3\n"
        "animation_duration_open=%4\n"
        "animation_duration_tag=%5\n"
        "animation_duration_close=%6\n"
        "animation_duration_focus=%7\n")
        .arg(safeAnimType(app.value(QStringLiteral("animationTypeOpen")).toString(QStringLiteral("zoom"))),
             safeAnimType(app.value(QStringLiteral("animationTypeClose")).toString(QStringLiteral("zoom"))))
        .arg(durMove)
        .arg(durOpen)
        .arg(durTag)
        .arg(durClose)
        .arg(durFocus);

    content += QStringLiteral(
        "\n# Extended macOS-Parity Input, Hot Corner & Workspace Sync\n"
        "enable_hotarea=%1\n"
        "xkb_rules_layout=%2\n"
        "repeat_rate=%3\n"
        "repeat_delay=%4\n"
        "numlock_on=%5\n"
        "tap_to_click=%6\n"
        "tap_and_drag=%7\n"
        "trackpad_natural_scrolling=%8\n"
        "trackpad_disable_while_typing=%9\n"
        "trackpad_accel_speed=%10\n"
        "trackpad_scroll_factor=%11\n"
        "trackpad_left_handed=%12\n"
        "mouse_natural_scrolling=%13\n"
        "mouse_accel_speed=%14\n"
        "axis_scroll_factor=%15\n"
        "mouse_left_handed=%16\n"
        "disable_middle_paste=%17\n"
        "cursor_theme=%18\n"
        "cursor_size=%19\n")
        .arg(win.value(QStringLiteral("enableHotarea")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("keyboardLayout")).toString(QStringLiteral("us")))
        .arg(win.value(QStringLiteral("repeatRate")).toInt(30))
        .arg(win.value(QStringLiteral("repeatDelay")).toInt(400))
        .arg(win.value(QStringLiteral("numlockOn")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("tapToClick")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("tapAndDrag")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("trackpadNaturalScroll")).toBool(true) ? 1 : 0)
        .arg(win.value(QStringLiteral("trackpadDisableWhileTyping")).toBool(true) ? 1 : 0)
        .arg(QString::number(win.value(QStringLiteral("trackpadSpeed")).toDouble(0.0), 'f', 2))
        .arg(QString::number(win.value(QStringLiteral("trackpadScrollFactor")).toDouble(1.0), 'f', 2))
        .arg(win.value(QStringLiteral("trackpadLeftHanded")).toBool(false) ? 1 : 0)
        .arg(win.value(QStringLiteral("mouseNaturalScroll")).toBool(false) ? 1 : 0)
        .arg(QString::number(win.value(QStringLiteral("mouseSpeed")).toDouble(0.0), 'f', 2))
        .arg(QString::number(win.value(QStringLiteral("mouseScrollFactor")).toDouble(1.0), 'f', 2))
        .arg(win.value(QStringLiteral("mouseLeftHanded")).toBool(false) ? 1 : 0)
        .arg(win.value(QStringLiteral("disableMiddlePaste")).toBool(false) ? 1 : 0)
        .arg(app.value(QStringLiteral("cursorTheme")).toString(QStringLiteral("Yohaku-Cursor")))
        .arg(app.value(QStringLiteral("cursorSize")).toInt(24));

    const QJsonObject sh = settings.value(QStringLiteral("shell")).toObject();
    int wsCount = sh.value(QStringLiteral("workspaceCount")).toInt(-1);
    if (wsCount < 1) {
        wsCount = win.value(QStringLiteral("workspaceCount")).toInt(1);
    }
    wsCount = qBound(1, wsCount, 9);

    content += QStringLiteral(
        "\n# Dynamic Workspace Count & Lightweight 4-Finger Overview\n"
        "tag_num=%1\n"
        "overview_gap_inner=8\n"
        "overview_gap_outer=20\n"
        "workspace_overview_gap=10\n"
        "workspace_overview_unfocused_dim_opacity=0.10\n"
        "animation_duration_workspace_overview_open=180\n"
        "animation_duration_workspace_overview_close=140\n")
        .arg(wsCount);

    const QJsonArray customShortcuts = win.value(QStringLiteral("customShortcuts")).toArray();
    if (!customShortcuts.isEmpty()) {
        content += QStringLiteral("\n# User Custom Keyboard Shortcuts\n");
        for (const QJsonValue& val : customShortcuts) {
            const QJsonObject sc = val.toObject();
            const QString mods = sc.value(QStringLiteral("mods")).toString(QStringLiteral("SUPER")).trimmed().remove(QLatin1Char('\n'));
            const QString key = sc.value(QStringLiteral("key")).toString().trimmed().remove(QLatin1Char('\n'));
            const QString action = sc.value(QStringLiteral("action")).toString().trimmed().remove(QLatin1Char('\n'));
            if (mods.isEmpty() || key.isEmpty() || action.isEmpty()) {
                continue;
            }
            const QString dispatchLine = action.contains(QLatin1Char(','))
                ? action
                : (QStringLiteral("spawn,") + action);
            content += QStringLiteral("bind=%1,%2,%3\n").arg(mods, key, dispatchLine);
        }
    }

    const QJsonObject displays = settings.value(QStringLiteral("displays")).toObject();
    if (!displays.isEmpty()) {
        auto transformToRr = [](const QString& tr) -> int {
            const QString t = tr.trimmed().toLower();
            if (t == QStringLiteral("90")) return 1;
            if (t == QStringLiteral("180")) return 2;
            if (t == QStringLiteral("270")) return 3;
            if (t == QStringLiteral("flipped")) return 4;
            if (t == QStringLiteral("flipped-90")) return 5;
            if (t == QStringLiteral("flipped-180")) return 6;
            if (t == QStringLiteral("flipped-270")) return 7;
            return 0;
        };
        QStringList rules;
        for (auto it = displays.constBegin(); it != displays.constEnd(); ++it) {
            const QString outName = it.key().trimmed();
            if (outName.isEmpty() || outName.contains(QLatin1Char(',')) || outName.contains(QLatin1Char('\n'))) {
                continue;
            }
            const QJsonObject d = it.value().toObject();
            QStringList parts{QStringLiteral("name:%1").arg(outName)};
            const int w = d.value(QStringLiteral("width")).toInt(0);
            const int h = d.value(QStringLiteral("height")).toInt(0);
            const double refresh = d.value(QStringLiteral("refresh")).toDouble(0.0);
            if (w > 0 && h > 0 && refresh > 0.0) {
                parts << QStringLiteral("width:%1").arg(w)
                      << QStringLiteral("height:%1").arg(h)
                      << QStringLiteral("refresh:%1").arg(QString::number(refresh, 'f', 3));
            }
            if (d.contains(QStringLiteral("scale"))) {
                const double sc = qBound(0.25, d.value(QStringLiteral("scale")).toDouble(1.0), 4.0);
                parts << QStringLiteral("scale:%1").arg(QString::number(sc, 'f', 2));
            }
            if (d.contains(QStringLiteral("posX")) && d.contains(QStringLiteral("posY"))) {
                parts << QStringLiteral("x:%1").arg(d.value(QStringLiteral("posX")).toInt(0))
                      << QStringLiteral("y:%1").arg(d.value(QStringLiteral("posY")).toInt(0));
            }
            parts << QStringLiteral("rr:%1").arg(transformToRr(d.value(QStringLiteral("transform")).toString(QStringLiteral("normal"))));
            if (d.contains(QStringLiteral("adaptiveSync"))) {
                const bool vrr = d.value(QStringLiteral("adaptiveSync")).toString().trimmed().toLower() == QStringLiteral("enabled");
                parts << QStringLiteral("vrr:%1").arg(vrr ? 1 : 0);
            }
            rules << (QStringLiteral("monitor_rule=") + parts.join(QLatin1Char(',')));
        }
        if (!rules.isEmpty()) {
            content += QStringLiteral("\n# Persisted Display Layout Rules\n") + rules.join(QLatin1Char('\n')) + QLatin1Char('\n');
        }
    }

    return writeTextAtomic(xdgConfigHome() + QStringLiteral("/mango/yohaku-theme.conf"), content.toUtf8());
}

QStringList TokenSync::buildSwayidleArgs(const QJsonObject& settings) {
    const QJsonObject pwr = settings.value(QStringLiteral("power")).toObject();
    const int lockSec = qMax(0, pwr.value(QStringLiteral("screenLockTimeoutSec")).toInt(300));
    const int suspendSec = qMax(0, pwr.value(QStringLiteral("autoSuspendSec")).toInt(0));
    const bool lockOnSuspend = pwr.value(QStringLiteral("lockOnSuspend")).toBool(true);

    if (lockSec == 0 && suspendSec == 0 && !lockOnSuspend) {
        return {};
    }

    QStringList args{QStringLiteral("-w")};
    if (lockSec > 0) {
        args << QStringLiteral("timeout") << QString::number(lockSec) << QStringLiteral("yohaku lock");
    }
    if (suspendSec > 0) {
        args << QStringLiteral("timeout") << QString::number(suspendSec) << QStringLiteral("systemctl suspend");
    }
    if (lockOnSuspend) {
        args << QStringLiteral("before-sleep") << QStringLiteral("yohaku lock");
    }
    return args;
}

bool TokenSync::writeGtkThemes(const QJsonObject& settings, const YohakuPalette& pal) const {
    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    const QString iconTheme = app.value(QStringLiteral("iconTheme")).toString(
        SettingsStore::defaultIconThemeForMode(pal.id));
    const QString cursorTheme = app.value(QStringLiteral("cursorTheme")).toString(QStringLiteral("Yohaku-Cursor"));
    const int cursorSize = app.value(QStringLiteral("cursorSize")).toInt(24);
    const QString uiFont = app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora"));
    const int fontSize = app.value(QStringLiteral("fontSize")).toInt(10);

    const QString settingsIni = QStringLiteral(
        "[Settings]\n"
        "gtk-theme-name=%1\n"
        "gtk-icon-theme-name=%2\n"
        "gtk-font-name=%3 %4\n"
        "gtk-cursor-theme-name=%5\n"
        "gtk-cursor-theme-size=%6\n"
        "gtk-application-prefer-dark-theme=%7\n"
        "gtk-decoration-layout=:minimize,maximize,close\n"
        "gtk-shell-shows-menubar=1\n")
        .arg(pal.isDark ? QStringLiteral("Adwaita-dark") : QStringLiteral("Adwaita"),
             iconTheme,
             uiFont)
        .arg(fontSize)
        .arg(cursorTheme)
        .arg(cursorSize)
        .arg(pal.isDark ? 1 : 0);

    const QByteArray gtk3CssBytes = generateGtkCss(settings, pal, false).toUtf8();
    const QByteArray gtk4CssBytes = generateGtkCss(settings, pal, true).toUtf8();
    const QByteArray iniBytes = settingsIni.toUtf8();

    const QString cfg = xdgConfigHome();
    bool ok = true;
    ok &= writeTextAtomic(cfg + QStringLiteral("/gtk-3.0/gtk.css"), gtk3CssBytes);
    ok &= writeTextAtomic(cfg + QStringLiteral("/gtk-3.0/settings.ini"), iniBytes);
    ok &= writeTextAtomic(cfg + QStringLiteral("/gtk-4.0/gtk.css"), gtk4CssBytes);
    ok &= writeTextAtomic(cfg + QStringLiteral("/gtk-4.0/settings.ini"), iniBytes);
    return ok;
}

bool TokenSync::writeQtPaletteAndCt(const QJsonObject& settings, const YohakuPalette& pal) const {
    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    const QJsonObject qtJson{
        {QStringLiteral("palette"), pal.toJson()},
        {QStringLiteral("fontUi"), app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora"))},
        {QStringLiteral("fontDisplay"), app.value(QStringLiteral("fontDisplay")).toString(QStringLiteral("Ubuntu Sans"))},
        {QStringLiteral("fontMono"), app.value(QStringLiteral("fontMono")).toString(QStringLiteral("Red Hat Mono"))},
        {QStringLiteral("fontSize"), app.value(QStringLiteral("fontSize")).toInt(10)},
        {QStringLiteral("iconTheme"), app.value(QStringLiteral("iconTheme")).toString(
            SettingsStore::defaultIconThemeForMode(pal.id))},
        {QStringLiteral("windowRadius"), app.value(QStringLiteral("windowRadius")).toInt(16)},
    };
    bool ok = writeTextAtomic(
        m_store.configDir() + QStringLiteral("/qt-palette.json"),
        QJsonDocument(qtJson).toJson(QJsonDocument::Indented));

    const QString qtctConf = QStringLiteral(
        "[Appearance]\n"
        "icon_theme=%1\n"
        "style=yohaku\n"
        "\n"
        "[Fonts]\n"
        "general=\"%2,%3,-1,5,400,0,0,0,0,0\"\n"
        "fixed=\"%4,%3,-1,5,400,0,0,0,0,0\"\n")
        .arg(app.value(QStringLiteral("iconTheme")).toString(
                 SettingsStore::defaultIconThemeForMode(pal.id)),
             app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora")))
        .arg(app.value(QStringLiteral("fontSize")).toInt(10))
        .arg(app.value(QStringLiteral("fontMono")).toString(QStringLiteral("Red Hat Mono")));

    const QString cfg = xdgConfigHome();
    ok &= writeTextAtomic(cfg + QStringLiteral("/qt6ct/qt6ct.conf"), qtctConf.toUtf8());
    ok &= writeTextAtomic(cfg + QStringLiteral("/qt5ct/qt5ct.conf"), qtctConf.toUtf8());
    return ok;
}

bool TokenSync::writeTerminalThemes(const QJsonObject& settings, const YohakuPalette& pal) const {
    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    const QString monoFont = app.value(QStringLiteral("fontMono")).toString(QStringLiteral("Red Hat Mono"));
    const QString uiFont = app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora"));
    const int fontSize = app.value(QStringLiteral("fontSize")).toInt(10) + 1;

    auto stripHash = [](const QString& hex) {
        return hex.startsWith(QLatin1Char('#')) ? hex.mid(1) : hex;
    };
    auto argbHex = [&stripHash](const QString& hex) {
        const QString h = stripHash(hex);
        return h.size() == 6 ? (QStringLiteral("ff") + h) : h;
    };

    const QString footIni = QStringLiteral(
        "# Auto-generated by yohakud TokenSync\n"
        "[main]\n"
        "font=%1:size=%2\n"
        "pad=14x14\n"
        "\n"
        "[csd]\n"
        "preferred=server\n"
        "size=28\n"
        "font=%9\n"
        "color=%10\n"
        "hide-when-maximized=no\n"
        "double-click-to-maximize=yes\n"
        "border-width=0\n"
        "button-width=28\n"
        "button-color=%11\n"
        "button-minimize-color=ffD97706\n"
        "button-maximize-color=ff059669\n"
        "button-close-color=ffE11D48\n"
        "\n"
        "[colors]\n"
        "alpha=0.95\n"
        "background=%3\n"
        "foreground=%4\n"
        "regular2=%5\n"
        "regular3=%6\n"
        "regular1=%7\n"
        "selection-background=%5\n"
        "selection-foreground=%8\n")
        .arg(monoFont)
        .arg(fontSize)
        .arg(stripHash(pal.surfaceLowest),
             stripHash(pal.onSurface),
             stripHash(pal.primary),
             stripHash(pal.secondary),
             stripHash(pal.error),
             stripHash(pal.onPrimary),
             uiFont,
             argbHex(pal.surfaceContainer),
             argbHex(pal.onSurface));

    const QString fishConf = QStringLiteral(
        "# Auto-generated by yohakud TokenSync\n"
        "set -g yohaku_theme_mode \"%1\"\n"
        "set -g fish_color_command \"%2\"\n"
        "set -g fish_color_param \"%3\"\n"
        "set -g fish_color_error \"%4\"\n\n"
        "alias yfetch 'yohaku fetch'\n\n"
        "function fastfetch --wraps fastfetch --description \"YohakuOS Fastfetch with crispy logo\"\n"
        "    if contains -- --logo $argv; or contains -- -l $argv; or contains -- --help $argv; or contains -- -h $argv; or contains -- --version $argv; or contains -- --list-modules $argv; or contains -- --format $argv\n"
        "        command fastfetch $argv\n"
        "    else if command -q yohaku\n"
        "        yohaku fetch $argv\n"
        "    else\n"
        "        command fastfetch $argv\n"
        "    end\n"
        "end\n")
        .arg(pal.id,
             stripHash(pal.primary),
             stripHash(pal.onSurface),
             stripHash(pal.error));

    const QString cfg = xdgConfigHome();
    const QString yohakuFootPath = cfg + QStringLiteral("/foot/yohaku.ini");
    const QString mainFootPath = cfg + QStringLiteral("/foot/foot.ini");
    bool ok = true;
    ok &= writeTextAtomic(yohakuFootPath, footIni.toUtf8());

    QString mainFootText;
    QFile mainFootFile(mainFootPath);
    if (mainFootFile.exists() && mainFootFile.open(QIODevice::ReadOnly)) {
        mainFootText = QString::fromUtf8(mainFootFile.readAll());
        mainFootFile.close();
    }
    if (!mainFootText.contains(QStringLiteral("yohaku.ini"))) {
        if (!mainFootText.isEmpty() && !mainFootText.endsWith(QLatin1Char('\n'))) {
            mainFootText += QLatin1Char('\n');
        }
        mainFootText += QStringLiteral("include=%1\n").arg(yohakuFootPath);
        ok &= writeTextAtomic(mainFootPath, mainFootText.toUtf8());
    }

    ok &= writeTextAtomic(cfg + QStringLiteral("/fish/conf.d/yohaku.fish"), fishConf.toUtf8());

    // Write theme-synced Alacritty configuration (keeps user config intact via general.import)
    const QString alacrittyTheme = QStringLiteral(
        "# Auto-generated by yohakud TokenSync\n"
        "[window]\n"
        "padding = { x = 14, y = 12 }\n"
        "opacity = 0.95\n"
        "decorations = \"Full\"\n\n"
        "[font]\n"
        "size = %1\n"
        "normal = { family = \"%2\", style = \"Regular\" }\n\n"
        "[colors.primary]\n"
        "background = \"%3\"\n"
        "foreground = \"%4\"\n\n"
        "[colors.selection]\n"
        "text = \"%5\"\n"
        "background = \"%6\"\n\n"
        "[colors.normal]\n"
        "black = \"%7\"\n"
        "red = \"%8\"\n"
        "green = \"%6\"\n"
        "yellow = \"%9\"\n"
        "blue = \"%6\"\n"
        "magenta = \"%9\"\n"
        "cyan = \"%6\"\n"
        "white = \"%4\"\n")
        .arg(fontSize)
        .arg(monoFont,
             pal.surfaceLowest,
             pal.onSurface,
             pal.onPrimary,
             pal.primary,
             pal.surfaceContainer,
             pal.error,
             pal.secondary);
    const QString yohakuAlacrittyPath = cfg + QStringLiteral("/alacritty/yohaku-theme.toml");
    const QString mainAlacrittyPath = cfg + QStringLiteral("/alacritty/alacritty.toml");
    ok &= writeTextAtomic(yohakuAlacrittyPath, alacrittyTheme.toUtf8());

    QString mainAlacrittyText;
    QFile mainAlacrittyFile(mainAlacrittyPath);
    if (mainAlacrittyFile.exists() && mainAlacrittyFile.open(QIODevice::ReadOnly)) {
        mainAlacrittyText = QString::fromUtf8(mainAlacrittyFile.readAll());
        mainAlacrittyFile.close();
    }
    if (!mainAlacrittyText.contains(QStringLiteral("yohaku-theme.toml"))) {
        const QString importBlock = QStringLiteral("[general]\nimport = [\"%1\"]\n").arg(yohakuAlacrittyPath);
        if (mainAlacrittyText.trimmed().isEmpty()) {
            mainAlacrittyText = importBlock;
        } else {
            mainAlacrittyText = importBlock + QLatin1Char('\n') + mainAlacrittyText;
        }
        ok &= writeTextAtomic(mainAlacrittyPath, mainAlacrittyText.toUtf8());
    }

    // Write theme-synced Fastfetch configuration
    const QString brandBase = m_store.dataDir() + QStringLiteral("/brand");
    const QString iconRel = (pal.id == QStringLiteral("moss"))
        ? QStringLiteral("icons/yohaku-icon-moss.png")
        : ((pal.id == QStringLiteral("sakura") || pal.id == QStringLiteral("mineral"))
               ? QStringLiteral("icons/yohaku-icon-mineral.png")
               : QStringLiteral("icons/yohaku-icon-scenic.png"));
    const QString pngLogoPath = brandBase + QLatin1Char('/') + iconRel;
    const QString asciiLogoPath = brandBase + QStringLiteral("/yohaku-logo-ascii.txt");
    auto hasLibPrefix = [](const QString& prefix) {
        for (const QString& dir : {QStringLiteral("/usr/lib/x86_64-linux-gnu"),
                                   QStringLiteral("/usr/lib/aarch64-linux-gnu"),
                                   QStringLiteral("/usr/lib")}) {
            if (!QDir(dir).entryList({prefix + QLatin1Char('*')}, QDir::Files).isEmpty()) {
                return true;
            }
        }
        return false;
    };
    const bool useImageLogo = QFileInfo::exists(pngLogoPath) &&
                              hasLibPrefix(QStringLiteral("libMagickWand-7.Q16")) &&
                              hasLibPrefix(QStringLiteral("libchafa"));

    QJsonObject logoObj{
        {QStringLiteral("type"), useImageLogo ? QStringLiteral("auto") : QStringLiteral("file")},
        {QStringLiteral("source"), useImageLogo ? pngLogoPath : asciiLogoPath},
        {QStringLiteral("padding"), QJsonObject{
            {QStringLiteral("top"), 1},
            {QStringLiteral("left"), 2},
            {QStringLiteral("right"), 3},
        }},
        {QStringLiteral("color"), QJsonObject{
            {QStringLiteral("1"), pal.primary},
            {QStringLiteral("2"), pal.secondary},
            {QStringLiteral("3"), pal.onSurface},
            {QStringLiteral("4"), pal.onSurfaceVariant},
        }},
    };
    if (useImageLogo) {
        logoObj.insert(QStringLiteral("width"), 28);
        logoObj.insert(QStringLiteral("height"), 14);
        logoObj.insert(QStringLiteral("preserveAspectRatio"), true);
    }

    const QJsonObject fastfetchRoot{
        {QStringLiteral("$schema"), QStringLiteral("https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json")},
        {QStringLiteral("logo"), logoObj},
        {QStringLiteral("display"), QJsonObject{
            {QStringLiteral("separator"), QStringLiteral("  ")},
            {QStringLiteral("color"), QJsonObject{
                {QStringLiteral("keys"), pal.primary},
                {QStringLiteral("title"), pal.secondary},
            }},
        }},
        {QStringLiteral("modules"), QJsonArray{
            QStringLiteral("title"),
            QStringLiteral("separator"),
            QJsonObject{{QStringLiteral("type"), QStringLiteral("custom")}, {QStringLiteral("key"), QStringLiteral("OS")}, {QStringLiteral("format"), QStringLiteral("YohakuOS 1.8 (Wayland)")}},
            QJsonObject{{QStringLiteral("type"), QStringLiteral("custom")}, {QStringLiteral("key"), QStringLiteral("DE")}, {QStringLiteral("format"), QStringLiteral("YohakuOS · Quickshell v0.3.2")}},
            QJsonObject{{QStringLiteral("type"), QStringLiteral("custom")}, {QStringLiteral("key"), QStringLiteral("WM")}, {QStringLiteral("format"), QStringLiteral("Yohaku-Mango (wlroots + SceneFX)")}},
            QJsonObject{{QStringLiteral("type"), QStringLiteral("custom")}, {QStringLiteral("key"), QStringLiteral("Theme")}, {QStringLiteral("format"), pal.label + QStringLiteral(" · TokenSync")}},
            QStringLiteral("kernel"),
            QStringLiteral("uptime"),
            QStringLiteral("packages"),
            QStringLiteral("shell"),
            QStringLiteral("terminal"),
            QStringLiteral("display"),
            QStringLiteral("cpu"),
            QStringLiteral("gpu"),
            QStringLiteral("memory"),
            QStringLiteral("disk"),
            QStringLiteral("battery"),
            QStringLiteral("colors"),
        }},
    };
    ok &= writeTextAtomic(cfg + QStringLiteral("/fastfetch/config.jsonc"),
                          QJsonDocument(fastfetchRoot).toJson(QJsonDocument::Indented));
    return ok;
}

bool TokenSync::writePortalConfig() const {
    const QString portalConf = xdgConfigHome() + QStringLiteral("/xdg-desktop-portal-wlr/config");
    QFile existing(portalConf);
    if (existing.exists() && existing.open(QIODevice::ReadOnly)) {
        const QString cur = QString::fromUtf8(existing.readAll());
        existing.close();
        if (!cur.contains(QStringLiteral("# Auto-generated by yohakud"))) {
            return true;
        }
    }
    const QByteArray data = QByteArrayLiteral(
        "# Auto-generated by yohakud TokenSync — YohakuOS ScreenCast Picker\n"
        "[screencast]\n"
        "chooser_type=dmenu\n"
        "chooser_cmd=yohaku-screencast-picker\n");
    return writeTextAtomic(portalConf, data);
}

bool TokenSync::writeGreeterConfig(const QJsonObject& settings, const YohakuPalette& pal) const {
    if (m_homeDir != QDir::homePath()) {
        return true;
    }

    const QString sddmUserConf = QStringLiteral("/usr/share/sddm/themes/yohaku-sddm/theme.conf.user");
    const QFileInfo confInfo(sddmUserConf);
    if (!confInfo.exists() || !confInfo.isWritable()) {
        return true;
    }

    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    QString wp = app.value(QStringLiteral("wallpaperPath")).toString(
        QStringLiteral("/usr/share/backgrounds/yohaku/yohaku-fuji-dusk.png"));
    if (wp.startsWith(QStringLiteral("~/"))) {
        wp = QDir::homePath() + wp.mid(1);
    }

    QString greeterBg = wp;
    if (!wp.startsWith(QStringLiteral("/usr/share/"))) {
        const QFileInfo wpInfo(wp);
        const QString greeterDir = QStringLiteral("/var/lib/yohaku/greeter");
        if (wpInfo.exists() && wpInfo.isFile() && QFileInfo(greeterDir).isWritable()) {
            const QString ext = wpInfo.suffix().isEmpty() ? QStringLiteral("png") : wpInfo.suffix();
            const QString dst = greeterDir + QStringLiteral("/live-wallpaper.") + ext;
            QFile srcFile(wp);
            if (srcFile.open(QIODevice::ReadOnly)) {
                QSaveFile out(dst);
                if (out.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                    out.write(srcFile.readAll());
                    if (out.commit()) {
                        QFile::setPermissions(dst, QFileDevice::ReadOwner | QFileDevice::WriteOwner |
                                                   QFileDevice::ReadGroup | QFileDevice::ReadOther);
                        greeterBg = dst;
                    }
                }
            }
        }
    }

    const QString conf = QStringLiteral(
        "[General]\n"
        "background=%1\n"
        "themeMode=%2\n"
        "fontDisplay=%3\n"
        "fontUi=%4\n"
        "fontMono=%5\n")
        .arg(greeterBg,
             pal.id,
             app.value(QStringLiteral("fontDisplay")).toString(QStringLiteral("Ubuntu Sans")),
             app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora")),
             app.value(QStringLiteral("fontMono")).toString(QStringLiteral("Red Hat Mono")));

    // Write in-place (never QSaveFile) because /usr/share/sddm/themes/yohaku-sddm is root-owned 0755
    // while theme.conf.user itself is pre-created writable for desktop theme persistence across logout/login.
    QFile f(sddmUserConf);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return true;
    }
    f.write(conf.toUtf8());
    f.flush();
    f.close();
    return true;
}

void TokenSync::applyGSettings(const QJsonObject& settings, const YohakuPalette& pal) const {
    if (QStandardPaths::findExecutable(QStringLiteral("gsettings")).isEmpty()) {
        return;
    }
    const QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    const QString iconTheme = app.value(QStringLiteral("iconTheme")).toString(
        SettingsStore::defaultIconThemeForMode(pal.id));
    const QString cursorTheme = app.value(QStringLiteral("cursorTheme")).toString(QStringLiteral("Yohaku-Cursor"));
    const QString uiFont = QStringLiteral("%1 %2")
                               .arg(app.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora")))
                               .arg(app.value(QStringLiteral("fontSize")).toInt(10));
    const QString monoFont = QStringLiteral("%1 %2")
                                 .arg(app.value(QStringLiteral("fontMono")).toString(QStringLiteral("Red Hat Mono")))
                                 .arg(app.value(QStringLiteral("fontSize")).toInt(10));

    auto runGs = [](const QString& key, const QString& val) {
        QProcess::startDetached(QStringLiteral("gsettings"),
                                {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.interface"), key, val});
    };

    runGs(QStringLiteral("color-scheme"), pal.isDark ? QStringLiteral("prefer-dark") : QStringLiteral("prefer-light"));
    runGs(QStringLiteral("gtk-theme"), pal.isDark ? QStringLiteral("Adwaita-dark") : QStringLiteral("Adwaita"));
    runGs(QStringLiteral("icon-theme"), iconTheme);
    runGs(QStringLiteral("cursor-theme"), cursorTheme);
    runGs(QStringLiteral("font-name"), uiFont);
    runGs(QStringLiteral("monospace-font-name"), monoFont);
    QProcess::startDetached(QStringLiteral("gsettings"),
                            {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.wm.preferences"),
                             QStringLiteral("button-layout"), QStringLiteral(":minimize,maximize,close")});
}

void TokenSync::triggerMangoReload() const {
    if (QStandardPaths::findExecutable(QStringLiteral("mmsg")).isEmpty()) {
        return;
    }
    if (qEnvironmentVariableIsEmpty("MANGO_INSTANCE_SIGNATURE")) {
        const QString runtimeDir = qEnvironmentVariable("XDG_RUNTIME_DIR");
        if (!runtimeDir.isEmpty()) {
            const QFileInfoList socks = QDir(runtimeDir).entryInfoList(
                {QStringLiteral("mango-*.sock")}, QDir::System, QDir::Time);
            if (!socks.isEmpty()) {
                qputenv("MANGO_INSTANCE_SIGNATURE", socks.first().absoluteFilePath().toUtf8());
            }
        }
    }
    if (qEnvironmentVariableIsEmpty("MANGO_INSTANCE_SIGNATURE")) {
        return;
    }
    QProcess::startDetached(QStringLiteral("mmsg"), {QStringLiteral("dispatch"), QStringLiteral("reload_config")});
}

bool TokenSync::syncApplicationsFolder(const QString& homeDir,
                                      const QString& gtkConfigDir,
                                      const QStringList& appDirsOverride) {
    if (homeDir.isEmpty()) {
        return false;
    }

    const QString appsDir = homeDir + QStringLiteral("/Applications");
    QDir().mkpath(appsDir);

    const QStringList searchDirs = !appDirsOverride.isEmpty() ? appDirsOverride : QStringList{
        QStringLiteral("/usr/share/applications"),
        QStringLiteral("/usr/local/share/applications"),
        QStringLiteral("/var/lib/snapd/desktop/applications"),
        QStringLiteral("/var/lib/flatpak/exports/share/applications"),
        homeDir + QStringLiteral("/.local/share/flatpak/exports/share/applications"),
        homeDir + QStringLiteral("/.local/share/applications"),
    };

    struct DesktopMeta {
        QString desktopId;
        QString targetPath;
        QString displayName;
    };
    QMap<QString, DesktopMeta> discovered;

    for (const QString& dirPath : searchDirs) {
        const QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        const QFileInfoList entries = dir.entryInfoList(
            {QStringLiteral("*.desktop")}, QDir::Files | QDir::Readable, QDir::Name);
        for (const QFileInfo& fi : entries) {
            QFile f(fi.absoluteFilePath());
            if (!f.open(QIODevice::ReadOnly)) {
                continue;
            }
            const QString raw = QString::fromUtf8(f.readAll());
            bool inEntry = false;
            bool skip = false;
            bool isApp = false;
            QString execCmd;
            QString dispName;
            for (const QString& line : raw.split(QLatin1Char('\n'))) {
                const QString t = line.trimmed();
                if (t.isEmpty() || t.startsWith(QLatin1Char('#'))) {
                    continue;
                }
                if (t.startsWith(QLatin1Char('['))) {
                    if (t == QStringLiteral("[Desktop Entry]")) {
                        inEntry = true;
                        continue;
                    }
                    if (inEntry) {
                        break;
                    }
                    continue;
                }
                if (!inEntry) {
                    continue;
                }
                const int eq = t.indexOf(QLatin1Char('='));
                if (eq <= 0) {
                    continue;
                }
                const QString key = t.left(eq).trimmed();
                const QString val = t.mid(eq + 1).trimmed();
                if (key == QStringLiteral("Type")) {
                    isApp = (val == QStringLiteral("Application"));
                } else if (key == QStringLiteral("NoDisplay") || key == QStringLiteral("Hidden")) {
                    if (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0) {
                        skip = true;
                    }
                } else if (key == QStringLiteral("Name") && dispName.isEmpty()) {
                    dispName = val;
                } else if (key == QStringLiteral("Exec") && execCmd.isEmpty()) {
                    execCmd = val;
                }
            }
            const QString desktopId = fi.fileName();
            if (skip || !isApp || execCmd.isEmpty()) {
                discovered.remove(desktopId);
                continue;
            }
            if (dispName.isEmpty()) {
                dispName = fi.completeBaseName();
            }
            discovered.insert(desktopId, DesktopMeta{desktopId, fi.absoluteFilePath(), dispName});
        }
    }

    QMap<QString, QString> desiredLinks; // symlinkPath -> targetPath
    QSet<QString> usedNames;
    for (auto it = discovered.cbegin(); it != discovered.cend(); ++it) {
        QString clean = it->displayName;
        clean.replace(QLatin1Char('/'), QLatin1Char('-'));
        clean.replace(QLatin1Char('\\'), QLatin1Char('-'));
        clean.remove(QLatin1Char('\0'));
        clean = clean.trimmed();
        if (clean.isEmpty()) {
            clean = QFileInfo(it->desktopId).completeBaseName();
        }
        QString linkName = clean + QStringLiteral(".desktop");
        if (usedNames.contains(linkName.toLower())) {
            const QString stem = QFileInfo(it->desktopId).completeBaseName();
            linkName = clean + QStringLiteral(" (") + stem + QStringLiteral(").desktop");
        }
        usedNames.insert(linkName.toLower());
        desiredLinks.insert(appsDir + QLatin1Char('/') + linkName, it->targetPath);
    }

    const QFileInfoList existing = QDir(appsDir).entryInfoList(
        QDir::Files | QDir::System | QDir::Hidden | QDir::NoDotAndDotDot);
    for (const QFileInfo& fi : existing) {
        if (!fi.isSymLink()) {
            continue;
        }
        const QString p = fi.absoluteFilePath();
        const QString desiredTarget = desiredLinks.value(p);
        if (desiredTarget.isEmpty() || !fi.exists() || fi.symLinkTarget() != desiredTarget) {
            QFile::remove(p);
        }
    }

    for (auto it = desiredLinks.cbegin(); it != desiredLinks.cend(); ++it) {
        const QFileInfo fi(it.key());
        if (fi.exists() || fi.isSymLink()) {
            if (fi.isSymLink() && fi.symLinkTarget() == it.value()) {
                continue;
            }
            if (!fi.isSymLink()) {
                continue;
            }
            QFile::remove(it.key());
        }
        QFile::link(it.value(), it.key());
    }

    if (!gtkConfigDir.isEmpty()) {
        const QString bookmarkPath = gtkConfigDir + QStringLiteral("/gtk-3.0/bookmarks");
        const QString targetLine = QStringLiteral("file://") + appsDir + QStringLiteral(" Applications");
        QString existingBookmarks;
        QFile bf(bookmarkPath);
        if (bf.open(QIODevice::ReadOnly)) {
            existingBookmarks = QString::fromUtf8(bf.readAll());
        }
        const QStringList lines = existingBookmarks.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        bool hasAppsBookmark = false;
        for (const QString& ln : lines) {
            if (ln.startsWith(QStringLiteral("file://") + appsDir)) {
                hasAppsBookmark = true;
                break;
            }
        }
        if (!hasAppsBookmark) {
            QString updated = existingBookmarks.trimmed();
            if (!updated.isEmpty()) {
                updated += QLatin1Char('\n');
            }
            updated += targetLine + QLatin1Char('\n');
            writeTextAtomic(bookmarkPath, updated.toUtf8());
        }
    }

    return true;
}

bool TokenSync::applyAll(bool reloadCompositor) const {
    const QJsonObject settings = m_store.loadSettings();
    const YohakuPalette pal = m_store.resolveActivePalette(settings);

    ensureMangoConfigSynced(xdgConfigHome());

    bool ok = true;
    ok &= writeShellTokens(settings, pal);
    ok &= writeMangoThemeConf(settings, pal);
    ok &= writeGtkThemes(settings, pal);
    ok &= writeQtPaletteAndCt(settings, pal);
    ok &= writeTerminalThemes(settings, pal);
    ok &= writePortalConfig();
    ok &= writeGreeterConfig(settings, pal);
    ok &= syncApplicationsFolder(m_homeDir, xdgConfigHome());

    if (reloadCompositor) {
        applyGSettings(settings, pal);
        triggerMangoReload();
    }
    return ok;
}

} // namespace yohaku
