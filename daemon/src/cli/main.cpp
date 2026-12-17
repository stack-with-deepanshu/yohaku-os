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
#include <QStandardPaths>
#include <QTextStream>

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
    out << "YohakuOS CLI (yohaku 1.0)\n\n"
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
        << "  yohaku drawer                   Toggle Full App Drawer\n"
        << "  yohaku overview                 Toggle Mutter-style Workspace Overview\n"
        << "  yohaku screenshot [ui|full|region|delay|folder]\n"
        << "                                Open Screenshot Studio or capture immediately\n"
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

    out << "OS           YohakuOS 1.0 (Wayland)\n";
    out << "Shell        Yohaku Shell (Quickshell v0.3.2)\n";
    out << "Compositor   Yohaku-Mango (wlroots + scenefx)\n";
    out << "Windowing    " << (wsMode == QStringLiteral("float") ? "Free Float" : "Hybrid (Tile + Float)") << "\n";
    out << "Theme Engine " << pal.label << " (Global Token Sync)\n";
    out << "Fonts        Ubuntu Sans / Sora / Red Hat Mono\n";
    out << "Icons        " << settings.value(QStringLiteral("appearance")).toObject()
                               .value(QStringLiteral("iconTheme")).toString() << "\n";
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
        const QJsonObject sh = store.loadSettings().value(QStringLiteral("shell")).toObject();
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
        return QProcess::execute(QStringLiteral("bash"),
                                 {QStringLiteral("-c"), script, QStringLiteral("bash"), dir, mode,
                                  copyClip ? QStringLiteral("1") : QStringLiteral("0"),
                                  includeCursor ? QStringLiteral("1") : QStringLiteral("0"),
                                  resolveYohakuShellDir()}) == 0
                   ? 0
                   : 1;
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
