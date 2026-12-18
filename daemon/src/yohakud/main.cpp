#include "appmenu_registrar.hpp"
#include "yohaku_daemon.hpp"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusVirtualObject>
#include <QDebug>
#include <QProcess>
#include <QStandardPaths>
#include <QUrl>

namespace {

// Intercepts org.gnome.NautilusPreviewer so pressing Spacebar in GNOME Files
// opens YohakuOS Quick Look even when gnome-sushi is absent or incompatible.
class NautilusPreviewerProxy final : public QDBusVirtualObject {
public:
    using QDBusVirtualObject::QDBusVirtualObject;

    QString introspect(const QString& /*path*/) const override {
        return QStringLiteral(
            "<interface name=\"org.gnome.NautilusPreviewer\">\n"
            "  <method name=\"ShowFile\">\n"
            "    <arg name=\"FileUri\" type=\"s\" direction=\"in\"/>\n"
            "    <arg name=\"ParentXid\" type=\"i\" direction=\"in\"/>\n"
            "    <arg name=\"CloseIfShown\" type=\"b\" direction=\"in\"/>\n"
            "  </method>\n"
            "  <method name=\"Close\"/>\n"
            "</interface>\n");
    }

    bool handleMessage(const QDBusMessage& message, const QDBusConnection& connection) override {
        const QString member = message.member();
        if (member == QStringLiteral("ShowFile")) {
            const QVariantList args = message.arguments();
            QString uriOrPath = !args.isEmpty() ? args.at(0).toString().trimmed() : QString();
            const QUrl url(uriOrPath);
            if (url.isLocalFile()) {
                uriOrPath = url.toLocalFile();
            } else if (uriOrPath.startsWith(QStringLiteral("file://"))) {
                uriOrPath = QUrl::fromPercentEncoding(uriOrPath.mid(7).toUtf8());
            }
            const bool toggleFlag = (args.size() >= 3) ? args.at(2).toBool() : true;
            if (!uriOrPath.isEmpty()) {
                const QString previewBin = QStandardPaths::findExecutable(QStringLiteral("yohaku-preview"));
                QStringList launchArgs;
                if (toggleFlag) {
                    launchArgs << QStringLiteral("--toggle");
                }
                launchArgs << uriOrPath;
                if (!previewBin.isEmpty()) {
                    QProcess::startDetached(previewBin, launchArgs);
                } else {
                    QStringList cliArgs{QStringLiteral("preview")};
                    cliArgs.append(launchArgs);
                    QProcess::startDetached(QStringLiteral("yohaku"), cliArgs);
                }
            }
            if (message.isReplyRequired()) {
                connection.send(message.createReply());
            }
            return true;
        }
        if (member == QStringLiteral("Close")) {
            QDBusInterface iface(QStringLiteral("org.yohaku.Preview"),
                                 QStringLiteral("/Hub"),
                                 QStringLiteral("org.yohaku.Hub"),
                                 connection);
            if (iface.isValid()) {
                iface.asyncCall(QStringLiteral("Close"));
            }
            if (message.isReplyRequired()) {
                connection.send(message.createReply());
            }
            return true;
        }
        return false;
    }
};

} // namespace

int main(int argc, char* argv[]) {
    QCoreApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("yohakud"));
    app.setOrganizationName(QStringLiteral("YohakuOS"));
    app.setApplicationVersion(QStringLiteral("1.7.0"));

    auto* registrar = new yohaku::AppMenuRegistrar(&app);
    auto* daemon = new yohaku::YohakuDaemon(registrar, &app);
    auto* previewer = new NautilusPreviewerProxy(&app);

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

        if (bus.registerService(QStringLiteral("org.gnome.NautilusPreviewer"))) {
            bus.registerVirtualObject(QStringLiteral("/org/gnome/NautilusPreviewer"), previewer);
        }
    }

    daemon->start();
    return app.exec();
}
