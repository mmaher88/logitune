#include "RadialMenuConfig.h"

#include "ActionExecutor.h"

#include <algorithm>

namespace logitune {
namespace {

bool supportedAdjustment(const QString &adjustment)
{
    return adjustment == QLatin1String("volume")
        || adjustment == QLatin1String("brightness");
}

RadialMenuItem fallbackItem(int index)
{
    const auto defaults = RadialMenuConfig::defaultItems();
    if (index >= 0 && index < defaults.size())
        return defaults.at(index);
    return {QStringLiteral("Action %1").arg(index + 1), {ButtonAction::Default, {}}};
}

RadialMenuItem cleanLeaf(RadialMenuItem item, int index)
{
    const RadialMenuItem fallback = fallbackItem(index);
    item.label = item.label.trimmed();
    if (item.label.isEmpty())
        item.label = fallback.label;
    item.adjustment = item.adjustment.trimmed();
    if (supportedAdjustment(item.adjustment))
        item.action = {ButtonAction::Default, {}};
    else if (!item.adjustment.isEmpty()) {
        item.adjustment.clear();
        item.action = fallback.action;
    } else if (!item.children.isEmpty() || !RadialMenuConfig::validAction(item.action))
        item.action = fallback.action;
    item.children.clear();
    return item;
}

RadialMenuItem cleanItem(RadialMenuItem item, int index)
{
    if (item.children.isEmpty())
        return cleanLeaf(std::move(item), index);

    item.label = item.label.trimmed();
    if (item.label.isEmpty())
        item.label = fallbackItem(index).label;
    if (item.children.size() < 2 || item.children.size() > 8)
        return cleanLeaf(fallbackItem(index), index);

    item.action = {ButtonAction::Default, {}};
    item.adjustment.clear();
    for (int childIndex = 0; childIndex < item.children.size(); ++childIndex)
        item.children[childIndex] = cleanLeaf(item.children.at(childIndex), childIndex);
    return item;
}

} // namespace

QList<RadialMenuItem> RadialMenuConfig::defaultItems()
{
    return {
        {QStringLiteral("Copy"), {ButtonAction::Keystroke, QStringLiteral("Ctrl+C")}},
        {QStringLiteral("Paste"), {ButtonAction::Keystroke, QStringLiteral("Ctrl+V")}},
        {QStringLiteral("Undo"), {ButtonAction::Keystroke, QStringLiteral("Ctrl+Z")}},
        {QStringLiteral("Redo"), {ButtonAction::Keystroke, QStringLiteral("Ctrl+Shift+Z")}},
    };
}

RadialMenuConfig RadialMenuConfig::defaults()
{
    return {};
}

bool RadialMenuConfig::validAction(const ButtonAction &action)
{
    switch (action.type) {
    case ButtonAction::Default:
    case ButtonAction::SmartShiftToggle:
    case ButtonAction::DpiCycle:
        return true;
    case ButtonAction::Keystroke:
    case ButtonAction::Media:
        return !action.payload.trimmed().isEmpty()
            && !ActionExecutor::parseKeystroke(action.payload).empty();
    case ButtonAction::AppLaunch:
    case ButtonAction::DBus:
    case ButtonAction::PresetRef:
        return !action.payload.trimmed().isEmpty();
    case ButtonAction::GestureTrigger:
    case ButtonAction::RadialMenu:
        return false;
    }
    return false;
}

bool RadialMenuConfig::isValid() const
{
    if (items.size() < 2 || items.size() > 8)
        return false;
    return std::all_of(items.cbegin(), items.cend(), [](const RadialMenuItem &item) {
        return validItem(item);
    });
}

bool RadialMenuConfig::validItem(const RadialMenuItem &item, bool allowFolder)
{
    if (item.label.trimmed().isEmpty())
        return false;
    if (item.children.isEmpty())
        return item.adjustment.isEmpty() ? validAction(item.action)
             : supportedAdjustment(item.adjustment)
                && item.action.type == ButtonAction::Default;
    if (!allowFolder || item.children.size() < 2 || item.children.size() > 8)
        return false;
    if (!item.adjustment.isEmpty()) return false;
    return std::all_of(item.children.cbegin(), item.children.cend(),
                       [](const RadialMenuItem &child) {
        return validItem(child, false);
    });
}

RadialMenuConfig RadialMenuConfig::load(QSettings &settings)
{
    const RadialMenuConfig fallback = defaults();
    if (!settings.contains(QStringLiteral("ActionRing/count")))
        return fallback;

    bool countOk = false;
    const int storedCount = settings.value(QStringLiteral("ActionRing/count")).toInt(&countOk);
    const int count = countOk && storedCount >= 2 && storedCount <= 8
        ? storedCount : fallback.items.size();

    RadialMenuConfig result;
    result.items.clear();
    result.items.reserve(count);
    for (int i = 0; i < count; ++i) {
        const RadialMenuItem fallbackEntry = fallbackItem(i);
        const QString prefix = QStringLiteral("ActionRing/Items/%1/").arg(i);

        QString label = settings.value(prefix + QStringLiteral("label"),
                                       fallbackEntry.label).toString().trimmed();
        if (label.isEmpty())
            label = fallbackEntry.label;

        if (settings.value(prefix + QStringLiteral("type")).toString()
            == QLatin1String("folder")) {
            bool childCountOk = false;
            const int childCount = settings.value(prefix + QStringLiteral("childCount"))
                                       .toInt(&childCountOk);
            if (!childCountOk || childCount < 2 || childCount > 8) {
                result.items.append({label, fallbackEntry.action});
                continue;
            }

            QList<RadialMenuItem> children;
            children.reserve(childCount);
            for (int childIndex = 0; childIndex < childCount; ++childIndex) {
                const RadialMenuItem fallbackChild = fallbackItem(childIndex);
                const QString childPrefix = prefix + QStringLiteral("Children/%1/")
                                                    .arg(childIndex);
                QString childLabel = settings.value(
                    childPrefix + QStringLiteral("label"), fallbackChild.label)
                                         .toString().trimmed();
                if (childLabel.isEmpty()) childLabel = fallbackChild.label;
                const QString serialized = settings.value(
                    childPrefix + QStringLiteral("action"),
                    fallbackChild.action.serialize()).toString();
                ButtonAction action = ButtonAction::parse(serialized);
                if (action.serialize() != serialized || !validAction(action))
                    action = fallbackChild.action;
                const QString adjustment = settings.value(
                    childPrefix + QStringLiteral("adjustment")).toString().trimmed();
                RadialMenuItem child{childLabel, action, {}, adjustment};
                children.append(cleanLeaf(std::move(child), childIndex));
            }
            result.items.append({label, {ButtonAction::Default, {}}, children});
        } else {
            const QString serialized = settings.value(
                prefix + QStringLiteral("action"), fallbackEntry.action.serialize()).toString();
            ButtonAction action = ButtonAction::parse(serialized);
            if (action.serialize() != serialized || !validAction(action))
                action = fallbackEntry.action;
            const QString adjustment = settings.value(
                prefix + QStringLiteral("adjustment")).toString().trimmed();
            result.items.append(cleanLeaf({label, action, {}, adjustment}, i));
        }
    }
    return result;
}

void RadialMenuConfig::save(QSettings &settings) const
{
    RadialMenuConfig clean = *this;
    if (clean.items.size() < 2 || clean.items.size() > 8)
        clean = defaults();
    else {
        for (int i = 0; i < clean.items.size(); ++i)
            clean.items[i] = cleanItem(clean.items.at(i), i);
    }
    settings.remove(QStringLiteral("ActionRing"));
    settings.setValue(QStringLiteral("ActionRing/count"), clean.items.size());
    for (int i = 0; i < clean.items.size(); ++i) {
        const QString prefix = QStringLiteral("ActionRing/Items/%1/").arg(i);
        settings.setValue(prefix + QStringLiteral("label"), clean.items.at(i).label);
        if (clean.items.at(i).isFolder()) {
            settings.setValue(prefix + QStringLiteral("type"), QStringLiteral("folder"));
            settings.setValue(prefix + QStringLiteral("childCount"),
                              clean.items.at(i).children.size());
            for (int childIndex = 0;
                 childIndex < clean.items.at(i).children.size(); ++childIndex) {
                const RadialMenuItem &child = clean.items.at(i).children.at(childIndex);
                const QString childPrefix = prefix + QStringLiteral("Children/%1/")
                                                    .arg(childIndex);
                settings.setValue(childPrefix + QStringLiteral("label"), child.label);
                settings.setValue(childPrefix + QStringLiteral("action"),
                                  child.action.serialize());
                if (!child.adjustment.isEmpty())
                    settings.setValue(childPrefix + QStringLiteral("adjustment"),
                                      child.adjustment);
            }
        } else {
            settings.setValue(prefix + QStringLiteral("action"),
                              clean.items.at(i).action.serialize());
            if (!clean.items.at(i).adjustment.isEmpty())
                settings.setValue(prefix + QStringLiteral("adjustment"),
                                  clean.items.at(i).adjustment);
        }
    }
}

} // namespace logitune
