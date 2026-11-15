#include <gtest/gtest.h>

#include <QTemporaryDir>

#include "PanelSettings.h"

using namespace logitune;

TEST(PanelSettings, MissingFileHasNothingStored)
{
    QTemporaryDir dir;
    const auto stored = loadPanelSettings(dir.filePath(QStringLiteral("devices/A/panel.conf")));
    EXPECT_FALSE(stored.hapticsEnabled.has_value());
    EXPECT_FALSE(stored.hapticsLevel.has_value());
    EXPECT_FALSE(stored.panelForce.has_value());
}

TEST(PanelSettings, SavesEachSettingWithoutOverwritingTheOther)
{
    QTemporaryDir dir;
    const QString file = dir.filePath(QStringLiteral("devices/A/panel.conf"));
    savePanelForce(file, 4803);
    auto stored = loadPanelSettings(file);
    EXPECT_EQ(stored.panelForce, 4803);
    EXPECT_FALSE(stored.hapticsLevel.has_value());

    saveHaptics(file, false, 60);
    stored = loadPanelSettings(file);
    EXPECT_EQ(stored.hapticsEnabled, false);
    EXPECT_EQ(stored.hapticsLevel, 60);
    EXPECT_EQ(stored.panelForce, 4803);
}

TEST(PanelSettings, PathIsScopedBySerial)
{
    EXPECT_NE(panelSettingsPath(QStringLiteral("mouse-a")),
              panelSettingsPath(QStringLiteral("mouse-b")));
    EXPECT_TRUE(panelSettingsPath(QStringLiteral("mouse-a"))
                    .endsWith(QStringLiteral("/devices/mouse-a/panel.conf")));
}
