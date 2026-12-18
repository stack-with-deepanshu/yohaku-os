#include "yohaku_daemon.hpp"
#include "common/dbusmenu_parser.hpp"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStandardPaths>
#include <QSysInfo>

namespace yohaku {

namespace {

QString runQuickCmd(const QString& bin, const QStringList& args, int timeoutMs = 4000) {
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

QString readTrimmedFile(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QString::fromUtf8(f.readAll()).trimmed();
}

} // namespace

YohakuDaemon::YohakuDaemon(AppMenuRegistrar* registrar, QObject* parent)
    : QObject(parent),
      m_sync(m_store),
      m_registrar(registrar),
      m_watcher(new QFileSystemWatcher(this)),
      m_rearmWatcherTimer(new QTimer(this)) {
    DBusMenuParser::registerMetaTypes();

    m_rearmWatcherTimer->setSingleShot(true);
    m_rearmWatcherTimer->setInterval(80);
    connect(m_rearmWatcherTimer, &QTimer::timeout, this, [this]() {
        const QString sp = m_store.settingsPath();
        if (QFile::exists(sp) && !m_watcher->files().contains(sp)) {
            m_watcher->addPath(sp);
        }
        syncAll();
    });

    connect(m_watcher, &QFileSystemWatcher::fileChanged,
            this, &YohakuDaemon::onSettingsFileChanged);

    if (m_registrar) {
        connect(m_registrar, &AppMenuRegistrar::registryChanged,
                this, &YohakuDaemon::refreshActiveMenu);
    }
}

bool YohakuDaemon::start() {
    QDir().mkpath(m_store.configDir());
    if (!QFile::exists(m_store.settingsPath())) {
        m_store.saveSettings(m_store.loadSettings());
    }
    m_watcher->addPath(m_store.settingsPath());

    syncAll();
    const QJsonObject initialSettings = m_store.loadSettings();
    ensureNightLightState(initialSettings);
    ensureIdleWatcherState(initialSettings);
    writeActiveMenuFile(QStringLiteral("{\"appName\":\"YohakuOS\",\"items\":[]}"));
    startMangoWatcher();

    QDBusConnection::systemBus().connect(
        QStringLiteral("org.freedesktop.login1"),
        QStringLiteral("/org/freedesktop/login1"),
        QStringLiteral("org.freedesktop.login1.Manager"),
        QStringLiteral("PrepareForSleep"),
        this,
        SLOT(onPrepareForSleep(bool)));

    QTimer::singleShot(900, this, []() {
        if (!QStandardPaths::findExecutable(QStringLiteral("yohaku")).isEmpty()) {
            QProcess::startDetached(QStringLiteral("yohaku"), {QStringLiteral("sound"), QStringLiteral("login")});
        }
    });

    if (!QFileInfo::exists(m_store.configDir() + QStringLiteral("/welcomed")) &&
        qEnvironmentVariableIsEmpty("YOHAKU_SKIP_WELCOME")) {
        QTimer::singleShot(1600, this, []() {
            if (!QStandardPaths::findExecutable(QStringLiteral("yohaku-welcome")).isEmpty()) {
                QProcess::startDetached(QStringLiteral("yohaku-welcome"), {});
            } else if (!QStandardPaths::findExecutable(QStringLiteral("yohaku-hub")).isEmpty()) {
                QProcess::startDetached(QStringLiteral("yohaku-hub"), {QStringLiteral("--welcome")});
            }
        });
    }

    return true;
}

void YohakuDaemon::startMangoWatcher() {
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

    // Populate focused client immediately (handles mid-session yohakud restarts cleanly)
    const QString curJson = runQuickCmd(QStringLiteral("mmsg"), {QStringLiteral("get"), QStringLiteral("focusing-client")}, 1500).trimmed();
    if (!curJson.isEmpty()) {
        m_mangoLineBuffer.append(curJson.toUtf8() + '\n');
    }

    m_mangoWatch = new QProcess(this);
    m_mangoWatch->setProgram(QStringLiteral("mmsg"));
    m_mangoWatch->setArguments({QStringLiteral("watch"), QStringLiteral("focusing-client")});

    connect(m_mangoWatch, &QProcess::readyReadStandardOutput,
            this, &YohakuDaemon::onMangoStdout);
    connect(m_mangoWatch, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this](int, QProcess::ExitStatus) {
                QTimer::singleShot(1500, this, &YohakuDaemon::startMangoWatcher);
            });
    m_mangoWatch->start();
    if (!m_mangoLineBuffer.isEmpty()) {
        onMangoStdout();
    }
}

void YohakuDaemon::onMangoStdout() {
    if (!m_mangoWatch) {
        return;
    }
    m_mangoLineBuffer.append(m_mangoWatch->readAllStandardOutput());
    int idx = -1;
    while ((idx = m_mangoLineBuffer.indexOf('\n')) >= 0) {
        const QByteArray line = m_mangoLineBuffer.left(idx).trimmed();
        m_mangoLineBuffer.remove(0, idx + 1);
        if (line.isEmpty()) {
            continue;
        }
        const QJsonDocument doc = QJsonDocument::fromJson(line);
        if (!doc.isObject()) {
            continue;
        }
        const QJsonObject obj = doc.object();
        m_focusedPid = obj.value(QStringLiteral("pid")).toInteger(0);
        m_focusedX11Win = static_cast<quint32>(obj.value(QStringLiteral("x11_window_id")).toDouble(0));
        m_focusedAppId = obj.value(QStringLiteral("appid")).toString();
        m_focusedTitle = obj.value(QStringLiteral("title")).toString();
        m_waylandMenuService = obj.value(QStringLiteral("appmenu_service")).toString();
        m_waylandMenuPath = obj.value(QStringLiteral("appmenu_path")).toString();
        refreshActiveMenu();
    }
}

void YohakuDaemon::refreshActiveMenu() {
    QString service;
    QString path;

    if (!m_waylandMenuService.isEmpty() && !m_waylandMenuPath.isEmpty()) {
        service = m_waylandMenuService;
        path = m_waylandMenuPath;
    } else if (m_registrar) {
        AppMenuEntry entry;
        if (m_registrar->findByWindowId(m_focusedX11Win, entry) ||
            m_registrar->findByPid(m_focusedPid, entry)) {
            service = entry.service;
            path = entry.objectPath;
        }
    }

    if (m_activeMenuService != service || m_activeMenuPath != path) {
        if (!m_activeMenuService.isEmpty() && !m_activeMenuPath.isEmpty()) {
            QDBusConnection::sessionBus().disconnect(
                m_activeMenuService, m_activeMenuPath,
                QStringLiteral("com.canonical.dbusmenu"),
                QStringLiteral("LayoutUpdated"),
                this, SLOT(onLayoutUpdatedDbus(quint32,qint32)));
        }
        m_activeMenuService = service;
        m_activeMenuPath = path;
        if (!service.isEmpty() && !path.isEmpty()) {
            QDBusConnection::sessionBus().connect(
                service, path,
                QStringLiteral("com.canonical.dbusmenu"),
                QStringLiteral("LayoutUpdated"),
                this, SLOT(onLayoutUpdatedDbus(quint32,qint32)));
        }
    }

    const QString appDisplay = m_focusedAppId.isEmpty() ? QStringLiteral("YohakuOS") : m_focusedAppId;
    auto emitMenuPayload = [this, appDisplay, service, path](const QJsonArray& items) {
        const QJsonObject payload{
            {QStringLiteral("appName"), appDisplay},
            {QStringLiteral("title"), m_focusedTitle},
            {QStringLiteral("service"), service},
            {QStringLiteral("objectPath"), path},
            {QStringLiteral("hasMenu"), !items.isEmpty()},
            {QStringLiteral("items"), items},
        };
        const QString json = QString::fromUtf8(QJsonDocument(payload).toJson(QJsonDocument::Compact));
        m_activeMenuJson = json;
        writeActiveMenuFile(json);
        emit activeMenuChanged(json);
    };

    if (service.isEmpty() || path.isEmpty()) {
        emitMenuPayload(QJsonArray{});
        return;
    }

    QDBusMessage call = QDBusMessage::createMethodCall(
        service, path, QStringLiteral("com.canonical.dbusmenu"), QStringLiteral("GetLayout"));
    call << qint32(0) << qint32(3) << QStringList{};

    QDBusPendingCall pending = QDBusConnection::sessionBus().asyncCall(call, 600);
    auto* watcher = new QDBusPendingCallWatcher(pending, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
            [this, watcher, service, path, appDisplay, emitMenuPayload]() {
                watcher->deleteLater();
                if (m_activeMenuService != service || m_activeMenuPath != path) {
                    return;
                }
                QJsonArray items;
                const QDBusMessage reply = watcher->reply();
                if (reply.type() == QDBusMessage::ReplyMessage && reply.arguments().size() >= 2) {
                    DBusMenuLayoutItem rootItem;
                    if (DBusMenuParser::extractLayoutItem(reply.arguments().at(1), rootItem)) {
                        items = DBusMenuParser::rootChildrenToJson(rootItem);
                    }
                }
                emitMenuPayload(items);
            });
}

void YohakuDaemon::onLayoutUpdatedDbus(quint32, qint32) {
    refreshActiveMenu();
}

void YohakuDaemon::writeActiveMenuFile(const QString& json) {
    const QString path = m_store.configDir() + QStringLiteral("/active-menu.json");
    QSaveFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(json.toUtf8());
        f.commit();
    }
}

bool YohakuDaemon::activateMenuItem(int itemId) {
    if (m_activeMenuService.isEmpty() || m_activeMenuPath.isEmpty()) {
        return false;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(
        m_activeMenuService, m_activeMenuPath,
        QStringLiteral("com.canonical.dbusmenu"), QStringLiteral("Event"));
    call << qint32(itemId)
         << QStringLiteral("clicked")
         << QVariant::fromValue(QDBusVariant(QVariant(0)))
         << static_cast<quint32>(QDateTime::currentSecsSinceEpoch());
    return QDBusConnection::sessionBus().send(call);
}

bool YohakuDaemon::aboutToShowMenuItem(int itemId) {
    if (m_activeMenuService.isEmpty() || m_activeMenuPath.isEmpty()) {
        return false;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(
        m_activeMenuService, m_activeMenuPath,
        QStringLiteral("com.canonical.dbusmenu"), QStringLiteral("AboutToShow"));
    call << qint32(itemId);
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call, QDBus::Block, 300);
    if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty() &&
        reply.arguments().at(0).toBool()) {
        refreshActiveMenu();
    }
    return reply.type() == QDBusMessage::ReplyMessage;
}

void YohakuDaemon::onSettingsFileChanged(const QString&) {
    m_rearmWatcherTimer->start();
}

QString YohakuDaemon::getSettingsJson() const {
    return QString::fromUtf8(QJsonDocument(m_store.loadSettings()).toJson(QJsonDocument::Compact));
}

QString YohakuDaemon::getTokensJson() const {
    const QJsonObject settings = m_store.loadSettings();
    const YohakuPalette pal = m_store.resolveActivePalette(settings);
    return QString::fromUtf8(QJsonDocument(pal.toJson()).toJson(QJsonDocument::Compact));
}

bool YohakuDaemon::setSetting(const QString& dottedKey, const QString& jsonValue) {
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(QByteArray("{\"v\":") + jsonValue.toUtf8() + "}", &err);
    QVariant val = (err.error == QJsonParseError::NoError)
                       ? doc.object().value(QStringLiteral("v")).toVariant()
                       : QVariant(jsonValue);
    if (!m_store.setValue(dottedKey, val)) {
        return false;
    }
    return syncAll();
}

bool YohakuDaemon::setThemeMode(const QString& mode) {
    QJsonObject s = m_store.loadSettings();
    const QString norm = SettingsStore::applyThemeMode(s, mode);
    if (!m_store.saveSettings(s)) {
        return false;
    }
    const bool ok = syncAll();
    emit themeChanged(norm);
    return ok;
}

bool YohakuDaemon::toggleTheme() {
    const QString current = m_store.getValue(QStringLiteral("appearance.themeMode"), QStringLiteral("twilight")).toString();
    return setThemeMode(SettingsStore::toggleTargetTheme(current));
}

bool YohakuDaemon::applyWallpaperPalette(const QString& wallpaperPath) {
    if (wallpaperPath.isEmpty() || !QFile::exists(wallpaperPath)) {
        return false;
    }
    QJsonObject s = m_store.loadSettings();
    const QString matched = SettingsStore::matchedThemeForWallpaper(wallpaperPath);
    if (!matched.isEmpty()) {
        SettingsStore::applyThemeMode(s, matched);
        QJsonObject app = s.value(QStringLiteral("appearance")).toObject();
        app.insert(QStringLiteral("wallpaperPath"), wallpaperPath);
        app.insert(QStringLiteral("useWallpaperPalette"), false);
        s.insert(QStringLiteral("appearance"), app);
        const bool ok = m_store.saveSettings(s) && syncAll();
        emit themeChanged(matched);
        return ok;
    }

    QJsonObject app = s.value(QStringLiteral("appearance")).toObject();
    app.insert(QStringLiteral("wallpaperPath"), wallpaperPath);

    if (!QStandardPaths::findExecutable(QStringLiteral("matugen")).isEmpty()) {
        const QString out = runQuickCmd(QStringLiteral("matugen"), {QStringLiteral("image"), wallpaperPath, QStringLiteral("-j"), QStringLiteral("hex")}, 8000);
        const QJsonDocument mdoc = QJsonDocument::fromJson(out.toUtf8());
        if (mdoc.isObject()) {
            const QJsonObject colors = mdoc.object().value(QStringLiteral("colors")).toObject();
            const QJsonObject light = colors.value(QStringLiteral("light")).toObject();
            const QJsonObject dark = colors.value(QStringLiteral("dark")).toObject();
            if (!light.isEmpty() && !dark.isEmpty()) {
                auto mapMatugen = [](const QJsonObject& c, bool isDark) {
                    return QJsonObject{
                        {QStringLiteral("primary"), c.value(QStringLiteral("primary")).toString()},
                        {QStringLiteral("onPrimary"), c.value(QStringLiteral("on_primary")).toString()},
                        {QStringLiteral("primaryContainer"), c.value(QStringLiteral("primary_container")).toString()},
                        {QStringLiteral("secondary"), c.value(QStringLiteral("secondary")).toString()},
                        {QStringLiteral("background"), c.value(QStringLiteral("background")).toString()},
                        {QStringLiteral("surface"), c.value(QStringLiteral("surface")).toString()},
                        {QStringLiteral("surfaceLow"), c.value(QStringLiteral("surface_container_low")).toString()},
                        {QStringLiteral("surfaceContainer"), c.value(QStringLiteral("surface_container")).toString()},
                        {QStringLiteral("surfaceHigh"), c.value(QStringLiteral("surface_container_high")).toString()},
                        {QStringLiteral("surfaceHighest"), c.value(QStringLiteral("surface_container_highest")).toString()},
                        {QStringLiteral("onSurface"), c.value(QStringLiteral("on_surface")).toString()},
                        {QStringLiteral("onSurfaceVariant"), c.value(QStringLiteral("on_surface_variant")).toString()},
                        {QStringLiteral("outline"), c.value(QStringLiteral("outline")).toString()},
                        {QStringLiteral("outlineVariant"), c.value(QStringLiteral("outline_variant")).toString()},
                        {QStringLiteral("isDark"), isDark},
                    };
                };
                const QJsonObject lightPal = mapMatugen(light, false);
                const QJsonObject darkPal = mapMatugen(dark, true);
                const QJsonObject palDoc{
                    {QStringLiteral("mineral"), lightPal},
                    {QStringLiteral("sakura"), lightPal},
                    {QStringLiteral("moss"), darkPal},
                    {QStringLiteral("twilight"), darkPal},
                };
                QSaveFile pf(m_store.configDir() + QStringLiteral("/wallpaper-palette.json"));
                if (pf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                    pf.write(QJsonDocument(palDoc).toJson(QJsonDocument::Indented));
                    pf.commit();
                    app.insert(QStringLiteral("useWallpaperPalette"), true);
                }
            }
        }
    }

    s.insert(QStringLiteral("appearance"), app);
    return m_store.saveSettings(s) && syncAll();
}

bool YohakuDaemon::syncAll() {
    const bool ok = m_sync.applyAll(true);
    const QJsonObject s = m_store.loadSettings();
    ensureNightLightState(s);
    ensureIdleWatcherState(s);
    emit settingsChanged(QString::fromUtf8(QJsonDocument(s).toJson(QJsonDocument::Compact)));
    return ok;
}

void YohakuDaemon::onPrepareForSleep(bool active) {
    if (!active) {
        return;
    }
    const QJsonObject pwr = m_store.loadSettings().value(QStringLiteral("power")).toObject();
    if (pwr.value(QStringLiteral("lockOnSuspend")).toBool(true)) {
        QProcess::execute(QStringLiteral("yohaku"), {QStringLiteral("lock")});
    }
}

void YohakuDaemon::ensureIdleWatcherState(const QJsonObject& settings) {
    const QStringList args = TokenSync::buildSwayidleArgs(settings);
    if (args == m_lastSwayidleArgs && m_swayidleProc && m_swayidleProc->state() != QProcess::NotRunning) {
        return;
    }

    if (m_swayidleProc) {
        m_swayidleProc->disconnect(this);
        m_swayidleProc->terminate();
        m_swayidleProc->waitForFinished(500);
        m_swayidleProc->deleteLater();
        m_swayidleProc = nullptr;
    }

    m_lastSwayidleArgs = args;
    if (args.isEmpty()) {
        return;
    }

    const QString swayidle = QStandardPaths::findExecutable(QStringLiteral("swayidle"));
    if (swayidle.isEmpty()) {
        return;
    }

    m_swayidleProc = new QProcess(this);
    connect(m_swayidleProc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this](int, QProcess::ExitStatus) {
                QTimer::singleShot(2000, this, [this]() {
                    ensureIdleWatcherState(m_store.loadSettings());
                });
            });
    m_swayidleProc->start(swayidle, args);
}

void YohakuDaemon::ensureNightLightState(const QJsonObject& settings) {
    const QJsonObject power = settings.value(QStringLiteral("power")).toObject();
    const bool enabled = power.value(QStringLiteral("nightLightEnabled")).toBool(false);
    const int temp = qBound(1800, power.value(QStringLiteral("nightLightTemp")).toInt(4200), 6500);

    if (m_nightLightProc) {
        m_nightLightProc->terminate();
        m_nightLightProc->waitForFinished(500);
        m_nightLightProc->deleteLater();
        m_nightLightProc = nullptr;
    }

    if (!enabled) {
        return;
    }

    const QString wlsunset = QStandardPaths::findExecutable(QStringLiteral("wlsunset"));
    if (!wlsunset.isEmpty()) {
        m_nightLightProc = new QProcess(this);
        m_nightLightProc->start(wlsunset, {QStringLiteral("-T"), QString::number(temp), QStringLiteral("-t"), QString::number(temp)});
    }
}

QString YohakuDaemon::getSystemInfoJson() const {
    const QString prettyOs = [&]() {
        const QString osRel = readTrimmedFile(QStringLiteral("/etc/os-release"));
        for (const QString& line : osRel.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("PRETTY_NAME="))) {
                QString val = line.mid(12);
                val.remove(QLatin1Char('"'));
                return val;
            }
        }
        return QSysInfo::prettyProductName();
    }();

    const QString memInfo = readTrimmedFile(QStringLiteral("/proc/meminfo"));
    qint64 memTotalKb = 0;
    qint64 memAvailKb = 0;
    for (const QString& line : memInfo.split(QLatin1Char('\n'))) {
        if (line.startsWith(QStringLiteral("MemTotal:"))) {
            memTotalKb = line.simplified().section(QLatin1Char(' '), 1, 1).toLongLong();
        } else if (line.startsWith(QStringLiteral("MemAvailable:"))) {
            memAvailKb = line.simplified().section(QLatin1Char(' '), 1, 1).toLongLong();
        }
    }

    const QJsonObject info{
        {QStringLiteral("os"), prettyOs},
        {QStringLiteral("desktop"), QStringLiteral("YohakuOS 1.5 (Wayland)")},
        {QStringLiteral("kernel"), QSysInfo::kernelVersion()},
        {QStringLiteral("arch"), QSysInfo::currentCpuArchitecture()},
        {QStringLiteral("hostname"), QSysInfo::machineHostName()},
        {QStringLiteral("compositor"), QStringLiteral("Yohaku-Mango (wlroots + scenefx)")},
        {QStringLiteral("shell"), QStringLiteral("Yohaku Shell (Quickshell v0.3.2)")},
        {QStringLiteral("memTotalMb"), static_cast<double>(memTotalKb / 1024)},
        {QStringLiteral("memUsedMb"), static_cast<double>((memTotalKb - memAvailKb) / 1024)},
    };
    return QString::fromUtf8(QJsonDocument(info).toJson(QJsonDocument::Compact));
}

QString YohakuDaemon::listDisplaysJson() const {
    const QString raw = runQuickCmd(QStringLiteral("wlr-randr"), {QStringLiteral("--json")});
    if (!raw.isEmpty()) {
        return raw;
    }
    return QStringLiteral("[]");
}

bool YohakuDaemon::applyDisplayConfig(const QString& output, const QString& mode, double scale, const QString& transform) {
    if (output.isEmpty() || QStandardPaths::findExecutable(QStringLiteral("wlr-randr")).isEmpty()) {
        return false;
    }
    QStringList args{QStringLiteral("--output"), output};
    if (!mode.isEmpty()) {
        args << QStringLiteral("--mode") << mode;
    }
    if (scale > 0.2) {
        args << QStringLiteral("--scale") << QString::number(scale, 'f', 2);
    }
    if (!transform.isEmpty()) {
        args << QStringLiteral("--transform") << transform;
    }
    return QProcess::execute(QStringLiteral("wlr-randr"), args) == 0;
}

bool YohakuDaemon::setNightLight(bool enabled, int tempKelvin) {
    QJsonObject s = m_store.loadSettings();
    QJsonObject p = s.value(QStringLiteral("power")).toObject();
    p.insert(QStringLiteral("nightLightEnabled"), enabled);
    p.insert(QStringLiteral("nightLightTemp"), qBound(1800, tempKelvin, 6500));
    s.insert(QStringLiteral("power"), p);
    return m_store.saveSettings(s) && syncAll();
}

bool YohakuDaemon::setPowerProfile(const QString& profile) {
    QDBusInterface iface(QStringLiteral("net.hadess.PowerProfiles"),
                         QStringLiteral("/net/hadess/PowerProfiles"),
                         QStringLiteral("org.freedesktop.DBus.Properties"),
                         QDBusConnection::systemBus());
    if (iface.isValid()) {
        iface.call(QStringLiteral("Set"),
                   QStringLiteral("net.hadess.PowerProfiles"),
                   QStringLiteral("ActiveProfile"),
                   QVariant::fromValue(QDBusVariant(profile)));
    }
    return m_store.setValue(QStringLiteral("power.powerProfile"), profile) && syncAll();
}

QString YohakuDaemon::listSnapshotsJson() const {
    QJsonArray arr;
    if (!QStandardPaths::findExecutable(QStringLiteral("timeshift")).isEmpty()) {
        const QString out = runQuickCmd(QStringLiteral("pkexec"), {QStringLiteral("timeshift"), QStringLiteral("--list")}, 5000);
        for (const QString& line : out.split(QLatin1Char('\n'))) {
            if (line.contains(QStringLiteral("BTRFS")) || line.contains(QStringLiteral("RSYNC"))) {
                arr.append(QJsonObject{{QStringLiteral("raw"), line.trimmed()}});
            }
        }
    }
    return QString::fromUtf8(QJsonDocument(arr).toJson(QJsonDocument::Compact));
}

bool YohakuDaemon::createSnapshot(const QString& description) {
    if (QStandardPaths::findExecutable(QStringLiteral("timeshift")).isEmpty()) {
        return false;
    }
    const QString comment = description.isEmpty() ? QStringLiteral("YohakuOS Time Vault") : description;
    return QProcess::startDetached(QStringLiteral("pkexec"),
                                   {QStringLiteral("timeshift"), QStringLiteral("--create"),
                                    QStringLiteral("--comments"), comment});
}

bool YohakuDaemon::restoreSnapshot(const QString& id) {
    if (id.isEmpty() || QStandardPaths::findExecutable(QStringLiteral("timeshift")).isEmpty()) {
        return false;
    }
    return QProcess::startDetached(QStringLiteral("pkexec"),
                                   {QStringLiteral("timeshift"), QStringLiteral("--restore"),
                                    QStringLiteral("--snapshot"), id});
}

} // namespace yohaku
