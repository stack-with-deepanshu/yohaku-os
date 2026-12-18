#include "yohaku_proxy_style.hpp"

#include <QApplication>
#include <QFont>
#include <QIcon>
#include <QPainter>
#include <QPainterPath>
#include <QPalette>
#include <QStyleFactory>
#include <QStyleOption>
#include <QStyleOptionButton>
#include <QStyleOptionProgressBar>
#include <QStyleOptionSlider>
#include <algorithm>

YohakuProxyStyle::YohakuProxyStyle()
    : QProxyStyle(QStyleFactory::create(QStringLiteral("fusion"))) {}

yohaku::YohakuPalette YohakuProxyStyle::loadCurrentPalette() const {
    const yohaku::SettingsStore store;
    const QJsonObject settings = store.loadSettings();
    return store.resolveActivePalette(settings);
}

void YohakuProxyStyle::polish(QPalette& palette) {
    const yohaku::YohakuPalette p = loadCurrentPalette();

    palette.setColor(QPalette::Window, QColor(p.background));
    palette.setColor(QPalette::WindowText, QColor(p.onSurface));
    palette.setColor(QPalette::Base, QColor(p.surfaceLowest));
    palette.setColor(QPalette::AlternateBase, QColor(p.surfaceLow));
    palette.setColor(QPalette::ToolTipBase, QColor(p.inverseSurface));
    palette.setColor(QPalette::ToolTipText, QColor(p.inverseOnSurface));
    palette.setColor(QPalette::Text, QColor(p.onSurface));
    palette.setColor(QPalette::Button, QColor(p.surfaceContainer));
    palette.setColor(QPalette::ButtonText, QColor(p.onSurface));
    palette.setColor(QPalette::BrightText, QColor(p.onPrimary));
    palette.setColor(QPalette::Highlight, QColor(p.primary));
    palette.setColor(QPalette::HighlightedText, QColor(p.onPrimary));
    palette.setColor(QPalette::Link, QColor(p.primary));
    palette.setColor(QPalette::Mid, QColor(p.outlineVariant));
    palette.setColor(QPalette::Dark, QColor(p.outline));
    palette.setColor(QPalette::PlaceholderText, QColor(p.onSurfaceVariant));
}

void YohakuProxyStyle::polish(QApplication* app) {
    QProxyStyle::polish(app);
    if (!app) {
        return;
    }
    const yohaku::SettingsStore store;
    const QJsonObject settings = store.loadSettings();
    const QJsonObject appearance = settings.value(QStringLiteral("appearance")).toObject();
    const yohaku::YohakuPalette p = store.resolveActivePalette(settings);

    const QString uiFont = appearance.value(QStringLiteral("fontUi")).toString(QStringLiteral("Sora"));
    const int fontSize = appearance.value(QStringLiteral("fontSize")).toInt(10);
    app->setFont(QFont(uiFont, fontSize));

    const QString iconTheme = appearance.value(QStringLiteral("iconTheme")).toString(
        yohaku::SettingsStore::defaultIconThemeForMode(p.id));
    QIcon::setThemeName(iconTheme);
    QIcon::setFallbackThemeName(QStringLiteral("Papirus"));
}

int YohakuProxyStyle::pixelMetric(PixelMetric metric,
                                const QStyleOption* option,
                                const QWidget* widget) const {
    switch (metric) {
    case PM_SliderThickness:
        return 22;
    case PM_SliderControlThickness:
        return 20;
    case PM_SliderLength:
        return 20;
    case PM_ScrollBarExtent:
        return 10;
    case PM_IndicatorWidth:
    case PM_IndicatorHeight:
        return 18;
    case PM_ExclusiveIndicatorWidth:
    case PM_ExclusiveIndicatorHeight:
        return 18;
    case PM_ButtonMargin:
        return 8;
    default:
        return QProxyStyle::pixelMetric(metric, option, widget);
    }
}

void YohakuProxyStyle::drawComplexControl(ComplexControl control,
                                        const QStyleOptionComplex* option,
                                        QPainter* painter,
                                        const QWidget* widget) const {
    if (control == CC_Slider) {
        const auto* slider = qstyleoption_cast<const QStyleOptionSlider*>(option);
        if (!slider) {
            QProxyStyle::drawComplexControl(control, option, painter, widget);
            return;
        }
        const yohaku::YohakuPalette p = loadCurrentPalette();
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, true);

        const QRect r = slider->rect;
        const bool horizontal = (slider->orientation == Qt::Horizontal);
        const int span = std::max(1, slider->maximum - slider->minimum);
        const qreal ratio = static_cast<qreal>(slider->sliderPosition - slider->minimum) / span;
        const qreal effRatio = slider->upsideDown ? (1.0 - ratio) : ratio;

        if (horizontal) {
            const int trackH = 6;
            const int trackY = r.center().y() - trackH / 2;
            const int pad = 10;
            const QRectF trackRect(r.left() + pad, trackY, std::max(4, r.width() - 2 * pad), trackH);

            painter->setPen(Qt::NoPen);
            painter->setBrush(QColor(p.surfaceHighest));
            painter->drawRoundedRect(trackRect, 3.0, 3.0);

            const qreal fillW = trackRect.width() * std::clamp(effRatio, 0.0, 1.0);
            const QRectF fillRect(trackRect.left(), trackRect.top(), fillW, trackH);
            painter->setBrush(QColor(p.primary));
            painter->drawRoundedRect(fillRect, 3.0, 3.0);

            const qreal handleX = trackRect.left() + fillW;
            const QPointF center(handleX, r.center().y());
            if (slider->state & State_MouseOver || slider->state & State_HasFocus) {
                QColor halo(p.primary);
                halo.setAlpha(45);
                painter->setBrush(halo);
                painter->drawEllipse(center, 12.0, 12.0);
            }
            painter->setBrush(QColor(p.surfaceLowest));
            painter->setPen(QPen(QColor(p.primary), 2.5));
            painter->drawEllipse(center, 8.0, 8.0);
        } else {
            const int trackW = 6;
            const int trackX = r.center().x() - trackW / 2;
            const int pad = 10;
            const QRectF trackRect(trackX, r.top() + pad, trackW, std::max(4, r.height() - 2 * pad));

            painter->setPen(Qt::NoPen);
            painter->setBrush(QColor(p.surfaceHighest));
            painter->drawRoundedRect(trackRect, 3.0, 3.0);

            const qreal fillH = trackRect.height() * std::clamp(effRatio, 0.0, 1.0);
            const QRectF fillRect(trackRect.left(), trackRect.bottom() - fillH, trackW, fillH);
            painter->setBrush(QColor(p.primary));
            painter->drawRoundedRect(fillRect, 3.0, 3.0);

            const QPointF center(r.center().x(), trackRect.bottom() - fillH);
            painter->setBrush(QColor(p.surfaceLowest));
            painter->setPen(QPen(QColor(p.primary), 2.5));
            painter->drawEllipse(center, 8.0, 8.0);
        }
        painter->restore();
        return;
    }

    if (control == CC_ScrollBar) {
        const auto* sb = qstyleoption_cast<const QStyleOptionSlider*>(option);
        if (!sb) {
            QProxyStyle::drawComplexControl(control, option, painter, widget);
            return;
        }
        const yohaku::YohakuPalette p = loadCurrentPalette();
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, true);
        const QRect sliderRect = subControlRect(CC_ScrollBar, sb, SC_ScrollBarSlider, widget);
        if (sliderRect.isValid()) {
            QColor thumb(p.outline);
            thumb.setAlpha((sb->state & State_MouseOver) ? 180 : 110);
            painter->setPen(Qt::NoPen);
            painter->setBrush(thumb);
            const QRectF inset = QRectF(sliderRect).adjusted(2, 2, -2, -2);
            painter->drawRoundedRect(inset, 4.0, 4.0);
        }
        painter->restore();
        return;
    }

    QProxyStyle::drawComplexControl(control, option, painter, widget);
}

void YohakuProxyStyle::drawControl(ControlElement element,
                                 const QStyleOption* option,
                                 QPainter* painter,
                                 const QWidget* widget) const {
    if (element == CE_PushButton) {
        const auto* btn = qstyleoption_cast<const QStyleOptionButton*>(option);
        if (btn) {
            const yohaku::YohakuPalette p = loadCurrentPalette();
            painter->save();
            painter->setRenderHint(QPainter::Antialiasing, true);

            const bool isPrimary = (btn->features & QStyleOptionButton::DefaultButton) != 0;
            const bool isDown = (btn->state & State_Sunken) != 0;
            const bool isHover = (btn->state & State_MouseOver) != 0;

            QColor bg = isPrimary ? QColor(p.primary) : QColor(p.surfaceContainer);
            if (isHover && !isDown) {
                bg = isPrimary ? QColor(p.primaryContainer) : QColor(p.surfaceHigh);
            } else if (isDown) {
                bg = isPrimary ? QColor(p.primaryContainer) : QColor(p.surfaceHighest);
            }

            const QRectF box = QRectF(btn->rect).adjusted(1, 1, -1, -1);
            painter->setPen(isPrimary ? Qt::NoPen : QPen(QColor(p.outlineVariant), 1.0));
            painter->setBrush(bg);
            painter->drawRoundedRect(box, 10.0, 10.0);

            painter->setPen(isPrimary ? QColor(p.onPrimary) : QColor(p.onSurface));
            painter->drawText(btn->rect, Qt::AlignCenter, btn->text);
            painter->restore();
            return;
        }
    }

    if (element == CE_ProgressBar) {
        const auto* pb = qstyleoption_cast<const QStyleOptionProgressBar*>(option);
        if (pb) {
            const yohaku::YohakuPalette p = loadCurrentPalette();
            painter->save();
            painter->setRenderHint(QPainter::Antialiasing, true);

            const QRectF track(pb->rect.left(), pb->rect.center().y() - 4, pb->rect.width(), 8);
            painter->setPen(Qt::NoPen);
            painter->setBrush(QColor(p.surfaceHighest));
            painter->drawRoundedRect(track, 4.0, 4.0);

            const int span = std::max(1, pb->maximum - pb->minimum);
            const qreal ratio = std::clamp(static_cast<qreal>(pb->progress - pb->minimum) / span, 0.0, 1.0);
            const QRectF fill(track.left(), track.top(), track.width() * ratio, track.height());
            painter->setBrush(QColor(p.primary));
            painter->drawRoundedRect(fill, 4.0, 4.0);
            painter->restore();
            return;
        }
    }

    if (element == CE_CheckBox || element == CE_RadioButton) {
        const auto* btn = qstyleoption_cast<const QStyleOptionButton*>(option);
        if (btn) {
            const yohaku::YohakuPalette p = loadCurrentPalette();
            painter->save();
            painter->setRenderHint(QPainter::Antialiasing, true);

            const bool checked = (btn->state & State_On) != 0;
            const QRect indRect = subElementRect(
                element == CE_CheckBox ? SE_CheckBoxIndicator : SE_RadioButtonIndicator, btn, widget);

            if (element == CE_CheckBox) {
                painter->setBrush(checked ? QColor(p.primary) : QColor(p.surfaceLowest));
                painter->setPen(QPen(checked ? QColor(p.primary) : QColor(p.outline), 1.5));
                painter->drawRoundedRect(QRectF(indRect).adjusted(1, 1, -1, -1), 5.0, 5.0);
                if (checked) {
                    painter->setPen(QPen(QColor(p.onPrimary), 2.0, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
                    QPainterPath check;
                    check.moveTo(indRect.left() + 4.5, indRect.center().y() + 0.5);
                    check.lineTo(indRect.left() + 7.5, indRect.bottom() - 4.5);
                    check.lineTo(indRect.right() - 4.0, indRect.top() + 5.0);
                    painter->drawPath(check);
                }
            } else {
                painter->setBrush(QColor(p.surfaceLowest));
                painter->setPen(QPen(checked ? QColor(p.primary) : QColor(p.outline), checked ? 2.0 : 1.5));
                painter->drawEllipse(QRectF(indRect).adjusted(1, 1, -1, -1));
                if (checked) {
                    painter->setPen(Qt::NoPen);
                    painter->setBrush(QColor(p.primary));
                    painter->drawEllipse(QPointF(indRect.center()), 4.5, 4.5);
                }
            }

            const QRect labelRect = subElementRect(
                element == CE_CheckBox ? SE_CheckBoxContents : SE_RadioButtonContents, btn, widget);
            painter->setPen(QColor(p.onSurface));
            painter->drawText(labelRect, Qt::AlignVCenter | Qt::AlignLeft, btn->text);
            painter->restore();
            return;
        }
    }

    QProxyStyle::drawControl(element, option, painter, widget);
}
