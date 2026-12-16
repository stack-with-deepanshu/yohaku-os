#include "yohaku_style_plugin.hpp"
#include "yohaku_proxy_style.hpp"

QStyle* YohakuStylePlugin::create(const QString& key) {
    if (key.compare(QStringLiteral("yohaku"), Qt::CaseInsensitive) == 0) {
        return new YohakuProxyStyle();
    }
    return nullptr;
}
