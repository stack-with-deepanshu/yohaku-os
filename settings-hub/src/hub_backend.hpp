#pragma once

#include "common/settings_store.hpp"
#include "common/token_sync.hpp"

#include <QFileSystemWatcher>
#include <QObject>
#include <QProcess>
#include <QVariantList>
#include <QVariantMap>

namespace yohaku {

/**
 * Unified backend exposed to YohakuOS System Settings QML: bridges OS settings,
 * Control Center toggles, Wallpaper gallery/picker, Animations/SceneFX, MangoWC,
 * NetworkManager, BlueZ, PipeWire, Displays, Brightness, and Time Vault snapshots.
 */
class HubBackend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap settings READ settings NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap palette READ palette NOTIFY stateChanged)
    Q_PROPERTY(bool isDark READ isDark NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap systemInfo READ systemInfo NOTIFY systemInfoChanged)
    Q_PROPERTY(QVariantList wallpapers READ wallpapers NOTIFY wallpapersChanged)
    Q_PROPERTY(QVariantList wifiNetworks READ wifiNetworks NOTIFY wifiChanged)
    Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY wifiChanged)
    Q_PROPERTY(QVariantList bluetoothDevices READ bluetoothDevices NOTIFY bluetoothChanged)
    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY bluetoothChanged)
    Q_PROPERTY(QVariantList displays READ displays NOTIFY displaysChanged)
    Q_PROPERTY(QVariantList snapshots READ snapshots NOTIFY snapshotsChanged)
    Q_PROPERTY(int volumePercent READ volumePercent NOTIFY audioChanged)
    Q_PROPERTY(bool audioMuted READ audioMuted NOTIFY audioChanged)
    Q_PROPERTY(int brightnessPercent READ brightnessPercent NOTIFY brightnessChanged)
    Q_PROPERTY(int requestedSection READ requestedSection NOTIFY requestedSectionChanged)
    Q_PROPERTY(QStringList pickerCandidates READ pickerCandidates NOTIFY pickerCandidatesChanged)
    Q_PROPERTY(QString previewPath READ previewPath NOTIFY previewPathChanged)
    Q_PROPERTY(bool previewAudioPlaying READ previewAudioPlaying NOTIFY previewAudioChanged)
    Q_PROPERTY(bool installerDryRun READ installerDryRun NOTIFY installerStateChanged)
    Q_PROPERTY(bool installerRunning READ installerRunning NOTIFY installerStateChanged)
    Q_PROPERTY(int installerProgress READ installerProgress NOTIFY installerStateChanged)
    Q_PROPERTY(QString installerStatusText READ installerStatusText NOTIFY installerStateChanged)
    Q_PROPERTY(QString installerLog READ installerLog NOTIFY installerStateChanged)

public:
    explicit HubBackend(QObject* parent = nullptr);
    ~HubBackend() override;

    QVariantMap settings() const { return m_settings; }
    QVariantMap palette() const { return m_palette; }
    bool isDark() const { return m_isDark; }
    QVariantMap systemInfo() const { return m_systemInfo; }
    QVariantList wallpapers() const { return m_wallpapers; }
    QVariantList wifiNetworks() const { return m_wifiNetworks; }
    bool wifiEnabled() const { return m_wifiEnabled; }
    QVariantList bluetoothDevices() const { return m_bluetoothDevices; }
    bool bluetoothEnabled() const { return m_bluetoothEnabled; }
    QVariantList displays() const { return m_displays; }
    QVariantList snapshots() const { return m_snapshots; }
    int volumePercent() const { return m_volumePercent; }
    bool audioMuted() const { return m_audioMuted; }
    int brightnessPercent() const { return m_brightnessPercent; }
    int requestedSection() const { return m_requestedSection; }
    QStringList pickerCandidates() const { return m_pickerCandidates; }
    void setPickerCandidates(const QStringList& candidates);
    bool pickerDone() const { return m_pickerDone; }
    QString previewPath() const { return m_previewPath; }
    bool previewAudioPlaying() const { return m_previewAudioPlaying; }
    Q_INVOKABLE void setPreviewPath(const QString& path);
    bool installerDryRun() const { return m_installerDryRun; }
    bool installerRunning() const { return m_installerRunning; }
    int installerProgress() const { return m_installerProgress; }
    QString installerStatusText() const { return m_installerStatusText; }
    QString installerLog() const { return m_installerLog; }
    void setInstallerDryRun(bool dryRun);

    void setRequestedSection(int section);
    Q_INVOKABLE void reloadState();
    Q_INVOKABLE bool setSetting(const QString& dottedKey, const QVariant& value);
    Q_INVOKABLE bool setThemeMode(const QString& mode);
    Q_INVOKABLE bool toggleTheme();
    Q_INVOKABLE void refreshWallpapers();
    Q_INVOKABLE bool applyWallpaper(const QString& path);
    Q_INVOKABLE bool pickAndApplyWallpaper();

    // Compositor & Windowing (Mango + Mutter hybrid)
    Q_INVOKABLE void setWorkspaceMode(const QString& mode);
    Q_INVOKABLE void setTilingLayout(const QString& layoutName);
    Q_INVOKABLE void toggleOverview();

    // Network & Bluetooth
    Q_INVOKABLE void refreshWifi();
    Q_INVOKABLE void setWifiEnabled(bool enabled);
    Q_INVOKABLE bool connectWifi(const QString& ssid, const QString& password);
    Q_INVOKABLE void refreshBluetooth();
    Q_INVOKABLE void setBluetoothPower(bool on);

    // Sound, Display, Brightness & Night Light
    Q_INVOKABLE void refreshAudio();
    Q_INVOKABLE void setVolumePercent(int pct);
    Q_INVOKABLE void toggleAudioMute();
    Q_INVOKABLE void refreshBrightness();
    Q_INVOKABLE void setBrightnessPercent(int pct);
    Q_INVOKABLE void refreshDisplays();
    Q_INVOKABLE bool applyDisplay(const QString& output, double scale, const QString& transform);
    Q_INVOKABLE void setNightLight(bool enabled, int kelvin);

    // Power & Time Vault
    Q_INVOKABLE void setPowerProfile(const QString& profile);
    Q_INVOKABLE void refreshSnapshots();
    Q_INVOKABLE void createSnapshot(const QString& description);
    Q_INVOKABLE void launchTerminal();
    Q_INVOKABLE QVariantMap getSystemSummary();
    Q_INVOKABLE QVariantMap getBatteryInfo();
    Q_INVOKABLE bool setHostName(const QString& newHost);
    Q_INVOKABLE QVariantMap getDateTimeInfo();
    Q_INVOKABLE void setNtpEnabled(bool enabled);
    Q_INVOKABLE QVariantList getAudioSinks();
    Q_INVOKABLE void setDefaultAudioSink(const QString& sinkName);
    Q_INVOKABLE QVariantMap getMicStatus();
    Q_INVOKABLE void setMicVolume(int pct);
    Q_INVOKABLE void setMicMute(bool muted);
    Q_INVOKABLE void disconnectWifi(const QString& iface);
    Q_INVOKABLE void connectBluetoothDevice(const QString& mac);
    Q_INVOKABLE void disconnectBluetoothDevice(const QString& mac);
    Q_INVOKABLE bool applyDisplayFull(const QString& name, const QString& mode, double scale, const QString& transform);
    Q_INVOKABLE bool applyDisplayLayout(const QString& name, const QString& mode, double scale, const QString& transform, int posX, int posY, const QString& adaptiveSync);
    Q_INVOKABLE QVariantMap getDefaultApps();
    Q_INVOKABLE void setDefaultBrowser(const QString& desktopId);
    Q_INVOKABLE QVariantMap getDefaultMimeApps();
    Q_INVOKABLE void setDefaultMimeApp(const QString& mimeType, const QString& desktopId);
    Q_INVOKABLE QVariantList listInstalledApps();
    Q_INVOKABLE QStringList listInstalledFonts();
    Q_INVOKABLE QStringList listInstalledIconThemes();
    Q_INVOKABLE QVariantList getAudioStreams();
    Q_INVOKABLE void setAudioStreamVolume(int index, int pct);
    Q_INVOKABLE void setAudioStreamMute(int index, bool muted);
    Q_INVOKABLE QVariantList getNetworkConnections();
    Q_INVOKABLE void setConnectionActive(const QString& uuid, bool active);
    Q_INVOKABLE void openNetworkEditor();
    Q_INVOKABLE bool addCustomShortcut(const QString& mods, const QString& key, const QString& action, const QString& label);
    Q_INVOKABLE bool removeCustomShortcut(int index);
    Q_INVOKABLE QVariantList getStartupApps();
    Q_INVOKABLE void setStartupAppEnabled(const QString& fileName, bool enabled);
    Q_INVOKABLE QStringList listCommonTimezones();
    Q_INVOKABLE void setTimezone(const QString& tz);
    Q_INVOKABLE QVariantMap checkSystemUpdates();
    Q_INVOKABLE void launchSystemUpgrade();
    Q_INVOKABLE QVariantMap getAccessibilityTools();
    Q_INVOKABLE void toggleScreenKeyboard();
    Q_INVOKABLE void setScreenReaderEnabled(bool enabled);
    Q_INVOKABLE void launchScreenshot(const QString& mode = QString());
    Q_INVOKABLE void openScreenshotsFolder();
    Q_INVOKABLE void clearClipboardHistory();
    Q_INVOKABLE void reloadCompositor();
    Q_INVOKABLE void restartShell();
    Q_INVOKABLE QString runDoctor();
    Q_INVOKABLE void sessionAction(const QString& action);
    Q_INVOKABLE bool isWelcomed() const;
    Q_INVOKABLE void markWelcomed();
    Q_INVOKABLE void openWelcomeWizard();
    Q_INVOKABLE void launchTerminalFastfetch();
    Q_INVOKABLE void playSystemSound(const QString& eventName);
    Q_INVOKABLE void selectScreenCastOutput(const QString& outputName);
    Q_INVOKABLE void cancelScreenCastPicker();

    // Native Notes App (yohaku-notes)
    Q_INVOKABLE QVariantList listNotes();
    Q_INVOKABLE QVariantMap loadNote(const QString& id);
    Q_INVOKABLE QString saveNote(const QString& id, const QString& title, const QString& content, bool pinned);
    Q_INVOKABLE bool deleteNote(const QString& id);
    Q_INVOKABLE void openNotesFolder();

    // System-wide Quick Look Preview (yohaku-preview)
    Q_INVOKABLE QVariantMap inspectFileForPreview(const QString& path);
    Q_INVOKABLE void togglePreviewAudio(const QString& path);
    Q_INVOKABLE void stopPreviewAudio();
    Q_INVOKABLE void openPathWithDefault(const QString& path);
    Q_INVOKABLE void revealInFiles(const QString& path);
    Q_INVOKABLE void copyTextToClipboard(const QString& text);

    // Phase 4B: Credits, Option-A Zed Installer & Graphical OS Installer
    Q_INVOKABLE QString getThirdPartyNotices() const;
    Q_INVOKABLE bool isZedInstalled() const;
    Q_INVOKABLE void installOfficialZed();
    Q_INVOKABLE QVariantList listInstallerDisks() const;
    Q_INVOKABLE void startSystemInstall(const QVariantMap& params);
    Q_INVOKABLE void cancelSystemInstall();
    Q_INVOKABLE void rebootSystem();

signals:
    void stateChanged();
    void systemInfoChanged();
    void wallpapersChanged();
    void wifiChanged();
    void bluetoothChanged();
    void displaysChanged();
    void snapshotsChanged();
    void audioChanged();
    void brightnessChanged();
    void requestedSectionChanged();
    void pickerCandidatesChanged();
    void previewPathChanged();
    void previewAudioChanged();
    void installerStateChanged();
    void installerFinished(bool success);
    void statusBanner(const QString& message);

private:
    void loadSystemInfo();
    void syncDaemonOrLocal();
    QString runCmd(const QString& bin, const QStringList& args, int timeoutMs = 4000) const;

    SettingsStore m_store;
    TokenSync m_sync;
    QFileSystemWatcher m_watcher;

    QVariantMap m_settings;
    QVariantMap m_palette;
    bool m_isDark = false;
    QVariantMap m_systemInfo;
    QVariantList m_wallpapers;
    QVariantList m_wifiNetworks;
    bool m_wifiEnabled = true;
    QVariantList m_bluetoothDevices;
    bool m_bluetoothEnabled = true;
    QVariantList m_displays;
    QVariantList m_snapshots;
    int m_volumePercent = 65;
    bool m_audioMuted = false;
    int m_brightnessPercent = 80;
    int m_requestedSection = 0;
    QStringList m_pickerCandidates;
    bool m_pickerDone = false;
    QString m_previewPath;
    QProcess* m_previewAudioProc = nullptr;
    bool m_previewAudioPlaying = false;
    bool m_installerDryRun = false;
    bool m_installerRunning = false;
    int m_installerProgress = 0;
    QString m_installerStatusText;
    QString m_installerLog;
    QString m_installerLineBuf;
    QProcess* m_installerProc = nullptr;
};

} // namespace yohaku
