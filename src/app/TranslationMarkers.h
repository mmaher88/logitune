#pragma once

#include <QCoreApplication>

// Display names originate in device descriptor JSON. Keep them registered
// with lupdate while leaving the descriptor values as stable identifiers.
static const char *const deviceControlTranslationMarkers[] = {
    QT_TRANSLATE_NOOP("DeviceControls", "Left click"),
    QT_TRANSLATE_NOOP("DeviceControls", "Right click"),
    QT_TRANSLATE_NOOP("DeviceControls", "Middle click"),
    QT_TRANSLATE_NOOP("DeviceControls", "Back"),
    QT_TRANSLATE_NOOP("DeviceControls", "Forward"),
    QT_TRANSLATE_NOOP("DeviceControls", "Gesture button"),
    QT_TRANSLATE_NOOP("DeviceControls", "Shift wheel mode"),
    QT_TRANSLATE_NOOP("DeviceControls", "Thumb wheel"),
};

static const char *const actionTranslationMarkers[] = {
    QT_TRANSLATE_NOOP("ActionModel", "Horizontal scroll"),
    QT_TRANSLATE_NOOP("ActionModel", "Zoom in/out"),
    QT_TRANSLATE_NOOP("ActionModel", "Volume control"),
    QT_TRANSLATE_NOOP("ActionModel", "No action"),
    QT_TRANSLATE_NOOP("ActionModel", "Left click"),
    QT_TRANSLATE_NOOP("ActionModel", "Right click"),
};
