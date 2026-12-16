#pragma once

#include <QDBusContext>
#include <QDBusObjectPath>
#include <QHash>
#include <QObject>
#include <QString>

namespace yohaku {

struct AppMenuEntry {
    QString service;
    QString objectPath;
    quint32 windowId = 0;
    qint64 pid = 0;
};

/**
 * Implements com.canonical.AppMenu.Registrar on the session D-Bus so GTK
 * (appmenu-gtk-module), Qt, LibreOffice, and XWayland applications can export
 * their menu trees to Yohaku Shell.
 */
class AppMenuRegistrar : public QObject, protected QDBusContext {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "com.canonical.AppMenu.Registrar")

public:
    explicit AppMenuRegistrar(QObject* parent = nullptr);

    bool findByWindowId(quint32 windowId, AppMenuEntry& out) const;
    bool findByPid(qint64 pid, AppMenuEntry& out) const;

public slots:
    void RegisterWindow(quint32 windowId, const QDBusObjectPath& menuObjectPath);
    void UnregisterWindow(quint32 windowId);
    QString GetMenuForWindow(quint32 windowId, QDBusObjectPath& menuObjectPath);

signals:
    void WindowRegistered(quint32 windowId, const QString& service, const QDBusObjectPath& menuObjectPath);
    void WindowUnregistered(quint32 windowId);
    void registryChanged();

private slots:
    void onServiceUnregistered(const QString& service);

private:
    qint64 resolveSenderPid(const QString& service) const;
    QHash<quint32, AppMenuEntry> m_byWindowId;
};

} // namespace yohaku
