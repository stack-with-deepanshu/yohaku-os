#pragma once

#include <QJsonObject>
#include <QString>
#include <QVariant>

namespace yohaku {

/**
 * Palette definition resolved from tokens/yohaku-tokens.json (mineral, moss, or custom).
 */
struct YohakuPalette {
    QString id;
    QString label;
    QString shortLabel;
    bool isDark = false;

    QString primary;
    QString onPrimary;
    QString primaryContainer;
    QString onPrimaryContainer;
    QString secondary;
    QString onSecondary;
    QString secondaryContainer;
    QString onSecondaryContainer;
    QString tertiary;
    QString onTertiary;
    QString error;
    QString onError;
    QString errorContainer;
    QString background;
    QString onBackground;
    QString surface;
    QString surfaceDim;
    QString surfaceLowest;
    QString surfaceLow;
    QString surfaceContainer;
    QString surfaceHigh;
    QString surfaceHighest;
    QString surfaceVariant;
    QString onSurface;
    QString onSurfaceVariant;
    QString outline;
    QString outlineVariant;
    QString inverseSurface;
    QString inverseOnSurface;
    QString inversePrimary;

    QJsonObject toJson() const;
    static YohakuPalette fromJson(const QString& id, const QJsonObject& obj);
};

/**
 * Manages unified YohakuOS configuration (~/.config/yohaku/settings.json)
 * and resolves design tokens from tokens/yohaku-tokens.json.
 */
class SettingsStore {
public:
    explicit SettingsStore(QString configDir = QString(), QString dataDir = QString());

    QString configDir() const { return m_configDir; }
    QString dataDir() const { return m_dataDir; }
    QString settingsPath() const { return m_configDir + QStringLiteral("/settings.json"); }
    QString tokensPath() const;

    QJsonObject loadSettings() const;
    bool saveSettings(const QJsonObject& settings) const;

    QVariant getValue(const QString& dottedKey, const QVariant& fallback = {}) const;
    bool setValue(const QString& dottedKey, const QVariant& value);

    QJsonObject loadTokens() const;
    YohakuPalette resolveActivePalette(const QJsonObject& settings) const;

    static QJsonObject mergeObjects(const QJsonObject& base, const QJsonObject& overlay);
    static QString normalizeThemeMode(const QString& mode);
    static QString toggleTargetTheme(const QString& currentMode);
    static QString defaultIconThemeForMode(const QString& mode);
    static QString matchedThemeForWallpaper(const QString& wallpaperPath);
    static QString applyThemeMode(QJsonObject& settings, const QString& mode);
    static QJsonObject defaultSettingsFallback();
    static QJsonObject defaultTokensFallback();

private:
    QString m_configDir;
    QString m_dataDir;
};

} // namespace yohaku
