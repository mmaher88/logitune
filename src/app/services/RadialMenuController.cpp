#include "RadialMenuController.h"
#include "interfaces/IDesktopIntegration.h"
#include <QGuiApplication>
#include <QMargins>
#include <QScreen>
#include <QSettings>
#include <QWindow>
#include <algorithm>

#ifdef LOGITUNE_LAYER_SHELL
#include <LayerShellQt/Window>
#endif

namespace logitune {

RadialMenuController::RadialMenuController(IDesktopIntegration *desktop, QObject *parent)
    : QObject(parent), m_desktop(desktop)
{
    m_sizeIndex = std::clamp(QSettings().value(QStringLiteral("ActionRing/size"), 1).toInt(),
                             0, 2);
    if (!m_desktop) return;
    connect(m_desktop, &IDesktopIntegration::actionRingPlacementReady, this,
            [this](int requestId, const QPoint &position, const QRect &screenGeometry,
                   const QPoint &cursorPosition) {
        if (!m_active || requestId != m_requestId) return;
        m_overlayPosition = screenGeometry.topLeft();
        m_screenGeometry = screenGeometry;
        m_cursorPosition = cursorPosition;
        m_hubPosition = position - screenGeometry.topLeft()
            + QPoint(m_requestedExtent / 2, m_requestedExtent / 2);
        if (m_window) {
            m_window->resize(screenGeometry.size());
            if (QScreen *screen = QGuiApplication::screenAt(cursorPosition))
                m_window->setScreen(screen);
#ifdef LOGITUNE_LAYER_SHELL
            if (m_layerShell) {
                if (QScreen *screen = m_window->screen()) {
                    LayerShellQt::Window::get(m_window)->setMargins(QMargins());
                }
            }
#endif
            m_window->setPosition(screenGeometry.topLeft());
        }
        m_visible = true;
        emit changed();
    });
    connect(m_desktop, &IDesktopIntegration::actionRingPlacementFailed, this,
            [this](int requestId) {
        if (m_active && requestId == m_requestId) cancel();
    });
}

qreal RadialMenuController::ringScale() const
{
    static constexpr qreal scales[] = {0.85, 1.0, 1.15};
    return scales[m_sizeIndex];
}

void RadialMenuController::setSizeIndex(int index)
{
    if (index < 0 || index > 2 || index == m_sizeIndex) return;
    m_sizeIndex = index;
    QSettings().setValue(QStringLiteral("ActionRing/size"), index);
    emit sizeChanged();
}

QVariantList RadialMenuController::items() const
{
    const auto toVariant = [](const RadialMenuItem &item) {
        QVariantList children;
        children.reserve(item.children.size());
        for (const RadialMenuItem &child : item.children) {
            children.push_back(QVariantMap{
                {QStringLiteral("label"), child.label},
                {QStringLiteral("action"), child.action.serialize()},
                {QStringLiteral("adjustment"), child.adjustment},
            });
        }
        return QVariantMap{{QStringLiteral("label"), item.label},
                           {QStringLiteral("action"), item.action.serialize()},
                           {QStringLiteral("children"), children},
                           {QStringLiteral("adjustment"), item.adjustment}};
    };
    QVariantList result;
    result.reserve(m_config.items.size());
    for (const RadialMenuItem &item : m_config.items)
        result.push_back(toVariant(item));
    return result;
}

void RadialMenuController::begin(const RadialMenuConfig &config)
{
    close(false);
    if (!m_desktop || !m_desktop->supportsActionRing() || !config.isValid()) return;
    m_config = config;
    m_hoveredIndex = -2;
    m_hoveredChildIndex = -1;
    m_adjustmentIndex = -1;
    m_adjustmentChildIndex = -1;
    m_adjustmentSteps = 0;
    m_active = true;
    emit itemsChanged();
    ++m_requestId;
    m_requestedExtent = qRound(kOverlaySize * ringScale());
    const QPoint anchor(m_requestedExtent / 2, m_requestedExtent / 2);
    m_desktop->requestActionRingPlacement(
        m_requestId, QSize(m_requestedExtent, m_requestedExtent), anchor);
}

void RadialMenuController::setHoveredTarget(int index, int childIndex)
{
    if (!m_active) return;
    if (index < -2 || index >= m_config.items.size()) index = -2;
    if (index < 0 || childIndex < 0
        || childIndex >= m_config.items.at(index).children.size())
        childIndex = -1;
    if (m_hoveredIndex == index && m_hoveredChildIndex == childIndex)
        return;
    m_hoveredIndex = index;
    m_hoveredChildIndex = childIndex;
    emit hoveredTargetChanged(index, childIndex);
}

void RadialMenuController::activateHovered()
{
    if (m_hoveredIndex == -1) {
        cancel();
        return;
    }
    activate(m_hoveredIndex, m_hoveredChildIndex);
}

void RadialMenuController::activate(int index, int childIndex)
{
    if (!m_visible || index < 0 || index >= m_config.items.size()) return;
    const RadialMenuItem &item = m_config.items.at(index);
    if (item.isFolder() && childIndex < 0) return;
    if (childIndex >= item.children.size()) return;
    const RadialMenuItem &target = childIndex >= 0 ? item.children.at(childIndex) : item;
    if (!target.adjustment.isEmpty()) {
        emit adjustmentRequested(target.adjustment, 0);
        return;
    }
    const ButtonAction action = target.action;
    close(false);
    emit triggered(action);
}

void RadialMenuController::adjust(int index, int childIndex, int steps)
{
    if (!m_visible || steps == 0 || index < 0 || index >= m_config.items.size()) return;
    const RadialMenuItem &item = m_config.items.at(index);
    if (childIndex >= item.children.size()) return;
    const RadialMenuItem &target = childIndex >= 0 ? item.children.at(childIndex) : item;
    if (target.adjustment.isEmpty()) return;
    const int direction = steps > 0 ? 1 : -1;
    if (m_adjustmentIndex != index || m_adjustmentChildIndex != childIndex) {
        m_adjustmentIndex = index;
        m_adjustmentChildIndex = childIndex;
        m_adjustmentSteps = 0;
    }
    m_adjustmentSteps = std::clamp(m_adjustmentSteps + direction, -1000, 1000);
    emit changed();
    emit adjustmentRequested(target.adjustment, direction);
}

void RadialMenuController::cancel()
{
    close(true);
}

void RadialMenuController::close(bool notifyDismissed)
{
    if (m_desktop && m_active)
        m_desktop->cancelActionRingPlacement(m_requestId);
    const bool changedState = m_active || m_visible;
    m_active = false;
    m_visible = false;
    m_hoveredIndex = -2;
    m_hoveredChildIndex = -1;
    m_adjustmentIndex = -1;
    m_adjustmentChildIndex = -1;
    m_adjustmentSteps = 0;
    if (changedState) emit changed();
    if (changedState && notifyDismissed) emit dismissed();
}

void RadialMenuController::configureWindow(QWindow *window)
{
    m_window = window;
#ifdef LOGITUNE_LAYER_SHELL
    if (window && m_desktop && m_desktop->supportsActionRing()
        && QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        auto *layer = LayerShellQt::Window::get(window);
        layer->setLayer(LayerShellQt::Window::LayerOverlay);
        layer->setAnchors(LayerShellQt::Window::Anchors(LayerShellQt::Window::AnchorTop)
                          | LayerShellQt::Window::AnchorRight
                          | LayerShellQt::Window::AnchorBottom
                          | LayerShellQt::Window::AnchorLeft);
        layer->setExclusiveZone(-1);
        layer->setKeyboardInteractivity(
            LayerShellQt::Window::KeyboardInteractivityNone);
        layer->setScope(QStringLiteral("logitune-action-ring"));
        m_layerShell = true;
    }
#else
    Q_UNUSED(window)
#endif
}

} // namespace logitune
