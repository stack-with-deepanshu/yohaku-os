#pragma once

#include <QStylePlugin>

class YohakuStylePlugin : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "yohaku.json")

public:
    explicit YohakuStylePlugin(QObject* parent = nullptr) : QStylePlugin(parent) {}
    QStyle* create(const QString& key) override;
};
