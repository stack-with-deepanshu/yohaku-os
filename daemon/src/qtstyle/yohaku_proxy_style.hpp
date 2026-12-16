#pragma once

#include "common/settings_store.hpp"
#include <QProxyStyle>

/**
 * Custom Qt6 QProxyStyle implementing YohakuOS's Daylight Mineral / Deep Moss
 * micro-details: pill sliders, rounded checkboxes/radios, crisp buttons,
 * thin overlay scrollbars, and unified typography/palettes.
 */
class YohakuProxyStyle : public QProxyStyle {
    Q_OBJECT

public:
    YohakuProxyStyle();

    void polish(QPalette& palette) override;
    void polish(QApplication* app) override;

    int pixelMetric(PixelMetric metric,
                    const QStyleOption* option = nullptr,
                    const QWidget* widget = nullptr) const override;

    void drawComplexControl(ComplexControl control,
                            const QStyleOptionComplex* option,
                            QPainter* painter,
                            const QWidget* widget = nullptr) const override;

    void drawControl(ControlElement element,
                     const QStyleOption* option,
                     QPainter* painter,
                     const QWidget* widget = nullptr) const override;

private:
    yohaku::YohakuPalette loadCurrentPalette() const;
};
