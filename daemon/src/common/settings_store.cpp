#include "settings_store.hpp"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStandardPaths>

namespace yohaku {

namespace {

QString resolveDefaultConfigDir() {
    const QString env = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (!env.isEmpty()) {
        return env + QStringLiteral("/yohaku");
    }
    return QDir::homePath() + QStringLiteral("/.config/yohaku");
}

QString resolveDefaultDataDir() {
    const QString env = qEnvironmentVariable("YOHAKU_DATA_DIR");
    if (!env.isEmpty()) {
        return env;
    }
    if (QDir(QStringLiteral("/usr/share/yohaku")).exists()) {
        return QStringLiteral("/usr/share/yohaku");
    }
    return QStringLiteral("/usr/local/share/yohaku");
}

QJsonObject readJsonObjectFile(const QString& path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject()) {
        return {};
    }
    return doc.object();
}

bool writeJsonObjectAtomic(const QString& path, const QJsonObject& obj) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
    return file.commit();
}

} // namespace

QJsonObject YohakuPalette::toJson() const {
    return QJsonObject{
        {QStringLiteral("id"), id},
        {QStringLiteral("label"), label},
        {QStringLiteral("shortLabel"), shortLabel},
        {QStringLiteral("isDark"), isDark},
        {QStringLiteral("primary"), primary},
        {QStringLiteral("onPrimary"), onPrimary},
        {QStringLiteral("primaryContainer"), primaryContainer},
        {QStringLiteral("onPrimaryContainer"), onPrimaryContainer},
        {QStringLiteral("secondary"), secondary},
        {QStringLiteral("onSecondary"), onSecondary},
        {QStringLiteral("secondaryContainer"), secondaryContainer},
        {QStringLiteral("onSecondaryContainer"), onSecondaryContainer},
        {QStringLiteral("tertiary"), tertiary},
        {QStringLiteral("onTertiary"), onTertiary},
        {QStringLiteral("error"), error},
        {QStringLiteral("onError"), onError},
        {QStringLiteral("errorContainer"), errorContainer},
        {QStringLiteral("background"), background},
        {QStringLiteral("onBackground"), onBackground},
        {QStringLiteral("surface"), surface},
        {QStringLiteral("surfaceDim"), surfaceDim},
        {QStringLiteral("surfaceLowest"), surfaceLowest},
        {QStringLiteral("surfaceLow"), surfaceLow},
        {QStringLiteral("surfaceContainer"), surfaceContainer},
        {QStringLiteral("surfaceHigh"), surfaceHigh},
        {QStringLiteral("surfaceHighest"), surfaceHighest},
        {QStringLiteral("surfaceVariant"), surfaceVariant},
        {QStringLiteral("onSurface"), onSurface},
        {QStringLiteral("onSurfaceVariant"), onSurfaceVariant},
        {QStringLiteral("outline"), outline},
        {QStringLiteral("outlineVariant"), outlineVariant},
        {QStringLiteral("inverseSurface"), inverseSurface},
        {QStringLiteral("inverseOnSurface"), inverseOnSurface},
        {QStringLiteral("inversePrimary"), inversePrimary},
    };
}

YohakuPalette YohakuPalette::fromJson(const QString& id, const QJsonObject& obj) {
    YohakuPalette p;
    p.id = id;
    p.label = obj.value(QStringLiteral("label")).toString(id);
    p.shortLabel = obj.value(QStringLiteral("shortLabel")).toString(p.label);
    p.isDark = obj.value(QStringLiteral("isDark")).toBool(false);
    p.primary = obj.value(QStringLiteral("primary")).toString(QStringLiteral("#00652C"));
    p.onPrimary = obj.value(QStringLiteral("onPrimary")).toString(QStringLiteral("#FFFFFF"));
    p.primaryContainer = obj.value(QStringLiteral("primaryContainer")).toString(QStringLiteral("#15803D"));
    p.onPrimaryContainer = obj.value(QStringLiteral("onPrimaryContainer")).toString(QStringLiteral("#D3FFD5"));
    p.secondary = obj.value(QStringLiteral("secondary")).toString(QStringLiteral("#805600"));
    p.onSecondary = obj.value(QStringLiteral("onSecondary")).toString(QStringLiteral("#FFFFFF"));
    p.secondaryContainer = obj.value(QStringLiteral("secondaryContainer")).toString(QStringLiteral("#FEB63C"));
    p.onSecondaryContainer = obj.value(QStringLiteral("onSecondaryContainer")).toString(QStringLiteral("#6E4900"));
    p.tertiary = obj.value(QStringLiteral("tertiary")).toString(QStringLiteral("#97344A"));
    p.onTertiary = obj.value(QStringLiteral("onTertiary")).toString(QStringLiteral("#FFFFFF"));
    p.error = obj.value(QStringLiteral("error")).toString(QStringLiteral("#BA1A1A"));
    p.onError = obj.value(QStringLiteral("onError")).toString(QStringLiteral("#FFFFFF"));
    p.errorContainer = obj.value(QStringLiteral("errorContainer")).toString(QStringLiteral("#FFDAD6"));
    p.background = obj.value(QStringLiteral("background")).toString(QStringLiteral("#F7FAF8"));
    p.onBackground = obj.value(QStringLiteral("onBackground")).toString(QStringLiteral("#181C1B"));
    p.surface = obj.value(QStringLiteral("surface")).toString(p.background);
    p.surfaceDim = obj.value(QStringLiteral("surfaceDim")).toString(QStringLiteral("#D7DBD9"));
    p.surfaceLowest = obj.value(QStringLiteral("surfaceLowest")).toString(QStringLiteral("#FFFFFF"));
    p.surfaceLow = obj.value(QStringLiteral("surfaceLow")).toString(QStringLiteral("#F1F4F2"));
    p.surfaceContainer = obj.value(QStringLiteral("surfaceContainer")).toString(QStringLiteral("#EBEFED"));
    p.surfaceHigh = obj.value(QStringLiteral("surfaceHigh")).toString(QStringLiteral("#E6E9E7"));
    p.surfaceHighest = obj.value(QStringLiteral("surfaceHighest")).toString(QStringLiteral("#E0E3E1"));
    p.surfaceVariant = obj.value(QStringLiteral("surfaceVariant")).toString(QStringLiteral("#DAE6D7"));
    p.onSurface = obj.value(QStringLiteral("onSurface")).toString(p.onBackground);
    p.onSurfaceVariant = obj.value(QStringLiteral("onSurfaceVariant")).toString(QStringLiteral("#3F493F"));
    p.outline = obj.value(QStringLiteral("outline")).toString(QStringLiteral("#6F7A6E"));
    p.outlineVariant = obj.value(QStringLiteral("outlineVariant")).toString(QStringLiteral("#BECABC"));
    p.inverseSurface = obj.value(QStringLiteral("inverseSurface")).toString(QStringLiteral("#2D3130"));
    p.inverseOnSurface = obj.value(QStringLiteral("inverseOnSurface")).toString(QStringLiteral("#EEF1EF"));
    p.inversePrimary = obj.value(QStringLiteral("inversePrimary")).toString(QStringLiteral("#79DB8D"));
    return p;
}

SettingsStore::SettingsStore(QString configDir, QString dataDir)
    : m_configDir(configDir.isEmpty() ? resolveDefaultConfigDir() : std::move(configDir)),
      m_dataDir(dataDir.isEmpty() ? resolveDefaultDataDir() : std::move(dataDir)) {}

QString SettingsStore::tokensPath() const {
    const QString userOverride = m_configDir + QStringLiteral("/yohaku-tokens.json");
    if (QFile::exists(userOverride)) {
        return userOverride;
    }
    return m_dataDir + QStringLiteral("/tokens/yohaku-tokens.json");
}

QJsonObject SettingsStore::mergeObjects(const QJsonObject& base, const QJsonObject& overlay) {
    QJsonObject result = base;
    for (auto it = overlay.constBegin(); it != overlay.constEnd(); ++it) {
        if (it.value().isObject() && result.value(it.key()).isObject()) {
            result.insert(it.key(), mergeObjects(result.value(it.key()).toObject(), it.value().toObject()));
        } else {
            result.insert(it.key(), it.value());
        }
    }
    return result;
}

QJsonObject SettingsStore::defaultSettingsFallback() {
    return QJsonObject{
        {QStringLiteral("version"), 1},
        {QStringLiteral("appearance"), QJsonObject{
            {QStringLiteral("themeMode"), QStringLiteral("mineral")},
            {QStringLiteral("accentColor"), QStringLiteral("")},
            {QStringLiteral("useWallpaperPalette"), false},
            {QStringLiteral("wallpaperPath"), QStringLiteral("/usr/share/backgrounds/yohaku/mineral-sculptural.svg")},
            {QStringLiteral("iconTheme"), QStringLiteral("Yohaku-Mineral")},
            {QStringLiteral("cursorTheme"), QStringLiteral("Yohaku-Cursor")},
            {QStringLiteral("cursorSize"), 24},
            {QStringLiteral("fontDisplay"), QStringLiteral("Ubuntu Sans")},
            {QStringLiteral("fontUi"), QStringLiteral("Sora")},
            {QStringLiteral("fontMono"), QStringLiteral("Red Hat Mono")},
            {QStringLiteral("fontSize"), 10},
            {QStringLiteral("windowRadius"), 16},
            {QStringLiteral("blurEnabled"), true},
            {QStringLiteral("blurRadius"), 8},
            {QStringLiteral("shadowsEnabled"), true},
            {QStringLiteral("animationsEnabled"), true},
            {QStringLiteral("animationTypeOpen"), QStringLiteral("zoom")},
            {QStringLiteral("animationTypeClose"), QStringLiteral("zoom")},
            {QStringLiteral("animationScale"), 1.0},
        }},
        {QStringLiteral("windowing"), QJsonObject{
            {QStringLiteral("workspaceMode"), QStringLiteral("hybrid")},
            {QStringLiteral("tilingLayout"), QStringLiteral("tile")},
            {QStringLiteral("gapsInner"), 8},
            {QStringLiteral("gapsOuter"), 10},
            {QStringLiteral("borderWidth"), 2},
            {QStringLiteral("floatingSnap"), true},
            {QStringLiteral("snapDistance"), 28},
            {QStringLiteral("sloppyFocus"), true},
            {QStringLiteral("touchpadGestures"), true},
            {QStringLiteral("naturalScroll"), true},
            {QStringLiteral("tapToClick"), true},
            {QStringLiteral("keyboardLayout"), QStringLiteral("us")},
            {QStringLiteral("repeatRate"), 30},
            {QStringLiteral("repeatDelay"), 400},
        }},
        {QStringLiteral("shell"), QJsonObject{
            {QStringLiteral("dockPosition"), QStringLiteral("bottom")},
            {QStringLiteral("dockAutoHide"), false},
            {QStringLiteral("dockIconSize"), 34},
            {QStringLiteral("pinnedApps"), QJsonArray{QStringLiteral("org.gnome.Nautilus"), QStringLiteral("firefox"), QStringLiteral("foot")}},
            {QStringLiteral("topBarGlobalMenu"), true},
            {QStringLiteral("topBarDynamicIsland"), true},
            {QStringLiteral("topBarWorkspaces"), true},
            {QStringLiteral("workspaceNames"), QJsonArray{QStringLiteral("Focus"), QStringLiteral("Code"), QStringLiteral("Media"), QStringLiteral("Design"), QStringLiteral("Docs"), QStringLiteral("Lab")}},
            {QStringLiteral("showGreeting"), true},
            {QStringLiteral("userName"), QStringLiteral("")},
        }},
        {QStringLiteral("power"), QJsonObject{
            {QStringLiteral("powerProfile"), QStringLiteral("balanced")},
            {QStringLiteral("screenLockTimeoutSec"), 300},
            {QStringLiteral("suspendTimeoutSec"), 900},
            {QStringLiteral("nightLightEnabled"), false},
            {QStringLiteral("nightLightTemp"), 4200},
            {QStringLiteral("btrfsAutoSnapshots"), true},
        }},
    };
}

QJsonObject SettingsStore::defaultTokensFallback() {
    const QJsonObject mineral{
        {QStringLiteral("label"), QStringLiteral("Daylight Mineral")},
        {QStringLiteral("shortLabel"), QStringLiteral("Mineral")},
        {QStringLiteral("isDark"), false},
        {QStringLiteral("primary"), QStringLiteral("#00652C")},
        {QStringLiteral("onPrimary"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("primaryContainer"), QStringLiteral("#15803D")},
        {QStringLiteral("onPrimaryContainer"), QStringLiteral("#D3FFD5")},
        {QStringLiteral("secondary"), QStringLiteral("#805600")},
        {QStringLiteral("onSecondary"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("secondaryContainer"), QStringLiteral("#FEB63C")},
        {QStringLiteral("onSecondaryContainer"), QStringLiteral("#6E4900")},
        {QStringLiteral("tertiary"), QStringLiteral("#97344A")},
        {QStringLiteral("onTertiary"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("error"), QStringLiteral("#BA1A1A")},
        {QStringLiteral("onError"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("errorContainer"), QStringLiteral("#FFDAD6")},
        {QStringLiteral("background"), QStringLiteral("#F7FAF8")},
        {QStringLiteral("onBackground"), QStringLiteral("#181C1B")},
        {QStringLiteral("surface"), QStringLiteral("#F7FAF8")},
        {QStringLiteral("surfaceDim"), QStringLiteral("#D7DBD9")},
        {QStringLiteral("surfaceLowest"), QStringLiteral("#FFFFFF")},
        {QStringLiteral("surfaceLow"), QStringLiteral("#F1F4F2")},
        {QStringLiteral("surfaceContainer"), QStringLiteral("#EBEFED")},
        {QStringLiteral("surfaceHigh"), QStringLiteral("#E6E9E7")},
        {QStringLiteral("surfaceHighest"), QStringLiteral("#E0E3E1")},
        {QStringLiteral("surfaceVariant"), QStringLiteral("#DAE6D7")},
        {QStringLiteral("onSurface"), QStringLiteral("#181C1B")},
        {QStringLiteral("onSurfaceVariant"), QStringLiteral("#3F493F")},
        {QStringLiteral("outline"), QStringLiteral("#6F7A6E")},
        {QStringLiteral("outlineVariant"), QStringLiteral("#BECABC")},
        {QStringLiteral("inverseSurface"), QStringLiteral("#2D3130")},
        {QStringLiteral("inverseOnSurface"), QStringLiteral("#EEF1EF")},
        {QStringLiteral("inversePrimary"), QStringLiteral("#79DB8D")},
    };
    const QJsonObject moss{
        {QStringLiteral("label"), QStringLiteral("Deep Moss")},
        {QStringLiteral("shortLabel"), QStringLiteral("Deep Moss")},
        {QStringLiteral("isDark"), true},
        {QStringLiteral("primary"), QStringLiteral("#79DB8D")},
        {QStringLiteral("onPrimary"), QStringLiteral("#003916")},
        {QStringLiteral("primaryContainer"), QStringLiteral("#15803D")},
        {QStringLiteral("onPrimaryContainer"), QStringLiteral("#D3FFD5")},
        {QStringLiteral("secondary"), QStringLiteral("#FFBA46")},
        {QStringLiteral("onSecondary"), QStringLiteral("#442C00")},
        {QStringLiteral("secondaryContainer"), QStringLiteral("#C68700")},
        {QStringLiteral("onSecondaryContainer"), QStringLiteral("#3E2800")},
        {QStringLiteral("tertiary"), QStringLiteral("#FFB2BD")},
        {QStringLiteral("onTertiary"), QStringLiteral("#630A25")},
        {QStringLiteral("error"), QStringLiteral("#FFB4AB")},
        {QStringLiteral("onError"), QStringLiteral("#690005")},
        {QStringLiteral("errorContainer"), QStringLiteral("#93000A")},
        {QStringLiteral("background"), QStringLiteral("#101413")},
        {QStringLiteral("onBackground"), QStringLiteral("#E0E3E1")},
        {QStringLiteral("surface"), QStringLiteral("#101413")},
        {QStringLiteral("surfaceDim"), QStringLiteral("#101413")},
        {QStringLiteral("surfaceLowest"), QStringLiteral("#0B0F0E")},
        {QStringLiteral("surfaceLow"), QStringLiteral("#181C1B")},
        {QStringLiteral("surfaceContainer"), QStringLiteral("#1C201F")},
        {QStringLiteral("surfaceHigh"), QStringLiteral("#272B2A")},
        {QStringLiteral("surfaceHighest"), QStringLiteral("#313635")},
        {QStringLiteral("surfaceVariant"), QStringLiteral("#3F493F")},
        {QStringLiteral("onSurface"), QStringLiteral("#E0E3E1")},
        {QStringLiteral("onSurfaceVariant"), QStringLiteral("#BECABC")},
        {QStringLiteral("outline"), QStringLiteral("#889487")},
        {QStringLiteral("outlineVariant"), QStringLiteral("#3F493F")},
        {QStringLiteral("inverseSurface"), QStringLiteral("#E0E3E1")},
        {QStringLiteral("inverseOnSurface"), QStringLiteral("#2D3130")},
        {QStringLiteral("inversePrimary"), QStringLiteral("#006D30")},
    };
    return QJsonObject{
        {QStringLiteral("palettes"), QJsonObject{
            {QStringLiteral("mineral"), mineral},
            {QStringLiteral("moss"), moss},
        }},
    };
}

QJsonObject SettingsStore::loadSettings() const {
    QJsonObject base = defaultSettingsFallback();
    const QJsonObject diskDefaults = readJsonObjectFile(m_dataDir + QStringLiteral("/tokens/default-settings.json"));
    if (!diskDefaults.isEmpty()) {
        base = mergeObjects(base, diskDefaults);
    }
    const QJsonObject user = readJsonObjectFile(settingsPath());
    if (!user.isEmpty()) {
        base = mergeObjects(base, user);
    }
    return base;
}

bool SettingsStore::saveSettings(const QJsonObject& settings) const {
    return writeJsonObjectAtomic(settingsPath(), settings);
}

QVariant SettingsStore::getValue(const QString& dottedKey, const QVariant& fallback) const {
    const QStringList parts = dottedKey.split(QLatin1Char('.'), Qt::SkipEmptyParts);
    if (parts.isEmpty()) {
        return fallback;
    }
    QJsonValue cur = loadSettings();
    for (const QString& part : parts) {
        if (!cur.isObject()) {
            return fallback;
        }
        const QJsonObject obj = cur.toObject();
        if (!obj.contains(part)) {
            return fallback;
        }
        cur = obj.value(part);
    }
    return cur.toVariant();
}

bool SettingsStore::setValue(const QString& dottedKey, const QVariant& value) {
    const QStringList parts = dottedKey.split(QLatin1Char('.'), Qt::SkipEmptyParts);
    if (parts.isEmpty()) {
        return false;
    }
    QJsonObject root = loadSettings();
    if (parts.size() == 1) {
        root.insert(parts[0], QJsonValue::fromVariant(value));
        return saveSettings(root);
    }
    if (parts.size() == 2) {
        QJsonObject section = root.value(parts[0]).toObject();
        section.insert(parts[1], QJsonValue::fromVariant(value));
        root.insert(parts[0], section);
        return saveSettings(root);
    }
    return false;
}

QJsonObject SettingsStore::loadTokens() const {
    QJsonObject tokens = defaultTokensFallback();
    const QJsonObject fromDisk = readJsonObjectFile(tokensPath());
    if (!fromDisk.isEmpty()) {
        tokens = mergeObjects(tokens, fromDisk);
    }
    return tokens;
}

YohakuPalette SettingsStore::resolveActivePalette(const QJsonObject& settings) const {
    const QJsonObject appearance = settings.value(QStringLiteral("appearance")).toObject();
    const QString mode = appearance.value(QStringLiteral("themeMode")).toString(QStringLiteral("mineral"));
    const QString paletteKey = (mode == QStringLiteral("moss") || mode == QStringLiteral("dark"))
                                   ? QStringLiteral("moss")
                                   : QStringLiteral("mineral");

    const QJsonObject tokens = loadTokens();
    QJsonObject palObj = tokens.value(QStringLiteral("palettes")).toObject().value(paletteKey).toObject();

    // Optional Matugen wallpaper palette overlay when enabled
    if (appearance.value(QStringLiteral("useWallpaperPalette")).toBool(false)) {
        const QJsonObject matugen = readJsonObjectFile(m_configDir + QStringLiteral("/wallpaper-palette.json"));
        const QJsonObject matMode = matugen.value(paletteKey).toObject();
        if (!matMode.isEmpty()) {
            palObj = mergeObjects(palObj, matMode);
        }
    }

    YohakuPalette pal = YohakuPalette::fromJson(paletteKey, palObj);
    const QString accentOverride = appearance.value(QStringLiteral("accentColor")).toString().trimmed();
    if (!accentOverride.isEmpty()) {
        pal.primary = accentOverride;
    }
    return pal;
}

QString SettingsStore::applyThemeMode(QJsonObject& settings, const QString& mode) {
    const QString norm = (mode == QStringLiteral("moss") || mode == QStringLiteral("dark"))
                             ? QStringLiteral("moss")
                             : QStringLiteral("mineral");
    QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
    app.insert(QStringLiteral("themeMode"), norm);

    const QString curIcon = app.value(QStringLiteral("iconTheme")).toString();
    if (curIcon.isEmpty() || curIcon.startsWith(QStringLiteral("Yohaku-"))) {
        app.insert(QStringLiteral("iconTheme"),
                   norm == QStringLiteral("moss") ? QStringLiteral("Yohaku-Moss") : QStringLiteral("Yohaku-Mineral"));
    }

    const QString curWp = app.value(QStringLiteral("wallpaperPath")).toString();
    if (norm == QStringLiteral("moss")) {
        if (curWp.isEmpty() || curWp.endsWith(QStringLiteral("/mineral-sculptural.svg"))) {
            app.insert(QStringLiteral("wallpaperPath"), QStringLiteral("/usr/share/backgrounds/yohaku/moss-sculptural.svg"));
        } else if (curWp.endsWith(QStringLiteral("/alpine-mist.svg"))) {
            app.insert(QStringLiteral("wallpaperPath"), QStringLiteral("/usr/share/backgrounds/yohaku/emerald-aurora.svg"));
        }
    } else {
        if (curWp.isEmpty() || curWp.endsWith(QStringLiteral("/moss-sculptural.svg"))) {
            app.insert(QStringLiteral("wallpaperPath"), QStringLiteral("/usr/share/backgrounds/yohaku/mineral-sculptural.svg"));
        } else if (curWp.endsWith(QStringLiteral("/emerald-aurora.svg"))) {
            app.insert(QStringLiteral("wallpaperPath"), QStringLiteral("/usr/share/backgrounds/yohaku/alpine-mist.svg"));
        }
    }

    settings.insert(QStringLiteral("appearance"), app);
    return norm;
}

} // namespace yohaku
