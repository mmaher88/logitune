#pragma once

#include <QString>
#include <optional>

namespace logitune {

struct StoredPanelSettings {
    std::optional<bool> hapticsEnabled;
    std::optional<int> hapticsLevel;
    std::optional<int> panelForce;
};

QString panelSettingsPath(const QString &serial);
StoredPanelSettings loadPanelSettings(const QString &file);
void saveHaptics(const QString &file, bool enabled, int level);
void savePanelForce(const QString &file, int force);

} // namespace logitune
