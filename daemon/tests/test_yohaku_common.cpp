#include "common/dbusmenu_parser.hpp"
#include "common/settings_store.hpp"
#include "common/token_sync.hpp"

#include <QFile>
#include <QJsonDocument>
#include <QTemporaryDir>
#include <QtTest/QtTest>

class TestYohakuCommon : public QObject {
    Q_OBJECT

private slots:
    void testSettingsStoreMergeAndPalette() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        yohaku::SettingsStore store(dir.path() + QStringLiteral("/cfg"), dir.path() + QStringLiteral("/data"));
        const QJsonObject defaults = store.loadSettings();
        QCOMPARE(defaults.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("themeMode")).toString(),
                 QStringLiteral("twilight"));

        QVERIFY(store.setValue(QStringLiteral("appearance.themeMode"), QStringLiteral("sakura")));
        const yohaku::YohakuPalette sakuraPal = store.resolveActivePalette(store.loadSettings());
        QVERIFY(!sakuraPal.isDark);
        QCOMPARE(sakuraPal.primary, QStringLiteral("#B82E6F"));
        QCOMPARE(sakuraPal.surface, QStringLiteral("#FAF7FD"));

        QVERIFY(store.setValue(QStringLiteral("appearance.themeMode"), QStringLiteral("moss")));
        const QJsonObject updated = store.loadSettings();
        const yohaku::YohakuPalette pal = store.resolveActivePalette(updated);
        QVERIFY(pal.isDark);
        QCOMPARE(pal.primary, QStringLiteral("#79DB8D"));
        QCOMPARE(pal.surface, QStringLiteral("#101413"));
    }

    void testTokenSyncGeneratesAllTargets() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        const QString cfg = dir.path() + QStringLiteral("/.config/yohaku");
        const QString home = dir.path();
        yohaku::SettingsStore store(cfg, dir.path() + QStringLiteral("/data"));
        QVERIFY(store.saveSettings(store.loadSettings()));

        const yohaku::TokenSync sync(store, home);
        QVERIFY(sync.applyAll(false));

        QVERIFY(QFile::exists(cfg + QStringLiteral("/shell-tokens.json")));
        QVERIFY(QFile::exists(cfg + QStringLiteral("/qt-palette.json")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/mango/yohaku-theme.conf")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/gtk-3.0/gtk.css")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/gtk-4.0/gtk.css")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/qt6ct/qt6ct.conf")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/foot/yohaku.ini")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/foot/foot.ini")));
        QFile footYohaku(home + QStringLiteral("/.config/foot/yohaku.ini"));
        QVERIFY(footYohaku.open(QIODevice::ReadOnly));
        const QString footText = QString::fromUtf8(footYohaku.readAll());
        QVERIFY(footText.contains(QStringLiteral("[csd]")));
        QVERIFY(footText.contains(QStringLiteral("preferred=server")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/fish/conf.d/yohaku.fish")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/alacritty/yohaku-theme.toml")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/alacritty/alacritty.toml")));
        QFile alacrittyCfg(home + QStringLiteral("/.config/alacritty/yohaku-theme.toml"));
        QVERIFY(alacrittyCfg.open(QIODevice::ReadOnly));
        QVERIFY(QString::fromUtf8(alacrittyCfg.readAll()).contains(QStringLiteral("#C48BFF")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/fastfetch/config.jsonc")));
        QVERIFY(QFile::exists(home + QStringLiteral("/.config/xdg-desktop-portal-wlr/config")));

        QFile ffCfg(home + QStringLiteral("/.config/fastfetch/config.jsonc"));
        QVERIFY(ffCfg.open(QIODevice::ReadOnly));
        const QString ffText = QString::fromUtf8(ffCfg.readAll());
        QVERIFY(ffText.contains(QStringLiteral("YohakuOS 1.8")));
        QVERIFY(ffText.contains(QStringLiteral("#C48BFF")));

        QFile portalCfg(home + QStringLiteral("/.config/xdg-desktop-portal-wlr/config"));
        QVERIFY(portalCfg.open(QIODevice::ReadOnly));
        QVERIFY(QString::fromUtf8(portalCfg.readAll()).contains(QStringLiteral("chooser_cmd=yohaku-screencast-picker")));

        QFile gtk3Css(home + QStringLiteral("/.config/gtk-3.0/gtk.css"));
        QVERIFY(gtk3Css.open(QIODevice::ReadOnly));
        const QString css3Text = QString::fromUtf8(gtk3Css.readAll());
        QVERIFY(!css3Text.contains(QStringLiteral("-gtk-icon-size")));
        QVERIFY(css3Text.contains(QStringLiteral("-gtk-icon-transform: scale(0.75)")));

        QFile gtkCss(home + QStringLiteral("/.config/gtk-4.0/gtk.css"));
        QVERIFY(gtkCss.open(QIODevice::ReadOnly));
        const QString cssText = QString::fromUtf8(gtkCss.readAll());
        QVERIFY(cssText.contains(QStringLiteral("scale slider")));
        QVERIFY(cssText.contains(QStringLiteral("#C48BFF")));
        QVERIFY(cssText.contains(QStringLiteral("windowcontrols > button.minimize")));
        QVERIFY(cssText.contains(QStringLiteral("margin: 8px 3px;")));
        QVERIFY(cssText.contains(QStringLiteral("-gtk-icon-size: 10px;")));
        QVERIFY(cssText.contains(QStringLiteral("#F43F5E")));

        QFile mangoTheme(home + QStringLiteral("/.config/mango/yohaku-theme.conf"));
        QVERIFY(mangoTheme.open(QIODevice::ReadOnly));
        const QString mangoText = QString::fromUtf8(mangoTheme.readAll());
        QVERIFY(mangoText.contains(QStringLiteral("tag_num=1")));
        QVERIFY(mangoText.contains(QStringLiteral("overview_gap_inner=8")));
        QVERIFY(mangoText.contains(QStringLiteral("sloppy_focus=0")));
        QVERIFY(mangoText.contains(QStringLiteral("always_show_group_bar=1")));
        QVERIFY(mangoText.contains(QStringLiteral("floating_titlebar=1")));
        QVERIFY(mangoText.contains(QStringLiteral("group_bar_button_size=18")));
        QVERIFY(mangoText.contains(QStringLiteral("group_bar_decorate_border_width=0")));
        QVERIFY(mangoText.contains(QStringLiteral("enable_border_resize=1")));
        QVERIFY(mangoText.contains(QStringLiteral("numlock_on=1")));
        QVERIFY(mangoText.contains(QStringLiteral("tap_and_drag=1")));
        QVERIFY(mangoText.contains(QStringLiteral("trackpad_disable_while_typing=1")));
        QVERIFY(mangoText.contains(QStringLiteral("mouse_natural_scrolling=0")));
        QVERIFY(mangoText.contains(QStringLiteral("axis_scroll_factor=1.00")));
        QVERIFY(mangoText.contains(QStringLiteral("enable_hotarea=1")));
        QVERIFY(mangoText.contains(QStringLiteral("cursor_size=24")));
        QVERIFY(mangoText.contains(QStringLiteral("blur_params_num_passes=")));

        QFile shellTokens(cfg + QStringLiteral("/shell-tokens.json"));
        QVERIFY(shellTokens.open(QIODevice::ReadOnly));
        const QString tokText = QString::fromUtf8(shellTokens.readAll());
        QVERIFY(tokText.contains(QStringLiteral("effectiveGraphicsProfile")));
        QVERIFY(tokText.contains(QStringLiteral("iconsDir")));

        QVERIFY(store.setValue(QStringLiteral("appearance.graphicsProfile"), QStringLiteral("igpu")));
        QVERIFY(sync.applyAll(false));
        QFile igpuMango(home + QStringLiteral("/.config/mango/yohaku-theme.conf"));
        QVERIFY(igpuMango.open(QIODevice::ReadOnly));
        const QString igpuText = QString::fromUtf8(igpuMango.readAll());
        QVERIFY(igpuText.contains(QStringLiteral("blur_optimized=1")));
        QVERIFY(igpuText.contains(QStringLiteral("blur_params_num_passes=2")));
        QVERIFY(igpuText.contains(QStringLiteral("blur_params_radius=6")));

        QVERIFY(store.setValue(QStringLiteral("appearance.graphicsProfile"), QStringLiteral("ultra")));
        QVERIFY(store.setValue(QStringLiteral("shell.workspaceCount"), 4));
        QVERIFY(sync.applyAll(false));
        QFile ultraMango(home + QStringLiteral("/.config/mango/yohaku-theme.conf"));
        QVERIFY(ultraMango.open(QIODevice::ReadOnly));
        const QString ultraText = QString::fromUtf8(ultraMango.readAll());
        QVERIFY(ultraText.contains(QStringLiteral("blur_optimized=0")));
        QVERIFY(ultraText.contains(QStringLiteral("blur_params_num_passes=3")));
        QVERIFY(ultraText.contains(QStringLiteral("blur_params_radius=8")));
        QVERIFY(ultraText.contains(QStringLiteral("tag_num=4")));

        // Verify legacy config.conf migration strips old titlebar/rule/gesture lines cleanly and adds v1.7.0 rules
        QFile oldCfg(home + QStringLiteral("/.config/mango/config.conf"));
        QVERIFY(oldCfg.open(QIODevice::WriteOnly));
        oldCfg.write("always_show_group_bar=0\nfloating_titlebar=0\ntag_num=6\ngesturebind=none,up,3,togglemaximizescreen\ngesturebind=none,down,3,togglefloating\nwindow_rule=app_id:^(foot|footclient)$,allow_csd:1\nbind=SUPER+SHIFT,s,spawn,yohaku screenshot\nsource_optional=~/.config/mango/yohaku-theme.conf\n");
        oldCfg.close();
        QVERIFY(sync.applyAll(false));
        QFile newCfg(home + QStringLiteral("/.config/mango/config.conf"));
        QVERIFY(newCfg.open(QIODevice::ReadOnly));
        const QString migratedCfg = QString::fromUtf8(newCfg.readAll());
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-config-v1.8.0")));
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-installer")));
        QVERIFY(migratedCfg.contains(QStringLiteral("Alacritty|alacritty")));
        QVERIFY(!migratedCfg.contains(QStringLiteral("togglemaximizescreen")));
        QVERIFY(!migratedCfg.contains(QStringLiteral("gesturebind=none,down,3,togglefloating")));
        QVERIFY(migratedCfg.contains(QStringLiteral("tag_num=1")));
        QVERIFY(migratedCfg.contains(QStringLiteral("gesturebind=none,up,3,spawn,yohaku mission")));
        QVERIFY(migratedCfg.contains(QStringLiteral("gesturebind=none,down,3,spawn,yohaku expose")));
        QVERIFY(migratedCfg.contains(QStringLiteral("bind=SUPER,v,spawn,yohaku clipboard")));
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-notes")));
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-preview")));
        QVERIFY(migratedCfg.contains(QStringLiteral("layer_name:yohaku-dismiss")));
        QVERIFY(migratedCfg.contains(QStringLiteral("always_show_group_bar=1")));
        QVERIFY(migratedCfg.contains(QStringLiteral("floating_titlebar=1")));
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-hub")));
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-welcome")));
        QVERIFY(migratedCfg.contains(QStringLiteral("yohaku-screencast-picker")));
        QVERIFY(migratedCfg.contains(QStringLiteral("NautilusPreviewer|sushi")));
        QVERIFY(migratedCfg.contains(QStringLiteral("app_id:^(foot|footclient|Alacritty|alacritty)$,allow_csd:0")));
        QVERIFY(migratedCfg.contains(QStringLiteral("firefox.*")));
        QVERIFY(migratedCfg.contains(QStringLiteral("bind=NONE,XF86AudioRaiseVolume,spawn,yohaku osd vol-up")));
        QVERIFY(migratedCfg.contains(QStringLiteral("bind=NONE,XF86MonBrightnessUp,spawn,yohaku osd bright-up")));
        QCOMPARE(migratedCfg.count(QStringLiteral("bind=SUPER+SHIFT,s,spawn,yohaku screenshot")), 1);

        // Verify ~/Applications folder symlink sync & Files bookmark
        QTemporaryDir mockApps;
        QVERIFY(mockApps.isValid());
        QFile visApp(mockApps.path() + QStringLiteral("/org.test.DemoApp.desktop"));
        QVERIFY(visApp.open(QIODevice::WriteOnly));
        visApp.write("[Desktop Entry]\nType=Application\nName=Demo Note\nExec=demo-note\n");
        visApp.close();
        QFile hidApp(mockApps.path() + QStringLiteral("/hidden.desktop"));
        QVERIFY(hidApp.open(QIODevice::WriteOnly));
        hidApp.write("[Desktop Entry]\nType=Application\nName=Hidden Tool\nNoDisplay=true\nExec=hidden\n");
        hidApp.close();
        const QString isolatedHome = dir.path() + QStringLiteral("/isolated-home");
        const QString isolatedCfg = isolatedHome + QStringLiteral("/.config");
        QVERIFY(yohaku::TokenSync::syncApplicationsFolder(isolatedHome, isolatedCfg, {mockApps.path()}));
        QVERIFY(QFileInfo(isolatedHome + QStringLiteral("/Applications/Demo Note.desktop")).isSymLink());
        QVERIFY(!QFileInfo::exists(isolatedHome + QStringLiteral("/Applications/Hidden Tool.desktop")));
        QFile bmFile(isolatedCfg + QStringLiteral("/gtk-3.0/bookmarks"));
        QVERIFY(bmFile.open(QIODevice::ReadOnly));
        QVERIFY(QString::fromUtf8(bmFile.readAll()).contains(QStringLiteral("/Applications Applications")));
    }

    void testIdleArgsAndCustomShortcutsAndHighContrast() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString cfg = dir.path() + QStringLiteral("/.config/yohaku");
        yohaku::SettingsStore store(cfg, dir.path() + QStringLiteral("/data"));

        QJsonObject settings = yohaku::SettingsStore::defaultSettingsFallback();
        const QStringList defArgs = yohaku::TokenSync::buildSwayidleArgs(settings);
        QCOMPARE(defArgs, (QStringList{QStringLiteral("-w"),
                                       QStringLiteral("timeout"), QStringLiteral("300"), QStringLiteral("yohaku lock"),
                                       QStringLiteral("before-sleep"), QStringLiteral("yohaku lock")}));

        QJsonObject pwr = settings.value(QStringLiteral("power")).toObject();
        pwr.insert(QStringLiteral("screenLockTimeoutSec"), 0);
        pwr.insert(QStringLiteral("autoSuspendSec"), 0);
        pwr.insert(QStringLiteral("lockOnSuspend"), false);
        settings.insert(QStringLiteral("power"), pwr);
        QVERIFY(yohaku::TokenSync::buildSwayidleArgs(settings).isEmpty());

        QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
        app.insert(QStringLiteral("highContrast"), true);
        settings.insert(QStringLiteral("appearance"), app);

        QJsonObject win = settings.value(QStringLiteral("windowing")).toObject();
        win.insert(QStringLiteral("borderWidth"), 1);
        win.insert(QStringLiteral("customShortcuts"), QJsonArray{
            QJsonObject{
                {QStringLiteral("mods"), QStringLiteral("SUPER")},
                {QStringLiteral("key"), QStringLiteral("b")},
                {QStringLiteral("action"), QStringLiteral("firefox")},
                {QStringLiteral("label"), QStringLiteral("Browser")}
            }
        });
        settings.insert(QStringLiteral("windowing"), win);
        settings.insert(QStringLiteral("displays"), QJsonObject{
            {QStringLiteral("eDP-1"), QJsonObject{
                {QStringLiteral("width"), 1920},
                {QStringLiteral("height"), 1080},
                {QStringLiteral("refresh"), 59.977},
                {QStringLiteral("scale"), 1.25},
                {QStringLiteral("transform"), QStringLiteral("90")},
                {QStringLiteral("posX"), 0},
                {QStringLiteral("posY"), 0},
                {QStringLiteral("adaptiveSync"), QStringLiteral("enabled")}
            }}
        });
        QVERIFY(store.saveSettings(settings));

        const yohaku::TokenSync sync(store, dir.path());
        QVERIFY(sync.applyAll(false));

        QFile mangoTheme(dir.path() + QStringLiteral("/.config/mango/yohaku-theme.conf"));
        QVERIFY(mangoTheme.open(QIODevice::ReadOnly));
        const QString themeText = QString::fromUtf8(mangoTheme.readAll());
        QVERIFY(themeText.contains(QStringLiteral("border_px=3")));
        QVERIFY(themeText.contains(QStringLiteral("bind=SUPER,b,spawn,firefox")));
        QVERIFY(themeText.contains(QStringLiteral("monitor_rule=name:eDP-1,width:1920,height:1080,refresh:59.977,scale:1.25,x:0,y:0,rr:1,vrr:1")));
    }

    void testDBusMenuMnemonicAndHexConversion() {
        QCOMPARE(yohaku::DBusMenuParser::stripMnemonic(QStringLiteral("_File")), QStringLiteral("File"));
        QCOMPARE(yohaku::DBusMenuParser::stripMnemonic(QStringLiteral("&Edit")), QStringLiteral("Edit"));
        QCOMPARE(yohaku::DBusMenuParser::stripMnemonic(QStringLiteral("Save && Exit")), QStringLiteral("Save & Exit"));
        QCOMPARE(yohaku::TokenSync::toHexRgbaMango(QStringLiteral("#00652C")), QStringLiteral("0x00652Cff"));
        QCOMPARE(yohaku::TokenSync::toHexRgbaMango(QStringLiteral("#00652C"), QStringLiteral("44")), QStringLiteral("0x00652C44"));
    }

    void testApplyThemeModeSwapsDefaultWallpaper() {
        QJsonObject settings = yohaku::SettingsStore::defaultSettingsFallback();
        QCOMPARE(yohaku::SettingsStore::applyThemeMode(settings, QStringLiteral("sakura")), QStringLiteral("sakura"));
        QCOMPARE(settings.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("wallpaperPath")).toString(),
                 QStringLiteral("/usr/share/backgrounds/yohaku/yohaku-sakura-dawn.png"));
        QCOMPARE(settings.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("iconTheme")).toString(),
                 QStringLiteral("Yohaku-Sakura"));

        QCOMPARE(yohaku::SettingsStore::applyThemeMode(settings, QStringLiteral("twilight")), QStringLiteral("twilight"));
        QCOMPARE(settings.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("wallpaperPath")).toString(),
                 QStringLiteral("/usr/share/backgrounds/yohaku/yohaku-fuji-dusk.png"));

        QCOMPARE(yohaku::SettingsStore::applyThemeMode(settings, QStringLiteral("moss")), QStringLiteral("moss"));
        QCOMPARE(settings.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("wallpaperPath")).toString(),
                 QStringLiteral("/usr/share/backgrounds/yohaku/moss-sculptural.svg"));
        QCOMPARE(settings.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("iconTheme")).toString(),
                 QStringLiteral("Yohaku-Moss"));

        QCOMPARE(yohaku::SettingsStore::matchedThemeForWallpaper(QStringLiteral("/usr/share/backgrounds/yohaku/yohaku-dusk-waves.png")),
                 QStringLiteral("twilight"));
        QCOMPARE(yohaku::SettingsStore::matchedThemeForWallpaper(QStringLiteral("/usr/share/backgrounds/yohaku/yohaku-sakura-dawn.png")),
                 QStringLiteral("sakura"));

        // Verify v1 -> v2 mouse-first migration updates legacy v1 settings without overwriting v2 explicit choices
        QTemporaryDir migDir;
        QVERIFY(migDir.isValid());
        const QString migCfg = migDir.path() + QStringLiteral("/cfg");
        QDir().mkpath(migCfg);
        QFile v1File(migCfg + QStringLiteral("/settings.json"));
        QVERIFY(v1File.open(QIODevice::WriteOnly));
        v1File.write("{\"version\":1,\"windowing\":{\"sloppyFocus\":true,\"workspaceMode\":\"hybrid\"}}");
        v1File.close();
        yohaku::SettingsStore migStore(migCfg, migDir.path() + QStringLiteral("/data"));
        const QJsonObject migrated = migStore.loadSettings();
        QCOMPARE(migrated.value(QStringLiteral("version")).toInt(), 4);
        QCOMPARE(migrated.value(QStringLiteral("windowing")).toObject().value(QStringLiteral("sloppyFocus")).toBool(), false);
        QCOMPARE(migrated.value(QStringLiteral("windowing")).toObject().value(QStringLiteral("workspaceMode")).toString(), QStringLiteral("float"));
        QCOMPARE(migrated.value(QStringLiteral("windowing")).toObject().value(QStringLiteral("alwaysShowTitlebars")).toBool(), true);
        QVERIFY(migStore.setValue(QStringLiteral("windowing.sloppyFocus"), true));
        QCOMPARE(migStore.loadSettings().value(QStringLiteral("windowing")).toObject().value(QStringLiteral("sloppyFocus")).toBool(), true);

        // Preserve user-chosen custom wallpaper across mode toggles
        QJsonObject app = settings.value(QStringLiteral("appearance")).toObject();
        app.insert(QStringLiteral("wallpaperPath"), QStringLiteral("/home/user/custom.png"));
        settings.insert(QStringLiteral("appearance"), app);
        yohaku::SettingsStore::applyThemeMode(settings, QStringLiteral("mineral"));
        QCOMPARE(settings.value(QStringLiteral("appearance")).toObject().value(QStringLiteral("wallpaperPath")).toString(),
                 QStringLiteral("/home/user/custom.png"));
    }
};

QTEST_GUILESS_MAIN(TestYohakuCommon)
#include "test_yohaku_common.moc"
