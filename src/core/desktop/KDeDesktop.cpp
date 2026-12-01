#include "desktop/KDeDesktop.h"
#include "logging/LogManager.h"
#include "actions/ActionPresetRegistry.h"
#include <optional>
#include <algorithm>
#include <memory>
#include <QCoreApplication>
#include <QCursor>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusReply>
#include <QDir>
#include <QGuiApplication>
#include <QJsonObject>
#include <QProcessEnvironment>
#include <QScreen>
#include <QTemporaryFile>

namespace logitune {
namespace {

QDBusMessage scriptingCall(const QString &method)
{
    return QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"),
                                          QStringLiteral("/Scripting"),
                                          QStringLiteral("org.kde.kwin.Scripting"),
                                          method);
}

void unloadScript(const QString &name)
{
    if (name.isEmpty()) return;
    QDBusMessage message = scriptingCall(QStringLiteral("unloadScript"));
    message << name;
    QDBusConnection::sessionBus().asyncCall(message);
}

} // namespace

KDeDesktop::KDeDesktop(QObject *parent)
    : LinuxDesktopBase(parent)
{
    static int instance = 0;
    m_actionRingObjectPath = QStringLiteral("/Logitune/KDeDesktop%1").arg(++instance);
    m_actionRingTimeout.setSingleShot(true);
    m_actionRingTimeout.setInterval(200);
    connect(&m_actionRingTimeout, &QTimer::timeout,
            this, &KDeDesktop::actionRingRequestFailed);
}

KDeDesktop::~KDeDesktop()
{
    if (!m_focusWatcherName.isEmpty()) {
        unloadScript(m_focusWatcherName);
        QDBusConnection::sessionBus().unregisterObject(
            m_actionRingObjectPath + QStringLiteral("/FocusWatcher"));
    }
    if (m_actionRingRequest >= 0)
        cancelActionRingPlacement(m_actionRingRequest);
    if (m_actionRingObjectRegistered)
        QDBusConnection::sessionBus().unregisterObject(m_actionRingObjectPath);
}

QPoint KDeDesktop::actionRingPlacement(const QPoint &cursor, const QRect &available,
                                       const QSize &windowSize, const QPoint &anchor)
{
    const QPoint desired = cursor - anchor;
    const int maxX = std::max(available.left(), available.x() + available.width()
                                                    - windowSize.width());
    const int maxY = std::max(available.top(), available.y() + available.height()
                                                   - windowSize.height());
    return {std::clamp(desired.x(), available.left(), maxX),
            std::clamp(desired.y(), available.top(), maxY)};
}

void KDeDesktop::cancelActionRingPlacement(int requestId)
{
    if (requestId != m_actionRingRequest) return;
    m_actionRingTimeout.stop();
    m_actionRingRequest = -1;
    unloadScript(m_actionRingScriptName);
    m_actionRingScriptName.clear();
}

void KDeDesktop::actionRingRequestFailed()
{
    if (m_actionRingRequest < 0) return;
    const int requestId = m_actionRingRequest;
    cancelActionRingPlacement(requestId);
    emit actionRingPlacementFailed(requestId);
}

void KDeDesktop::actionRingCursorPosition(int requestId, int x, int y)
{
    if (requestId != m_actionRingRequest) return;
    const QPoint cursor(x, y);
    QScreen *screen = QGuiApplication::screenAt(cursor);
    if (!screen) screen = QGuiApplication::primaryScreen();
    if (!screen) {
        actionRingRequestFailed();
        return;
    }
    const QRect geometry = screen->availableGeometry();
    const QPoint position = actionRingPlacement(cursor, geometry, m_actionRingSize,
                                                m_actionRingAnchor);
    cancelActionRingPlacement(requestId);
    emit actionRingPlacementReady(requestId, position, geometry, cursor);
}

void KDeDesktop::requestActionRingPlacement(int requestId, const QSize &windowSize,
                                            const QPoint &anchor)
{
    if (m_actionRingRequest >= 0)
        cancelActionRingPlacement(m_actionRingRequest);
    m_actionRingRequest = requestId;
    m_actionRingSize = windowSize;
    m_actionRingAnchor = anchor;

    if (!QGuiApplication::platformName().startsWith(QStringLiteral("wayland"))) {
        const QPoint cursor = QCursor::pos();
        actionRingCursorPosition(requestId, cursor.x(), cursor.y());
        return;
    }

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!m_actionRingObjectRegistered) {
        m_actionRingObjectRegistered = bus.registerObject(
            m_actionRingObjectPath, this, QDBusConnection::ExportAllSlots);
    }
    if (!m_actionRingObjectRegistered) {
        actionRingRequestFailed();
        return;
    }

    m_actionRingScriptName = QStringLiteral("logitune_action_ring_%1_%2_%3")
        .arg(QCoreApplication::applicationPid())
        .arg(m_actionRingObjectPath.section('/', -1))
        .arg(requestId);
    const QString scriptName = m_actionRingScriptName;
    auto script = std::make_shared<QTemporaryFile>(
        QDir::tempPath() + QStringLiteral("/logitune-action-ring-XXXXXX.js"));
    if (!script->open()) {
        actionRingRequestFailed();
        return;
    }
    const QByteArray source = QStringLiteral(
        "var p = workspace.cursorPos;\n"
        "callDBus('%1', '%2', 'com.logitune.KDeDesktop', "
        "'actionRingCursorPosition', %3, p.x, p.y);\n")
        .arg(bus.baseService(), m_actionRingObjectPath)
        .arg(requestId)
        .toUtf8();
    if (script->write(source) != source.size() || !script->flush()) {
        actionRingRequestFailed();
        return;
    }

    QDBusMessage load = scriptingCall(QStringLiteral("loadScript"));
    load << script->fileName() << scriptName;
    m_actionRingTimeout.start();
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(load, 200), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, watcher,
            [this, watcher, requestId, scriptName, script]() {
        const QDBusPendingReply<int> reply = *watcher;
        watcher->deleteLater();
        if (requestId != m_actionRingRequest) {
            unloadScript(scriptName);
            return;
        }
        if (reply.isError() || reply.value() < 0) {
            actionRingRequestFailed();
            return;
        }
        QDBusMessage run = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.KWin"),
            QStringLiteral("/Scripting/Script%1").arg(reply.value()),
            QStringLiteral("org.kde.kwin.Script"), QStringLiteral("run"));
        auto *running = new QDBusPendingCallWatcher(
            QDBusConnection::sessionBus().asyncCall(run, 200), this);
        connect(running, &QDBusPendingCallWatcher::finished, running,
                [this, running, requestId, script]() {
            const QDBusPendingReply<> result = *running;
            running->deleteLater();
            if (requestId == m_actionRingRequest && result.isError())
                actionRingRequestFailed();
        });
    });
}

void KDeDesktop::start()
{
    // Connect to the KWin script engine D-Bus interface to detect window changes.
    // KWin exposes window activity via org.kde.KWin on the session bus.
    m_kwin = new QDBusInterface(
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("/KWin"),
        QStringLiteral("org.kde.KWin"),
        QDBusConnection::sessionBus(),
        this);

    if (!m_kwin->isValid()) {
        m_available = false;
        return;
    }

    m_available = true;

    // KWin 5.x emits activeClientChanged, KDE 6 removed it.
    // Keep the legacy signal and use a script for Plasma 6.
    QDBusConnection::sessionBus().connect(
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("/KWin"),
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("activeClientChanged"),
        this,
        SLOT(onActiveWindowChanged()));

    QTimer::singleShot(500, this, &KDeDesktop::startFocusWatcher);
}

bool KDeDesktop::available() const
{
    return m_available;
}

QString KDeDesktop::desktopName() const
{
    return QStringLiteral("KDE");
}

QStringList KDeDesktop::detectedCompositors() const
{
    QStringList compositors;
    const QString desktop = QProcessEnvironment::systemEnvironment()
                                .value(QStringLiteral("XDG_CURRENT_DESKTOP"));
    if (desktop.contains(QStringLiteral("KDE"), Qt::CaseInsensitive))
        compositors << QStringLiteral("KWin");
    return compositors;
}

void KDeDesktop::onActiveWindowChanged()
{
    if (!m_kwin || !m_kwin->isValid())
        return;

    // Ask KWin for the active client's details.
    // We call org.kde.KWin.activeClient() to get the window id, then query
    // org.kde.KWin.Client (the active window's interface) for resourceClass / caption.
    QDBusMessage reply = m_kwin->call(QStringLiteral("activeClient"));
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
        return;

    // The active client is returned as an object path or int depending on KWin version.
    // For KWin >= 5.23 it is an object path under /org/kde/KWin/Clients/<id>.
    QString wmClass;
    QString title;

    QVariant clientVariant = reply.arguments().first();
    QString clientPath = clientVariant.toString();

    if (!clientPath.isEmpty()) {
        QDBusInterface clientIface(
            QStringLiteral("org.kde.KWin"),
            clientPath,
            QStringLiteral("org.kde.KWin.Window"),
            QDBusConnection::sessionBus());

        if (clientIface.isValid()) {
            wmClass = clientIface.property("resourceClass").toString();
            title   = clientIface.property("caption").toString();
        }
    }

    emit activeWindowChanged(wmClass, title);
}

void KDeDesktop::startFocusWatcher()
{
    if (!m_focusWatcherName.isEmpty()) return;

    QDBusConnection bus = QDBusConnection::sessionBus();
    const QString path = m_actionRingObjectPath + QStringLiteral("/FocusWatcher");
    const QString name = QStringLiteral("logitune_focus_watcher_%1_%2")
        .arg(QCoreApplication::applicationPid())
        .arg(m_actionRingObjectPath.section('/', -1));
    const QByteArray source = QStringLiteral(
        "function update() {\n"
        "    var c = workspace.activeWindow;\n"
        "    if (c) {\n"
        "        callDBus('%1', '%2', 'com.logitune.KDeDesktop', 'focusChanged',\n"
        "                 String(c.resourceClass), String(c.caption),\n"
        "                 String(c.desktopFileName || ''));\n"
        "    }\n"
        "}\n"
        "workspace.windowActivated.connect(update);\n"
        "update();\n").arg(bus.baseService(), path).toUtf8();
    QTemporaryFile script(QDir::tempPath() + QStringLiteral("/logitune-focus-XXXXXX.js"));
    if (!script.open() || script.write(source) != source.size() || !script.flush()) {
        qCWarning(lcFocus) << "Cannot write KWin focus watcher" << script.errorString();
        return;
    }
    if (!bus.registerObject(path, this, QDBusConnection::ExportAllSlots)) {
        qCWarning(lcFocus) << "Cannot export KWin focus watcher" << bus.lastError();
        return;
    }

    QDBusMessage load = scriptingCall(QStringLiteral("loadScript"));
    load << script.fileName() << name;
    const QDBusReply<int> loaded = bus.call(load, QDBus::Block, 1000);
    if (!loaded.isValid() || loaded.value() < 0) {
        qCWarning(lcFocus) << "Cannot load KWin focus watcher" << loaded.error();
        bus.unregisterObject(path);
        unloadScript(name);
        return;
    }

    const QDBusMessage run = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.KWin"),
        QStringLiteral("/Scripting/Script%1").arg(loaded.value()),
        QStringLiteral("org.kde.kwin.Script"), QStringLiteral("run"));
    const QDBusReply<void> started = bus.call(run, QDBus::Block, 1000);
    if (!started.isValid()) {
        qCWarning(lcFocus) << "Cannot start KWin focus watcher" << started.error();
        bus.unregisterObject(path);
        unloadScript(name);
        return;
    }
    m_focusWatcherName = name;
}

void KDeDesktop::focusChanged(const QString &resourceClass, const QString &title,
                              const QString &desktopFileName)
{
    // Resolve to canonical app ID: the .desktop file completeBaseName, which is
    // what the "add profile" picker records (runningApplications()).
    // KWin's desktopFileName is the Wayland app_id and is not always a .desktop
    // ID: flatpak Chrome reports "google-chrome" but ships
    // com.google.Chrome.desktop with StartupWMClass=google-chrome.
    // 1. desktopFileName when it names an installed .desktop file
    // 2. the .desktop file claiming desktopFileName / resourceClass through
    //    StartupWMClass or its reverse-DNS tail ("zoom" -> "us.zoom.Zoom")
    // 3. KWin's own name when no installed .desktop file claims the window
    const QString kwinId = desktopFileName.isEmpty() ? resourceClass : desktopFileName;
    QString appId = findDesktopFile(kwinId);
    if (appId.isEmpty() && kwinId != resourceClass)
        appId = findDesktopFile(resourceClass);
    if (appId.isEmpty())
        appId = kwinId;

    if (appId == m_lastWmClass) return;
    if (appId != kwinId)
        qCDebug(lcFocus) << "KWin window" << kwinId << "resolved to desktop file" << appId;
    m_lastWmClass = appId;
    emit activeWindowChanged(appId, title);
}

void KDeDesktop::blockGlobalShortcuts(bool block)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.kglobalaccel"),
        QStringLiteral("/kglobalaccel"),
        QStringLiteral("org.kde.KGlobalAccel"),
        QStringLiteral("blockGlobalShortcuts"));
    msg << block;
    QDBusConnection::sessionBus().call(msg, QDBus::NoBlock);
}

QString KDeDesktop::variantKey() const
{
    return QStringLiteral("kde");
}

std::optional<ButtonAction> KDeDesktop::resolveNamedAction(const QString &id) const
{
    if (!m_registry)
        return std::nullopt;

    const QJsonObject variant = m_registry->variantData(id, QStringLiteral("kde"));
    if (variant.isEmpty())
        return std::nullopt;

    // kglobalaccel: invoke a named action by DBus. Encoded as a five-field
    // comma-separated payload: service,path,interface,method,arg
    // The DBus fields cannot contain commas by construction; the action name
    // (arg) must not contain commas either (no escape is supported). Every
    // kglobalaccel action we ship is comma-free.
    if (variant.contains(QStringLiteral("kglobalaccel"))) {
        const QJsonObject spec = variant.value(QStringLiteral("kglobalaccel")).toObject();
        const QString component = spec.value(QStringLiteral("component")).toString();
        const QString name = spec.value(QStringLiteral("name")).toString();
        if (component.isEmpty() || name.isEmpty())
            return std::nullopt;

        const QString payload =
            QStringLiteral("org.kde.kglobalaccel,/component/") + component +
            QStringLiteral(",org.kde.kglobalaccel.Component,invokeShortcut,") + name;
        return ButtonAction{ButtonAction::DBus, payload};
    }

    // app-launch: simpler, same transport as the existing AppLaunch type.
    if (variant.contains(QStringLiteral("app-launch"))) {
        const QJsonObject spec = variant.value(QStringLiteral("app-launch")).toObject();
        const QString binary = spec.value(QStringLiteral("binary")).toString();
        if (binary.isEmpty())
            return std::nullopt;
        return ButtonAction{ButtonAction::AppLaunch, binary};
    }

    return std::nullopt;
}

} // namespace logitune
