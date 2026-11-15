#include "PanelSettings.h"

#include <QDir>
#include <QFileInfo>
#include <QSettings>
#include <QStandardPaths>

namespace logitune {

QString panelSettingsPath(const QString &serial)
{
    return QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
           + QStringLiteral("/devices/") + serial + QStringLiteral("/panel.conf");
}

StoredPanelSettings loadPanelSettings(const QString &file)
{
    StoredPanelSettings stored;
    if (!QFileInfo::exists(file)) return stored;

    QSettings settings(file, QSettings::IniFormat);
    if (settings.contains(QStringLiteral("Haptics/enabled")))
        stored.hapticsEnabled = settings.value(QStringLiteral("Haptics/enabled")).toBool();
    if (settings.contains(QStringLiteral("Haptics/level")))
        stored.hapticsLevel = settings.value(QStringLiteral("Haptics/level")).toInt();
    if (settings.contains(QStringLiteral("Panel/force")))
        stored.panelForce = settings.value(QStringLiteral("Panel/force")).toInt();
    return stored;
}

static void ensureFolder(const QString &file)
{
    QDir().mkpath(QFileInfo(file).absolutePath());
}

void saveHaptics(const QString &file, bool enabled, int level)
{
    ensureFolder(file);
    QSettings settings(file, QSettings::IniFormat);
    settings.setValue(QStringLiteral("Haptics/enabled"), enabled);
    settings.setValue(QStringLiteral("Haptics/level"), level);
}

void savePanelForce(const QString &file, int force)
{
    ensureFolder(file);
    QSettings settings(file, QSettings::IniFormat);
    settings.setValue(QStringLiteral("Panel/force"), force);
}

} // namespace logitune
