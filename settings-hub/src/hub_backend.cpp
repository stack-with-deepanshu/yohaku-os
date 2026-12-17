#include "hub_backend.hpp"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTimer>

namespace yohaku {

namespace {

QString humanizeWallpaperName(const QString& baseName) {
    QString s = baseName;
    s.replace(QLatin1Char('-'), QLatin1Char(' '));
    s.replace(QLatin1Char('_'), QLatin1Char(' '));
    const QStringList parts = s.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    QStringList out;
    for (const QString& p : parts) {
        out.append(p.left(1).toUpper() + p.mid(1));
    }
    return out.join(QLatin1Char(' '));
}

} // namespace

HubBackend::HubBackend(QObject* parent)
    : QObject(parent),
      m_sync(m_store) {
    reloadState();
    loadSystemInfo();
    refreshWallpapers();
    refreshAudio();
    refreshBrightness();
    refreshWifi();
    refreshBluetooth();
    refreshDisplays();

    if (QFile::exists(m_store.settingsPath())) {
        m_watcher.addPath(m_store.settingsPath());
    }
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this]() {
        QTimer::singleShot(60, this, [this]() {
            if (QFile::exists(m_store.settingsPath()) && !m_watcher.files().contains(m_store.settingsPath())) {
                m_watcher.addPath(m_store.settingsPath());
            }
            reloadState();
        });
    });
}

QString HubBackend::runCmd(const QString& bin, const QStringList& args, int timeoutMs) const {
    if (QStandardPaths::findExecutable(bin).isEmpty()) {
        return {};
    }
    QProcess proc;
    proc.start(bin, args);
    if (!proc.waitForFinished(timeoutMs)) {
        proc.kill();
        return {};
    }
    return QString::fromUtf8(proc.readAllStandardOutput());
}

void HubBackend::reloadState() {
    const QJsonObject s = m_store.loadSettings();
    const YohakuPalette p = m_store.resolveActivePalette(s);
    m_settings = s.toVariantMap();
    m_palette = p.toJson().toVariantMap();
    m_isDark = p.isDark;
    emit stateChanged();
}

void HubBackend::setRequestedSection(int section) {
    const int clamped = qBound(0, section, 7);
    if (m_requestedSection != clamped) {
        m_requestedSection = clamped;
        emit requestedSectionChanged();
    }
}

void HubBackend::syncDaemonOrLocal() {
    QDBusInterface iface(QStringLiteral("org.yohaku.Daemon"),
                         QStringLiteral("/org/yohaku/Daemon"),
                         QStringLiteral("org.yohaku.Daemon"),
                         QDBusConnection::sessionBus());
    if (iface.isValid()) {
        iface.asyncCall(QStringLiteral("syncAll"));
    } else {
        m_sync.applyAll(true);
    }
}

bool HubBackend::setSetting(const QString& dottedKey, const QVariant& value) {
    if (!m_store.setValue(dottedKey, value)) {
        return false;
    }
    reloadState();
    syncDaemonOrLocal();
    return true;
}

bool HubBackend::setThemeMode(const QString& mode) {
    QJsonObject s = m_store.loadSettings();
    const QString norm = SettingsStore::applyThemeMode(s, mode);
    if (!m_store.saveSettings(s)) {
        return false;
    }
    reloadState();
    syncDaemonOrLocal();
    QString label = m_palette.value(QStringLiteral("label")).toString();
    if (label.isEmpty()) {
        label = norm;
    }
    emit statusBanner(QStringLiteral("Global theme switched to ") + label);
    return true;
}

bool HubBackend::toggleTheme() {
    QString cur = m_palette.value(QStringLiteral("id")).toString();
    if (cur.isEmpty()) {
        cur = m_isDark ? QStringLiteral("twilight") : QStringLiteral("sakura");
    }
    return setThemeMode(SettingsStore::toggleTargetTheme(cur));
}

void HubBackend::refreshWallpapers() {
    QVariantList list;
    QSet<QString> seen;

    const QStringList dirs{
        QStringLiteral("/usr/share/backgrounds/yohaku"),
        QStringLiteral("/usr/local/share/backgrounds/yohaku"),
        QDir::homePath() + QStringLiteral("/.local/share/wallpapers"),
        QDir::homePath() + QStringLiteral("/Pictures/Wallpapers"),
    };
    const QStringList filters{
        QStringLiteral("*.svg"), QStringLiteral("*.png"),
        QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"),
        QStringLiteral("*.webp")
    };

    for (const QString& dPath : dirs) {
        QDir d(dPath);
        if (!d.exists()) {
            continue;
        }
        for (const QFileInfo& fi : d.entryInfoList(filters, QDir::Files, QDir::Name)) {
            const QString abs = fi.absoluteFilePath();
            if (seen.contains(abs)) {
                continue;
            }
            seen.insert(abs);
            list.append(QVariantMap{
                {QStringLiteral("name"), humanizeWallpaperName(fi.completeBaseName())},
                {QStringLiteral("path"), abs},
                {QStringLiteral("url"), QStringLiteral("file://") + abs},
            });
        }
    }

    const QString current = m_store.getValue(QStringLiteral("appearance.wallpaperPath")).toString();
    if (!current.isEmpty() && QFileInfo::exists(current) && !seen.contains(current)) {
        const QFileInfo curFi(current);
        list.prepend(QVariantMap{
            {QStringLiteral("name"), humanizeWallpaperName(curFi.completeBaseName())},
            {QStringLiteral("path"), current},
            {QStringLiteral("url"), QStringLiteral("file://") + current},
        });
    }

    m_wallpapers = list;
    emit wallpapersChanged();
}

bool HubBackend::applyWallpaper(const QString& path) {
    QString clean = path;
    if (clean.startsWith(QStringLiteral("file://"))) {
        clean = clean.mid(7);
    }
    if (clean.isEmpty() || !QFile::exists(clean)) {
        return false;
    }

    QDBusInterface iface(QStringLiteral("org.yohaku.Daemon"),
                         QStringLiteral("/org/yohaku/Daemon"),
                         QStringLiteral("org.yohaku.Daemon"),
                         QDBusConnection::sessionBus());
    bool ok = false;
    if (iface.isValid()) {
        const QDBusReply<bool> r = iface.call(QStringLiteral("applyWallpaperPalette"), clean);
        ok = r.isValid() && r.value();
    }
    if (!ok) {
        QJsonObject s = m_store.loadSettings();
        const QString matched = SettingsStore::matchedThemeForWallpaper(clean);
        if (!matched.isEmpty()) {
            SettingsStore::applyThemeMode(s, matched);
        }
        QJsonObject app = s.value(QStringLiteral("appearance")).toObject();
        app.insert(QStringLiteral("wallpaperPath"), clean);
        app.insert(QStringLiteral("useWallpaperPalette"), false);
        s.insert(QStringLiteral("appearance"), app);
        ok = m_store.saveSettings(s);
        reloadState();
        syncDaemonOrLocal();
    } else {
        reloadState();
    }
    refreshWallpapers();
    emit statusBanner(QStringLiteral("Wallpaper updated to ") + QFileInfo(clean).fileName());
    return ok;
}

bool HubBackend::pickAndApplyWallpaper() {
    const QString startDir = QFileInfo::exists(QDir::homePath() + QStringLiteral("/Pictures"))
                                 ? (QDir::homePath() + QStringLiteral("/Pictures"))
                                 : QDir::homePath();
    const QString chosen = QFileDialog::getOpenFileName(
        nullptr,
        QStringLiteral("Choose Wallpaper Image"),
        startDir,
        QStringLiteral("Images (*.png *.jpg *.jpeg *.webp *.svg);;All Files (*)"));
    if (chosen.isEmpty()) {
        return false;
    }
    return applyWallpaper(chosen);
}

void HubBackend::setWorkspaceMode(const QString& mode) {
    setSetting(QStringLiteral("windowing.workspaceMode"), mode);
    if (!QStandardPaths::findExecutable(QStringLiteral("mmsg")).isEmpty()) {
        const QString target = mode == QStringLiteral("float") ? QStringLiteral("float") : QStringLiteral("tile");
        QProcess::startDetached(QStringLiteral("mmsg"),
                                {QStringLiteral("dispatch"),
                                 QStringLiteral("set_workspace_mode,") + target});
    }
}

void HubBackend::setTilingLayout(const QString& layoutName) {
    setSetting(QStringLiteral("windowing.tilingLayout"), layoutName);
    if (!QStandardPaths::findExecutable(QStringLiteral("mmsg")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("mmsg"),
                                {QStringLiteral("dispatch"),
                                 QStringLiteral("setlayout,") + layoutName});
    }
}

void HubBackend::toggleOverview() {
    if (!QStandardPaths::findExecutable(QStringLiteral("mmsg")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("mmsg"),
                                {QStringLiteral("dispatch"),
                                 QStringLiteral("toggleworkspaceoverview,all")});
    }
}

void HubBackend::refreshWifi() {
    const QString radio = runCmd(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi")}).trimmed();
    if (!radio.isEmpty()) {
        m_wifiEnabled = (radio == QStringLiteral("enabled"));
    }
    const QString raw = runCmd(QStringLiteral("nmcli"),
                               {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("IN-USE,SSID,SIGNAL,SECURITY"),
                                QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("list")},
                               5000);
    QVariantList nets;
    for (const QString& line : raw.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList cols = line.split(QLatin1Char(':'));
        if (cols.size() >= 3 && !cols[1].isEmpty()) {
            nets.append(QVariantMap{
                {QStringLiteral("inUse"), cols[0].trimmed() == QStringLiteral("*")},
                {QStringLiteral("ssid"), cols[1]},
                {QStringLiteral("signal"), cols[2].toInt()},
                {QStringLiteral("security"), cols.size() > 3 ? cols[3] : QString()},
            });
        }
    }
    m_wifiNetworks = nets;
    emit wifiChanged();
}

void HubBackend::setWifiEnabled(bool enabled) {
    runCmd(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi"), enabled ? QStringLiteral("on") : QStringLiteral("off")});
    refreshWifi();
}

bool HubBackend::connectWifi(const QString& ssid, const QString& password) {
    QStringList args{QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("connect"), ssid};
    if (!password.isEmpty()) {
        args << QStringLiteral("password") << password;
    }
    const QString out = runCmd(QStringLiteral("nmcli"), args, 12000);
    refreshWifi();
    const bool ok = out.contains(QStringLiteral("successfully"), Qt::CaseInsensitive);
    emit statusBanner(ok ? (QStringLiteral("Connected to ") + ssid) : (QStringLiteral("Could not connect to ") + ssid));
    return ok;
}

void HubBackend::refreshBluetooth() {
    const QString show = runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("show")});
    if (!show.isEmpty()) {
        m_bluetoothEnabled = show.contains(QStringLiteral("Powered: yes"), Qt::CaseInsensitive);
    }
    const QString raw = runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("devices")});
    QVariantList devs;
    for (const QString& line : raw.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        if (line.startsWith(QStringLiteral("Device "))) {
            const QString rest = line.mid(7);
            const int sp = rest.indexOf(QLatin1Char(' '));
            if (sp > 0) {
                devs.append(QVariantMap{
                    {QStringLiteral("mac"), rest.left(sp)},
                    {QStringLiteral("name"), rest.mid(sp + 1)},
                });
            }
        }
    }
    m_bluetoothDevices = devs;
    emit bluetoothChanged();
}

void HubBackend::setBluetoothPower(bool on) {
    runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("power"), on ? QStringLiteral("on") : QStringLiteral("off")});
    m_bluetoothEnabled = on;
    refreshBluetooth();
}

void HubBackend::refreshAudio() {
    const QString out = runCmd(QStringLiteral("wpctl"), {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")});
    if (!out.isEmpty()) {
        static const QRegularExpression re(QStringLiteral("Volume:\\s*([0-9.]+)"));
        const auto m = re.match(out);
        if (m.hasMatch()) {
            m_volumePercent = qRound(m.captured(1).toDouble() * 100.0);
        }
        m_audioMuted = out.contains(QStringLiteral("[MUTED]"));
        emit audioChanged();
    }
}

void HubBackend::setVolumePercent(int pct) {
    const int clamped = qBound(0, pct, 150);
    m_volumePercent = clamped;
    const QString volStr = QString::number(clamped / 100.0, 'f', 2);
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), {QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), volStr});
    }
    emit audioChanged();
}

void HubBackend::toggleAudioMute() {
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), {QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), QStringLiteral("toggle")});
    }
    m_audioMuted = !m_audioMuted;
    emit audioChanged();
}

void HubBackend::refreshBrightness() {
    const QString curStr = runCmd(QStringLiteral("brightnessctl"), {QStringLiteral("get")}).trimmed();
    const QString maxStr = runCmd(QStringLiteral("brightnessctl"), {QStringLiteral("max")}).trimmed();
    bool okCur = false;
    bool okMax = false;
    const double cur = curStr.toDouble(&okCur);
    const double maxVal = maxStr.toDouble(&okMax);
    if (okCur && okMax && maxVal > 0.0) {
        m_brightnessPercent = qBound(5, qRound((cur / maxVal) * 100.0), 100);
        emit brightnessChanged();
    }
}

void HubBackend::setBrightnessPercent(int pct) {
    const int clamped = qBound(5, pct, 100);
    m_brightnessPercent = clamped;
    if (!QStandardPaths::findExecutable(QStringLiteral("brightnessctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("brightnessctl"),
                                {QStringLiteral("set"), QString::number(clamped) + QLatin1Char('%')});
    }
    emit brightnessChanged();
}

void HubBackend::refreshDisplays() {
    const QString raw = runCmd(QStringLiteral("wlr-randr"), {QStringLiteral("--json")});
    const QJsonDocument doc = QJsonDocument::fromJson(raw.toUtf8());
    if (doc.isArray()) {
        m_displays = doc.array().toVariantList();
    } else {
        m_displays = QVariantList{
            QVariantMap{
                {QStringLiteral("name"), QStringLiteral("eDP-1")},
                {QStringLiteral("description"), QStringLiteral("Built-in Display")},
                {QStringLiteral("scale"), 1.0},
                {QStringLiteral("transform"), QStringLiteral("normal")},
                {QStringLiteral("enabled"), true},
            }
        };
    }
    emit displaysChanged();
}

bool HubBackend::applyDisplay(const QString& output, double scale, const QString& transform) {
    if (QStandardPaths::findExecutable(QStringLiteral("wlr-randr")).isEmpty()) {
        return false;
    }
    const bool ok = QProcess::execute(QStringLiteral("wlr-randr"),
                                      {QStringLiteral("--output"), output,
                                       QStringLiteral("--scale"), QString::number(scale, 'f', 2),
                                       QStringLiteral("--transform"), transform}) == 0;
    refreshDisplays();
    return ok;
}

void HubBackend::setNightLight(bool enabled, int kelvin) {
    QJsonObject s = m_store.loadSettings();
    QJsonObject p = s.value(QStringLiteral("power")).toObject();
    p.insert(QStringLiteral("nightLightEnabled"), enabled);
    p.insert(QStringLiteral("nightLightTemp"), qBound(1800, kelvin, 6500));
    s.insert(QStringLiteral("power"), p);
    m_store.saveSettings(s);
    reloadState();
    syncDaemonOrLocal();
}

void HubBackend::setPowerProfile(const QString& profile) {
    setSetting(QStringLiteral("power.powerProfile"), profile);
    if (!QStandardPaths::findExecutable(QStringLiteral("powerprofilesctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("powerprofilesctl"), {QStringLiteral("set"), profile});
    }
}

void HubBackend::refreshSnapshots() {
    QDBusInterface iface(QStringLiteral("org.yohaku.Daemon"),
                         QStringLiteral("/org/yohaku/Daemon"),
                         QStringLiteral("org.yohaku.Daemon"),
                         QDBusConnection::sessionBus());
    QVariantList list;
    if (iface.isValid()) {
        const QDBusReply<QString> r = iface.call(QStringLiteral("listSnapshotsJson"));
        const QJsonDocument doc = QJsonDocument::fromJson(r.value().toUtf8());
        if (doc.isArray()) {
            list = doc.array().toVariantList();
        }
    }
    m_snapshots = list;
    emit snapshotsChanged();
}

void HubBackend::createSnapshot(const QString& description) {
    QDBusInterface iface(QStringLiteral("org.yohaku.Daemon"),
                         QStringLiteral("/org/yohaku/Daemon"),
                         QStringLiteral("org.yohaku.Daemon"),
                         QDBusConnection::sessionBus());
    if (iface.isValid()) {
        iface.asyncCall(QStringLiteral("createSnapshot"), description);
        emit statusBanner(QStringLiteral("Snapshot requested via Time Vault"));
    }
}

void HubBackend::launchTerminal() {
    if (!QStandardPaths::findExecutable(QStringLiteral("foot")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("foot"), {});
    } else {
        QProcess::startDetached(QStringLiteral("x-terminal-emulator"), {});
    }
}

void HubBackend::loadSystemInfo() {
    QString prettyOs = QSysInfo::prettyProductName();
    QFile f(QStringLiteral("/etc/os-release"));
    if (f.open(QIODevice::ReadOnly)) {
        for (const QByteArray& line : f.readAll().split('\n')) {
            if (line.startsWith("PRETTY_NAME=")) {
                prettyOs = QString::fromUtf8(line.mid(12)).remove(QLatin1Char('"')).trimmed();
                break;
            }
        }
    }
    m_systemInfo = QVariantMap{
        {QStringLiteral("os"), prettyOs},
        {QStringLiteral("desktop"), QStringLiteral("YohakuOS 1.0 (Wayland)")},
        {QStringLiteral("compositor"), QStringLiteral("Yohaku-Mango (wlroots + scenefx)")},
        {QStringLiteral("shell"), QStringLiteral("Yohaku Shell (Quickshell v0.3.2)")},
        {QStringLiteral("kernel"), QSysInfo::kernelVersion()},
        {QStringLiteral("arch"), QSysInfo::currentCpuArchitecture()},
        {QStringLiteral("hostname"), QSysInfo::machineHostName()},
    };
    emit systemInfoChanged();
}

} // namespace yohaku
