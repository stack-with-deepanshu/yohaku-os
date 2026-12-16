#include "appmenu_registrar.hpp"
#include "yohaku_daemon.hpp"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDebug>

int main(int argc, char* argv[]) {
    QCoreApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("yohakud"));
    app.setOrganizationName(QStringLiteral("YohakuOS"));
    app.setApplicationVersion(QStringLiteral("1.0.0"));

    auto* registrar = new yohaku::AppMenuRegistrar(&app);
    auto* daemon = new yohaku::YohakuDaemon(registrar, &app);

    auto bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        if (!bus.registerService(QStringLiteral("com.canonical.AppMenu.Registrar"))) {
            qWarning() << "com.canonical.AppMenu.Registrar already claimed or failed";
        }
        bus.registerObject(QStringLiteral("/com/canonical/AppMenu/Registrar"),
                           registrar,
                           QDBusConnection::ExportAllSlots | QDBusConnection::ExportAllSignals);

        if (!bus.registerService(QStringLiteral("org.yohaku.Daemon"))) {
            qWarning() << "org.yohaku.Daemon already running on session bus";
        }
        bus.registerObject(QStringLiteral("/org/yohaku/Daemon"),
                           daemon,
                           QDBusConnection::ExportAllSlots | QDBusConnection::ExportAllSignals);
    }

    daemon->start();
    return app.exec();
}
