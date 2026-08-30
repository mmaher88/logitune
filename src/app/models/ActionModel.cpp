#include "ActionModel.h"
#include <QCoreApplication>


namespace logitune {

ActionModel::ActionModel(QObject *parent)
    : QAbstractListModel(parent)
{
    //                name                   description                                  actionType         payload                 category
    m_actions = {
        // Device
        { QT_TRANSLATE_NOOP("ActionModel", "DPI cycle"),             QT_TRANSLATE_NOOP("ActionModel", "Step through the device's DPI preset list"),  "dpi-cycle",         "",                  QT_TRANSLATE_NOOP("ActionModel", "Device") },
        { QT_TRANSLATE_NOOP("ActionModel", "Gestures"), QT_TRANSLATE_NOOP("ActionModel", "Trigger gesture recognition"), "gesture-trigger", "", QT_TRANSLATE_NOOP("ActionModel", "Device") },
        { QT_TRANSLATE_NOOP("ActionModel", "Action ring"), QT_TRANSLATE_NOOP("ActionModel", "Open the circular action overlay"), "radial-menu", "", "Device" },
        { QT_TRANSLATE_NOOP("ActionModel", "Shift wheel mode"), QT_TRANSLATE_NOOP("ActionModel", "Toggle scroll wheel ratchet/freespin"), "smartshift-toggle", "", QT_TRANSLATE_NOOP("ActionModel", "Device") },

        // Edit
        { QT_TRANSLATE_NOOP("ActionModel", "Copy"), QT_TRANSLATE_NOOP("ActionModel", "Copy selected content to clipboard"), "keystroke", "Ctrl+C", QT_TRANSLATE_NOOP("ActionModel", "Edit") },
        { QT_TRANSLATE_NOOP("ActionModel", "Cut"), QT_TRANSLATE_NOOP("ActionModel", "Cut selected content to clipboard"), "keystroke", "Ctrl+X", QT_TRANSLATE_NOOP("ActionModel", "Edit") },
        { QT_TRANSLATE_NOOP("ActionModel", "Paste"), QT_TRANSLATE_NOOP("ActionModel", "Paste clipboard content"), "keystroke", "Ctrl+V", QT_TRANSLATE_NOOP("ActionModel", "Edit") },
        { QT_TRANSLATE_NOOP("ActionModel", "Redo"), QT_TRANSLATE_NOOP("ActionModel", "Redo last undone action"), "keystroke", "Ctrl+Shift+Z", QT_TRANSLATE_NOOP("ActionModel", "Edit") },
        { QT_TRANSLATE_NOOP("ActionModel", "Undo"), QT_TRANSLATE_NOOP("ActionModel", "Undo the last action"), "keystroke", "Ctrl+Z", QT_TRANSLATE_NOOP("ActionModel", "Edit") },

        // Media
        { QT_TRANSLATE_NOOP("ActionModel", "Mute"), QT_TRANSLATE_NOOP("ActionModel", "Toggle audio mute"), "keystroke", "Mute", QT_TRANSLATE_NOOP("ActionModel", "Media") },
        { QT_TRANSLATE_NOOP("ActionModel", "Next track"), QT_TRANSLATE_NOOP("ActionModel", "Skip to next media track"), "keystroke", "Next", QT_TRANSLATE_NOOP("ActionModel", "Media") },
        { QT_TRANSLATE_NOOP("ActionModel", "Play/Pause"), QT_TRANSLATE_NOOP("ActionModel", "Play or pause media"), "keystroke", "Play", QT_TRANSLATE_NOOP("ActionModel", "Media") },
        { QT_TRANSLATE_NOOP("ActionModel", "Previous track"), QT_TRANSLATE_NOOP("ActionModel", "Go to previous media track"), "keystroke", "Previous", QT_TRANSLATE_NOOP("ActionModel", "Media") },
        { QT_TRANSLATE_NOOP("ActionModel", "Stop"), QT_TRANSLATE_NOOP("ActionModel", "Stop media playback"), "keystroke", "Stop", QT_TRANSLATE_NOOP("ActionModel", "Media") },
        { QT_TRANSLATE_NOOP("ActionModel", "Volume down"), QT_TRANSLATE_NOOP("ActionModel", "Decrease system volume"), "keystroke", "VolumeDown", QT_TRANSLATE_NOOP("ActionModel", "Media") },
        { QT_TRANSLATE_NOOP("ActionModel", "Volume up"), QT_TRANSLATE_NOOP("ActionModel", "Increase system volume"), "keystroke", "VolumeUp", QT_TRANSLATE_NOOP("ActionModel", "Media") },

        // Navigation
        { QT_TRANSLATE_NOOP("ActionModel", "Back"), QT_TRANSLATE_NOOP("ActionModel", "Navigate backward in browser/file manager"), "keystroke", "Alt+Left", QT_TRANSLATE_NOOP("ActionModel", "Navigation") },
        { QT_TRANSLATE_NOOP("ActionModel", "Forward"), QT_TRANSLATE_NOOP("ActionModel", "Navigate forward in browser/file manager"), "keystroke", "Alt+Right", QT_TRANSLATE_NOOP("ActionModel", "Navigation") },

        // Other
        { QT_TRANSLATE_NOOP("ActionModel", "Do nothing"), QT_TRANSLATE_NOOP("ActionModel", "Button is disabled"), "none", "", QT_TRANSLATE_NOOP("ActionModel", "Other") },
        { QT_TRANSLATE_NOOP("ActionModel", "Keyboard shortcut"), QT_TRANSLATE_NOOP("ActionModel", "Send a custom key combination"), "keystroke", "", QT_TRANSLATE_NOOP("ActionModel", "Other") },
        { QT_TRANSLATE_NOOP("ActionModel", "Middle click"), QT_TRANSLATE_NOOP("ActionModel", "Emulate middle mouse button click"), "default", "", QT_TRANSLATE_NOOP("ActionModel", "Other") },

        // System
        { QT_TRANSLATE_NOOP("ActionModel", "Brightness down"), QT_TRANSLATE_NOOP("ActionModel", "Decrease display brightness"), "keystroke", "BrightnessDown", QT_TRANSLATE_NOOP("ActionModel", "System") },
        { QT_TRANSLATE_NOOP("ActionModel", "Brightness up"), QT_TRANSLATE_NOOP("ActionModel", "Increase display brightness"), "keystroke", "BrightnessUp", QT_TRANSLATE_NOOP("ActionModel", "System") },
        { QT_TRANSLATE_NOOP("ActionModel", "Calculator"), QT_TRANSLATE_NOOP("ActionModel", "Open the system calculator"), "preset", "calculator", QT_TRANSLATE_NOOP("ActionModel", "System") },
        { QT_TRANSLATE_NOOP("ActionModel", "Screenshot"), QT_TRANSLATE_NOOP("ActionModel", "Capture a screenshot"), "preset", "screenshot", QT_TRANSLATE_NOOP("ActionModel", "System") },

        // Window
        { QT_TRANSLATE_NOOP("ActionModel", "Close window"), QT_TRANSLATE_NOOP("ActionModel", "Close the active window"), "preset", "close-window", QT_TRANSLATE_NOOP("ActionModel", "Window") },

        // Workspace
        { QT_TRANSLATE_NOOP("ActionModel", "Show desktop"), QT_TRANSLATE_NOOP("ActionModel", "Minimize all windows to show desktop"), "preset", "show-desktop", QT_TRANSLATE_NOOP("ActionModel", "Workspace") },
        { QT_TRANSLATE_NOOP("ActionModel", "Switch desktop left"), QT_TRANSLATE_NOOP("ActionModel", "Switch to the virtual desktop on the left"), "preset", "switch-desktop-left", QT_TRANSLATE_NOOP("ActionModel", "Workspace") },
        { QT_TRANSLATE_NOOP("ActionModel", "Switch desktop right"), QT_TRANSLATE_NOOP("ActionModel", "Switch to the virtual desktop on the right"), "preset", "switch-desktop-right", QT_TRANSLATE_NOOP("ActionModel", "Workspace") },
        { QT_TRANSLATE_NOOP("ActionModel", "Task switcher"), QT_TRANSLATE_NOOP("ActionModel", "Open the window/task switcher"), "preset", "task-switcher", QT_TRANSLATE_NOOP("ActionModel", "Workspace") },
    };
}

int ActionModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid())
        return 0;
    return m_actions.size();
}

QVariant ActionModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_actions.size())
        return {};

    const ActionEntry &entry = m_actions[index.row()];
    switch (role) {
    case NameRole:        return entry.name;
    case DescriptionRole: return entry.description;
    case ActionTypeRole:  return entry.actionType;
    case PayloadRole:     return entry.payload;
    case CategoryRole:    return entry.category;
    default:              return {};
    }
}

QHash<int, QByteArray> ActionModel::roleNames() const
{
    return {
        { NameRole,        "name"        },
        { DescriptionRole, "description" },
        { ActionTypeRole,  "actionType"  },
        { PayloadRole,     "payload"     },
        { CategoryRole,    "category"    },
    };
}

int ActionModel::selectedIndex() const
{
    return m_selectedIndex;
}

void ActionModel::setSelectedIndex(int idx)
{
    if (m_selectedIndex == idx)
        return;
    m_selectedIndex = idx;
    emit selectedIndexChanged();
}

int ActionModel::indexForName(const QString &name) const
{
    for (int i = 0; i < m_actions.size(); ++i) {
        if (m_actions[i].name == name)
            return i;
    }
    return -1;
}

QString ActionModel::payloadForName(const QString &name) const
{
    for (const auto &a : m_actions) {
        if (a.name == name)
            return a.payload;
    }
    return {};
}

QString ActionModel::buttonActionToName(const ButtonAction &ba) const
{
    if (ba.type == ButtonAction::Default)
        return QString();
    if (ba.type == ButtonAction::GestureTrigger)
        return QStringLiteral("Gestures");
    if (ba.type == ButtonAction::RadialMenu)
        return QStringLiteral("Action ring");
    if (ba.type == ButtonAction::PresetRef) {
        for (const auto &a : m_actions) {
            if (a.actionType == QStringLiteral("preset") && a.payload == ba.payload)
                return a.name;
        }
        return ba.payload;
    }
    if (ba.type == ButtonAction::Keystroke) {
        for (const auto &a : m_actions) {
            if (a.actionType == QStringLiteral("keystroke") && a.payload == ba.payload)
                return a.name;
        }
        return ba.payload;
    }
    return ba.payload;
}

ButtonAction ActionModel::buttonEntryToAction(const QString &actionType, const QString &actionName) const
{
    if (actionType == QStringLiteral("default"))
        return {ButtonAction::Default, {}};
    if (actionType == QStringLiteral("gesture-trigger"))
        return {ButtonAction::GestureTrigger, {}};
    if (actionType == QStringLiteral("radial-menu"))
        return {ButtonAction::RadialMenu, {}};
    if (actionType == QStringLiteral("smartshift-toggle"))
        return {ButtonAction::SmartShiftToggle, {}};
    if (actionType == QStringLiteral("dpi-cycle"))
        return {ButtonAction::DpiCycle, {}};
    if (actionType == QStringLiteral("keystroke")) {
        QString payload = payloadForName(actionName);
        if (payload.isEmpty() && actionName != QStringLiteral("Keyboard shortcut"))
            payload = actionName;
        return {ButtonAction::Keystroke, payload};
    }
    if (actionType == QStringLiteral("app-launch")) {
        QString payload = payloadForName(actionName);
        if (payload.isEmpty()) payload = actionName;
        return {ButtonAction::AppLaunch, payload};
    }
    if (actionType == QStringLiteral("preset")) {
        QString payload = payloadForName(actionName);
        if (payload.isEmpty()) payload = actionName;
        return {ButtonAction::PresetRef, payload};
    }
    return {ButtonAction::Default, {}};
}

} // namespace logitune
