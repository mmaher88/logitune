#include "ButtonActionDispatcher.h"
#include "ActionExecutor.h"
#include "DeviceSession.h"
#include "PhysicalDevice.h"
#include "ProfileEngine.h"
#include "interfaces/IDesktopIntegration.h"
#include "interfaces/IDevice.h"
#include "logging/LogManager.h"
#include <cstdlib>

namespace logitune {

ButtonActionDispatcher::ButtonActionDispatcher(ProfileEngine *profileEngine,
                                               ActionExecutor *actionExecutor,
                                               IDesktopIntegration *desktop,
                                               QObject *parent)
    : QObject(parent)
    , m_profileEngine(profileEngine)
    , m_actionExecutor(actionExecutor)
    , m_desktop(desktop)
    , m_radialMenu(desktop, this)
{
    connect(&m_radialMenu, &RadialMenuController::triggered,
            this, &ButtonActionDispatcher::executeRadialAction);
    connect(&m_radialMenu, &RadialMenuController::adjustmentRequested,
            this, &ButtonActionDispatcher::executeRadialAdjustment);
    connect(&m_radialMenu, &RadialMenuController::hoveredTargetChanged,
            this, [this](int index, int) {
        if (index < 0 || !m_radialDevice)
            return;
        if (DeviceSession *session = m_radialDevice->primary())
            session->playHaptic(0x04);
    });
    connect(&m_radialMenu, &RadialMenuController::dismissed, this, [this]() {
        m_radialDevice.clear();
        m_radialSerial.clear();
        m_radialControl = 0;
    });
}

void ButtonActionDispatcher::cancelRadialMenu()
{
    m_radialMenu.cancel();
    m_radialDevice.clear();
    m_radialSerial.clear();
    m_radialControl = 0;
}

void ButtonActionDispatcher::onDeviceRemoved(const QString &serial)
{
    if (serial == m_radialSerial) cancelRadialMenu();
    m_state.remove(serial);
}

void ButtonActionDispatcher::onDeviceStateChanged(PhysicalDevice *device)
{
    if (device != m_radialDevice) return;
    DeviceSession *session = device ? device->primary() : nullptr;
    if (!session || !session->isConnected()) cancelRadialMenu();
}

void ButtonActionDispatcher::onProfileApplied(const QString &serial)
{
    if (serial == m_radialSerial) cancelRadialMenu();
    auto it = m_state.find(serial);
    if (it != m_state.end()) it->thumbAccum = 0;
}

void ButtonActionDispatcher::onGestureRaw(PhysicalDevice *device, int16_t dx, int16_t dy)
{
    if (!device || !device->primary()) return;
    auto &state = m_state[device->deviceSerial()];
    if (state.gestureActive) {
        state.gestureAccumX += dx;
        state.gestureAccumY += dy;
    }
}

void ButtonActionDispatcher::onDivertedButtonPressed(PhysicalDevice *device,
                                                     uint16_t controlId, bool pressed)
{
    DeviceSession *session = device ? device->primary() : nullptr;
    if (!session) return;
    const QString serial = device->deviceSerial();
    if (serial.isEmpty()) return;
    auto &state = m_state[serial];

    if (!pressed && serial == m_radialSerial
        && (controlId == 0 || controlId == m_radialControl)) {
        const bool heldToSelect = m_radialPressTimer.isValid()
            && m_radialPressTimer.elapsed() >= 500;
        m_radialControl = 0;
        m_radialPressTimer.invalidate();
        if (heldToSelect) m_radialMenu.activateHovered();
        return;
    }

    const Profile &hwProfile = m_profileEngine->cachedProfile(
        serial, m_profileEngine->hardwareProfile(serial));

    if (!pressed && state.gestureActive
        && (controlId == 0 || controlId == state.gestureControlId)) {
        state.gestureActive = false;
        int dx = state.gestureAccumX;
        int dy = state.gestureAccumY;

        QString dir;
        if (std::abs(dx) > kGestureThreshold || std::abs(dy) > kGestureThreshold) {
            if (std::abs(dx) > std::abs(dy))
                dir = dx > 0 ? "right" : "left";
            else
                dir = dy > 0 ? "down" : "up";
        } else {
            dir = "click";
        }

        auto it = hwProfile.gestures.find(dir);
        if (it == hwProfile.gestures.end() || it->second.type == ButtonAction::Default)
            return;

        // Mirrors the PresetRef branch in the press path below: if the action
        // is a PresetRef, resolve via the desktop integration to a concrete
        // ButtonAction, then fire it via the executor. Otherwise fire the
        // stored action directly.
        ButtonAction toFire = it->second;
        if (toFire.type == ButtonAction::PresetRef) {
            if (!m_desktop) {
                qCWarning(lcApp) << "gesture preset" << toFire.payload
                                 << "requested but desktop integration is null";
                return;
            }
            auto resolved = m_desktop->resolveNamedAction(toFire.payload);
            if (!resolved.has_value()) {
                qCWarning(lcApp) << "gesture preset" << toFire.payload
                                 << "not resolvable on" << m_desktop->variantKey();
                return;
            }
            toFire = *resolved;
        }
        m_actionExecutor->executeAction(toFire);
        return;
    }

    if (!pressed) return;

    const IDevice *descriptor = device->descriptor();
    if (!descriptor) return;
    int idx = -1;
    for (const auto &ctrl : descriptor->controls()) {
        if (ctrl.controlId == controlId) {
            idx = ctrl.buttonIndex;
            break;
        }
    }
    if (idx < 0) return;

    const auto &ba = (static_cast<std::size_t>(idx) < hwProfile.buttons.size())
        ? hwProfile.buttons[static_cast<std::size_t>(idx)]
        : ButtonAction{ButtonAction::Default, {}};

    qCDebug(lcApp) << "button" << idx << "action type=" << ba.type << "payload=" << ba.payload;

    if (ba.type == ButtonAction::Default) return;

    if (ba.type == ButtonAction::RadialMenu) {
        if (!m_desktop || !m_desktop->supportsActionRing()) return;
        if (m_radialMenu.isActive()) {
            if (m_radialDevice == device && m_radialControl == controlId) return;
            cancelRadialMenu();
            return;
        }
        state.gestureActive = false;
        state.gestureAccumX = 0;
        state.gestureAccumY = 0;
        m_radialDevice = device;
        m_radialSerial = serial;
        m_radialControl = controlId;
        m_radialPressTimer.start();
        m_radialMenu.begin(hwProfile.radialMenu);
        if (!m_radialMenu.isActive()) cancelRadialMenu();
        return;
    }

    if (ba.type == ButtonAction::SmartShiftToggle) {
        bool current = session->smartShiftEnabled();
        session->setSmartShift(!current, session->smartShiftThreshold());
        emit smartShiftChangedByButton(serial, !current, session->smartShiftThreshold());
    } else if (ba.type == ButtonAction::DpiCycle) {
        session->cycleDpi();
        emit dpiChangedByButton(serial, session->currentDPI());
    } else if ((ba.type == ButtonAction::Keystroke || ba.type == ButtonAction::Media)
               && !ba.payload.isEmpty()) {
        m_actionExecutor->injectKeystroke(ba.payload);
    } else if (ba.type == ButtonAction::GestureTrigger) {
        state.gestureAccumX = 0;
        state.gestureAccumY = 0;
        state.gestureActive = true;
        state.gestureControlId = controlId;
    } else if (ba.type == ButtonAction::AppLaunch && !ba.payload.isEmpty()) {
        m_actionExecutor->launchApp(ba.payload);
    } else if (ba.type == ButtonAction::PresetRef && !ba.payload.isEmpty()) {
        if (!m_desktop) {
            qCWarning(lcApp) << "preset action requested but desktop integration is null"
                             << ba.payload;
            return;
        }
        auto resolved = m_desktop->resolveNamedAction(ba.payload);
        if (!resolved.has_value()) {
            qCWarning(lcApp) << "preset" << ba.payload
                             << "not resolvable on" << m_desktop->variantKey();
            return;
        }
        m_actionExecutor->executeAction(*resolved);
    }
}

void ButtonActionDispatcher::executeRadialAction(const ButtonAction &action)
{
    QPointer<PhysicalDevice> device = m_radialDevice;
    const QString serial = m_radialSerial;
    cancelRadialMenu();
    DeviceSession *session = device ? device->primary() : nullptr;
    if (!session) return;
    session->playHaptic(0x01);

    if (action.type == ButtonAction::SmartShiftToggle) {
        const bool enabled = !session->smartShiftEnabled();
        session->setSmartShift(enabled, session->smartShiftThreshold());
        emit smartShiftChangedByButton(serial, enabled, session->smartShiftThreshold());
        return;
    }
    if (action.type == ButtonAction::DpiCycle) {
        session->cycleDpi();
        emit dpiChangedByButton(serial, session->currentDPI());
        return;
    }

    ButtonAction toFire = action;
    if (toFire.type == ButtonAction::PresetRef) {
        if (!m_desktop) return;
        const auto resolved = m_desktop->resolveNamedAction(toFire.payload);
        if (!resolved.has_value()) return;
        toFire = *resolved;
    }
    m_actionExecutor->executeAction(toFire);
}

void ButtonActionDispatcher::executeRadialAdjustment(const QString &adjustment, int steps)
{
    if (!m_radialDevice
        || (adjustment != QLatin1String("volume")
            && adjustment != QLatin1String("brightness"))) return;
    if (DeviceSession *session = m_radialDevice->primary())
        session->playHaptic(0x04);
    if (steps > 0)
        m_actionExecutor->injectKeystroke(adjustment == QLatin1String("brightness")
            ? QStringLiteral("BrightnessUp") : QStringLiteral("VolumeUp"));
    else if (steps < 0)
        m_actionExecutor->injectKeystroke(adjustment == QLatin1String("brightness")
            ? QStringLiteral("BrightnessDown") : QStringLiteral("VolumeDown"));
    else if (adjustment == QLatin1String("volume"))
        m_actionExecutor->injectKeystroke(QStringLiteral("Mute"));
}

void ButtonActionDispatcher::onThumbWheelRotation(PhysicalDevice *device, int delta)
{
    DeviceSession *session = device ? device->primary() : nullptr;
    if (!session) return;
    auto &state = m_state[device->deviceSerial()];

    const QString &mode = session->thumbWheelMode();
    int normalized = delta * session->thumbWheelDefaultDirection();
    qCDebug(lcInput) << "thumbWheel raw=" << delta << "normalized=" << normalized
                      << "mode=" << mode << "invert=" << session->thumbWheelInvert();
    state.thumbAccum += normalized;

    if (std::abs(state.thumbAccum) < kThumbThreshold)
        return;

    int steps = state.thumbAccum / kThumbThreshold;
    state.thumbAccum %= kThumbThreshold;

    qCDebug(lcInput) << "thumbWheel steps=" << steps << "accum=" << state.thumbAccum;
    for (int i = 0; i < std::abs(steps); ++i) {
        if (mode == "scroll") {
            int dir = steps > 0 ? 1 : -1;
            qCDebug(lcInput) << "thumbWheel action: HScroll" << dir;
            m_actionExecutor->injectHorizontalScroll(dir);
        } else if (mode == "volume") {
            QString key = steps > 0 ? "VolumeUp" : "VolumeDown";
            qCDebug(lcInput) << "thumbWheel action:" << key;
            m_actionExecutor->injectKeystroke(key);
        } else if (mode == "zoom") {
            int dir = steps > 0 ? 1 : -1;
            qCDebug(lcInput) << "thumbWheel action: CtrlScroll" << dir;
            m_actionExecutor->injectCtrlScroll(dir);
        }
    }
}

} // namespace logitune
