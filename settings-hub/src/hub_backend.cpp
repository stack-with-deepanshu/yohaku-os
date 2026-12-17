#include "hub_backend.hpp"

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
    const QJsonDocument doc = QJsonDocument::fromJson(raw.toUtf8());
    if (doc.isArray()) {
        QVariantList normalized;
        for (const QJsonValue& val : doc.array()) {
            QVariantMap m = val.toObject().toVariantMap();
            const QJsonArray modesArr = val.toObject().value(QStringLiteral("modes")).toArray();
            QStringList modeStrings;
            QString curMode;
            QString resLabel = QStringLiteral("Auto");
            for (const QJsonValue& mv : modesArr) {
                const QJsonObject mo = mv.toObject();
                const int w = mo.value(QStringLiteral("width")).toInt();
                const int h = mo.value(QStringLiteral("height")).toInt();
                const double r = mo.value(QStringLiteral("refresh")).toDouble();
                if (w <= 0 || h <= 0) continue;
                const QString mStr = r > 0.1
                    ? QStringLiteral("%1x%2@%3Hz").arg(w).arg(h).arg(QString::number(r, 'f', 0))
                    : QStringLiteral("%1x%2").arg(w).arg(h);
                if (!modeStrings.contains(mStr)) {
                    modeStrings.append(mStr);
                }
                if (mo.value(QStringLiteral("current")).toBool()) {
                    curMode = mStr;
                    resLabel = QStringLiteral("%1x%2 @ %3 Hz").arg(w).arg(h).arg(QString::number(r, 'f', 0));
                }
            }
            m.insert(QStringLiteral("modeStrings"), modeStrings);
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

QVariantMap HubBackend::getSystemSummary() {
    QVariantMap out = m_systemInfo;
    out.insert(QStringLiteral("hostName"), QSysInfo::machineHostName());
    out.insert(QStringLiteral("kernel"), QSysInfo::kernelVersion());
    out.insert(QStringLiteral("arch"), QSysInfo::currentCpuArchitecture());
    out.insert(QStringLiteral("cpuCores"), QThread::idealThreadCount());
    out.insert(QStringLiteral("compositor"), QStringLiteral("MangoWC (Wayland + SceneFX)"));
    out.insert(QStringLiteral("shell"), QStringLiteral("Yohaku Shell (Quickshell v0.3.2)"));
    out.insert(QStringLiteral("deVersion"), QStringLiteral("YohakuOS 1.3"));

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

void HubBackend::applyDisplayFull(const QString& name, const QString& mode, double scale, const QString& transform) {
    if (name.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("wlr-randr")).isEmpty()) {
        return;
    }
    QStringList args{
        QStringLiteral("--output"), name,
        QStringLiteral("--scale"), QString::number(qBound(0.5, scale, 3.0), 'f', 2),
        QStringLiteral("--transform"), transform.isEmpty() ? QStringLiteral("normal") : transform
    };
    if (!mode.trimmed().isEmpty()) {
        args << QStringLiteral("--mode") << mode.trimmed();
    }
    runCmd(QStringLiteral("wlr-randr"), args, 4000);
    refreshDisplays();
    emit statusBanner(QStringLiteral("Updated display ") + name);
}

QVariantMap HubBackend::getDefaultApps() {
    QString curBrowser = QStringLiteral("firefox.desktop");
    if (!QStandardPaths::findExecutable(QStringLiteral("xdg-settings")).isEmpty()) {
        const QString out = runCmd(QStringLiteral("xdg-settings"), {QStringLiteral("get"), QStringLiteral("default-web-browser")}, 1500).trimmed();
        if (!out.isEmpty()) curBrowser = out;
    }

    QVariantList browsers;
    QSet<QString> seen;
    const QStringList dirs{
        QStringLiteral("/usr/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/applications")
    };
    for (const QString& d : dirs) {
        QDirIterator it(d, {QStringLiteral("*.desktop")}, QDir::Files);
        while (it.hasNext()) {
            const QString file = it.next();
            const QString id = QFileInfo(file).fileName();
            if (seen.contains(id)) continue;
            QFile f(file);
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QString raw = QString::fromUtf8(f.readAll());
            if (!raw.contains(QStringLiteral("WebBrowser"))) continue;
            QString name = id;
            for (const QString& line : raw.split(QLatin1Char('\n'))) {
                if (line.startsWith(QStringLiteral("Name="))) {
                    name = line.mid(5).trimmed();
                    break;
                }
            }
            seen.insert(id);
            browsers.append(QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("name"), name}});
        }
    }
    return QVariantMap{
        {QStringLiteral("currentBrowser"), curBrowser},
        {QStringLiteral("browsers"), browsers}
    };
}

void HubBackend::setDefaultBrowser(const QString& desktopId) {
    if (desktopId.trimmed().isEmpty() || QStandardPaths::findExecutable(QStringLiteral("xdg-settings")).isEmpty()) return;
    runCmd(QStringLiteral("xdg-settings"), {QStringLiteral("set"), QStringLiteral("default-web-browser"), desktopId}, 3000);
    emit statusBanner(QStringLiteral("Default browser set to ") + desktopId);
}

QVariantList HubBackend::listInstalledApps() {
    QVariantList apps;
    QSet<QString> seen;
    const QStringList dirs{
        QStringLiteral("/usr/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/applications")
    };
    for (const QString& d : dirs) {
        QDirIterator it(d, {QStringLiteral("*.desktop")}, QDir::Files);
        while (it.hasNext()) {
            const QString file = it.next();
            const QString base = QFileInfo(file).completeBaseName();
            if (seen.contains(base)) continue;
            QFile f(file);
            if (!f.open(QIODevice::ReadOnly)) continue;
            const QString raw = QString::fromUtf8(f.readAll());
            if (raw.contains(QStringLiteral("NoDisplay=true")) || raw.contains(QStringLiteral("Hidden=true"))) continue;
            if (!raw.contains(QStringLiteral("Type=Application"))) continue;
            QString name = base;
            for (const QString& line : raw.split(QLatin1Char('\n'))) {
                if (line.startsWith(QStringLiteral("Name="))) {
                    name = line.mid(5).trimmed();
                    break;
                }
            }
            seen.insert(base);
            apps.append(QVariantMap{{QStringLiteral("id"), base}, {QStringLiteral("name"), name}});
        }
    }
    std::sort(apps.begin(), apps.end(), [](const QVariant& a, const QVariant& b) {
        return a.toMap().value(QStringLiteral("name")).toString().compare(
                   b.toMap().value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
    });
    return apps;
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
    }
}

} // namespace yohaku
