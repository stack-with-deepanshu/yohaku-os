#include "hub_backend.hpp"

#include <QCoreApplication>
#include <QDateTime>
#include <QDirIterator>
#include <QRegularExpression>
#include <QStorageInfo>
#include <QSysInfo>
#include <QThread>
#include <QTimeZone>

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
#include <QSaveFile>
#include <cstdio>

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
    const int clamped = qBound(0, section, 12);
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
    const QString connRaw = runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("devices"), QStringLiteral("Connected")});
    QSet<QString> connectedMacs;
    for (const QString& line : connRaw.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        if (line.startsWith(QStringLiteral("Device "))) {
            const QString rest = line.mid(7);
            const int sp = rest.indexOf(QLatin1Char(' '));
            if (sp > 0) {
                connectedMacs.insert(rest.left(sp).trimmed());
            }
        }
    }
    const QString raw = runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("devices")});
    QVariantList devs;
    for (const QString& line : raw.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        if (line.startsWith(QStringLiteral("Device "))) {
            const QString rest = line.mid(7);
            const int sp = rest.indexOf(QLatin1Char(' '));
            if (sp > 0) {
                const QString mac = rest.left(sp).trimmed();
                devs.append(QVariantMap{
                    {QStringLiteral("mac"), mac},
                    {QStringLiteral("name"), rest.mid(sp + 1)},
                    {QStringLiteral("connected"), connectedMacs.contains(mac)},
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
    auto formatWlrMode = [](int w, int h, double r) -> QString {
        if (r <= 0.1) {
            return QStringLiteral("%1x%2").arg(w).arg(h);
        }
        QString hz = QString::number(r, 'f', 3);
        while (hz.contains(QLatin1Char('.')) && hz.endsWith(QLatin1Char('0'))) {
            hz.chop(1);
        }
        if (hz.endsWith(QLatin1Char('.'))) {
            hz.chop(1);
        }
        return QStringLiteral("%1x%2@%3Hz").arg(w).arg(h).arg(hz);
    };
    auto formatModeLabel = [](int w, int h, double r) -> QString {
        if (r <= 0.1) {
            return QStringLiteral("%1x%2").arg(w).arg(h);
        }
        const int decimals = (qAbs(r - qRound(r)) < 0.05) ? 0 : 2;
        return QStringLiteral("%1x%2 @ %3 Hz").arg(w).arg(h).arg(QString::number(r, 'f', decimals));
    };

    const QJsonDocument doc = QJsonDocument::fromJson(raw.toUtf8());
    if (doc.isArray()) {
        QVariantList normalized;
        for (const QJsonValue& val : doc.array()) {
            const QJsonObject dispObj = val.toObject();
            QVariantMap m = dispObj.toVariantMap();
            const QJsonArray modesArr = dispObj.value(QStringLiteral("modes")).toArray();
            QStringList modeStrings;
            QVariantList modeOptions;
            QSet<QString> seenModes;
            QString curMode;
            QString resLabel = QStringLiteral("Auto");
            int curW = 1920;
            int curH = 1080;
            double curR = 60.0;
            for (const QJsonValue& mv : modesArr) {
                const QJsonObject mo = mv.toObject();
                const int w = mo.value(QStringLiteral("width")).toInt();
                const int h = mo.value(QStringLiteral("height")).toInt();
                const double r = mo.value(QStringLiteral("refresh")).toDouble();
                if (w <= 0 || h <= 0) continue;
                const QString mStr = formatWlrMode(w, h, r);
                const QString mLabel = formatModeLabel(w, h, r);
                if (!seenModes.contains(mStr)) {
                    seenModes.insert(mStr);
                    modeStrings.append(mStr);
                    modeOptions.append(QVariantMap{
                        {QStringLiteral("label"), mLabel},
                        {QStringLiteral("value"), mStr},
                        {QStringLiteral("width"), w},
                        {QStringLiteral("height"), h},
                        {QStringLiteral("refresh"), r},
                    });
                }
                if (mo.value(QStringLiteral("current")).toBool()) {
                    curMode = mStr;
                    curW = w;
                    curH = h;
                    curR = r;
                    resLabel = mLabel;
                }
            }
            const QJsonObject posObj = dispObj.value(QStringLiteral("position")).toObject();
            m.insert(QStringLiteral("posX"), posObj.value(QStringLiteral("x")).toInt(0));
            m.insert(QStringLiteral("posY"), posObj.value(QStringLiteral("y")).toInt(0));
            m.insert(QStringLiteral("curWidth"), curW);
            m.insert(QStringLiteral("curHeight"), curH);
            m.insert(QStringLiteral("curRefresh"), curR);
            m.insert(QStringLiteral("adaptiveSync"), dispObj.value(QStringLiteral("adaptive_sync")).toBool(false));
            m.insert(QStringLiteral("modeStrings"), modeStrings);
            m.insert(QStringLiteral("modeOptions"), modeOptions);
            m.insert(QStringLiteral("currentMode"), curMode);
            m.insert(QStringLiteral("resolution"), resLabel);
            normalized.append(m);
        }
        m_displays = normalized;
    } else {
        m_displays = QVariantList{
            QVariantMap{
                {QStringLiteral("name"), QStringLiteral("eDP-1")},
                {QStringLiteral("description"), QStringLiteral("Built-in Display")},
                {QStringLiteral("resolution"), QStringLiteral("Auto")},
                {QStringLiteral("currentMode"), QString()},
                {QStringLiteral("modeStrings"), QStringList{QStringLiteral("1920x1080@60Hz"), QStringLiteral("1600x900@60Hz")}},
                {QStringLiteral("modeOptions"), QVariantList{
                    QVariantMap{{QStringLiteral("label"), QStringLiteral("1920x1080 @ 60 Hz")}, {QStringLiteral("value"), QStringLiteral("1920x1080@60Hz")}, {QStringLiteral("width"), 1920}, {QStringLiteral("height"), 1080}, {QStringLiteral("refresh"), 60.0}},
                    QVariantMap{{QStringLiteral("label"), QStringLiteral("1600x900 @ 60 Hz")}, {QStringLiteral("value"), QStringLiteral("1600x900@60Hz")}, {QStringLiteral("width"), 1600}, {QStringLiteral("height"), 900}, {QStringLiteral("refresh"), 60.0}},
                }},
                {QStringLiteral("scale"), 1.0},
                {QStringLiteral("transform"), QStringLiteral("normal")},
                {QStringLiteral("posX"), 0},
                {QStringLiteral("posY"), 0},
                {QStringLiteral("curWidth"), 1920},
                {QStringLiteral("curHeight"), 1080},
                {QStringLiteral("curRefresh"), 60.0},
                {QStringLiteral("adaptiveSync"), false},
                {QStringLiteral("enabled"), true},
            }
        };
    }
    emit displaysChanged();
}

bool HubBackend::applyDisplay(const QString& output, double scale, const QString& transform) {
    return applyDisplayLayout(output, QString(), scale, transform, INT_MIN, INT_MIN, QString());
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
        {QStringLiteral("desktop"), QStringLiteral("YohakuOS 1.5 (Wayland)")},
        {QStringLiteral("compositor"), QStringLiteral("Yohaku-Mango (wlroots + scenefx)")},
        {QStringLiteral("shell"), QStringLiteral("Yohaku Shell (Quickshell v0.3.2)")},
        {QStringLiteral("kernel"), QSysInfo::kernelVersion()},
        {QStringLiteral("arch"), QSysInfo::currentCpuArchitecture()},
        {QStringLiteral("hostname"), QSysInfo::machineHostName()},
    };
    emit systemInfoChanged();
}

QVariantMap HubBackend::getSystemSummary() {
    QVariantMap out = m_systemInfo;
    out.insert(QStringLiteral("hostName"), QSysInfo::machineHostName());
    out.insert(QStringLiteral("kernel"), QSysInfo::kernelVersion());
    out.insert(QStringLiteral("arch"), QSysInfo::currentCpuArchitecture());
    out.insert(QStringLiteral("cpuCores"), QThread::idealThreadCount());
    out.insert(QStringLiteral("compositor"), QStringLiteral("MangoWC (Wayland + SceneFX)"));
    out.insert(QStringLiteral("shell"), QStringLiteral("Yohaku Shell (Quickshell v0.3.2)"));
    out.insert(QStringLiteral("deVersion"), QStringLiteral("YohakuOS 1.6"));
    out.insert(QStringLiteral("gpuVendor"), TokenSync::detectGpuVendorLabel());
    out.insert(QStringLiteral("effectiveGraphicsProfile"), TokenSync::resolveEffectiveGraphicsProfile(m_store.loadSettings()));

    // OS Release name
    QFile osRel(QStringLiteral("/etc/os-release"));
    if (osRel.open(QIODevice::ReadOnly)) {
        const QString txt = QString::fromUtf8(osRel.readAll());
        for (const QString& line : txt.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("PRETTY_NAME="))) {
                QString val = line.mid(12).trimmed();
                if (val.startsWith(QLatin1Char('"')) && val.endsWith(QLatin1Char('"')) && val.size() >= 2) {
                    val = val.mid(1, val.size() - 2);
                }
                out.insert(QStringLiteral("osName"), val);
                break;
            }
        }
    }

    // Hardware vendor / model
    auto readSysStr = [](const QString& p) {
        QFile f(p);
        if (!f.open(QIODevice::ReadOnly)) return QString();
        return QString::fromUtf8(f.readAll()).trimmed();
    };
    const QString vendor = readSysStr(QStringLiteral("/sys/class/dmi/id/sys_vendor"));
    const QString prod = readSysStr(QStringLiteral("/sys/class/dmi/id/product_name"));
    if (!prod.isEmpty()) {
        out.insert(QStringLiteral("hardwareModel"), vendor.isEmpty() ? prod : (vendor + QStringLiteral(" ") + prod));
    }

    // CPU model
    QFile cpuF(QStringLiteral("/proc/cpuinfo"));
    if (cpuF.open(QIODevice::ReadOnly)) {
        const QString txt = QString::fromUtf8(cpuF.readAll());
        for (const QString& line : txt.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("model name"))) {
                const int col = line.indexOf(QLatin1Char(':'));
                if (col > 0) {
                    out.insert(QStringLiteral("cpuModel"), line.mid(col + 1).trimmed());
                    break;
                }
            }
        }
    }

    // Memory totals
    QFile memF(QStringLiteral("/proc/meminfo"));
    if (memF.open(QIODevice::ReadOnly)) {
        const QString txt = QString::fromUtf8(memF.readAll());
        double memTotalKb = 0.0;
        double memAvailKb = 0.0;
        for (const QString& line : txt.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("MemTotal:"))) {
                memTotalKb = line.section(QRegularExpression(QStringLiteral("\\s+")), 1, 1).toDouble();
            } else if (line.startsWith(QStringLiteral("MemAvailable:"))) {
                memAvailKb = line.section(QRegularExpression(QStringLiteral("\\s+")), 1, 1).toDouble();
            }
        }
        if (memTotalKb > 0.0) {
            const double totGb = memTotalKb / (1024.0 * 1024.0);
            const double usedGb = qMax(0.0, (memTotalKb - memAvailKb) / (1024.0 * 1024.0));
            out.insert(QStringLiteral("memTotalGb"), QString::number(totGb, 'f', 1));
            out.insert(QStringLiteral("memUsedGb"), QString::number(usedGb, 'f', 1));
        }
    }

    // Compressed ZRAM swap telemetry
    bool hasZram = false;
    double zramTotalMb = 0.0;
    double zramUsedMb = 0.0;
    QFile swapF(QStringLiteral("/proc/swaps"));
    if (swapF.open(QIODevice::ReadOnly)) {
        const QString txt = QString::fromUtf8(swapF.readAll());
        for (const QString& line : txt.split(QLatin1Char('\n'))) {
            if (line.contains(QStringLiteral("zram"))) {
                hasZram = true;
                const QStringList cols = line.simplified().split(QLatin1Char(' '));
                if (cols.size() >= 4) {
                    zramTotalMb += cols.at(2).toDouble() / 1024.0;
                    zramUsedMb += cols.at(3).toDouble() / 1024.0;
                }
            }
        }
    }
    out.insert(QStringLiteral("hasZram"), hasZram);
    out.insert(QStringLiteral("zramTotalMb"), qRound(zramTotalMb));
    out.insert(QStringLiteral("zramUsedMb"), qRound(zramUsedMb));

    // Root storage
    const QStorageInfo rootFs = QStorageInfo::root();
    if (rootFs.isValid() && rootFs.bytesTotal() > 0) {
        const double totGb = static_cast<double>(rootFs.bytesTotal()) / (1024.0 * 1024.0 * 1024.0);
        const double freeGb = static_cast<double>(rootFs.bytesAvailable()) / (1024.0 * 1024.0 * 1024.0);
        out.insert(QStringLiteral("diskTotalGb"), QString::number(totGb, 'f', 0));
        out.insert(QStringLiteral("diskFreeGb"), QString::number(freeGb, 'f', 0));
        out.insert(QStringLiteral("diskFs"), QString::fromUtf8(rootFs.fileSystemType()));
    }
    return out;
}

QVariantMap HubBackend::getBatteryInfo() {
    QVariantMap out;
    out.insert(QStringLiteral("present"), false);
    QDir psDir(QStringLiteral("/sys/class/power_supply"));
    if (!psDir.exists()) {
        return out;
    }

    auto readLine = [](const QString& path) {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) return QString();
        return QString::fromUtf8(f.readAll()).trimmed();
    };

    bool acOnline = false;
    for (const QString& name : psDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString p = psDir.filePath(name);
        const QString type = readLine(p + QStringLiteral("/type"));
        if (type == QStringLiteral("Mains") && readLine(p + QStringLiteral("/online")) == QStringLiteral("1")) {
            acOnline = true;
        }
        if (type == QStringLiteral("Battery") && !out.value(QStringLiteral("present")).toBool()) {
            const int cap = readLine(p + QStringLiteral("/capacity")).toInt();
            const QString status = readLine(p + QStringLiteral("/status"));
            const int cycles = readLine(p + QStringLiteral("/cycle_count")).toInt();
            double eFull = readLine(p + QStringLiteral("/energy_full")).toDouble();
            double eDesign = readLine(p + QStringLiteral("/energy_full_design")).toDouble();
            if (eFull <= 0.0) {
                eFull = readLine(p + QStringLiteral("/charge_full")).toDouble();
                eDesign = readLine(p + QStringLiteral("/charge_full_design")).toDouble();
            }
            int healthPct = 0;
            if (eFull > 0.0 && eDesign > 0.0) {
                healthPct = qBound(1, qRound((eFull / eDesign) * 100.0), 100);
            }
            const double pNowUw = readLine(p + QStringLiteral("/power_now")).toDouble();
            out.insert(QStringLiteral("present"), true);
            out.insert(QStringLiteral("deviceName"), name);
            out.insert(QStringLiteral("capacity"), cap);
            out.insert(QStringLiteral("status"), status.isEmpty() ? QStringLiteral("Unknown") : status);
            out.insert(QStringLiteral("cycleCount"), cycles);
            out.insert(QStringLiteral("healthPct"), healthPct);
            out.insert(QStringLiteral("powerWatts"), pNowUw > 0.0 ? QString::number(pNowUw / 1000000.0, 'f', 1) : QString());
        }
    }
    out.insert(QStringLiteral("acOnline"), acOnline);
    return out;
}

bool HubBackend::setHostName(const QString& newHost) {
    const QString cleaned = newHost.trimmed();
    static const QRegularExpression re(QStringLiteral("^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$"));
    if (!re.match(cleaned).hasMatch()) {
        emit statusBanner(QStringLiteral("Invalid hostname (use letters, digits, hyphens only)"));
        return false;
    }
    if (QStandardPaths::findExecutable(QStringLiteral("hostnamectl")).isEmpty()) {
        emit statusBanner(QStringLiteral("hostnamectl not installed"));
        return false;
    }
    runCmd(QStringLiteral("hostnamectl"), {QStringLiteral("set-hostname"), cleaned}, 5000);
    emit statusBanner(QStringLiteral("Hostname update requested: ") + cleaned);
    return true;
}

QVariantMap HubBackend::getDateTimeInfo() {
    QVariantMap out;
    out.insert(QStringLiteral("localTime"), QDateTime::currentDateTime().toString(QStringLiteral("ddd MMM d, yyyy · hh:mm:ss AP")));
    out.insert(QStringLiteral("timezone"), QTimeZone::systemTimeZoneId().isEmpty()
                                               ? QStringLiteral("Local")
                                               : QString::fromUtf8(QTimeZone::systemTimeZoneId()));
    out.insert(QStringLiteral("ntp"), true);
    out.insert(QStringLiteral("ntpSynced"), false);

    if (!QStandardPaths::findExecutable(QStringLiteral("timedatectl")).isEmpty()) {
        const QString raw = runCmd(QStringLiteral("timedatectl"),
                                   {QStringLiteral("show"),
                                    QStringLiteral("--property=Timezone"),
                                    QStringLiteral("--property=NTP"),
                                    QStringLiteral("--property=NTPSynchronized")},
                                   2000);
        for (const QString& line : raw.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("Timezone="))) {
                out.insert(QStringLiteral("timezone"), line.mid(9).trimmed());
            } else if (line.startsWith(QStringLiteral("NTP="))) {
                out.insert(QStringLiteral("ntp"), line.mid(4).trimmed() == QStringLiteral("yes"));
            } else if (line.startsWith(QStringLiteral("NTPSynchronized="))) {
                out.insert(QStringLiteral("ntpSynced"), line.mid(16).trimmed() == QStringLiteral("yes"));
            }
        }
    }
    return out;
}

void HubBackend::setNtpEnabled(bool enabled) {
    if (QStandardPaths::findExecutable(QStringLiteral("timedatectl")).isEmpty()) {
        return;
    }
    runCmd(QStringLiteral("timedatectl"), {QStringLiteral("set-ntp"), enabled ? QStringLiteral("true") : QStringLiteral("false")}, 3000);
    emit statusBanner(enabled ? QStringLiteral("Automatic NTP time enabled") : QStringLiteral("Automatic NTP time disabled"));
}

QVariantList HubBackend::getAudioSinks() {
    QVariantList sinks;
    if (!QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) {
        const QString defSink = runCmd(QStringLiteral("pactl"), {QStringLiteral("get-default-sink")}, 1500).trimmed();
        const QString rawJson = runCmd(QStringLiteral("pactl"), {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sinks")}, 2000);
        const QJsonDocument doc = QJsonDocument::fromJson(rawJson.toUtf8());
        if (doc.isArray()) {
            for (const QJsonValue& v : doc.array()) {
                const QJsonObject obj = v.toObject();
                const QString name = obj.value(QStringLiteral("name")).toString();
                if (name.isEmpty()) continue;
                QString desc = obj.value(QStringLiteral("description")).toString();
                if (desc.isEmpty()) desc = name;
                sinks.append(QVariantMap{
                    {QStringLiteral("id"), name},
                    {QStringLiteral("description"), desc},
                    {QStringLiteral("active"), name == defSink}
                });
            }
        }
    }
    return sinks;
}

void HubBackend::setDefaultAudioSink(const QString& sinkName) {
    if (sinkName.trimmed().isEmpty()) return;
    if (!QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) {
        runCmd(QStringLiteral("pactl"), {QStringLiteral("set-default-sink"), sinkName}, 2000);
        emit statusBanner(QStringLiteral("Switched audio output device"));
        emit audioChanged();
    }
}

QVariantMap HubBackend::getMicStatus() {
    QVariantMap out{{QStringLiteral("volume"), 80}, {QStringLiteral("muted"), false}};
    if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        return out;
    }
    const QString raw = runCmd(QStringLiteral("wpctl"), {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@")}, 1500);
    // e.g. "Volume: 0.72 [MUTED]"
    static const QRegularExpression volRe(QStringLiteral("Volume:\\s*([0-9.]+)"));
    const QRegularExpressionMatch m = volRe.match(raw);
    if (m.hasMatch()) {
        out.insert(QStringLiteral("volume"), qBound(0, qRound(m.captured(1).toDouble() * 100.0), 150));
    }
    out.insert(QStringLiteral("muted"), raw.contains(QStringLiteral("[MUTED]")));
    return out;
}

void HubBackend::setMicVolume(int pct) {
    if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) return;
    const int clamped = qBound(0, pct, 150);
    QProcess::startDetached(QStringLiteral("wpctl"),
                            {QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@"),
                             QString::number(clamped / 100.0, 'f', 2)});
}

void HubBackend::setMicMute(bool muted) {
    if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) return;
    QProcess::startDetached(QStringLiteral("wpctl"),
                            {QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@"),
                             muted ? QStringLiteral("1") : QStringLiteral("0")});
}

void HubBackend::disconnectWifi(const QString& iface) {
    if (QStandardPaths::findExecutable(QStringLiteral("nmcli")).isEmpty()) return;
    QString targetDev = iface.trimmed();
    if (targetDev.isEmpty()) {
        const QString devs = runCmd(QStringLiteral("nmcli"),
                                    {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("DEVICE,TYPE,STATE"), QStringLiteral("dev")},
                                    2000);
        for (const QString& line : devs.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QStringList cols = line.split(QLatin1Char(':'));
            if (cols.size() >= 3 && cols[1] == QStringLiteral("wifi") && cols[2] == QStringLiteral("connected")) {
                targetDev = cols[0];
                break;
            }
        }
    }
    if (!targetDev.isEmpty()) {
        runCmd(QStringLiteral("nmcli"), {QStringLiteral("device"), QStringLiteral("disconnect"), targetDev}, 4000);
        emit statusBanner(QStringLiteral("Disconnected Wi-Fi (") + targetDev + QLatin1Char(')'));
    } else {
        emit statusBanner(QStringLiteral("No active Wi-Fi connection"));
    }
    refreshWifi();
}

void HubBackend::connectBluetoothDevice(const QString& mac) {
    if (mac.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("bluetoothctl")).isEmpty()) return;
    runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("connect"), mac}, 8000);
    refreshBluetooth();
    emit statusBanner(QStringLiteral("Updated Bluetooth connection for ") + mac);
}

void HubBackend::disconnectBluetoothDevice(const QString& mac) {
    if (mac.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("bluetoothctl")).isEmpty()) return;
    runCmd(QStringLiteral("bluetoothctl"), {QStringLiteral("disconnect"), mac}, 5000);
    refreshBluetooth();
    emit statusBanner(QStringLiteral("Disconnected Bluetooth device ") + mac);
}

bool HubBackend::applyDisplayFull(const QString& name, const QString& mode, double scale, const QString& transform) {
    return applyDisplayLayout(name, mode, scale, transform, INT_MIN, INT_MIN, QString());
}

bool HubBackend::applyDisplayLayout(const QString& name, const QString& mode, double scale, const QString& transform, int posX, int posY, const QString& adaptiveSync) {
    const QString outName = name.trimmed();
    if (outName.isEmpty()) {
        emit statusBanner(QStringLiteral("Error: no display selected"));
        return false;
    }
    if (QStandardPaths::findExecutable(QStringLiteral("wlr-randr")).isEmpty()) {
        emit statusBanner(QStringLiteral("Error: wlr-randr is not installed"));
        return false;
    }

    const double clampedScale = qBound(0.5, scale, 3.0);
    const QString normTransform = transform.trimmed().isEmpty() ? QStringLiteral("normal") : transform.trimmed();
    const QString trimmedMode = mode.trimmed();

    auto buildArgs = [&](const QString& modeArg) {
        QStringList args{
            QStringLiteral("--output"), outName,
            QStringLiteral("--scale"), QString::number(clampedScale, 'f', 2),
            QStringLiteral("--transform"), normTransform
        };
        if (!modeArg.isEmpty()) {
            args << QStringLiteral("--mode") << modeArg;
        }
        if (posX > -100000 && posY > -100000) {
            args << QStringLiteral("--pos") << QStringLiteral("%1,%2").arg(posX).arg(posY);
        }
        const QString vrr = adaptiveSync.trimmed().toLower();
        if (vrr == QStringLiteral("enabled") || vrr == QStringLiteral("disabled")) {
            args << QStringLiteral("--adaptive-sync") << vrr;
        }
        return args;
    };

    auto execWlr = [](const QStringList& args, QString& errOut) -> bool {
        QProcess proc;
        proc.start(QStringLiteral("wlr-randr"), args);
        if (!proc.waitForFinished(4000)) {
            proc.kill();
            errOut = QStringLiteral("timed out");
            return false;
        }
        errOut = QString::fromUtf8(proc.readAllStandardError()).trimmed();
        if (errOut.isEmpty()) {
            errOut = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
        }
        return proc.exitStatus() == QProcess::NormalExit && proc.exitCode() == 0;
    };

    QString errMsg;
    bool ok = execWlr(buildArgs(trimmedMode), errMsg);
    if (!ok && trimmedMode.contains(QLatin1Char('@'))) {
        // Fallback: retry with WxH only if exact @Hz string wasn't matched by wlr-randr
        const QString baseRes = trimmedMode.section(QLatin1Char('@'), 0, 0);
        if (!baseRes.isEmpty()) {
            ok = execWlr(buildArgs(baseRes), errMsg);
        }
    }

    refreshDisplays();

    if (!ok) {
        const QString shortErr = errMsg.section(QLatin1Char('\n'), 0, 0).trimmed();
        emit statusBanner(QStringLiteral("Error: Display update failed%1")
                              .arg(shortErr.isEmpty() ? QString() : (QStringLiteral(" — ") + shortErr)));
        return false;
    }

    QVariantMap applied;
    for (const QVariant& item : m_displays) {
        const QVariantMap d = item.toMap();
        if (d.value(QStringLiteral("name")).toString() == outName) {
            applied = d;
            break;
        }
    }

    QJsonObject s = m_store.loadSettings();
    QJsonObject displaysObj = s.value(QStringLiteral("displays")).toObject();
    QJsonObject dObj = displaysObj.value(outName).toObject();
    if (!applied.isEmpty()) {
        const QString appliedTr = applied.value(QStringLiteral("transform"), normTransform).toString().trimmed();
        dObj.insert(QStringLiteral("width"), applied.value(QStringLiteral("curWidth"), 1920).toInt());
        dObj.insert(QStringLiteral("height"), applied.value(QStringLiteral("curHeight"), 1080).toInt());
        dObj.insert(QStringLiteral("refresh"), applied.value(QStringLiteral("curRefresh"), 60.0).toDouble());
        dObj.insert(QStringLiteral("scale"), applied.value(QStringLiteral("scale"), clampedScale).toDouble());
        dObj.insert(QStringLiteral("transform"), appliedTr.isEmpty() ? normTransform : appliedTr);
        dObj.insert(QStringLiteral("posX"), applied.value(QStringLiteral("posX"), 0).toInt());
        dObj.insert(QStringLiteral("posY"), applied.value(QStringLiteral("posY"), 0).toInt());
        dObj.insert(QStringLiteral("adaptiveSync"), applied.value(QStringLiteral("adaptiveSync"), false).toBool() ? QStringLiteral("enabled") : QStringLiteral("disabled"));
    } else {
        dObj.insert(QStringLiteral("scale"), clampedScale);
        dObj.insert(QStringLiteral("transform"), normTransform);
        if (posX > -100000 && posY > -100000) {
            dObj.insert(QStringLiteral("posX"), posX);
            dObj.insert(QStringLiteral("posY"), posY);
        }
        const QString vrr = adaptiveSync.trimmed().toLower();
        if (vrr == QStringLiteral("enabled") || vrr == QStringLiteral("disabled")) {
            dObj.insert(QStringLiteral("adaptiveSync"), vrr);
        }
    }
    displaysObj.insert(outName, dObj);
    s.insert(QStringLiteral("displays"), displaysObj);
    if (m_store.saveSettings(s)) {
        m_sync.applyAll(false);
        reloadState();
    }

    emit statusBanner(QStringLiteral("✓ Applied display settings for ") + outName);
    return true;
}

namespace {

QVariantList scanDesktopEntries(const QString& matchToken) {
    QVariantList items;
    QSet<QString> seen;
    const QStringList dirs{
        QStringLiteral("/usr/share/applications"),
        QStringLiteral("/var/lib/snapd/desktop/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/applications")
    };
    for (const QString& d : dirs) {
        if (!QFileInfo::exists(d)) continue;
        QDirIterator it(d, {QStringLiteral("*.desktop")}, QDir::Files);
        while (it.hasNext()) {
            const QString file = it.next();
            const QString id = QFileInfo(file).fileName();
            if (seen.contains(id)) continue;
            QFile f(file);
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QString raw = QString::fromUtf8(f.readAll());
            if (!raw.contains(QStringLiteral("Type=Application"))) continue;
            if (raw.contains(QStringLiteral("NoDisplay=true")) || raw.contains(QStringLiteral("Hidden=true"))) continue;
            if (!matchToken.isEmpty() && !raw.contains(matchToken)) continue;
            QString name = QFileInfo(file).completeBaseName();
            for (const QString& line : raw.split(QLatin1Char('\n'))) {
                if (line.startsWith(QStringLiteral("Name="))) {
                    name = line.mid(5).trimmed();
                    break;
                }
            }
            seen.insert(id);
            items.append(QVariantMap{
                {QStringLiteral("id"), id},
                {QStringLiteral("base"), QFileInfo(file).completeBaseName()},
                {QStringLiteral("name"), name}
            });
        }
    }
    std::sort(items.begin(), items.end(), [](const QVariant& a, const QVariant& b) {
        return a.toMap().value(QStringLiteral("name")).toString().compare(
                   b.toMap().value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
    });
    return items;
}

} // namespace

QVariantMap HubBackend::getDefaultApps() {
    QString curBrowser = QStringLiteral("firefox.desktop");
    if (!QStandardPaths::findExecutable(QStringLiteral("xdg-settings")).isEmpty()) {
        const QString out = runCmd(QStringLiteral("xdg-settings"), {QStringLiteral("get"), QStringLiteral("default-web-browser")}, 1500).trimmed();
        if (!out.isEmpty()) curBrowser = out;
    }
    return QVariantMap{
        {QStringLiteral("currentBrowser"), curBrowser},
        {QStringLiteral("browsers"), scanDesktopEntries(QStringLiteral("WebBrowser"))}
    };
}

void HubBackend::setDefaultBrowser(const QString& desktopId) {
    if (desktopId.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("xdg-settings")).isEmpty()) return;
    runCmd(QStringLiteral("xdg-settings"), {QStringLiteral("set"), QStringLiteral("default-web-browser"), desktopId}, 3000);
    emit statusBanner(QStringLiteral("Default browser set to ") + desktopId);
}

QVariantMap HubBackend::getDefaultMimeApps() {
    auto queryMime = [this](const QString& mime, const QString& fallback) {
        if (QStandardPaths::findExecutable(QStringLiteral("xdg-mime")).isEmpty()) return fallback;
        const QString out = runCmd(QStringLiteral("xdg-mime"), {QStringLiteral("query"), QStringLiteral("default"), mime}, 1200).trimmed();
        return out.isEmpty() ? fallback : out;
    };
    return QVariantMap{
        {QStringLiteral("currentFiles"), queryMime(QStringLiteral("inode/directory"), QStringLiteral("org.gnome.Nautilus.desktop"))},
        {QStringLiteral("currentEditor"), queryMime(QStringLiteral("text/plain"), QStringLiteral("org.gnome.TextEditor.desktop"))},
        {QStringLiteral("currentPdf"), queryMime(QStringLiteral("application/pdf"), QStringLiteral("org.gnome.Evince.desktop"))},
        {QStringLiteral("currentImage"), queryMime(QStringLiteral("image/png"), QStringLiteral("org.gnome.Loupe.desktop"))},
        {QStringLiteral("fileManagers"), scanDesktopEntries(QStringLiteral("inode/directory"))},
        {QStringLiteral("textEditors"), scanDesktopEntries(QStringLiteral("text/plain"))},
        {QStringLiteral("pdfViewers"), scanDesktopEntries(QStringLiteral("application/pdf"))},
        {QStringLiteral("imageViewers"), scanDesktopEntries(QStringLiteral("image/png"))},
    };
}

void HubBackend::setDefaultMimeApp(const QString& mimeType, const QString& desktopId) {
    if (mimeType.trimmed().isEmpty() || desktopId.trimmed().isEmpty()) return;
    if (QStandardPaths::findExecutable(QStringLiteral("xdg-mime")).isEmpty()) return;
    runCmd(QStringLiteral("xdg-mime"), {QStringLiteral("default"), desktopId, mimeType}, 3000);
    emit statusBanner(QStringLiteral("Default for ") + mimeType + QStringLiteral(" updated"));
}

QVariantList HubBackend::listInstalledApps() {
    QVariantList out;
    for (const QVariant& item : scanDesktopEntries(QString())) {
        const QVariantMap m = item.toMap();
        out.append(QVariantMap{
            {QStringLiteral("id"), m.value(QStringLiteral("base"))},
            {QStringLiteral("name"), m.value(QStringLiteral("name"))}
        });
    }
    return out;
}

QStringList HubBackend::listInstalledFonts() {
    QStringList prioritized{QStringLiteral("Sora"), QStringLiteral("Ubuntu Sans"), QStringLiteral("Red Hat Mono")};
    QSet<QString> seen(prioritized.begin(), prioritized.end());
    QStringList extras;
    if (!QStandardPaths::findExecutable(QStringLiteral("fc-list")).isEmpty()) {
        const QString raw = runCmd(QStringLiteral("fc-list"), {QStringLiteral(":"), QStringLiteral("family")}, 2500);
        for (const QString& line : raw.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            const QString fam = line.section(QLatin1Char(','), 0, 0).trimmed();
            if (fam.isEmpty() || seen.contains(fam)) continue;
            if (fam.contains(QStringLiteral("Symbol"), Qt::CaseInsensitive) ||
                fam.contains(QStringLiteral("Emoji"), Qt::CaseInsensitive)) {
                continue;
            }
            seen.insert(fam);
            extras.append(fam);
        }
    }
    extras.sort(Qt::CaseInsensitive);
    prioritized.append(extras.mid(0, 24));
    return prioritized;
}

QStringList HubBackend::listInstalledIconThemes() {
    QStringList prioritized{
        QStringLiteral("Yohaku-Twilight"), QStringLiteral("Yohaku-Sakura"),
        QStringLiteral("Yohaku-Mineral"), QStringLiteral("Yohaku-Moss"),
        QStringLiteral("Papirus")
    };
    QSet<QString> seen(prioritized.begin(), prioritized.end());
    QStringList extras;
    const QStringList iconRoots{
        QStringLiteral("/usr/share/icons"),
        QDir::homePath() + QStringLiteral("/.local/share/icons")
    };
    for (const QString& rootPath : iconRoots) {
        QDir rootDir(rootPath);
        if (!rootDir.exists()) continue;
        for (const QString& dirName : rootDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            if (seen.contains(dirName) || dirName == QStringLiteral("hicolor") || dirName == QStringLiteral("default")) continue;
            const QString idxPath = rootDir.filePath(dirName + QStringLiteral("/index.theme"));
            if (!QFileInfo::exists(idxPath)) continue;
            QFile f(idxPath);
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QString content = QString::fromUtf8(f.read(2048));
            if (content.contains(QStringLiteral("Directories="))) {
                seen.insert(dirName);
                extras.append(dirName);
            }
        }
    }
    extras.sort(Qt::CaseInsensitive);
    prioritized.append(extras);
    return prioritized;
}

QVariantList HubBackend::getAudioStreams() {
    QVariantList streams;
    if (QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) {
        return streams;
    }
    const QString rawJson = runCmd(QStringLiteral("pactl"), {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sink-inputs")}, 2000);
    const QJsonDocument doc = QJsonDocument::fromJson(rawJson.toUtf8());
    if (!doc.isArray()) {
        return streams;
    }
    static const QRegularExpression pctRe(QStringLiteral("(\\d+)%"));
    for (const QJsonValue& v : doc.array()) {
        const QJsonObject obj = v.toObject();
        const int idx = obj.value(QStringLiteral("index")).toInt(-1);
        if (idx < 0) continue;
        const QJsonObject props = obj.value(QStringLiteral("properties")).toObject();
        QString appName = props.value(QStringLiteral("application.name")).toString();
        if (appName.isEmpty()) appName = props.value(QStringLiteral("media.name")).toString();
        if (appName.isEmpty()) appName = QStringLiteral("Audio Stream #") + QString::number(idx);
        const QString mediaName = props.value(QStringLiteral("media.name")).toString();

        int volPct = 100;
        const QJsonObject volObj = obj.value(QStringLiteral("volume")).toObject();
        for (auto it = volObj.constBegin(); it != volObj.constEnd(); ++it) {
            const QString vp = it.value().toObject().value(QStringLiteral("value_percent")).toString();
            const QRegularExpressionMatch m = pctRe.match(vp);
            if (m.hasMatch()) {
                volPct = qBound(0, m.captured(1).toInt(), 150);
                break;
            }
        }
        streams.append(QVariantMap{
            {QStringLiteral("index"), idx},
            {QStringLiteral("appName"), appName},
            {QStringLiteral("mediaName"), mediaName},
            {QStringLiteral("volume"), volPct},
            {QStringLiteral("muted"), obj.value(QStringLiteral("mute")).toBool(false)}
        });
    }
    return streams;
}

void HubBackend::setAudioStreamVolume(int index, int pct) {
    if (index < 0 || QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) return;
    const int clamped = qBound(0, pct, 150);
    QProcess::startDetached(QStringLiteral("pactl"),
                            {QStringLiteral("set-sink-input-volume"), QString::number(index), QString::number(clamped) + QLatin1Char('%')});
}

void HubBackend::setAudioStreamMute(int index, bool muted) {
    if (index < 0 || QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) return;
    QProcess::startDetached(QStringLiteral("pactl"),
                            {QStringLiteral("set-sink-input-mute"), QString::number(index), muted ? QStringLiteral("1") : QStringLiteral("0")});
}

QVariantList HubBackend::getNetworkConnections() {
    QVariantList conns;
    if (QStandardPaths::findExecutable(QStringLiteral("nmcli")).isEmpty()) {
        return conns;
    }
    const QString raw = runCmd(QStringLiteral("nmcli"),
                               {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("NAME,UUID,TYPE,DEVICE,STATE"),
                                QStringLiteral("con"), QStringLiteral("show")},
                               2500);
    for (const QString& line : raw.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
        const QStringList cols = line.split(QLatin1Char(':'));
        if (cols.size() < 5) continue;
        const QString type = cols[2];
        if (!type.contains(QStringLiteral("ethernet")) && type != QStringLiteral("vpn") && type != QStringLiteral("wireguard")) {
            continue;
        }
        const QString dev = cols[3];
        QString ipAddr;
        if (!dev.isEmpty() && dev != QStringLiteral("--")) {
            const QString ipOut = runCmd(QStringLiteral("nmcli"),
                                         {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("IP4.ADDRESS"),
                                          QStringLiteral("dev"), QStringLiteral("show"), dev},
                                         1000).trimmed();
            if (!ipOut.isEmpty()) {
                ipAddr = ipOut.section(QLatin1Char(':'), 1).trimmed();
            }
        }
        conns.append(QVariantMap{
            {QStringLiteral("name"), cols[0]},
            {QStringLiteral("uuid"), cols[1]},
            {QStringLiteral("type"), type},
            {QStringLiteral("device"), dev},
            {QStringLiteral("active"), cols[4] == QStringLiteral("activated")},
            {QStringLiteral("ip"), ipAddr}
        });
    }
    return conns;
}

void HubBackend::setConnectionActive(const QString& uuid, bool active) {
    if (uuid.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("nmcli")).isEmpty()) return;
    runCmd(QStringLiteral("nmcli"), {QStringLiteral("con"), active ? QStringLiteral("up") : QStringLiteral("down"), QStringLiteral("uuid"), uuid}, 6000);
    emit statusBanner(active ? QStringLiteral("Connection activated") : QStringLiteral("Connection deactivated"));
}

void HubBackend::openNetworkEditor() {
    if (!QStandardPaths::findExecutable(QStringLiteral("nm-connection-editor")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("nm-connection-editor"), {});
    } else {
        emit statusBanner(QStringLiteral("Install network-manager-gnome for advanced GUI editor"));
    }
}

bool HubBackend::addCustomShortcut(const QString& mods, const QString& key, const QString& action, const QString& label) {
    const QString cleanMods = mods.trimmed().toUpper();
    const QString cleanKey = key.trimmed();
    const QString cleanAct = action.trimmed();
    if (cleanKey.isEmpty() || cleanAct.isEmpty()) {
        emit statusBanner(QStringLiteral("Key and command cannot be empty"));
        return false;
    }
    QJsonObject s = m_store.loadSettings();
    QJsonObject win = s.value(QStringLiteral("windowing")).toObject();
    QJsonArray arr = win.value(QStringLiteral("customShortcuts")).toArray();
    arr.append(QJsonObject{
        {QStringLiteral("mods"), cleanMods.isEmpty() ? QStringLiteral("SUPER") : cleanMods},
        {QStringLiteral("key"), cleanKey},
        {QStringLiteral("action"), cleanAct},
        {QStringLiteral("label"), label.trimmed().isEmpty() ? cleanAct : label.trimmed()}
    });
    win.insert(QStringLiteral("customShortcuts"), arr);
    s.insert(QStringLiteral("windowing"), win);
    if (!m_store.saveSettings(s)) {
        return false;
    }
    reloadState();
    syncDaemonOrLocal();
    emit statusBanner(QStringLiteral("Added shortcut ") + (cleanMods.isEmpty() ? QStringLiteral("SUPER") : cleanMods) + QStringLiteral("+") + cleanKey);
    return true;
}

bool HubBackend::removeCustomShortcut(int index) {
    QJsonObject s = m_store.loadSettings();
    QJsonObject win = s.value(QStringLiteral("windowing")).toObject();
    QJsonArray arr = win.value(QStringLiteral("customShortcuts")).toArray();
    if (index < 0 || index >= arr.size()) {
        return false;
    }
    arr.removeAt(index);
    win.insert(QStringLiteral("customShortcuts"), arr);
    s.insert(QStringLiteral("windowing"), win);
    if (!m_store.saveSettings(s)) {
        return false;
    }
    reloadState();
    syncDaemonOrLocal();
    emit statusBanner(QStringLiteral("Removed custom shortcut"));
    return true;
}

QVariantList HubBackend::getStartupApps() {
    QVariantList list;
    QMap<QString, QVariantMap> entries;
    const QString userDir = QDir::homePath() + QStringLiteral("/.config/autostart");
    const QStringList dirs{QStringLiteral("/etc/xdg/autostart"), userDir};
    for (const QString& d : dirs) {
        if (!QFileInfo::exists(d)) continue;
        QDirIterator it(d, {QStringLiteral("*.desktop")}, QDir::Files);
        while (it.hasNext()) {
            const QString file = it.next();
            const QString fname = QFileInfo(file).fileName();
            QFile f(file);
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QString raw = QString::fromUtf8(f.readAll());
            QString name = QFileInfo(file).completeBaseName();
            QString execStr;
            bool hidden = false;
            for (const QString& line : raw.split(QLatin1Char('\n'))) {
                if (line.startsWith(QStringLiteral("Name="))) name = line.mid(5).trimmed();
                else if (line.startsWith(QStringLiteral("Exec="))) execStr = line.mid(5).trimmed();
                else if (line.trimmed() == QStringLiteral("Hidden=true")) hidden = true;
            }
            entries.insert(fname, QVariantMap{
                {QStringLiteral("fileName"), fname},
                {QStringLiteral("name"), name},
                {QStringLiteral("exec"), execStr},
                {QStringLiteral("enabled"), !hidden},
                {QStringLiteral("sourcePath"), file}
            });
        }
    }
    for (const QVariantMap& m : std::as_const(entries)) {
        list.append(m);
    }
    return list;
}

void HubBackend::setStartupAppEnabled(const QString& fileName, bool enabled) {
    if (fileName.trimmed().isEmpty()) return;
    const QString userDir = QDir::homePath() + QStringLiteral("/.config/autostart");
    QDir().mkpath(userDir);
    const QString userPath = userDir + QLatin1Char('/') + fileName;
    const QString sysPath = QStringLiteral("/etc/xdg/autostart/") + fileName;

    QString content;
    const QString readPath = QFileInfo::exists(userPath) ? userPath : sysPath;
    QFile rf(readPath);
    if (rf.open(QIODevice::ReadOnly)) {
        content = QString::fromUtf8(rf.readAll());
        rf.close();
    }
    if (content.isEmpty()) return;

    content.replace(QRegularExpression(QStringLiteral("(?m)^Hidden=(true|false)\\s*$")),
                    enabled ? QStringLiteral("Hidden=false") : QStringLiteral("Hidden=true"));
    if (!content.contains(QRegularExpression(QStringLiteral("(?m)^Hidden=")))) {
        if (!content.endsWith(QLatin1Char('\n'))) content += QLatin1Char('\n');
        content += enabled ? QStringLiteral("Hidden=false\n") : QStringLiteral("Hidden=true\n");
    }
    QFile wf(userPath);
    if (wf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        wf.write(content.toUtf8());
        emit statusBanner(fileName + (enabled ? QStringLiteral(" enabled at login") : QStringLiteral(" disabled at login")));
    }
}

QStringList HubBackend::listCommonTimezones() {
    QStringList out{
        QStringLiteral("Asia/Kolkata"), QStringLiteral("UTC"),
        QStringLiteral("America/New_York"), QStringLiteral("America/Los_Angeles"),
        QStringLiteral("Europe/London"), QStringLiteral("Europe/Berlin"),
        QStringLiteral("Asia/Tokyo"), QStringLiteral("Asia/Singapore"),
        QStringLiteral("Australia/Sydney")
    };
    const QString cur = QString::fromUtf8(QTimeZone::systemTimeZoneId());
    if (!cur.isEmpty() && !out.contains(cur)) {
        out.prepend(cur);
    }
    return out;
}

void HubBackend::setTimezone(const QString& tz) {
    if (tz.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("timedatectl")).isEmpty()) return;
    runCmd(QStringLiteral("timedatectl"), {QStringLiteral("set-timezone"), tz.trimmed()}, 4000);
    emit statusBanner(QStringLiteral("Timezone set to ") + tz.trimmed());
}

QVariantMap HubBackend::checkSystemUpdates() {
    QVariantList pkgs;
    if (!QStandardPaths::findExecutable(QStringLiteral("apt")).isEmpty()) {
        const QString out = runCmd(QStringLiteral("apt"), {QStringLiteral("list"), QStringLiteral("--upgradable")}, 6000);
        for (const QString& line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (line.startsWith(QStringLiteral("Listing"))) continue;
            const QString pkg = line.section(QLatin1Char('/'), 0, 0).trimmed();
            if (!pkg.isEmpty()) pkgs.append(pkg);
        }
    }
    return QVariantMap{
        {QStringLiteral("count"), pkgs.size()},
        {QStringLiteral("packages"), pkgs.mid(0, 12)}
    };
}

void HubBackend::launchSystemUpgrade() {
    const QString cmd = QStringLiteral("sudo apt update && sudo apt upgrade; echo ''; read -n 1 -s -r -p 'Press any key to close...'");
    if (!QStandardPaths::findExecutable(QStringLiteral("foot")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("foot"), {QStringLiteral("-e"), QStringLiteral("bash"), QStringLiteral("-lc"), cmd});
    } else {
        QProcess::startDetached(QStringLiteral("x-terminal-emulator"), {QStringLiteral("-e"), QStringLiteral("bash"), QStringLiteral("-lc"), cmd});
    }
}

QVariantMap HubBackend::getAccessibilityTools() {
    const bool hasOsk = !QStandardPaths::findExecutable(QStringLiteral("wvkbd-mobintl")).isEmpty() ||
                        !QStandardPaths::findExecutable(QStringLiteral("squeekboard")).isEmpty();
    const bool hasOrca = !QStandardPaths::findExecutable(QStringLiteral("orca")).isEmpty();
    bool screenReaderOn = false;
    if (!QStandardPaths::findExecutable(QStringLiteral("gsettings")).isEmpty()) {
        const QString val = runCmd(QStringLiteral("gsettings"),
                                   {QStringLiteral("get"), QStringLiteral("org.gnome.desktop.a11y.applications"), QStringLiteral("screen-reader-enabled")},
                                   1000).trimmed();
        screenReaderOn = (val == QStringLiteral("true"));
    }
    return QVariantMap{
        {QStringLiteral("hasOsk"), hasOsk},
        {QStringLiteral("hasOrca"), hasOrca},
        {QStringLiteral("screenReaderEnabled"), screenReaderOn}
    };
}

void HubBackend::toggleScreenKeyboard() {
    QProcess::startDetached(QStringLiteral("yohaku"), {QStringLiteral("osk"), QStringLiteral("toggle")});
}

void HubBackend::setScreenReaderEnabled(bool enabled) {
    if (!QStandardPaths::findExecutable(QStringLiteral("gsettings")).isEmpty()) {
        runCmd(QStringLiteral("gsettings"),
               {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.a11y.applications"),
                QStringLiteral("screen-reader-enabled"), enabled ? QStringLiteral("true") : QStringLiteral("false")},
               1500);
    }
    if (enabled && !QStandardPaths::findExecutable(QStringLiteral("orca")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("orca"), {});
    } else if (!enabled) {
        QProcess::startDetached(QStringLiteral("pkill"), {QStringLiteral("-x"), QStringLiteral("orca")});
    }
    emit statusBanner(enabled ? QStringLiteral("Screen reader enabled") : QStringLiteral("Screen reader disabled"));
}

void HubBackend::launchScreenshot(const QString& mode) {
    QStringList args{QStringLiteral("screenshot")};
    if (!mode.trimmed().isEmpty()) {
        args << mode.trimmed();
    }
    QProcess::startDetached(QStringLiteral("yohaku"), args);
}

void HubBackend::openScreenshotsFolder() {
    QProcess::startDetached(QStringLiteral("yohaku"), {QStringLiteral("screenshot"), QStringLiteral("folder")});
}

void HubBackend::clearClipboardHistory() {
    QProcess::startDetached(QStringLiteral("sh"),
                            {QStringLiteral("-c"),
                             QStringLiteral("command -v cliphist >/dev/null 2>&1 && cliphist wipe; command -v wl-copy >/dev/null 2>&1 && wl-copy -c || true")});
    emit statusBanner(QStringLiteral("Clipboard history cleared"));
}

void HubBackend::reloadCompositor() {
    m_sync.applyAll(true);
    emit statusBanner(QStringLiteral("MangoWC compositor reloaded"));
}

void HubBackend::restartShell() {
    QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("--user"), QStringLiteral("restart"), QStringLiteral("yohaku-shell.service")});
    emit statusBanner(QStringLiteral("Restarting Yohaku Shell..."));
}

QString HubBackend::runDoctor() {
    if (QStandardPaths::findExecutable(QStringLiteral("yohaku")).isEmpty()) {
        return QStringLiteral("yohaku CLI binary not found in PATH");
    }
    return runCmd(QStringLiteral("yohaku"), {QStringLiteral("doctor")}, 5000);
}

void HubBackend::sessionAction(const QString& action) {
    if (action == QStringLiteral("lock")) {
        QProcess::startDetached(QStringLiteral("yohaku"), {QStringLiteral("lock")});
    } else if (action == QStringLiteral("sleep")) {
        QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("suspend")});
    } else if (action == QStringLiteral("logout")) {
        QProcess::startDetached(QStringLiteral("mmsg"), {QStringLiteral("dispatch"), QStringLiteral("quit")});
    } else if (action == QStringLiteral("reboot")) {
        QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("reboot")});
    } else if (action == QStringLiteral("poweroff")) {
        QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("poweroff")});
    } else if (action == QStringLiteral("open-settings")) {
        QProcess::startDetached(QStringLiteral("yohaku-hub"), {});
    }
}

void HubBackend::setPickerCandidates(const QStringList& candidates) {
    QStringList list;
    for (const QString& c : candidates) {
        const QString t = c.trimmed();
        if (!t.isEmpty() && !list.contains(t)) {
            list.append(t);
        }
    }
    if (list.isEmpty()) {
        for (const QVariant& item : m_displays) {
            const QString n = item.toMap().value(QStringLiteral("name")).toString().trimmed();
            if (!n.isEmpty() && !list.contains(n)) {
                list.append(n);
            }
        }
    }
    m_pickerCandidates = list;
    emit pickerCandidatesChanged();
}

bool HubBackend::isWelcomed() const {
    return QFileInfo::exists(m_store.configDir() + QStringLiteral("/welcomed"));
}

void HubBackend::markWelcomed() {
    QDir().mkpath(m_store.configDir());
    QSaveFile f(m_store.configDir() + QStringLiteral("/welcomed"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write("welcomed=1.5.0\n");
        f.commit();
    }
}

void HubBackend::openWelcomeWizard() {
    if (!QStandardPaths::findExecutable(QStringLiteral("yohaku-welcome")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("yohaku-welcome"), {});
    } else {
        QProcess::startDetached(QStringLiteral("yohaku-hub"), {QStringLiteral("--welcome")});
    }
}

void HubBackend::launchTerminalFastfetch() {
    if (!QStandardPaths::findExecutable(QStringLiteral("foot")).isEmpty()) {
        const QString cmd = QStringLiteral("command -v yohaku >/dev/null 2>&1 && yohaku fetch; exec ${SHELL:-fish}");
        QProcess::startDetached(QStringLiteral("foot"), {QStringLiteral("sh"), QStringLiteral("-c"), cmd});
    } else {
        QProcess::startDetached(QStringLiteral("x-terminal-emulator"), {});
    }
}

void HubBackend::playSystemSound(const QString& eventName) {
    if (QStandardPaths::findExecutable(QStringLiteral("yohaku")).isEmpty()) {
        return;
    }
    QProcess::startDetached(QStringLiteral("yohaku"),
                            {QStringLiteral("sound"), eventName.trimmed().isEmpty() ? QStringLiteral("test") : eventName.trimmed()});
}

void HubBackend::selectScreenCastOutput(const QString& outputName) {
    const QString clean = outputName.trimmed();
    if (clean.isEmpty() || m_pickerDone) {
        return;
    }
    m_pickerDone = true;
    std::fprintf(stdout, "%s\n", clean.toUtf8().constData());
    std::fflush(stdout);
    QCoreApplication::exit(0);
}

void HubBackend::cancelScreenCastPicker() {
    if (m_pickerDone) {
        return;
    }
    m_pickerDone = true;
    QCoreApplication::exit(1);
}

} // namespace yohaku
