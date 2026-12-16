#include "appmenu_registrar.hpp"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusServiceWatcher>

namespace yohaku {

AppMenuRegistrar::AppMenuRegistrar(QObject* parent) : QObject(parent) {
    auto* watcher = new QDBusServiceWatcher(this);
    watcher->setConnection(QDBusConnection::sessionBus());
    watcher->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    connect(watcher, &QDBusServiceWatcher::serviceUnregistered,
            this, &AppMenuRegistrar::onServiceUnregistered);
}

qint64 AppMenuRegistrar::resolveSenderPid(const QString& service) const {
    if (service.isEmpty() || !QDBusConnection::sessionBus().isConnected()) {
        return 0;
    }
    const QDBusReply<uint> reply = QDBusConnection::sessionBus().interface()->servicePid(service);
    return reply.isValid() ? static_cast<qint64>(reply.value()) : 0;
}

void AppMenuRegistrar::RegisterWindow(quint32 windowId, const QDBusObjectPath& menuObjectPath) {
    const QString sender = calledFromDBus() ? message().service() : QString();
    if (sender.isEmpty() || menuObjectPath.path().isEmpty()) {
        return;
    }

    AppMenuEntry entry;
    entry.service = sender;
    entry.objectPath = menuObjectPath.path();
    entry.windowId = windowId;
    entry.pid = resolveSenderPid(sender);

    m_byWindowId.insert(windowId, entry);
    emit WindowRegistered(windowId, sender, menuObjectPath);
    emit registryChanged();
}

void AppMenuRegistrar::UnregisterWindow(quint32 windowId) {
    if (m_byWindowId.remove(windowId) > 0) {
        emit WindowUnregistered(windowId);
        emit registryChanged();
    }
}

QString AppMenuRegistrar::GetMenuForWindow(quint32 windowId, QDBusObjectPath& menuObjectPath) {
    const auto it = m_byWindowId.constFind(windowId);
    if (it == m_byWindowId.constEnd()) {
        menuObjectPath = QDBusObjectPath(QStringLiteral("/"));
        return {};
    }
    menuObjectPath = QDBusObjectPath(it->objectPath);
    return it->service;
}

bool AppMenuRegistrar::findByWindowId(quint32 windowId, AppMenuEntry& out) const {
    if (windowId == 0) {
        return false;
    }
    const auto it = m_byWindowId.constFind(windowId);
    if (it == m_byWindowId.constEnd()) {
        return false;
    }
    out = it.value();
    return true;
}

bool AppMenuRegistrar::findByPid(qint64 pid, AppMenuEntry& out) const {
    if (pid <= 0) {
        return false;
    }
    for (auto it = m_byWindowId.constBegin(); it != m_byWindowId.constEnd(); ++it) {
        if (it.value().pid == pid) {
            out = it.value();
            return true;
        }
    }
    return false;
}

void AppMenuRegistrar::onServiceUnregistered(const QString& service) {
    QList<quint32> toRemove;
    for (auto it = m_byWindowId.constBegin(); it != m_byWindowId.constEnd(); ++it) {
        if (it.value().service == service) {
            toRemove.append(it.key());
        }
    }
    if (!toRemove.isEmpty()) {
        for (quint32 wid : toRemove) {
            m_byWindowId.remove(wid);
            emit WindowUnregistered(wid);
        }
        emit registryChanged();
    }
}

} // namespace yohaku
