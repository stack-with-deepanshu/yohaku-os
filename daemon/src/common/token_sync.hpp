#pragma once

#include "settings_store.hpp"
#include <QString>
#include <QStringList>

namespace yohaku {

/**
 * Global Token Sync engine: compiles unified settings + YohakuOS palette
 * into native configuration files for Shell, MangoWC, GTK3/4, Qt5/Qt6, and Foot/Fish.
 */
class TokenSync {
public:
    explicit TokenSync(const SettingsStore& store, QString homeDir = QString());

    bool applyAll(bool reloadCompositor = true) const;

    bool writeShellTokens(const QJsonObject& settings, const YohakuPalette& pal) const;
    bool writeMangoThemeConf(const QJsonObject& settings, const YohakuPalette& pal) const;
    bool writeGtkThemes(const QJsonObject& settings, const YohakuPalette& pal) const;
    bool writeQtPaletteAndCt(const QJsonObject& settings, const YohakuPalette& pal) const;
    bool writeTerminalThemes(const QJsonObject& settings, const YohakuPalette& pal) const;
    bool writePortalConfig() const;
    bool writeGreeterConfig(const QJsonObject& settings, const YohakuPalette& pal) const;

    static QString toHexRgbaMango(const QString& cssHex, const QString& alpha = QStringLiteral("ff"));
    static QString generateGtkCss(const QJsonObject& settings, const YohakuPalette& pal, bool forGtk4 = false);
    static bool syncApplicationsFolder(const QString& homeDir,
                                       const QString& gtkConfigDir,
                                       const QStringList& appDirsOverride = {});
    static QStringList buildSwayidleArgs(const QJsonObject& settings);
    static QString detectGpuVendorLabel();
    static QString resolveEffectiveGraphicsProfile(const QJsonObject& settings);

private:
    const SettingsStore& m_store;
    QString m_homeDir;

    QString xdgConfigHome() const;
    void applyGSettings(const QJsonObject& settings, const YohakuPalette& pal) const;
    void triggerMangoReload() const;
};

} // namespace yohaku
