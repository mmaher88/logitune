#include <gtest/gtest.h>
#include <QSignalSpy>

#include "desktop/KDeDesktop.h"
#include "mocks/MockDesktop.h"
#include "services/RadialMenuController.h"

using namespace logitune;
using namespace logitune::test;

TEST(RadialMenuController, UnsupportedDesktopNeverOpens)
{
    MockDesktop desktop;
    RadialMenuController controller(&desktop);

    controller.begin(RadialMenuConfig::defaults());

    EXPECT_FALSE(controller.isActive());
    EXPECT_FALSE(controller.visible());
    EXPECT_EQ(desktop.lastPlacementRequest(), -1);
}

TEST(RadialMenuController, RingSizeIsAlwaysWithinSupportedRange)
{
    MockDesktop desktop;
    RadialMenuController controller(&desktop);
    EXPECT_GE(controller.sizeIndex(), 0);
    EXPECT_LE(controller.sizeIndex(), 2);
    EXPECT_GE(controller.ringScale(), 0.85);
    EXPECT_LE(controller.ringScale(), 1.15);

    const int original = controller.sizeIndex();
    controller.setSizeIndex(-1);
    EXPECT_EQ(controller.sizeIndex(), original);
    controller.setSizeIndex(3);
    EXPECT_EQ(controller.sizeIndex(), original);
}

TEST(RadialMenuController, OpensOnlyAfterDesktopPlacementCompletes)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    desktop.setAutoCompletePlacement(false);
    RadialMenuController controller(&desktop);

    controller.begin(RadialMenuConfig::defaults());
    ASSERT_TRUE(controller.isActive());
    EXPECT_FALSE(controller.visible());
    const int request = desktop.lastPlacementRequest();

    emit desktop.actionRingPlacementReady(request, QPoint(10, 20),
                                          QRect(0, 0, 800, 600), QPoint(200, 185));
    EXPECT_TRUE(controller.visible());
    EXPECT_EQ(controller.overlayPosition(), QPoint(0, 0));
    EXPECT_EQ(controller.cursorPosition(), QPoint(200, 185));
    EXPECT_EQ(controller.hubPosition(),
              QPoint(10, 20) + desktop.lastAnchor());
    EXPECT_EQ(desktop.lastWindowSize(),
              QSize(qRound(520 * controller.ringScale()),
                    qRound(520 * controller.ringScale())));
    EXPECT_EQ(desktop.lastAnchor(),
              QPoint(desktop.lastWindowSize().width() / 2,
                     desktop.lastWindowSize().height() / 2));
}

TEST(RadialMenuController, UsesScreenLocalHubOnOffsetScreen)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    desktop.setAutoCompletePlacement(false);
    RadialMenuController controller(&desktop);

    controller.begin(RadialMenuConfig::defaults());
    emit desktop.actionRingPlacementReady(desktop.lastPlacementRequest(), QPoint(-1300, 20),
                                          QRect(-1920, 0, 1920, 1080),
                                          QPoint(-1200, 340));

    EXPECT_EQ(controller.overlayPosition(), QPoint(-1920, 0));
    EXPECT_EQ(controller.hubPosition(),
              QPoint(620, 20) + desktop.lastAnchor());
}

TEST(RadialMenuController, ActivationClosesBeforeEmittingAction)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    RadialMenuController controller(&desktop);
    ButtonAction fired;
    bool visibleWhileEmitting = true;
    QObject::connect(&controller, &RadialMenuController::triggered,
            [&controller, &fired, &visibleWhileEmitting](const ButtonAction &action) {
        fired = action;
        visibleWhileEmitting = controller.visible();
    });

    controller.begin(RadialMenuConfig::defaults());
    ASSERT_TRUE(controller.visible());
    controller.activate(0, -1);

    EXPECT_FALSE(visibleWhileEmitting);
    EXPECT_EQ(fired.type, ButtonAction::Keystroke);
    EXPECT_EQ(fired.payload, QStringLiteral("Ctrl+C"));
}

TEST(RadialMenuController, HeldReleaseActivatesHoveredItem)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    RadialMenuController controller(&desktop);
    ButtonAction fired;
    int firedCount = 0;
    QObject::connect(&controller, &RadialMenuController::triggered,
                     [&fired, &firedCount](const ButtonAction &action) {
        fired = action;
        ++firedCount;
    });

    controller.begin(RadialMenuConfig::defaults());
    controller.setHoveredTarget(1, -1);
    controller.activateHovered();

    EXPECT_FALSE(controller.visible());
    EXPECT_EQ(fired.type, ButtonAction::Keystroke);
    EXPECT_EQ(fired.payload, QStringLiteral("Ctrl+V"));
}

TEST(RadialMenuController, HoverSignalOnlyFiresWhenTargetChanges)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    RadialMenuController controller(&desktop);
    QSignalSpy spy(&controller, &RadialMenuController::hoveredTargetChanged);

    controller.begin(RadialMenuConfig::defaults());
    controller.setHoveredTarget(0, -1);
    controller.setHoveredTarget(0, -1);
    controller.setHoveredTarget(1, -1);

    ASSERT_EQ(spy.count(), 2);
    EXPECT_EQ(spy.at(0).at(0).toInt(), 0);
    EXPECT_EQ(spy.at(1).at(0).toInt(), 1);
}

TEST(RadialMenuController, HeldReleaseOnCentreCancels)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    RadialMenuController controller(&desktop);
    bool fired = false;
    QObject::connect(&controller, &RadialMenuController::triggered,
                     [&fired](const ButtonAction &) { fired = true; });

    controller.begin(RadialMenuConfig::defaults());
    controller.setHoveredTarget(-1, -1);
    controller.activateHovered();

    EXPECT_FALSE(controller.visible());
    EXPECT_FALSE(fired);
}

TEST(RadialMenuController, FolderParentStaysOpenAndChildActivates)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    RadialMenuController controller(&desktop);
    RadialMenuConfig config;
    config.items[0] = {
        QStringLiteral("Clipboard"), {ButtonAction::Default, {}}, {
            {QStringLiteral("Copy"), {ButtonAction::Keystroke, QStringLiteral("Ctrl+C")}},
            {QStringLiteral("Paste"), {ButtonAction::Keystroke, QStringLiteral("Ctrl+V")}},
        }};
    ButtonAction fired;
    int firedCount = 0;
    QObject::connect(&controller, &RadialMenuController::triggered,
                     [&fired, &firedCount](const ButtonAction &action) {
        fired = action;
        ++firedCount;
    });

    controller.begin(config);
    controller.activate(0, -1);
    EXPECT_TRUE(controller.visible());
    EXPECT_EQ(firedCount, 0);

    controller.setHoveredTarget(0, 1);
    controller.activateHovered();
    EXPECT_FALSE(controller.visible());
    EXPECT_EQ(firedCount, 1);
    EXPECT_EQ(fired.serialize(), QStringLiteral("keystroke:Ctrl+V"));
}

TEST(RadialMenuController, VolumeAdjustmentStaysOpenAndEmitsTypedSteps)
{
    MockDesktop desktop;
    desktop.setSupportsActionRing(true);
    RadialMenuController controller(&desktop);
    RadialMenuConfig config;
    config.items[0] = {QStringLiteral("Volume"), {ButtonAction::Default, {}}, {},
                       QStringLiteral("volume")};
    QString adjustment;
    int steps = 99;
    QObject::connect(&controller, &RadialMenuController::adjustmentRequested,
                     [&adjustment, &steps](const QString &name, int value) {
        adjustment = name;
        steps = value;
    });

    controller.begin(config);
    controller.adjust(0, -1, -120);
    EXPECT_TRUE(controller.visible());
    EXPECT_EQ(adjustment, QStringLiteral("volume"));
    EXPECT_EQ(steps, -1);
    EXPECT_EQ(controller.adjustmentIndex(), 0);
    EXPECT_EQ(controller.adjustmentChildIndex(), -1);
    EXPECT_EQ(controller.adjustmentSteps(), -1);

    controller.adjust(0, -1, -120);
    EXPECT_EQ(controller.adjustmentSteps(), -2);

    controller.activate(0, -1);
    EXPECT_TRUE(controller.visible());
    EXPECT_EQ(steps, 0);
}

TEST(KDeDesktop, ActionRingPlacementClampsToAvailableGeometry)
{
    const QRect available(100, 50, 1000, 700);
    const QSize size(520, 520);
    const QPoint anchor(260, 260);

    EXPECT_EQ(KDeDesktop::actionRingPlacement(QPoint(150, 80), available, size, anchor),
              QPoint(100, 50));
    EXPECT_EQ(KDeDesktop::actionRingPlacement(QPoint(1090, 740), available, size, anchor),
              QPoint(580, 230));
    EXPECT_EQ(KDeDesktop::actionRingPlacement(QPoint(600, 400), available, size, anchor),
              QPoint(340, 140));
}
