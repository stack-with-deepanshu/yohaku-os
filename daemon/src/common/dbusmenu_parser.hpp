#pragma once

#include <QDBusArgument>
#include <QDBusMetaType>
#include <QDBusVariant>
#include <QJsonArray>
#include <QJsonObject>
#include <QList>
#include <QString>
#include <QVariantMap>

namespace yohaku {

struct DBusMenuLayoutItem {
    qint32 id = 0;
    QVariantMap properties;
    QList<QDBusVariant> children;
};

QDBusArgument& operator<<(QDBusArgument& arg, const DBusMenuLayoutItem& item);
const QDBusArgument& operator>>(const QDBusArgument& arg, DBusMenuLayoutItem& item);

/**
 * Helpers for registering com.canonical.dbusmenu meta-types and converting
 * DBusMenu layout trees into JSON payloads consumed by Yohaku Shell's Global Menu.
 */
class DBusMenuParser {
public:
    static void registerMetaTypes();
    static QString stripMnemonic(const QString& label);
    static QString formatShortcut(const QVariant& rawShortcut);
    static QJsonObject itemToJson(const DBusMenuLayoutItem& item, int depth = 0, int maxDepth = 4);
    static QJsonArray rootChildrenToJson(const DBusMenuLayoutItem& root);
    static bool extractLayoutItem(const QVariant& variant, DBusMenuLayoutItem& out);
};

} // namespace yohaku

Q_DECLARE_METATYPE(yohaku::DBusMenuLayoutItem)
