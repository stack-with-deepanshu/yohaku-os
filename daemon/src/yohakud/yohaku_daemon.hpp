#pragma once

#include "appmenu_registrar.hpp"
#include "common/settings_store.hpp"
#include "common/token_sync.hpp"

#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QObject>
#include <QProcess>
#include <QTimer>

namespace yohaku {

/**
 * Core YohakuOS session daemon DBus service (org.yohaku.Daemon).
 * Unifies Global Menu resolution, Global Token Sync, and System Controls.
 */
class YohakuDaemon : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.yohaku.Daemon")

public:
    explicit YohakuDaemon(AppMenuRegistrar* registrar, QObject* parent = nullptr);
    bool start();

public slots:
    // Global Menu API
    QString getActiveMenuJson() const { return m_activeMenuJson; }
    bool activateMenuItem(int itemId);
    bool aboutToShowMenuItem(int itemId);

    // Unified Settings & Theme Engine API
    QString getSettingsJson() const;
    QString getTokensJson() const;
    bool setSetting(const QString& dottedKey, const QString& jsonValue);
    bool setThemeMode(const QString& mode);
    bool toggleTheme();
    bool applyWallpaperPalette(const QString& wallpaperPath);
    bool syncAll();

    // System & Hardware Control API
    QString getSystemInfoJson() const;
    QString listDisplaysJson() const;
    bool applyDisplayConfig(const QString& output, const QString& mode, double scale, const QString& transform);
    bool setNightLight(bool enabled, int tempKelvin);
    bool setPowerProfile(const QString& profile);
    QString listSnapshotsJson() const;
    bool createSnapshot(const QString& description);
    bool restoreSnapshot(const QString& id);

signals:
    void activeMenuChanged(const QString& json);
    void settingsChanged(const QString& json);
    void themeChanged(const QString& mode);

private slots:
    void onMangoStdout();
    void onSettingsFileChanged(const QString& path);
    void refreshActiveMenu();
    void onLayoutUpdatedDbus(quint32 revision, qint32 parentId);
    void onPrepareForSleep(bool active);

private:
    void startMangoWatcher();
    void ensureNightLightState(const QJsonObject& settings);
    void ensureIdleWatcherState(const QJsonObject& settings);
    void writeActiveMenuFile(const QString& json);

    SettingsStore m_store;
    TokenSync m_sync;
    AppMenuRegistrar* m_registrar = nullptr;
    QFileSystemWatcher* m_watcher = nullptr;
    QProcess* m_mangoWatch = nullptr;
    QProcess* m_nightLightProc = nullptr;
    QProcess* m_swayidleProc = nullptr;
    QStringList m_lastSwayidleArgs;
    QTimer* m_rearmWatcherTimer = nullptr;

    QByteArray m_mangoLineBuffer;
    qint64 m_focusedPid = 0;
    quint32 m_focusedX11Win = 0;
    QString m_focusedAppId;
    QString m_focusedTitle;
    QString m_waylandMenuService;
    QString m_waylandMenuPath;

    QString m_activeMenuService;
    QString m_activeMenuPath;
    QString m_activeMenuJson;
};

} // namespace yohaku
