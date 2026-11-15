#pragma once

#include "ButtonAction.h"

#include <QList>
#include <QSettings>
#include <QString>

namespace logitune {

struct RadialMenuItem {
    QString label;
    ButtonAction action;
    QList<RadialMenuItem> children;
    QString adjustment;

    bool isFolder() const { return !children.isEmpty(); }

    bool operator==(const RadialMenuItem &other) const;
};

inline bool RadialMenuItem::operator==(const RadialMenuItem &other) const
{
    if (label != other.label || action != other.action || adjustment != other.adjustment
        || children.size() != other.children.size())
        return false;
    for (int i = 0; i < children.size(); ++i) {
        if (!(children.at(i) == other.children.at(i))) return false;
    }
    return true;
}

struct RadialMenuConfig {
    QList<RadialMenuItem> items = defaultItems();

    bool isValid() const;
    static bool validAction(const ButtonAction &action);
    static bool validItem(const RadialMenuItem &item, bool allowFolder = true);

    static QList<RadialMenuItem> defaultItems();
    static RadialMenuConfig defaults();
    static RadialMenuConfig load(QSettings &settings);
    void save(QSettings &settings) const;
};

} // namespace logitune
