#include "hub_backend.hpp"

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDirIterator>
#include <QGuiApplication>
#include <QMimeDatabase>
#include <QRegularExpression>
#include <QStorageInfo>
#include <QSysInfo>
#include <QThread>
#include <QTimeZone>
#include <QUrl>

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

QString resolveNotesDir() {
    const QString env = qEnvironmentVariable("XDG_DATA_HOME");
    const QString base = env.isEmpty() ? (QDir::homePath() + QStringLiteral("/.local/share")) : env;
    const QString dir = base + QStringLiteral("/yohaku/notes");
    QDir().mkpath(dir);
    return dir;
}

QSet<QString> loadPinnedNoteIds(const QString& notesDir) {
    QSet<QString> pinned;
    QFile f(notesDir + QStringLiteral("/meta.json"));
    if (!f.open(QIODevice::ReadOnly)) {
        return pinned;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject()) {
        return pinned;
    }
    for (const QJsonValue& v : doc.object().value(QStringLiteral("pinnedIds")).toArray()) {
        pinned.insert(v.toString());
    }
    return pinned;
}

void savePinnedNoteIds(const QString& notesDir, const QSet<QString>& pinned) {
    QJsonArray arr;
    for (const QString& id : pinned) {
        arr.append(id);
    }
    QSaveFile f(notesDir + QStringLiteral("/meta.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(QJsonObject{{QStringLiteral("pinnedIds"), arr}}).toJson(QJsonDocument::Indented));
        f.commit();
    }
}

QString formatHumanSize(qint64 bytes) {
    if (bytes < 1024) return QStringLiteral("%1 B").arg(bytes);
    if (bytes < 1024 * 1024) return QStringLiteral("%1 KB").arg(bytes / 1024.0, 0, 'f', 1);
    if (bytes < 1024LL * 1024 * 1024) return QStringLiteral("%1 MB").arg(bytes / (1024.0 * 1024.0), 0, 'f', 1);
    return QStringLiteral("%1 GB").arg(bytes / (1024.0 * 1024.0 * 1024.0), 0, 'f', 2);
}

QString formatPermissions(QFileDevice::Permissions p) {
    auto bit = [p](QFileDevice::Permission flag, QChar ch) {
        return p.testFlag(flag) ? ch : QLatin1Char('-');
    };
    return QString()
        + bit(QFileDevice::ReadOwner, QLatin1Char('r'))
        + bit(QFileDevice::WriteOwner, QLatin1Char('w'))
        + bit(QFileDevice::ExeOwner, QLatin1Char('x'))
        + bit(QFileDevice::ReadGroup, QLatin1Char('r'))
        + bit(QFileDevice::WriteGroup, QLatin1Char('w'))
        + bit(QFileDevice::ExeGroup, QLatin1Char('x'))
        + bit(QFileDevice::ReadOther, QLatin1Char('r'))
        + bit(QFileDevice::WriteOther, QLatin1Char('w'))
        + bit(QFileDevice::ExeOther, QLatin1Char('x'));
}

QString normalizeLocalPath(const QString& input) {
    const QString trimmed = input.trimmed();
    if (trimmed.isEmpty()) {
        return {};
    }
    if (trimmed.startsWith(QStringLiteral("file://"))) {
        const QUrl u(trimmed);
        return u.isLocalFile() ? u.toLocalFile() : QUrl::fromPercentEncoding(trimmed.mid(7).toUtf8());
    }
    if (trimmed == QStringLiteral("~")) {
        return QDir::homePath();
    }
    if (trimmed.startsWith(QStringLiteral("~/"))) {
        return QDir::homePath() + trimmed.mid(1);
    }
    return QFileInfo(trimmed).absoluteFilePath();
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

HubBackend::~HubBackend() {
    stopPreviewAudio();
    cancelSystemInstall();
}

void HubBackend::cancelScreenCastPicker() {
    if (m_pickerDone) {
        return;
    }
    m_pickerDone = true;
    QCoreApplication::exit(1);
}

void HubBackend::setPreviewPath(const QString& path) {
    const QString norm = normalizeLocalPath(path);
    if (norm.isEmpty()) {
        return;
    }
    stopPreviewAudio();
    if (m_previewPath != norm) {
        m_previewPath = norm;
        emit previewPathChanged();
    } else {
        emit previewPathChanged();
    }
}

QVariantList HubBackend::listNotes() {
    const QString notesDir = resolveNotesDir();
    const QSet<QString> pinned = loadPinnedNoteIds(notesDir);

    QDir dir(notesDir);
    if (dir.entryList({QStringLiteral("*.md")}, QDir::Files).isEmpty()) {
        QFile seed(notesDir + QStringLiteral("/welcome-yohaku.md"));
        if (seed.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            seed.write(
                "# Welcome to Yohaku Notes\n\n"
                "Plain Markdown notes synced directly inside ~/.local/share/yohaku/notes/.\n\n"
                "- Click New Note or press Ctrl+N to capture ideas fast.\n"
                "- Pin important notes to keep them at the top.\n"
                "- Open your notes folder anytime to back up or edit .md files cleanly.\n");
            seed.close();
        }
    }

    struct NoteSortItem {
        bool pinned = false;
        qint64 mtime = 0;
        QVariantMap map;
    };
    QList<NoteSortItem> items;

    for (const QFileInfo& fi : dir.entryInfoList({QStringLiteral("*.md")}, QDir::Files, QDir::Time)) {
        QFile f(fi.absoluteFilePath());
        if (!f.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QString raw = QString::fromUtf8(f.readAll());
        const QStringList lines = raw.split(QLatin1Char('\n'));
        QString title = fi.completeBaseName();
        QString snippet;
        for (int i = 0; i < lines.size(); ++i) {
            const QString t = lines.at(i).trimmed();
            if (t.isEmpty()) {
                continue;
            }
            if (i == 0 && t.startsWith(QStringLiteral("# "))) {
                title = t.mid(2).trimmed();
            } else if (snippet.isEmpty()) {
                snippet = t.left(90);
            }
        }
        if (title.isEmpty()) {
            title = QStringLiteral("Untitled Note");
        }
        const QString id = fi.fileName();
        const bool isPinned = pinned.contains(id);
        const qint64 mtime = fi.lastModified().toMSecsSinceEpoch();
        items.append({isPinned, mtime, QVariantMap{
            {QStringLiteral("id"), id},
            {QStringLiteral("title"), title},
            {QStringLiteral("snippet"), snippet.isEmpty() ? QStringLiteral("No additional text") : snippet},
            {QStringLiteral("updatedText"), fi.lastModified().toString(QStringLiteral("MMM d · hh:mm"))},
            {QStringLiteral("updatedMs"), mtime},
            {QStringLiteral("pinned"), isPinned},
            {QStringLiteral("filePath"), fi.absoluteFilePath()},
        }});
    }

    std::sort(items.begin(), items.end(), [](const NoteSortItem& a, const NoteSortItem& b) {
        if (a.pinned != b.pinned) {
            return a.pinned && !b.pinned;
        }
        return a.mtime > b.mtime;
    });

    QVariantList out;
    out.reserve(items.size());
    for (const NoteSortItem& it : items) {
        out.append(it.map);
    }
    return out;
}

QVariantMap HubBackend::loadNote(const QString& id) {
    const QString notesDir = resolveNotesDir();
    const QString safeId = QFileInfo(id).fileName();
    const QString path = notesDir + QLatin1Char('/') + safeId;
    QFile f(path);
    if (safeId.isEmpty() || !f.open(QIODevice::ReadOnly)) {
        return {};
    }
    const QString raw = QString::fromUtf8(f.readAll());
    QString title = QFileInfo(safeId).completeBaseName();
    QString body = raw;
    const int nl = raw.indexOf(QLatin1Char('\n'));
    const QString firstLine = (nl >= 0 ? raw.left(nl) : raw).trimmed();
    if (firstLine.startsWith(QStringLiteral("# "))) {
        title = firstLine.mid(2).trimmed();
        body = (nl >= 0) ? raw.mid(nl + 1) : QString();
        if (body.startsWith(QLatin1Char('\n'))) {
            body = body.mid(1);
        }
    }
    const QSet<QString> pinned = loadPinnedNoteIds(notesDir);
    return QVariantMap{
        {QStringLiteral("id"), safeId},
        {QStringLiteral("title"), title},
        {QStringLiteral("content"), body},
        {QStringLiteral("pinned"), pinned.contains(safeId)},
        {QStringLiteral("filePath"), path},
    };
}

QString HubBackend::saveNote(const QString& id, const QString& title, const QString& content, bool pinned) {
    const QString notesDir = resolveNotesDir();
    QString safeId = QFileInfo(id).fileName();
    if (safeId.isEmpty() || !safeId.endsWith(QStringLiteral(".md"))) {
        QString slug = title.trimmed().toLower();
        slug.replace(QRegularExpression(QStringLiteral("[^a-z0-9]+")), QStringLiteral("-"));
        slug.remove(QRegularExpression(QStringLiteral("^-+|-+$")));
        if (slug.isEmpty()) {
            slug = QStringLiteral("note");
        }
        safeId = QStringLiteral("%1-%2.md").arg(slug.left(28)).arg(QDateTime::currentMSecsSinceEpoch());
    }

    const QString cleanTitle = title.trimmed().isEmpty() ? QStringLiteral("Untitled Note") : title.trimmed();
    QString payload = QStringLiteral("# ") + cleanTitle + QStringLiteral("\n\n") + content;
    if (!payload.endsWith(QLatin1Char('\n'))) {
        payload += QLatin1Char('\n');
    }

    QSaveFile f(notesDir + QLatin1Char('/') + safeId);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return {};
    }
    f.write(payload.toUtf8());
    if (!f.commit()) {
        return {};
    }

    QSet<QString> pinnedSet = loadPinnedNoteIds(notesDir);
    if (pinned) {
        pinnedSet.insert(safeId);
    } else {
        pinnedSet.remove(safeId);
    }
    savePinnedNoteIds(notesDir, pinnedSet);
    return safeId;
}

bool HubBackend::deleteNote(const QString& id) {
    const QString notesDir = resolveNotesDir();
    const QString safeId = QFileInfo(id).fileName();
    if (safeId.isEmpty()) {
        return false;
    }
    QSet<QString> pinnedSet = loadPinnedNoteIds(notesDir);
    pinnedSet.remove(safeId);
    savePinnedNoteIds(notesDir, pinnedSet);
    return QFile::remove(notesDir + QLatin1Char('/') + safeId);
}

void HubBackend::openNotesFolder() {
    openPathWithDefault(resolveNotesDir());
}

QVariantMap HubBackend::inspectFileForPreview(const QString& path) {
    const QString norm = normalizeLocalPath(path);
    const QFileInfo fi(norm);
    if (norm.isEmpty() || !fi.exists()) {
        return QVariantMap{
            {QStringLiteral("exists"), false},
            {QStringLiteral("path"), norm},
            {QStringLiteral("fileName"), fi.fileName().isEmpty() ? QStringLiteral("Missing File") : fi.fileName()},
        };
    }

    QMimeDatabase mimeDb;
    const QMimeType mime = mimeDb.mimeTypeForFile(fi);
    const QString mimeName = mime.name();
    const QString ext = fi.suffix().toLower();

    QVariantMap res{
        {QStringLiteral("exists"), true},
        {QStringLiteral("path"), fi.absoluteFilePath()},
        {QStringLiteral("dirPath"), fi.absolutePath()},
        {QStringLiteral("fileName"), fi.fileName()},
        {QStringLiteral("sizeText"), fi.isDir() ? QStringLiteral("Folder") : formatHumanSize(fi.size())},
        {QStringLiteral("modifiedText"), fi.lastModified().toString(QStringLiteral("yyyy-MM-dd hh:mm"))},
        {QStringLiteral("permissions"), formatPermissions(fi.permissions())},
        {QStringLiteral("mimeType"), mimeName},
        {QStringLiteral("kind"), QStringLiteral("binary")},
        {QStringLiteral("previewUrl"), QString()},
        {QStringLiteral("textContent"), QString()},
        {QStringLiteral("truncated"), false},
        {QStringLiteral("mediaInfo"), QString()},
        {QStringLiteral("entries"), QVariantList{}},
        {QStringLiteral("pdfPages"), QStringList{}},
    };

    if (fi.isDir()) {
        res[QStringLiteral("kind")] = QStringLiteral("directory");
        const QFileInfoList children = QDir(fi.absoluteFilePath()).entryInfoList(
            QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot,
            QDir::DirsFirst | QDir::Name);
        QVariantList list;
        const int cap = qMin(200, children.size());
        for (int i = 0; i < cap; ++i) {
            const QFileInfo& c = children.at(i);
            list.append(QVariantMap{
                {QStringLiteral("name"), c.fileName()},
                {QStringLiteral("path"), c.absoluteFilePath()},
                {QStringLiteral("isDir"), c.isDir()},
                {QStringLiteral("sizeText"), c.isDir() ? QStringLiteral("Folder") : formatHumanSize(c.size())},
            });
        }
        res[QStringLiteral("entries")] = list;
        res[QStringLiteral("sizeText")] = QStringLiteral("%1 items").arg(children.size());
        return res;
    }

    static const QSet<QString> imageExts{
        QStringLiteral("png"), QStringLiteral("jpg"), QStringLiteral("jpeg"), QStringLiteral("gif"),
        QStringLiteral("webp"), QStringLiteral("svg"), QStringLiteral("bmp"), QStringLiteral("ico"),
        QStringLiteral("avif")
    };
    if (mimeName.startsWith(QStringLiteral("image/")) || imageExts.contains(ext)) {
        res[QStringLiteral("kind")] = QStringLiteral("image");
        res[QStringLiteral("previewUrl")] = QUrl::fromLocalFile(fi.absoluteFilePath()).toString();
        res[QStringLiteral("isAnimated")] = (ext == QStringLiteral("gif") || ext == QStringLiteral("webp"));
        return res;
    }

    if (mimeName == QStringLiteral("application/pdf") || ext == QStringLiteral("pdf")) {
        res[QStringLiteral("kind")] = QStringLiteral("pdf");
        const QString cacheDir = QStringLiteral("/tmp/yohaku-preview-pdf-%1")
                                     .arg(QCoreApplication::applicationPid());
        QDir(cacheDir).removeRecursively();
        QDir().mkpath(cacheDir);
        if (!QStandardPaths::findExecutable(QStringLiteral("pdftoppm")).isEmpty()) {
            runCmd(QStringLiteral("pdftoppm"),
                   {QStringLiteral("-png"), QStringLiteral("-f"), QStringLiteral("1"),
                    QStringLiteral("-l"), QStringLiteral("6"),
                    QStringLiteral("-scale-to"), QStringLiteral("1400"),
                    fi.absoluteFilePath(), cacheDir + QStringLiteral("/page")},
                   6000);
            QStringList pages;
            for (const QFileInfo& pf : QDir(cacheDir).entryInfoList(
                     {QStringLiteral("page-*.png")}, QDir::Files, QDir::Name)) {
                pages.append(QUrl::fromLocalFile(pf.absoluteFilePath()).toString());
            }
            if (!pages.isEmpty()) {
                res[QStringLiteral("pdfPages")] = pages;
                res[QStringLiteral("previewUrl")] = pages.first();
            }
        }
        if (res.value(QStringLiteral("pdfPages")).toStringList().isEmpty()
            && !QStandardPaths::findExecutable(QStringLiteral("pdftotext")).isEmpty()) {
            const QString txt = runCmd(QStringLiteral("pdftotext"), {fi.absoluteFilePath(), QStringLiteral("-")}, 4000);
            res[QStringLiteral("textContent")] = txt.left(65536);
        }
        return res;
    }

    if (mimeName.startsWith(QStringLiteral("audio/")) || mimeName.startsWith(QStringLiteral("video/"))) {
        const bool isVid = mimeName.startsWith(QStringLiteral("video/"));
        res[QStringLiteral("kind")] = isVid ? QStringLiteral("video") : QStringLiteral("audio");
        if (!QStandardPaths::findExecutable(QStringLiteral("ffprobe")).isEmpty()) {
            const QString probe = runCmd(
                QStringLiteral("ffprobe"),
                {QStringLiteral("-v"), QStringLiteral("error"),
                 QStringLiteral("-show_entries"), QStringLiteral("format=duration:stream=codec_name,width,height"),
                 QStringLiteral("-of"), QStringLiteral("default=noprint_wrappers=1"),
                 fi.absoluteFilePath()},
                3000);
            res[QStringLiteral("mediaInfo")] = probe.trimmed();
        }
        if (isVid) {
            const QString thumb = QStringLiteral("/tmp/yohaku-preview-vid-%1.png")
                                      .arg(QCoreApplication::applicationPid());
            QFile::remove(thumb);
            if (!QStandardPaths::findExecutable(QStringLiteral("ffmpegthumbnailer")).isEmpty()) {
                runCmd(QStringLiteral("ffmpegthumbnailer"),
                       {QStringLiteral("-i"), fi.absoluteFilePath(), QStringLiteral("-o"), thumb,
                        QStringLiteral("-s"), QStringLiteral("960")},
                       4000);
            } else if (!QStandardPaths::findExecutable(QStringLiteral("ffmpeg")).isEmpty()) {
                runCmd(QStringLiteral("ffmpeg"),
                       {QStringLiteral("-y"), QStringLiteral("-ss"), QStringLiteral("00:00:01"),
                        QStringLiteral("-i"), fi.absoluteFilePath(),
                        QStringLiteral("-vframes"), QStringLiteral("1"), thumb},
                       4000);
            }
            if (QFileInfo::exists(thumb)) {
                res[QStringLiteral("previewUrl")] = QUrl::fromLocalFile(thumb).toString();
            }
        }
        return res;
    }

    static const QSet<QString> archiveExts{
        QStringLiteral("zip"), QStringLiteral("tar"), QStringLiteral("gz"),
        QStringLiteral("tgz"), QStringLiteral("xz"), QStringLiteral("bz2"),
        QStringLiteral("zst"), QStringLiteral("deb"), QStringLiteral("7z")
    };
    if (archiveExts.contains(ext) || mimeName.contains(QStringLiteral("zip"))
        || mimeName.contains(QStringLiteral("tar")) || mimeName.contains(QStringLiteral("debian-package"))) {
        QString listing;
        if (ext == QStringLiteral("zip") && !QStandardPaths::findExecutable(QStringLiteral("unzip")).isEmpty()) {
            listing = runCmd(QStringLiteral("unzip"), {QStringLiteral("-l"), fi.absoluteFilePath()}, 4000);
        } else if (ext == QStringLiteral("deb") && !QStandardPaths::findExecutable(QStringLiteral("dpkg-deb")).isEmpty()) {
            listing = runCmd(QStringLiteral("dpkg-deb"), {QStringLiteral("-c"), fi.absoluteFilePath()}, 4000);
        } else if (!QStandardPaths::findExecutable(QStringLiteral("tar")).isEmpty()) {
            listing = runCmd(QStringLiteral("tar"), {QStringLiteral("-tf"), fi.absoluteFilePath()}, 4000);
        }
        if (!listing.isEmpty()) {
            res[QStringLiteral("kind")] = QStringLiteral("archive");
            res[QStringLiteral("textContent")] = listing.left(65536);
            return res;
        }
    }

    static const QSet<QString> textExts{
        QStringLiteral("txt"), QStringLiteral("md"), QStringLiteral("markdown"), QStringLiteral("json"),
        QStringLiteral("jsonc"), QStringLiteral("yaml"), QStringLiteral("yml"), QStringLiteral("toml"),
        QStringLiteral("conf"), QStringLiteral("ini"), QStringLiteral("cfg"), QStringLiteral("desktop"),
        QStringLiteral("qml"), QStringLiteral("cpp"), QStringLiteral("hpp"), QStringLiteral("c"),
        QStringLiteral("h"), QStringLiteral("py"), QStringLiteral("sh"), QStringLiteral("bash"),
        QStringLiteral("zsh"), QStringLiteral("fish"), QStringLiteral("js"), QStringLiteral("ts"),
        QStringLiteral("css"), QStringLiteral("html"), QStringLiteral("xml"), QStringLiteral("svg"),
        QStringLiteral("csv"), QStringLiteral("log"), QStringLiteral("patch"), QStringLiteral("diff")
    };
    QFile tf(fi.absoluteFilePath());
    if (tf.open(QIODevice::ReadOnly)) {
        const qint64 maxBytes = 262144;
        const QByteArray raw = tf.read(maxBytes);
        const bool looksText = mimeName.startsWith(QStringLiteral("text/"))
            || mimeName.contains(QStringLiteral("json"))
            || mimeName.contains(QStringLiteral("xml"))
            || mimeName.contains(QStringLiteral("javascript"))
            || textExts.contains(ext)
            || (!raw.isEmpty() && !raw.contains('\0'));
        if (looksText) {
            res[QStringLiteral("kind")] = QStringLiteral("text");
            res[QStringLiteral("textContent")] = QString::fromUtf8(raw);
            res[QStringLiteral("truncated")] = (fi.size() > maxBytes);
        }
    }
    return res;
}

void HubBackend::stopPreviewAudio() {
    if (m_previewAudioProc) {
        if (m_previewAudioProc->state() != QProcess::NotRunning) {
            m_previewAudioProc->terminate();
            if (!m_previewAudioProc->waitForFinished(400)) {
                m_previewAudioProc->kill();
            }
        }
        m_previewAudioProc->deleteLater();
        m_previewAudioProc = nullptr;
    }
    if (m_previewAudioPlaying) {
        m_previewAudioPlaying = false;
        emit previewAudioChanged();
    }
}

void HubBackend::togglePreviewAudio(const QString& path) {
    if (m_previewAudioPlaying) {
        stopPreviewAudio();
        return;
    }
    const QString norm = normalizeLocalPath(path);
    if (norm.isEmpty() || !QFileInfo::exists(norm)) {
        return;
    }
    QString bin;
    QStringList args;
    if (!QStandardPaths::findExecutable(QStringLiteral("ffplay")).isEmpty()) {
        bin = QStringLiteral("ffplay");
        args = {QStringLiteral("-nodisp"), QStringLiteral("-autoexit"), QStringLiteral("-loglevel"), QStringLiteral("quiet"), norm};
    } else if (!QStandardPaths::findExecutable(QStringLiteral("gst-play-1.0")).isEmpty()) {
        bin = QStringLiteral("gst-play-1.0");
        args = {QStringLiteral("--no-interactive"), norm};
    } else if (!QStandardPaths::findExecutable(QStringLiteral("paplay")).isEmpty()) {
        bin = QStringLiteral("paplay");
        args = {norm};
    }
    if (bin.isEmpty()) {
        openPathWithDefault(norm);
        return;
    }
    stopPreviewAudio();
    m_previewAudioProc = new QProcess(this);
    connect(m_previewAudioProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this](int, QProcess::ExitStatus) {
        m_previewAudioPlaying = false;
        emit previewAudioChanged();
    });
    m_previewAudioProc->start(bin, args);
    m_previewAudioPlaying = true;
    emit previewAudioChanged();
}

void HubBackend::openPathWithDefault(const QString& path) {
    const QString norm = normalizeLocalPath(path);
    if (norm.isEmpty()) {
        return;
    }
    QProcess::startDetached(QStringLiteral("xdg-open"), {norm});
}

void HubBackend::revealInFiles(const QString& path) {
    const QString norm = normalizeLocalPath(path);
    if (norm.isEmpty()) {
        return;
    }
    QDBusInterface fm(QStringLiteral("org.freedesktop.FileManager1"),
                      QStringLiteral("/org/freedesktop/FileManager1"),
                      QStringLiteral("org.freedesktop.FileManager1"),
                      QDBusConnection::sessionBus());
    if (fm.isValid()) {
        const QString uri = QUrl::fromLocalFile(norm).toString();
        fm.asyncCall(QStringLiteral("ShowItems"), QStringList{uri}, QString());
        return;
    }
    const QFileInfo fi(norm);
    QProcess::startDetached(QStringLiteral("xdg-open"), {fi.isDir() ? fi.absoluteFilePath() : fi.absolutePath()});
}

void HubBackend::copyTextToClipboard(const QString& text) {
    if (QClipboard* cb = QGuiApplication::clipboard()) {
        cb->setText(text);
    }
    if (!QStandardPaths::findExecutable(QStringLiteral("wl-copy")).isEmpty()) {
        auto* proc = new QProcess(this);
        connect(proc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), proc, &QObject::deleteLater);
        proc->start(QStringLiteral("wl-copy"), {});
        if (proc->waitForStarted(300)) {
            proc->write(text.toUtf8());
            proc->closeWriteChannel();
        }
    }
}

void HubBackend::setInstallerDryRun(bool dryRun) {
    if (m_installerDryRun != dryRun) {
        m_installerDryRun = dryRun;
        emit installerStateChanged();
    }
}

QString HubBackend::getThirdPartyNotices() const {
    const QStringList candidates{
        QStringLiteral("/usr/share/yohaku/THIRD-PARTY-NOTICES.md"),
        m_store.dataDir() + QStringLiteral("/THIRD-PARTY-NOTICES.md"),
    };
    for (const QString& path : candidates) {
        QFile f(path);
        if (f.exists() && f.open(QIODevice::ReadOnly)) {
            return QString::fromUtf8(f.readAll());
        }
    }
    return QStringLiteral(
        "YohakuOS Third-Party Notices\n\n"
        "- Yohaku Docs/Slides/Sheets/PDF/Photo/Film: based on storytold/* (MIT OR Apache-2.0)\n"
        "- Alacritty: Apache-2.0 OR MIT\n"
        "- OpenCode: MIT (anomalyco/opencode)\n"
        "- RustyFiles (experimental): MIT (gelenmedya/rustyfiles)\n"
        "- Rustyard: MIT (rustyardorg/rustyard)\n"
        "- Mozilla Firefox: unmodified from packages.mozilla.org (MPL-2.0)\n"
        "- Zed Editor: NOT bundled; optional user download from https://zed.dev/install.sh\n");
}

bool HubBackend::isZedInstalled() const {
    if (!QStandardPaths::findExecutable(QStringLiteral("zed")).isEmpty()) {
        return true;
    }
    return QFileInfo::exists(QDir::homePath() + QStringLiteral("/.local/bin/zed"));
}

void HubBackend::installOfficialZed() {
    const QString cmd = QStringLiteral(
        "if [ -x /usr/share/yohaku/apps/install-zed.sh ]; then bash /usr/share/yohaku/apps/install-zed.sh; "
        "else echo 'Fetching official Zed directly from https://zed.dev/install.sh...'; curl -fL https://zed.dev/install.sh | sh; fi; "
        "echo ''; read -r -p 'Press Enter to close...' _");
    const QString term = !QStandardPaths::findExecutable(QStringLiteral("alacritty")).isEmpty()
                             ? QStringLiteral("alacritty")
                             : (!QStandardPaths::findExecutable(QStringLiteral("foot")).isEmpty()
                                    ? QStringLiteral("foot")
                                    : QStringLiteral("x-terminal-emulator"));
    if (term == QStringLiteral("alacritty") || term == QStringLiteral("x-terminal-emulator")) {
        QProcess::startDetached(term, {QStringLiteral("-e"), QStringLiteral("bash"), QStringLiteral("-c"), cmd});
    } else {
        QProcess::startDetached(term, {QStringLiteral("bash"), QStringLiteral("-c"), cmd});
    }
}

QVariantList HubBackend::listInstallerDisks() const {
    QVariantList out;
    if (!QStandardPaths::findExecutable(QStringLiteral("lsblk")).isEmpty()) {
        const QString jsonStr = runCmd(
            QStringLiteral("lsblk"),
            {QStringLiteral("-J"), QStringLiteral("-d"), QStringLiteral("-o"),
             QStringLiteral("NAME,PATH,SIZE,MODEL,TRAN,RM,TYPE,RO")},
            3000);
        const QJsonDocument doc = QJsonDocument::fromJson(jsonStr.toUtf8());
        if (doc.isObject()) {
            const QJsonArray devs = doc.object().value(QStringLiteral("blockdevices")).toArray();
            for (const QJsonValue& v : devs) {
                const QJsonObject d = v.toObject();
                if (d.value(QStringLiteral("type")).toString() != QStringLiteral("disk")) continue;
                if (d.value(QStringLiteral("ro")).toBool(false)) continue;
                const QString name = d.value(QStringLiteral("name")).toString();
                if (name.startsWith(QStringLiteral("loop")) || name.startsWith(QStringLiteral("zram"))) continue;
                out.append(QVariantMap{
                    {QStringLiteral("path"), d.value(QStringLiteral("path")).toString(QStringLiteral("/dev/") + name)},
                    {QStringLiteral("size"), d.value(QStringLiteral("size")).toString()},
                    {QStringLiteral("model"), d.value(QStringLiteral("model")).toString(name).trimmed()},
                    {QStringLiteral("transport"), d.value(QStringLiteral("tran")).toString(QStringLiteral("disk"))},
                    {QStringLiteral("removable"), d.value(QStringLiteral("rm")).toBool(false)},
                });
            }
        }
    }
    if (out.isEmpty() && m_installerDryRun) {
        out.append(QVariantMap{
            {QStringLiteral("path"), QStringLiteral("/dev/vda")},
            {QStringLiteral("size"), QStringLiteral("64G")},
            {QStringLiteral("model"), QStringLiteral("Virtual Disk (Dry-Run Preview)")},
            {QStringLiteral("transport"), QStringLiteral("virtio")},
            {QStringLiteral("removable"), false},
        });
    }
    return out;
}

void HubBackend::startSystemInstall(const QVariantMap& params) {
    if (m_installerRunning) {
        return;
    }
    const QString script = QFileInfo::exists(QStringLiteral("/usr/lib/yohaku/yohaku-install-backend.sh"))
                               ? QStringLiteral("/usr/lib/yohaku/yohaku-install-backend.sh")
                               : QStringLiteral("/usr/share/yohaku/installer/yohaku-install-backend.sh");
    const bool useDryRun = m_installerDryRun || !QFileInfo::exists(QStringLiteral("/cdrom/casper/filesystem.squashfs"));
    if (useDryRun && !m_installerDryRun) {
        m_installerDryRun = true;
    }

    QStringList args;
    if (!useDryRun) {
        args << script;
    }
    auto addOpt = [&args](const QString& flag, const QString& val) {
        args << flag << val;
    };
    addOpt(QStringLiteral("--disk"), params.value(QStringLiteral("disk")).toString());
    addOpt(QStringLiteral("--full-name"), params.value(QStringLiteral("fullName")).toString());
    addOpt(QStringLiteral("--username"), params.value(QStringLiteral("username")).toString());
    addOpt(QStringLiteral("--hostname"), params.value(QStringLiteral("hostName")).toString());
    args << QStringLiteral("--password-stdin");
    addOpt(QStringLiteral("--keyboard"), params.value(QStringLiteral("keyboard"), QStringLiteral("us")).toString());
    addOpt(QStringLiteral("--timezone"), params.value(QStringLiteral("timezone"), QStringLiteral("UTC")).toString());
    addOpt(QStringLiteral("--theme"), params.value(QStringLiteral("themeMode"), QStringLiteral("twilight")).toString());
    addOpt(QStringLiteral("--autologin"), params.value(QStringLiteral("autoLogin"), false).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    addOpt(QStringLiteral("--opt-artcraft"), params.value(QStringLiteral("optArtCraft"), true).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    addOpt(QStringLiteral("--opt-opencode"), params.value(QStringLiteral("optOpenCode"), true).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    addOpt(QStringLiteral("--opt-rust-tools"), params.value(QStringLiteral("optRustTools"), true).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    addOpt(QStringLiteral("--opt-firefox"), params.value(QStringLiteral("optFirefox"), true).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    addOpt(QStringLiteral("--opt-rustyfiles"), params.value(QStringLiteral("optRustyFiles"), false).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    addOpt(QStringLiteral("--opt-zed"), params.value(QStringLiteral("optZed"), false).toBool() ? QStringLiteral("1") : QStringLiteral("0"));
    if (useDryRun) {
        args << QStringLiteral("--dry-run");
    }

    m_installerProgress = 0;
    m_installerStatusText = QStringLiteral("Initializing installer...");
    m_installerLog.clear();
    m_installerLineBuf.clear();
    m_installerRunning = true;
    emit installerStateChanged();

    m_installerProc = new QProcess(this);
    m_installerProc->setProcessChannelMode(QProcess::MergedChannels);
    connect(m_installerProc, &QProcess::readyReadStandardOutput, this, [this]() {
        if (!m_installerProc) return;
        m_installerLineBuf += QString::fromUtf8(m_installerProc->readAllStandardOutput());
        while (true) {
            const int nl = m_installerLineBuf.indexOf(QLatin1Char('\n'));
            if (nl < 0) break;
            const QString line = m_installerLineBuf.left(nl).trimmed();
            m_installerLineBuf = m_installerLineBuf.mid(nl + 1);
            if (line.isEmpty()) continue;
            if (line.startsWith(QStringLiteral("PROGRESS:"))) {
                const QStringList parts = line.split(QLatin1Char(':'));
                if (parts.size() >= 4) {
                    m_installerProgress = parts.at(1).toInt();
                    m_installerStatusText = parts.mid(3).join(QLatin1Char(':'));
                }
            } else if (line.startsWith(QStringLiteral("ERROR:"))) {
                m_installerStatusText = line.mid(6);
            }
            m_installerLog += line + QLatin1Char('\n');
        }
        emit installerStateChanged();
    });
    connect(m_installerProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this](int exitCode, QProcess::ExitStatus status) {
        const bool ok = (status == QProcess::NormalExit && exitCode == 0);
        m_installerRunning = false;
        if (ok && m_installerProgress < 100) {
            m_installerProgress = 100;
        }
        emit installerStateChanged();
        emit installerFinished(ok);
        if (m_installerProc) {
            m_installerProc->deleteLater();
            m_installerProc = nullptr;
        }
    });

    if (useDryRun) {
        m_installerProc->start(script, args);
    } else {
        m_installerProc->start(QStringLiteral("pkexec"), args);
    }
    if (m_installerProc->waitForStarted(2000)) {
        const QByteArray pwLine = params.value(QStringLiteral("password")).toString().toUtf8() + '\n';
        m_installerProc->write(pwLine);
        m_installerProc->closeWriteChannel();
    }
}

void HubBackend::cancelSystemInstall() {
    if (m_installerProc) {
        if (m_installerProc->state() != QProcess::NotRunning) {
            m_installerProc->terminate();
            if (!m_installerProc->waitForFinished(500)) {
                m_installerProc->kill();
            }
        }
        m_installerProc->deleteLater();
        m_installerProc = nullptr;
    }
    if (m_installerRunning) {
        m_installerRunning = false;
        m_installerStatusText = QStringLiteral("Installation cancelled.");
        emit installerStateChanged();
    }
}

void HubBackend::rebootSystem() {
    QProcess::startDetached(QStringLiteral("systemctl"), {QStringLiteral("reboot")});
}

} // namespace yohaku
