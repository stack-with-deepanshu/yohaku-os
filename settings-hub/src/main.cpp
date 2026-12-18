#include "hub_backend.hpp"

#include <QApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QWindow>
#include <unistd.h>

namespace {

int parseRequestedSection(const QStringList& args) {
    for (int i = 1; i < args.size(); ++i) {
        if ((args.at(i) == QStringLiteral("--section") || args.at(i) == QStringLiteral("--page")) && i + 1 < args.size()) {
            const QString val = args.at(i + 1).trimmed().toLower();
            bool ok = false;
            const int num = val.toInt(&ok);
            if (ok) {
                return qBound(0, num, 12);
            }
            if (val == QStringLiteral("control")) return 0;
            if (val == QStringLiteral("appearance") || val == QStringLiteral("wallpaper") || val == QStringLiteral("theme") || val == QStringLiteral("cursor")) return 1;
            if (val == QStringLiteral("animations") || val == QStringLiteral("blur")) return 2;
            if (val == QStringLiteral("shell") || val == QStringLiteral("dock") || val == QStringLiteral("greeting") || val == QStringLiteral("screenshot")) return 3;
            if (val == QStringLiteral("windowing") || val == QStringLiteral("mango") || val == QStringLiteral("workspaces") || val == QStringLiteral("spaces")) return 4;
            if (val == QStringLiteral("input") || val == QStringLiteral("keyboard") || val == QStringLiteral("trackpad") || val == QStringLiteral("mouse") || val == QStringLiteral("shortcuts")) return 5;
            if (val == QStringLiteral("notifications") || val == QStringLiteral("focus") || val == QStringLiteral("dnd") || val == QStringLiteral("menubar")) return 6;
            if (val == QStringLiteral("network") || val == QStringLiteral("wifi") || val == QStringLiteral("bluetooth") || val == QStringLiteral("vpn") || val == QStringLiteral("wired")) return 7;
            if (val == QStringLiteral("sound") || val == QStringLiteral("audio") || val == QStringLiteral("display") || val == QStringLiteral("displays") || val == QStringLiteral("mic")) return 8;
            if (val == QStringLiteral("privacy") || val == QStringLiteral("security") || val == QStringLiteral("lock")) return 9;
            if (val == QStringLiteral("power") || val == QStringLiteral("battery") || val == QStringLiteral("vault")) return 10;
            if (val == QStringLiteral("general") || val == QStringLiteral("about") || val == QStringLiteral("datetime") || val == QStringLiteral("updates") || val == QStringLiteral("apps") || val == QStringLiteral("startup")) return 11;
            if (val == QStringLiteral("accessibility") || val == QStringLiteral("a11y") || val == QStringLiteral("osk") || val == QStringLiteral("contrast")) return 12;
        }
    }
    return -1;
}

class HubInstanceBridge : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.yohaku.Hub")
public:
    HubInstanceBridge(QQmlApplicationEngine* engine, yohaku::HubBackend* backend, QObject* parent = nullptr)
        : QObject(parent), m_engine(engine), m_backend(backend) {}

public slots:
    Q_SCRIPTABLE void Raise() {
        OpenSection(-1);
    }

    Q_SCRIPTABLE void OpenSection(int section) {
        if (section >= 0 && m_backend) {
            m_backend->setRequestedSection(section);
        }
        if (!m_engine || m_engine->rootObjects().isEmpty()) {
            return;
        }
        if (auto* win = qobject_cast<QWindow*>(m_engine->rootObjects().constFirst())) {
            win->show();
            win->raise();
            win->requestActivate();
        }
    }

private:
    QQmlApplicationEngine* m_engine;
    yohaku::HubBackend* m_backend;
};

} // namespace

#include "main.moc"

int main(int argc, char* argv[]) {
    qputenv("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1");
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("YohakuOS"));
    {
        const yohaku::SettingsStore store;
        const QJsonObject settings = store.loadSettings();
        const yohaku::YohakuPalette pal = store.resolveActivePalette(settings);
        const QString iconTheme = settings.value(QStringLiteral("appearance")).toObject()
                                      .value(QStringLiteral("iconTheme"))
                                      .toString(yohaku::SettingsStore::defaultIconThemeForMode(pal.id));
        QIcon::setThemeName(iconTheme);
        QIcon::setFallbackThemeName(QStringLiteral("Papirus"));
    }

    const QStringList args = app.arguments();
    const QString exeName = QFileInfo(args.first()).fileName().toLower();
    const bool isWelcome = args.contains(QStringLiteral("--welcome")) || exeName.contains(QStringLiteral("welcome"));
    const bool isPicker = args.contains(QStringLiteral("--screencast-picker")) || exeName.contains(QStringLiteral("screencast-picker"));

    if (isPicker) {
        app.setApplicationName(QStringLiteral("yohaku-screencast-picker"));
        app.setApplicationDisplayName(QStringLiteral("Share Screen"));
        app.setDesktopFileName(QStringLiteral("yohaku-screencast-picker"));

        QStringList candidates;
        if (!isatty(STDIN_FILENO)) {
            QFile inFile;
            if (inFile.open(STDIN_FILENO, QIODevice::ReadOnly)) {
                const QString raw = QString::fromUtf8(inFile.readAll());
                for (const QString& ln : raw.split(QLatin1Char('\n'))) {
                    const QString trimmed = ln.trimmed();
                    if (!trimmed.isEmpty()) {
                        candidates.append(trimmed);
                    }
                }
            }
        }

        QQuickStyle::setStyle(QStringLiteral("Basic"));
        yohaku::HubBackend backend;
        backend.setPickerCandidates(candidates);
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty(QStringLiteral("hub"), &backend);
        engine.load(QUrl(QStringLiteral("qrc:/qml/ScreenCastPicker.qml")));
        if (engine.rootObjects().isEmpty()) {
            return 1;
        }
        const int rc = app.exec();
        return backend.pickerDone() ? rc : 1;
    }

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (isWelcome) {
        app.setApplicationName(QStringLiteral("yohaku-welcome"));
        app.setApplicationDisplayName(QStringLiteral("Welcome to YohakuOS"));
        app.setDesktopFileName(QStringLiteral("yohaku-welcome"));

        if (bus.isConnected() && !bus.registerService(QStringLiteral("org.yohaku.Welcome"))) {
            QDBusInterface iface(QStringLiteral("org.yohaku.Welcome"),
                                 QStringLiteral("/Hub"),
                                 QStringLiteral("org.yohaku.Hub"),
                                 bus);
            if (iface.isValid()) {
                iface.call(QStringLiteral("Raise"));
                return 0;
            }
        }

        QQuickStyle::setStyle(QStringLiteral("Basic"));
        yohaku::HubBackend backend;
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty(QStringLiteral("hub"), &backend);
        engine.load(QUrl(QStringLiteral("qrc:/qml/WelcomeWizard.qml")));
        if (engine.rootObjects().isEmpty()) {
            return 1;
        }
        HubInstanceBridge bridge(&engine, &backend);
        if (bus.isConnected()) {
            bus.registerObject(QStringLiteral("/Hub"),
                               &bridge,
                               QDBusConnection::ExportScriptableSlots);
        }
        return app.exec();
    }

    app.setApplicationName(QStringLiteral("yohaku-hub"));
    app.setApplicationDisplayName(QStringLiteral("System Settings"));
    app.setDesktopFileName(QStringLiteral("yohaku-hub"));

    const int sectionReq = parseRequestedSection(args);

    if (bus.isConnected() && !bus.registerService(QStringLiteral("org.yohaku.Hub"))) {
        QDBusInterface iface(QStringLiteral("org.yohaku.Hub"),
                             QStringLiteral("/Hub"),
                             QStringLiteral("org.yohaku.Hub"),
                             bus);
        if (iface.isValid()) {
            if (sectionReq >= 0) {
                iface.call(QStringLiteral("OpenSection"), sectionReq);
            } else {
                iface.call(QStringLiteral("Raise"));
            }
            return 0;
        }
    }

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    yohaku::HubBackend backend;
    if (sectionReq >= 0) {
        backend.setRequestedSection(sectionReq);
    }
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("hub"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));

    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    HubInstanceBridge bridge(&engine, &backend);
    if (bus.isConnected()) {
        bus.registerObject(QStringLiteral("/Hub"),
                           &bridge,
                           QDBusConnection::ExportScriptableSlots);
    }
    return app.exec();
}
