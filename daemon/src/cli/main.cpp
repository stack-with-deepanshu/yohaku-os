#include "common/settings_store.hpp"
#include "common/token_sync.hpp"

#include <QCoreApplication>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTextStream>
#include <sys/ioctl.h>
#include <unistd.h>
#include <vector>

namespace {

int callDaemonBool(const QString& method, const QVariantList& args = {}) {
    QDBusInterface iface(QStringLiteral("org.yohaku.Daemon"),
                         QStringLiteral("/org/yohaku/Daemon"),
                         QStringLiteral("org.yohaku.Daemon"),
                         QDBusConnection::sessionBus());
    if (!iface.isValid()) {
        return -1;
    }
    const QDBusMessage reply = iface.callWithArgumentList(QDBus::Block, method, args);
    if (reply.type() != QDBusMessage::ReplyMessage) {
        return -1;
    }
    if (!reply.arguments().isEmpty() && !reply.arguments().at(0).toBool()) {
        return 1;
    }
    return 0;
}

QString resolveQuickshellBin() {
    const QString qs = QStandardPaths::findExecutable(QStringLiteral("qs"));
    if (!qs.isEmpty()) {
        return qs;
    }
    const QString full = QStandardPaths::findExecutable(QStringLiteral("quickshell"));
    return full.isEmpty() ? QStringLiteral("qs") : full;
}

QString resolveYohakuShellDir() {
    const QString env = qEnvironmentVariable("XDG_CONFIG_HOME");
    const QString cfg = (env.isEmpty() ? QDir::homePath() + QStringLiteral("/.config") : env)
        + QStringLiteral("/yohaku/shell");
    if (QFileInfo::exists(cfg + QStringLiteral("/shell.qml"))) {
        return cfg;
    }
    return QStringLiteral("/usr/share/yohaku/shell");
}

void printHelp(QTextStream& out) {
    out << "YohakuOS CLI (yohaku 1.7)\n\n"
        << "Usage:\n"
        << "  yohaku status [--system]        Show YohakuOS DE, compositor, theme & snapshot status\n"
        << "  yohaku theme <twilight|sakura|mineral|moss|toggle|wallpaper <path>>\n"
        << "                                Switch system-wide theme or wallpaper palette\n"
        << "  yohaku mode <hybrid|float|toggle>\n"
        << "                                Switch active workspace between Hybrid Tile and Free Float\n"
        << "  yohaku layout <tile|scroller|dwindle|grid|monocle>\n"
        << "                                Switch MangoWC layout for active workspace\n"
        << "  yohaku set <key> <jsonValue>  Update any dotted setting key cleanly\n"
        << "  yohaku settings                 Launch Unified Control Hub (yohaku-hub)\n"
        << "  yohaku notes                    Launch YohakuOS Markdown Notes (yohaku-notes)\n"
        << "  yohaku preview [--toggle] <path>\n"
        << "                                Open system-wide Spacebar Quick Look preview\n"
        << "  yohaku clipboard                Toggle Global Clipboard history popup (SUPER+V)\n"
        << "  yohaku mission                  Toggle Mission Control (all open windows)\n"
        << "  yohaku expose                   Toggle App Expose (focused app windows)\n"
        << "  yohaku sync-apps                Refresh ~/Applications symlinks & Files bookmark\n"
        << "  yohaku install-zed              Download & install official Zed directly from zed.dev\n"
        << "  yohaku installer [--dry-run]    Launch YohakuOS Graphical Installer\n"
        << "  yohaku welcome                  Launch First-Boot Welcome & Onboarding Wizard\n"
        << "  yohaku fetch [fastfetch args]   Run YohakuOS Fastfetch with crispy Sixel/Chafa/ASCII logo\n"
        << "  yohaku sound <event>            Play Yohaku system sound (login|screenshot|volume|notify|plug|unplug|test)\n"
        << "  yohaku drawer                   Toggle Full App Drawer\n"
        << "  yohaku overview                 Toggle Mutter-style Workspace Overview\n"
        << "  yohaku screenshot [ui|full|region|delay|folder]\n"
        << "                                Open Screenshot Studio or capture immediately\n"
        << "  yohaku osd <vol-up|vol-down|vol-mute|mic-mute|bright-up|bright-down>\n"
        << "                                Adjust audio/backlight and display live Shell OSD\n"
        << "  yohaku osk [toggle|on|off]    Toggle Wayland On-Screen Keyboard\n"
        << "  yohaku lock                     Lock Wayland session\n"
        << "  yohaku snapshot [list|create <desc>]\n"
        << "                                Manage Time Vault snapshots\n"
        << "  yohaku sync-initial             Write GTK/Qt/Mango/Shell theme tokens immediately\n"
        << "  yohaku doctor                   Inspect YohakuOS dependencies and services\n";
}

int cmdStatus(QTextStream& out) {
    const yohaku::SettingsStore store;
    const QJsonObject settings = store.loadSettings();
    const yohaku::YohakuPalette pal = store.resolveActivePalette(settings);
    const QString wsMode = settings.value(QStringLiteral("windowing")).toObject()
                               .value(QStringLiteral("workspaceMode")).toString(QStringLiteral("hybrid"));

    out << "OS           YohakuOS 1.6 (Wayland)\n";
    out << "Shell        Yohaku Shell (Quickshell v0.3.2)\n";
    out << "Compositor   Yohaku-Mango (wlroots + scenefx)\n";
    out << "Windowing    " << (wsMode == QStringLiteral("float") ? "Free Float" : "Hybrid (Tile + Float)") << "\n";
    out << "Graphics     " << yohaku::TokenSync::resolveEffectiveGraphicsProfile(settings)
        << " (" << yohaku::TokenSync::detectGpuVendorLabel() << ")\n";
    out << "Theme Engine " << pal.label << " (Global Token Sync)\n";
    out << "Fonts        Ubuntu Sans / Sora / Red Hat Mono\n";
    out << "Icons        " << settings.value(QStringLiteral("appearance")).toObject()
                               .value(QStringLiteral("iconTheme")).toString() << "\n";
    QFile swapsF(QStringLiteral("/proc/swaps"));
    if (swapsF.open(QIODevice::ReadOnly)) {
        const QString sw = QString::fromUtf8(swapsF.readAll());
        out << "ZRAM Swap    " << (sw.contains(QStringLiteral("zram")) ? "Active (zstd)" : "Not active (optional systemd-zram-generator)") << "\n";
    }
    return 0;
}

int cmdDoctor(QTextStream& out) {
    const QStringList bins{
        QStringLiteral("mango"),
        QStringLiteral("mmsg"),
        QStringLiteral("quickshell"),
        QStringLiteral("yohakud"),
        QStringLiteral("yohaku-hub"),
        QStringLiteral("foot"),
        QStringLiteral("fish"),
        QStringLiteral("wlr-randr"),
        QStringLiteral("grim"),
        QStringLiteral("slurp"),
        QStringLiteral("wl-copy"),
        QStringLiteral("timeshift"),
        QStringLiteral("matugen"),
        QStringLiteral("swayidle"),
        QStringLiteral("wpctl"),
        QStringLiteral("brightnessctl"),
        QStringLiteral("wvkbd-mobintl"),
        QStringLiteral("fastfetch"),
        QStringLiteral("xdg-desktop-portal-wlr"),
        QStringLiteral("gnome-sushi"),
        QStringLiteral("zramctl"),
    };
    out << "YohakuOS Environment Doctor:\n";
    int missing = 0;
    for (const QString& b : bins) {
        const QString found = QStandardPaths::findExecutable(b);
        out << "  " << (found.isEmpty() ? "[MISS] " : "[ OK ] ") << b
            << (found.isEmpty() ? QString() : QStringLiteral(" -> ") + found) << "\n";
        if (found.isEmpty() && (b == QStringLiteral("mango") || b == QStringLiteral("quickshell") || b == QStringLiteral("yohakud"))) {
            ++missing;
        }
    }
    return missing == 0 ? 0 : 1;
}

QString runSyncStdout(const QString& bin, const QStringList& args, int timeoutMs = 2000) {
    if (QStandardPaths::findExecutable(bin).isEmpty()) {
        return {};
    }
    QProcess proc;
    proc.start(bin, args);
    if (!proc.waitForFinished(timeoutMs)) {
        proc.kill();
        return {};
    }
    return QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
}

void maybePlaySystemSound(const QJsonObject& settings, const QString& themeSoundName) {
    const QJsonObject sh = settings.value(QStringLiteral("shell")).toObject();
    if (!sh.value(QStringLiteral("soundFeedback")).toBool(true) || sh.value(QStringLiteral("dndEnabled")).toBool(false)) {
        return;
    }
    const QString soundPath = QStringLiteral("/usr/share/sounds/freedesktop/stereo/%1.oga").arg(themeSoundName);
    if (!QFileInfo::exists(soundPath)) {
        return;
    }
    const QString player = !QStandardPaths::findExecutable(QStringLiteral("pw-play")).isEmpty()
        ? QStringLiteral("pw-play")
        : QStandardPaths::findExecutable(QStringLiteral("paplay"));
    if (!player.isEmpty()) {
        QProcess::startDetached(player, {soundPath});
    }
}

int handleOsdCommand(const QString& action, QTextStream& err) {
    const yohaku::SettingsStore store;
    const QJsonObject settings = store.loadSettings();

    QString icon;
    QString label;
    double value = 0.5;
    QString soundName;

    if (action == QStringLiteral("vol-up") || action == QStringLiteral("vol-down") ||
        action == QStringLiteral("vol-mute") || action == QStringLiteral("mic-mute")) {
        const bool isMic = (action == QStringLiteral("mic-mute"));
        const QString target = isMic ? QStringLiteral("@DEFAULT_AUDIO_SOURCE@") : QStringLiteral("@DEFAULT_AUDIO_SINK@");
        if (action == QStringLiteral("vol-up")) {
            runSyncStdout(QStringLiteral("wpctl"), {QStringLiteral("set-volume"), QStringLiteral("-l"), QStringLiteral("1.0"), target, QStringLiteral("5%+")});
        } else if (action == QStringLiteral("vol-down")) {
            runSyncStdout(QStringLiteral("wpctl"), {QStringLiteral("set-volume"), target, QStringLiteral("5%-")});
        } else {
            runSyncStdout(QStringLiteral("wpctl"), {QStringLiteral("set-mute"), target, QStringLiteral("toggle")});
        }
        const QString info = runSyncStdout(QStringLiteral("wpctl"), {QStringLiteral("get-volume"), target});
        static const QRegularExpression re(QStringLiteral("Volume:\\s*([0-9.]+)"));
        const QRegularExpressionMatch m = re.match(info);
        if (m.hasMatch()) {
            value = qBound(0.0, m.captured(1).toDouble(), 1.0);
        }
        const bool muted = info.contains(QStringLiteral("[MUTED]"));
        if (isMic) {
            icon = muted ? QStringLiteral("mic_off") : QStringLiteral("mic");
            label = muted ? QStringLiteral("Mic Muted") : QStringLiteral("Microphone");
        } else {
            icon = muted ? QStringLiteral("volume_off") : QStringLiteral("volume_up");
            label = muted ? QStringLiteral("Muted") : QStringLiteral("Volume");
        }
        if (muted) {
            value = 0.0;
        }
        soundName = QStringLiteral("audio-volume-change");
    } else if (action == QStringLiteral("bright-up") || action == QStringLiteral("bright-down")) {
        const QString delta = (action == QStringLiteral("bright-up")) ? QStringLiteral("+5%") : QStringLiteral("5%-");
        runSyncStdout(QStringLiteral("brightnessctl"), {QStringLiteral("set"), delta});
        const double cur = runSyncStdout(QStringLiteral("brightnessctl"), {QStringLiteral("get")}).toDouble();
        const double maxVal = runSyncStdout(QStringLiteral("brightnessctl"), {QStringLiteral("max")}).toDouble();
        value = (maxVal > 0.0) ? qBound(0.0, cur / maxVal, 1.0) : 0.8;
        icon = QStringLiteral("brightness_6");
        label = QStringLiteral("Brightness");
    } else {
        err << "Unknown OSD action: " << action << "\n";
        return 1;
    }

    QProcess::startDetached(resolveQuickshellBin(),
                            {QStringLiteral("ipc"), QStringLiteral("--any-display"),
                             QStringLiteral("-p"), resolveYohakuShellDir(),
                             QStringLiteral("call"), QStringLiteral("yohaku"),
                             QStringLiteral("showOsd"), icon, label, QString::number(value, 'f', 2)});
    if (!soundName.isEmpty()) {
        maybePlaySystemSound(settings, soundName);
    }
    return 0;
}

int handleOskCommand(const QString& mode, QTextStream& err) {
    QString oskBin = QStandardPaths::findExecutable(QStringLiteral("wvkbd-mobintl"));
    if (oskBin.isEmpty()) {
        oskBin = QStandardPaths::findExecutable(QStringLiteral("squeekboard"));
    }
    if (oskBin.isEmpty()) {
        err << "No Wayland On-Screen Keyboard found (install wvkbd or squeekboard)\n";
        return 1;
    }
    const QString binName = QFileInfo(oskBin).fileName();
    const bool running = QProcess::execute(QStringLiteral("pgrep"), {QStringLiteral("-x"), binName}) == 0;
    if (mode == QStringLiteral("off") || (mode == QStringLiteral("toggle") && running)) {
        QProcess::execute(QStringLiteral("pkill"), {QStringLiteral("-x"), binName});
        return 0;
    }
    if (mode == QStringLiteral("on") || (mode == QStringLiteral("toggle") && !running)) {
        if (binName == QStringLiteral("wvkbd-mobintl")) {
            return QProcess::startDetached(oskBin, {QStringLiteral("-L"), QStringLiteral("240")}) ? 0 : 1;
        }
        return QProcess::startDetached(oskBin, {}) ? 0 : 1;
    }
    return 0;
}

} // namespace

int main(int argc, char* argv[]) {
    QCoreApplication app(argc, argv);
    const QStringList args = app.arguments();
    QTextStream out(stdout);
    QTextStream err(stderr);

    if (args.size() < 2 || args.at(1) == QStringLiteral("--help") || args.at(1) == QStringLiteral("-h")) {
        printHelp(out);
        return 0;
    }

    const QString cmd = args.at(1);
    if (cmd == QStringLiteral("status")) {
        return cmdStatus(out);
    }

    if (cmd == QStringLiteral("sync-initial")) {
        const yohaku::SettingsStore store;
        const yohaku::TokenSync sync(store);
        return sync.applyAll(false) ? 0 : 1;
    }

    if (cmd == QStringLiteral("theme")) {
        if (args.size() < 3) {
            err << "Usage: yohaku theme <twilight|sakura|mineral|moss|toggle|wallpaper <path>>\n";
            return 1;
        }
        const QString sub = args.at(2);
        if (sub == QStringLiteral("wallpaper") && args.size() >= 4) {
            const int res = callDaemonBool(QStringLiteral("applyWallpaperPalette"), {args.at(3)});
            if (res >= 0) {
                return res;
            }
            yohaku::SettingsStore store;
            QJsonObject s = store.loadSettings();
            const QString matched = yohaku::SettingsStore::matchedThemeForWallpaper(args.at(3));
            if (!matched.isEmpty()) {
                yohaku::SettingsStore::applyThemeMode(s, matched);
            }
            QJsonObject app = s.value(QStringLiteral("appearance")).toObject();
            app.insert(QStringLiteral("wallpaperPath"), args.at(3));
            s.insert(QStringLiteral("appearance"), app);
            return store.saveSettings(s) && yohaku::TokenSync(store).applyAll(true) ? 0 : 1;
        }
        if (sub == QStringLiteral("toggle")) {
            const int res = callDaemonBool(QStringLiteral("toggleTheme"));
            if (res >= 0) {
                return res;
            }
            yohaku::SettingsStore store;
            QJsonObject s = store.loadSettings();
            const QString cur = store.getValue(QStringLiteral("appearance.themeMode"), QStringLiteral("twilight")).toString();
            yohaku::SettingsStore::applyThemeMode(s, yohaku::SettingsStore::toggleTargetTheme(cur));
            return store.saveSettings(s) && yohaku::TokenSync(store).applyAll(true) ? 0 : 1;
        }
        const QString norm = yohaku::SettingsStore::normalizeThemeMode(sub);
        const int res = callDaemonBool(QStringLiteral("setThemeMode"), {norm});
        if (res >= 0) {
            return res;
        }
        yohaku::SettingsStore store;
        QJsonObject s = store.loadSettings();
        yohaku::SettingsStore::applyThemeMode(s, norm);
        return store.saveSettings(s) && yohaku::TokenSync(store).applyAll(true) ? 0 : 1;
    }

    if (cmd == QStringLiteral("mode")) {
        const QString target = args.size() >= 3 ? args.at(2) : QStringLiteral("toggle");
        const QString mangoArg = target == QStringLiteral("hybrid") ? QStringLiteral("tile") : target;
        if (!QStandardPaths::findExecutable(QStringLiteral("mmsg")).isEmpty()) {
            QProcess::startDetached(QStringLiteral("mmsg"),
                                    {QStringLiteral("dispatch"), QStringLiteral("set_workspace_mode,") + mangoArg});
        }
        return 0;
    }

    if (cmd == QStringLiteral("layout") && args.size() >= 3) {
        if (!QStandardPaths::findExecutable(QStringLiteral("mmsg")).isEmpty()) {
            QProcess::startDetached(QStringLiteral("mmsg"),
                                    {QStringLiteral("dispatch"), QStringLiteral("setlayout,") + args.at(2)});
        }
        return 0;
    }

    if (cmd == QStringLiteral("set") && args.size() >= 4) {
        const QString key = args.at(2);
        const QString rawVal = args.at(3);
        const int res = callDaemonBool(QStringLiteral("setSetting"), {key, rawVal});
        if (res >= 0) {
            return res;
        }
        QJsonParseError err{};
        const QJsonDocument doc = QJsonDocument::fromJson(QByteArray("{\"v\":") + rawVal.toUtf8() + "}", &err);
        const QVariant val = (err.error == QJsonParseError::NoError)
                                 ? doc.object().value(QStringLiteral("v")).toVariant()
                                 : QVariant(rawVal);
        yohaku::SettingsStore store;
        if (!store.setValue(key, val)) {
            return 1;
        }
        return yohaku::TokenSync(store).applyAll(true) ? 0 : 1;
    }

    if (cmd == QStringLiteral("settings")) {
        return QProcess::startDetached(QStringLiteral("yohaku-hub"), {}) ? 0 : 1;
    }

    if (cmd == QStringLiteral("notes")) {
        const QString bin = QStandardPaths::findExecutable(QStringLiteral("yohaku-notes"));
        return (!bin.isEmpty()
                    ? QProcess::startDetached(bin, {})
                    : QProcess::startDetached(QStringLiteral("yohaku-hub"), {QStringLiteral("--notes")}))
                   ? 0
                   : 1;
    }

    if (cmd == QStringLiteral("preview")) {
        QStringList pArgs = args.mid(2);
        if (pArgs.isEmpty()) {
            err << "Usage: yohaku preview [--toggle] <path>\n";
            return 1;
        }
        const QString bin = QStandardPaths::findExecutable(QStringLiteral("yohaku-preview"));
        if (!bin.isEmpty()) {
            return QProcess::startDetached(bin, pArgs) ? 0 : 1;
        }
        QStringList hubArgs{QStringLiteral("--preview")};
        hubArgs.append(pArgs);
        return QProcess::startDetached(QStringLiteral("yohaku-hub"), hubArgs) ? 0 : 1;
    }

    if (cmd == QStringLiteral("sync-apps")) {
        const QString env = qEnvironmentVariable("XDG_CONFIG_HOME");
        const QString cfg = env.isEmpty() ? (QDir::homePath() + QStringLiteral("/.config")) : env;
        return yohaku::TokenSync::syncApplicationsFolder(QDir::homePath(), cfg) ? 0 : 1;
    }

    if (cmd == QStringLiteral("install-zed")) {
        const QString script = QStringLiteral("/usr/share/yohaku/apps/install-zed.sh");
        if (!QFileInfo::exists(script)) {
            err << "Missing " << script << "\n";
            return 1;
        }
        return QProcess::execute(QStringLiteral("bash"), {script}) == 0 ? 0 : 1;
    }

    if (cmd == QStringLiteral("installer")) {
        QStringList iArgs = args.mid(2);
        const QString bin = QStandardPaths::findExecutable(QStringLiteral("yohaku-installer"));
        if (!bin.isEmpty()) {
            return QProcess::startDetached(bin, iArgs) ? 0 : 1;
        }
        QStringList hubArgs{QStringLiteral("--installer")};
        hubArgs.append(iArgs);
        return QProcess::startDetached(QStringLiteral("yohaku-hub"), hubArgs) ? 0 : 1;
    }

    if (cmd == QStringLiteral("clipboard") || cmd == QStringLiteral("mission") || cmd == QStringLiteral("expose")) {
        const QString ipcMethod =
            (cmd == QStringLiteral("clipboard")) ? QStringLiteral("toggleClipboard")
            : (cmd == QStringLiteral("mission")) ? QStringLiteral("toggleMissionControl")
                                                 : QStringLiteral("toggleAppExpose");
        return QProcess::startDetached(resolveQuickshellBin(),
                                       {QStringLiteral("ipc"), QStringLiteral("--any-display"),
                                        QStringLiteral("-p"), resolveYohakuShellDir(),
                                        QStringLiteral("call"), QStringLiteral("yohaku"),
                                        ipcMethod})
                   ? 0
                   : 1;
    }

    if (cmd == QStringLiteral("welcome")) {
        if (!QStandardPaths::findExecutable(QStringLiteral("yohaku-welcome")).isEmpty()) {
            return QProcess::startDetached(QStringLiteral("yohaku-welcome"), {}) ? 0 : 1;
        }
        return QProcess::startDetached(QStringLiteral("yohaku-hub"), {QStringLiteral("--welcome")}) ? 0 : 1;
    }

    if (cmd == QStringLiteral("sound")) {
        const yohaku::SettingsStore store;
        const QJsonObject fullSettings = store.loadSettings();
        const QString ev = args.size() >= 3 ? args.at(2).trimmed().toLower() : QStringLiteral("test");
        QString snd = QStringLiteral("message-new-instant");
        if (ev == QStringLiteral("login")) snd = QStringLiteral("desktop-login");
        else if (ev == QStringLiteral("screenshot")) snd = QStringLiteral("camera-shutter");
        else if (ev == QStringLiteral("volume")) snd = QStringLiteral("audio-volume-change");
        else if (ev == QStringLiteral("notify")) snd = QStringLiteral("message-new-instant");
        else if (ev == QStringLiteral("plug")) snd = QStringLiteral("device-added");
        else if (ev == QStringLiteral("unplug")) snd = QStringLiteral("device-removed");
        else if (ev == QStringLiteral("error")) snd = QStringLiteral("bell");

        if (ev == QStringLiteral("test")) {
            QJsonObject forced = fullSettings;
            QJsonObject sh = forced.value(QStringLiteral("shell")).toObject();
            sh.insert(QStringLiteral("soundFeedback"), true);
            sh.insert(QStringLiteral("dndEnabled"), false);
            forced.insert(QStringLiteral("shell"), sh);
            maybePlaySystemSound(forced, QStringLiteral("desktop-login"));
        } else {
            maybePlaySystemSound(fullSettings, snd);
        }
        return 0;
    }

    if (cmd == QStringLiteral("fetch")) {
        const QString ffBin = QStandardPaths::findExecutable(QStringLiteral("fastfetch"));
        if (ffBin.isEmpty()) {
            err << "fastfetch is not installed (run: sudo apt install -y fastfetch libmagickwand-7.q16-10 libchafa0t64)\n";
            return 1;
        }
        const yohaku::SettingsStore store;
        const QJsonObject settings = store.loadSettings();
        const yohaku::YohakuPalette pal = store.resolveActivePalette(settings);
        const QString envCfg = qEnvironmentVariable("XDG_CONFIG_HOME");
        const QString cfgHome = envCfg.isEmpty() ? (QDir::homePath() + QStringLiteral("/.config")) : envCfg;
        const QString ffCfg = cfgHome + QStringLiteral("/fastfetch/config.jsonc");
        const QString brandBase = store.dataDir() + QStringLiteral("/brand");
        const QString iconRel = (pal.id == QStringLiteral("moss"))
            ? QStringLiteral("icons/yohaku-icon-moss.png")
            : ((pal.id == QStringLiteral("sakura") || pal.id == QStringLiteral("mineral"))
                   ? QStringLiteral("icons/yohaku-icon-mineral.png")
                   : QStringLiteral("icons/yohaku-icon-scenic.png"));
        const QString pngLogo = brandBase + QLatin1Char('/') + iconRel;
        const QString asciiLogo = brandBase + QStringLiteral("/yohaku-logo-ascii.txt");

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

        QStringList passArgs = args.mid(2);
        const bool hasCustomLogo = passArgs.contains(QStringLiteral("--logo")) || passArgs.contains(QStringLiteral("-l"));
        QStringList ffArgs;
        if (QFileInfo::exists(ffCfg) && !passArgs.contains(QStringLiteral("-c")) && !passArgs.contains(QStringLiteral("--config"))) {
            ffArgs << QStringLiteral("--config") << ffCfg;
        }
        if (!hasCustomLogo) {
            const QString term = qEnvironmentVariable("TERM").toLower();
            const QString termProg = qEnvironmentVariable("TERM_PROGRAM").toLower();
            const bool hasMagick = hasLibPrefix(QStringLiteral("libMagickWand-7.Q16"));
            const bool hasChafa = hasLibPrefix(QStringLiteral("libchafa"));
            struct winsize ws{};
            const bool hasPixelCells = ::isatty(STDOUT_FILENO) == 1 &&
                                       ::ioctl(STDOUT_FILENO, TIOCGWINSZ, &ws) == 0 &&
                                       ws.ws_xpixel > 0 && ws.ws_ypixel > 0;
            if (hasPixelCells && QFileInfo::exists(pngLogo) && hasMagick) {
                if (term.contains(QStringLiteral("foot")) || term.contains(QStringLiteral("wezterm")) ||
                    term.contains(QStringLiteral("mlterm")) || termProg.contains(QStringLiteral("wezterm"))) {
                    ffArgs << QStringLiteral("--logo") << pngLogo
                           << QStringLiteral("--logo-type") << QStringLiteral("sixel")
                           << QStringLiteral("--logo-width") << QStringLiteral("28")
                           << QStringLiteral("--logo-height") << QStringLiteral("14")
                           << QStringLiteral("--logo-preserve-aspect-ratio");
                } else if (term.contains(QStringLiteral("kitty")) || term.contains(QStringLiteral("ghostty")) ||
                           !qEnvironmentVariableIsEmpty("KITTY_WINDOW_ID")) {
                    ffArgs << QStringLiteral("--logo") << pngLogo
                           << QStringLiteral("--logo-type") << QStringLiteral("kitty")
                           << QStringLiteral("--logo-width") << QStringLiteral("28")
                           << QStringLiteral("--logo-height") << QStringLiteral("14")
                           << QStringLiteral("--logo-preserve-aspect-ratio");
                } else if (hasChafa && term != QStringLiteral("linux") && term != QStringLiteral("dumb")) {
                    ffArgs << QStringLiteral("--logo") << pngLogo
                           << QStringLiteral("--logo-type") << QStringLiteral("chafa")
                           << QStringLiteral("--logo-width") << QStringLiteral("30")
                           << QStringLiteral("--logo-height") << QStringLiteral("15")
                           << QStringLiteral("--logo-preserve-aspect-ratio");
                } else if (QFileInfo::exists(asciiLogo)) {
                    ffArgs << QStringLiteral("--logo") << asciiLogo
                           << QStringLiteral("--logo-type") << QStringLiteral("file");
                }
            } else if (QFileInfo::exists(asciiLogo)) {
                ffArgs << QStringLiteral("--logo") << asciiLogo
                       << QStringLiteral("--logo-type") << QStringLiteral("file");
            }
        }
        ffArgs << passArgs;

        // Replace process image so fastfetch sees the caller's shell (fish/bash) & controlling PTY directly
        std::vector<QByteArray> rawArgs;
        rawArgs.reserve(ffArgs.size() + 1);
        rawArgs.push_back(ffBin.toLocal8Bit());
        for (const QString& a : ffArgs) {
            rawArgs.push_back(a.toLocal8Bit());
        }
        std::vector<char*> cArgs;
        cArgs.reserve(rawArgs.size() + 1);
        for (QByteArray& b : rawArgs) {
            cArgs.push_back(b.data());
        }
        cArgs.push_back(nullptr);
        ::execvp(cArgs[0], cArgs.data());
        return 1;
    }

    if (cmd == QStringLiteral("drawer")) {
        return QProcess::startDetached(resolveQuickshellBin(),
                                       {QStringLiteral("ipc"), QStringLiteral("--any-display"),
                                        QStringLiteral("-p"), resolveYohakuShellDir(),
                                        QStringLiteral("call"), QStringLiteral("yohaku"),
                                        QStringLiteral("toggleDrawer")})
                   ? 0
                   : 1;
    }

    if (cmd == QStringLiteral("lock")) {
        return QProcess::startDetached(resolveQuickshellBin(),
                                       {QStringLiteral("ipc"), QStringLiteral("--any-display"),
                                        QStringLiteral("-p"), resolveYohakuShellDir(),
                                        QStringLiteral("call"), QStringLiteral("yohaku"),
                                        QStringLiteral("lock")})
                   ? 0
                   : 1;
    }

    if (cmd == QStringLiteral("osd")) {
        const QString act = args.size() >= 3 ? args.at(2).trimmed().toLower() : QString();
        return handleOsdCommand(act, err);
    }

    if (cmd == QStringLiteral("osk")) {
        const QString mode = args.size() >= 3 ? args.at(2).trimmed().toLower() : QStringLiteral("toggle");
        return handleOskCommand(mode, err);
    }

    if (cmd == QStringLiteral("overview")) {
        return QProcess::startDetached(QStringLiteral("mmsg"),
                                       {QStringLiteral("dispatch"), QStringLiteral("toggleworkspaceoverview,all")})
                   ? 0
                   : 1;
    }

    if (cmd == QStringLiteral("screenshot")) {
        const QString mode = args.size() >= 3 ? args.at(2).trimmed().toLower() : QStringLiteral("ui");
        if (mode == QStringLiteral("ui") || mode.isEmpty()) {
            return QProcess::startDetached(resolveQuickshellBin(),
                                           {QStringLiteral("ipc"), QStringLiteral("--any-display"),
                                            QStringLiteral("-p"), resolveYohakuShellDir(),
                                            QStringLiteral("call"), QStringLiteral("yohaku"),
                                            QStringLiteral("toggleScreenshot")})
                       ? 0
                       : 1;
        }
        const yohaku::SettingsStore store;
        const QJsonObject fullSettings = store.loadSettings();
        const QJsonObject sh = fullSettings.value(QStringLiteral("shell")).toObject();
        QString dir = sh.value(QStringLiteral("screenshotDir")).toString(QStringLiteral("~/Pictures/Screenshots"));
        if (dir == QStringLiteral("~")) {
            dir = QDir::homePath();
        } else if (dir.startsWith(QStringLiteral("~/"))) {
            dir = QDir::homePath() + dir.mid(1);
        }
        const bool copyClip = sh.value(QStringLiteral("screenshotCopyClipboard")).toBool(true);
        const bool includeCursor = sh.value(QStringLiteral("screenshotIncludeCursor")).toBool(false);
        const QString script = QStringLiteral(
            "set -e\n"
            "DIR=\"$1\"; MODE=\"$2\"; CLIP=\"$3\"; CUR=\"$4\"; SHELLDIR=\"$5\"\n"
            "mkdir -p \"$DIR\"\n"
            "if [ \"$MODE\" = \"folder\" ]; then exec xdg-open \"$DIR\"; fi\n"
            "if ! command -v grim >/dev/null 2>&1; then\n"
            "  command -v notify-send >/dev/null 2>&1 && notify-send -u critical 'YohakuOS Screenshot' 'grim not installed' || true\n"
            "  exit 1\n"
            "fi\n"
            "OUT=\"$DIR/Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png\"\n"
            "ARGS=(); [ \"$CUR\" = \"1\" ] && ARGS+=(\"-c\")\n"
            "if [ \"$MODE\" = \"region\" ] && command -v slurp >/dev/null 2>&1; then\n"
            "  GEOM=$(slurp) || exit 0\n"
            "  grim \"${ARGS[@]}\" -g \"$GEOM\" \"$OUT\"\n"
            "elif [ \"$MODE\" = \"delay\" ]; then\n"
            "  sleep 3\n"
            "  grim \"${ARGS[@]}\" \"$OUT\"\n"
            "else\n"
            "  grim \"${ARGS[@]}\" \"$OUT\"\n"
            "fi\n"
            "[ -s \"$OUT\" ] || exit 1\n"
            "if [ \"$CLIP\" = \"1\" ] && command -v wl-copy >/dev/null 2>&1; then wl-copy --type image/png < \"$OUT\" || true; fi\n"
            "if command -v notify-send >/dev/null 2>&1; then notify-send -i camera-photo 'YohakuOS Screenshot' \"Saved $(basename \"$OUT\")\" || true; fi\n"
            "QS_BIN=\"$(command -v qs || command -v quickshell || true)\"\n"
            "if [ -n \"$QS_BIN\" ]; then \"$QS_BIN\" ipc --any-display -p \"$SHELLDIR\" call yohaku showOsd photo_camera 'Screenshot Saved' 1.0 >/dev/null 2>&1 || true; fi\n");
        const int rc = QProcess::execute(QStringLiteral("bash"),
                                 {QStringLiteral("-c"), script, QStringLiteral("bash"), dir, mode,
                                  copyClip ? QStringLiteral("1") : QStringLiteral("0"),
                                  includeCursor ? QStringLiteral("1") : QStringLiteral("0"),
                                  resolveYohakuShellDir()});
        if (rc == 0 && mode != QStringLiteral("folder")) {
            maybePlaySystemSound(fullSettings, QStringLiteral("camera-shutter"));
        }
        return rc == 0 ? 0 : 1;
    }

    if (cmd == QStringLiteral("snapshot")) {
        const QString sub = args.size() >= 3 ? args.at(2) : QStringLiteral("list");
        QDBusInterface iface(QStringLiteral("org.yohaku.Daemon"),
                             QStringLiteral("/org/yohaku/Daemon"),
                             QStringLiteral("org.yohaku.Daemon"),
                             QDBusConnection::sessionBus());
        if (!iface.isValid()) {
            err << "yohakud daemon is not running\n";
            return 1;
        }
        if (sub == QStringLiteral("create")) {
            const QString desc = args.size() >= 4 ? args.at(3) : QStringLiteral("Manual YohakuOS snapshot");
            const QDBusReply<bool> r = iface.call(QStringLiteral("createSnapshot"), desc);
            return r.isValid() && r.value() ? 0 : 1;
        }
        const QDBusReply<QString> r = iface.call(QStringLiteral("listSnapshotsJson"));
        out << (r.isValid() ? r.value() : QStringLiteral("[]")) << "\n";
        return 0;
    }

    if (cmd == QStringLiteral("doctor")) {
        return cmdDoctor(out);
    }

    printHelp(err);
    return 1;
}
