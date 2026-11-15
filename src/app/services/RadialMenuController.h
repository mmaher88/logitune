#pragma once

#include "RadialMenuConfig.h"
#include <QObject>
#include <QPointer>
#include <QRect>
#include <QVariantList>

class QWindow;

namespace logitune {

class IDesktopIntegration;

class RadialMenuController : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool visible READ visible NOTIFY changed)
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)
    Q_PROPERTY(QRect screenGeometry READ screenGeometry NOTIFY changed)
    Q_PROPERTY(QPoint overlayPosition READ overlayPosition NOTIFY changed)
    Q_PROPERTY(QPoint cursorPosition READ cursorPosition NOTIFY changed)
    Q_PROPERTY(QPoint hubPosition READ hubPosition NOTIFY changed)
    Q_PROPERTY(int sizeIndex READ sizeIndex WRITE setSizeIndex NOTIFY sizeChanged)
    Q_PROPERTY(qreal ringScale READ ringScale NOTIFY sizeChanged)
    Q_PROPERTY(int adjustmentIndex READ adjustmentIndex NOTIFY changed)
    Q_PROPERTY(int adjustmentChildIndex READ adjustmentChildIndex NOTIFY changed)
    Q_PROPERTY(int adjustmentSteps READ adjustmentSteps NOTIFY changed)
public:
    explicit RadialMenuController(IDesktopIntegration *desktop,
                                  QObject *parent = nullptr);

    bool visible() const { return m_visible; }
    bool isActive() const { return m_active; }
    QVariantList items() const;
    QRect screenGeometry() const { return m_screenGeometry; }
    QPoint overlayPosition() const { return m_overlayPosition; }
    QPoint cursorPosition() const { return m_cursorPosition; }
    QPoint hubPosition() const { return m_hubPosition; }
    int sizeIndex() const { return m_sizeIndex; }
    qreal ringScale() const;
    int adjustmentIndex() const { return m_adjustmentIndex; }
    int adjustmentChildIndex() const { return m_adjustmentChildIndex; }
    int adjustmentSteps() const { return m_adjustmentSteps; }

    void begin(const RadialMenuConfig &config);
    Q_INVOKABLE void activate(int index, int childIndex);
    Q_INVOKABLE void adjust(int index, int childIndex, int steps);
    Q_INVOKABLE void setHoveredTarget(int index, int childIndex);
    void activateHovered();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void configureWindow(QWindow *window);
    Q_INVOKABLE void setSizeIndex(int index);

signals:
    void changed();
    void itemsChanged();
    void triggered(const logitune::ButtonAction &action);
    void adjustmentRequested(const QString &adjustment, int steps);
    void hoveredTargetChanged(int index, int childIndex);
    void dismissed();
    void sizeChanged();

private:
    void close(bool notifyDismissed);
    static constexpr int kOverlaySize = 520;
    IDesktopIntegration *m_desktop = nullptr;
    QPointer<QWindow> m_window;
    RadialMenuConfig m_config;
    QRect m_screenGeometry;
    QPoint m_overlayPosition;
    QPoint m_cursorPosition;
    QPoint m_hubPosition;
    int m_requestId = 0;
    int m_hoveredIndex = -2;
    int m_hoveredChildIndex = -1;
    int m_sizeIndex = 1;
    int m_adjustmentIndex = -1;
    int m_adjustmentChildIndex = -1;
    int m_adjustmentSteps = 0;
    int m_requestedExtent = kOverlaySize;
    bool m_active = false;
    bool m_visible = false;
    bool m_layerShell = false;
};

} // namespace logitune
