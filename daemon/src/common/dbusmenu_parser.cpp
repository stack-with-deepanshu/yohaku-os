#include "dbusmenu_parser.hpp"

namespace yohaku {

QDBusArgument& operator<<(QDBusArgument& arg, const DBusMenuLayoutItem& item) {
    arg.beginStructure();
    arg << item.id << item.properties;
    arg.beginArray(qMetaTypeId<QDBusVariant>());
    for (const auto& child : item.children) {
        arg << child;
    }
    arg.endArray();
    arg.endStructure();
    return arg;
}

const QDBusArgument& operator>>(const QDBusArgument& arg, DBusMenuLayoutItem& item) {
    arg.beginStructure();
    arg >> item.id >> item.properties;
    arg.beginArray();
    item.children.clear();
    while (!arg.atEnd()) {
        QDBusVariant childVar;
        arg >> childVar;
        item.children.append(childVar);
    }
    arg.endArray();
    arg.endStructure();
    return arg;
}

void DBusMenuParser::registerMetaTypes() {
    static bool registered = false;
    if (!registered) {
        qDBusRegisterMetaType<DBusMenuLayoutItem>();
        registered = true;
    }
}

QString DBusMenuParser::stripMnemonic(const QString& label) {
    QString out;
    out.reserve(label.size());
    for (int i = 0; i < label.size(); ++i) {
        const QChar ch = label.at(i);
        if (ch == QLatin1Char('_') || ch == QLatin1Char('&')) {
            if (i + 1 < label.size() && label.at(i + 1) == ch) {
                out.append(ch);
                ++i;
            }
            continue;
        }
        out.append(ch);
    }
    return out;
}

QString DBusMenuParser::formatShortcut(const QVariant& rawShortcut) {
    if (!rawShortcut.isValid()) {
        return {};
    }
    QStringList seqs;
    const QVariantList outer = rawShortcut.toList();
    for (const QVariant& entry : outer) {
        const QStringList parts = entry.toStringList();
        if (!parts.isEmpty()) {
            seqs.append(parts.join(QLatin1Char('+')));
        }
    }
    return seqs.join(QStringLiteral(", "));
}

bool DBusMenuParser::extractLayoutItem(const QVariant& variant, DBusMenuLayoutItem& out) {
    if (!variant.isValid()) {
        return false;
    }
    if (variant.canConvert<DBusMenuLayoutItem>()) {
        out = variant.value<DBusMenuLayoutItem>();
        return true;
    }
    if (variant.userType() == qMetaTypeId<QDBusArgument>()) {
        const auto arg = variant.value<QDBusArgument>();
        arg >> out;
        return true;
    }
    return false;
}

QJsonObject DBusMenuParser::itemToJson(const DBusMenuLayoutItem& item, int depth, int maxDepth) {
    const QString type = item.properties.value(QStringLiteral("type")).toString();
    const QString rawLabel = item.properties.value(QStringLiteral("label")).toString();
    const bool visible = item.properties.value(QStringLiteral("visible"), true).toBool();
    const bool enabled = item.properties.value(QStringLiteral("enabled"), true).toBool();
    const QString toggleType = item.properties.value(QStringLiteral("toggle-type")).toString();
    const int toggleState = item.properties.value(QStringLiteral("toggle-state"), 0).toInt();
    const QString iconName = item.properties.value(QStringLiteral("icon-name")).toString();
    const QString shortcut = formatShortcut(item.properties.value(QStringLiteral("shortcut")));

    QJsonArray childArr;
    if (depth < maxDepth) {
        for (const QDBusVariant& childVar : item.children) {
            DBusMenuLayoutItem childItem;
            if (extractLayoutItem(childVar.variant(), childItem)) {
                const bool childVisible = childItem.properties.value(QStringLiteral("visible"), true).toBool();
                if (childVisible) {
                    childArr.append(itemToJson(childItem, depth + 1, maxDepth));
                }
            }
        }
    }

    return QJsonObject{
        {QStringLiteral("id"), item.id},
        {QStringLiteral("label"), rawLabel},
        {QStringLiteral("cleanLabel"), stripMnemonic(rawLabel)},
        {QStringLiteral("isSeparator"), type == QStringLiteral("separator")},
        {QStringLiteral("enabled"), enabled},
        {QStringLiteral("visible"), visible},
        {QStringLiteral("toggleType"), toggleType},
        {QStringLiteral("toggleState"), toggleState},
        {QStringLiteral("iconName"), iconName},
        {QStringLiteral("shortcut"), shortcut},
        {QStringLiteral("hasChildren"), !childArr.isEmpty() ||
            item.properties.value(QStringLiteral("children-display")).toString() == QStringLiteral("submenu")},
        {QStringLiteral("children"), childArr},
    };
}

QJsonArray DBusMenuParser::rootChildrenToJson(const DBusMenuLayoutItem& root) {
    QJsonArray arr;
    for (const QDBusVariant& childVar : root.children) {
        DBusMenuLayoutItem childItem;
        if (extractLayoutItem(childVar.variant(), childItem)) {
            if (childItem.properties.value(QStringLiteral("visible"), true).toBool()) {
                arr.append(itemToJson(childItem, 1, 4));
            }
        }
    }
    return arr;
}

} // namespace yohaku
