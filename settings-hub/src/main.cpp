#include "hub_backend.hpp"

#include <QApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QWindow>

namespace {

class HubInstanceBridge : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.yohaku.Hub")
public:
    explicit HubInstanceBridge(QQmlApplicationEngine* engine, QObject* parent = nullptr)
        : QObject(parent), m_engine(engine) {}

public slots:
    Q_SCRIPTABLE void Raise() {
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
};

} // namespace

#include "main.moc"

int main(int argc, char* argv[]) {
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("yohaku-hub"));
    app.setApplicationDisplayName(QStringLiteral("System Settings"));
    app.setOrganizationName(QStringLiteral("YohakuOS"));
    app.setDesktopFileName(QStringLiteral("yohaku-hub"));

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(QStringLiteral("org.yohaku.Hub"))) {
        QDBusInterface iface(QStringLiteral("org.yohaku.Hub"),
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
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));

    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    HubInstanceBridge bridge(&engine);
    if (bus.isConnected()) {
        bus.registerObject(QStringLiteral("/Hub"),
                           &bridge,
                           QDBusConnection::ExportScriptableSlots);
    }
    return app.exec();
}
