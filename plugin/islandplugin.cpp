/*
 * Created on Mon Dec  7 18:12:00 2026
 *
 * @author: macbuildssys
 */

#include "islandplugin.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDir>
#include <QFile>
#include <KWindowEffects>
#include <KWindowShadow>
#include <KIO/ApplicationLauncherJob>
#include <KIO/OpenUrlJob>
#include <KService>
#include <Solid/Device>
#include <Solid/DeviceNotifier>
#include <Solid/StorageAccess>
#include <Solid/SolidNamespace>
#include <Solid/StorageDrive>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlProperty>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegion>
#include <QStandardPaths>

using namespace Qt::StringLiterals;

namespace
{
const QString brightnessService = u"org.kde.ScreenBrightness"_s;
const QString brightnessPath = u"/org/kde/ScreenBrightness"_s;
const QString powerService = u"org.freedesktop.UPower"_s;
const QString powerPath = u"/org/freedesktop/UPower"_s;
const QString batteryPath = u"/org/freedesktop/UPower/devices/DisplayDevice"_s;
const QString propertiesInterface = u"org.freedesktop.DBus.Properties"_s;

// Reads one property without ever blocking the desktop
template<typename Handler>
void readProperty(const QDBusConnection &bus, const QString &service, const QString &path, const QString &interface,
                  const QString &name, QObject *context, Handler handler)
{
    QDBusMessage call = QDBusMessage::createMethodCall(service, path, propertiesInterface, u"Get"_s);
    call << interface << name;
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(call), context);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, context, [handler](QDBusPendingCallWatcher *done) {
        const QDBusPendingReply<QDBusVariant> reply = *done;
        if (!reply.isError()) {
            handler(reply.value().variant());
        }
        done->deleteLater();
    });
}
}

bool InputRegion::supported() const
{
    const QStringList desktops = qEnvironmentVariable("XDG_CURRENT_DESKTOP").split(u':');
    return QGuiApplication::platformName().startsWith(u"wayland"_s) && desktops.contains(u"KDE"_s);
}

void InputRegion::apply(QWindow *window, const QVariantList &rects) const
{
    if (!window) {
        return;
    }
    QRegion region;
    for (const QVariant &entry : rects) {
        const QVariantMap rect = entry.toMap();
        region += QRect(rect.value(u"x"_s).toInt(), rect.value(u"y"_s).toInt(),
                        rect.value(u"width"_s).toInt(), rect.value(u"height"_s).toInt());
    }
    // An empty mask would make the whole window take clicks, so keep one pixel
    window->setMask(region.isEmpty() ? QRegion(0, 0, 1, 1) : region);
}

namespace
{
// Name and icon from the main part of a desktop file
std::pair<QString, QString> readApp(const QString &path)
{
    std::pair<QString, QString> app;
    QFile file(path);
    if (path.isEmpty() || !file.open(QIODevice::ReadOnly)) {
        return app;
    }
    bool mainGroup = false;
    while (!file.atEnd()) {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            mainGroup = line == QLatin1String("[Desktop Entry]");
        } else if (mainGroup && line.startsWith(QLatin1String("Name="))) {
            app.first = line.mid(5);
        } else if (mainGroup && line.startsWith(QLatin1String("Icon="))) {
            app.second = line.mid(5);
        }
    }
    return app;
}

QString iconOfFile(const QString &entry)
{
    // The name comes from the player, so it must not wander off into other folders
    if (entry.isEmpty() || entry.contains(QLatin1Char('/'))) {
        return {};
    }
    // Snap packages put their own name in front, as in spotify_spotify
    for (const QString &file : {entry, entry + QLatin1Char('_') + entry}) {
        const QString path = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, file + QLatin1String(".desktop"));
        const QString icon = readApp(path).second;
        if (!icon.isEmpty()) {
            return icon;
        }
    }
    return {};
}

// An app called exactly this, or with a maker's name around it, as in Google Chrome
QString iconOfName(const QString &name)
{
    if (name.size() < 3) {
        return {};
    }
    QString close;
    const QStringList folders = QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation);
    for (const QString &folder : folders) {
        const QDir dir(folder);
        const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name);
        for (const QString &file : files) {
            const auto [title, icon] = readApp(dir.filePath(file));
            if (icon.isEmpty()) {
                continue;
            }
            if (title.compare(name, Qt::CaseInsensitive) == 0) {
                return icon;
            }
            if (close.isEmpty()
                && (title.startsWith(name + QLatin1Char(' '), Qt::CaseInsensitive)
                    || title.endsWith(QLatin1Char(' ') + name, Qt::CaseInsensitive))) {
                close = icon;
            }
        }
    }
    return close;
}
}

QList<int> AppIcons::parents(int pid) const
{
    QList<int> found;
    while (found.size() < 3) {
        QFile file(u"/proc/%1/stat"_s.arg(pid));
        if (!file.open(QIODevice::ReadOnly)) {
            break;
        }
        // The name sits in brackets and may hold spaces, so count from its end
        const QByteArray line = file.readAll();
        const QList<QByteArray> fields = line.mid(line.lastIndexOf(')') + 2).split(' ');
        pid = fields.size() > 1 ? fields.at(1).toInt() : 0;
        if (pid <= 1) {
            break;
        }
        found.append(pid);
    }
    return found;
}

QVariantList AppIcons::installed() const
{
    QMap<QString, QString> apps;
    QSet<QString> seen;
    const QStringList folders = QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation);
    for (const QString &folder : folders) {
        const QDir dir(folder);
        const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files);
        for (const QString &file : files) {
            const QString id = file.chopped(8);
            // A file in the user's folder replaces the system one
            QFile desktop(dir.filePath(file));
            if (seen.contains(id) || !desktop.open(QIODevice::ReadOnly)) {
                continue;
            }
            seen.insert(id);
            bool main = false;
            bool shown = true;
            QString title;
            while (!desktop.atEnd()) {
                const QString line = QString::fromUtf8(desktop.readLine()).trimmed();
                if (line.startsWith(QLatin1Char('['))) {
                    main = line == QLatin1String("[Desktop Entry]");
                } else if (main && line.startsWith(QLatin1String("Name="))) {
                    title = line.mid(5);
                } else if (main && (line == QLatin1String("NoDisplay=true") || line == QLatin1String("Hidden=true"))) {
                    shown = false;
                }
            }
            if (shown && !title.isEmpty()) {
                apps.insert(title.toLower() + QLatin1Char('\n') + id, title);
            }
        }
    }
    QVariantList list;
    for (auto app = apps.cbegin(); app != apps.cend(); ++app) {
        list.append(QVariantMap{{QStringLiteral("id"), app.key().section(QLatin1Char('\n'), 1)}, {QStringLiteral("name"), app.value()}});
    }
    return list;
}

QString AppIcons::find(const QString &entry, const QString &name) const
{
    QString icon = iconOfFile(entry);
    if (icon.isEmpty()) {
        icon = iconOfFile(name.toLower());
    }
    if (icon.isEmpty()) {
        icon = iconOfName(name);
    }
    if (icon.isEmpty() && QIcon::hasThemeIcon(entry)) {
        icon = entry;
    }
    return icon;
}

namespace
{
// The background item Plasma gives these windows. It announces its shape, and
// Plasma answers by asking the compositor to frost the screen behind it
QQuickItem *plasmaBackground(QQuickWindow *window)
{
    const QList<QQuickItem *> items = window->contentItem()->childItems();
    for (QQuickItem *item : items) {
        if (item->metaObject()->indexOfSignal("maskChanged()") >= 0) {
            return item;
        }
    }
    return nullptr;
}

// Frosting and shadow are drawn by the compositor, so hiding the content is not
// enough: without this an empty grey box stays on screen
void removeDecoration(QWindow *window)
{
    KWindowEffects::enableBlurBehind(window, false);
    KWindowEffects::enableBackgroundContrast(window, false);
    const QList<KWindowShadow *> shadows = qApp->findChildren<KWindowShadow *>();
    for (KWindowShadow *shadow : shadows) {
        if (shadow->window() == window && shadow->isCreated()) {
            shadow->destroy();
        }
    }
}

void restoreDecoration(QQuickWindow *window)
{
    if (QQuickItem *background = plasmaBackground(window)) {
        QMetaObject::invokeMethod(background, "maskChanged");
    }
    const QList<KWindowShadow *> shadows = qApp->findChildren<KWindowShadow *>();
    for (KWindowShadow *shadow : shadows) {
        if (shadow->window() == window && !shadow->isCreated()) {
            shadow->create();
        }
    }
}
}

PopupHider::PopupHider(QObject *parent)
    : QObject(parent)
{
    qGuiApp->installEventFilter(this);
}

PopupHider::~PopupHider()
{
    setTakeOsds(false);
    restoreAll();
}

void AppIcons::start(const QString &entry) const
{
    const KService::Ptr service = KService::serviceByDesktopName(entry);
    if (service) {
        (new KIO::ApplicationLauncherJob(service))->start();
    }
}

Drives::Drives(QObject *parent)
    : QObject(parent)
{
    auto *notifier = Solid::DeviceNotifier::instance();
    connect(notifier, &Solid::DeviceNotifier::deviceAdded, this, [this](const QString &udi) {
        add(udi, true);
    });
    connect(notifier, &Solid::DeviceNotifier::deviceRemoved, this, &Drives::remove);
    const auto present = Solid::Device::listFromType(Solid::DeviceInterface::StorageAccess);
    for (const Solid::Device &device : present) {
        add(device.udi(), false);
    }
}

QVariantList Drives::drives() const
{
    QVariantList list;
    for (const QVariantMap &drive : m_drives) {
        list.append(drive);
    }
    return list;
}

void Drives::add(const QString &udi, bool announce)
{
    Solid::Device device(udi);
    if (!device.is<Solid::StorageAccess>() || m_drives.contains(udi)) {
        return;
    }
    // The disk that holds this volume says whether it can be unplugged
    Solid::Device disk = device;
    while (disk.isValid() && !disk.is<Solid::StorageDrive>()) {
        disk = disk.parent();
    }
    const auto *drive = disk.as<Solid::StorageDrive>();
    if (!drive || !(drive->isRemovable() || drive->isHotpluggable())) {
        return;
    }
    const QString name = device.description();
    const QString icon = device.icon();
    auto *access = device.as<Solid::StorageAccess>();
    m_devices.insert(udi, device);
    m_drives.insert(udi, {{u"udi"_s, udi}, {u"name"_s, name}, {u"icon"_s, icon}, {u"disk"_s, disk.udi()},
                          {u"mounted"_s, access->isAccessible()}, {u"busy"_s, false}});

    connect(access, &Solid::StorageAccess::accessibilityChanged, this, [this, udi](bool accessible) {
        set(udi, u"mounted"_s, accessible);
    });
    connect(access, &Solid::StorageAccess::setupDone, this, [this, udi](Solid::ErrorType error) {
        if (!m_mounting.remove(udi)) {
            return;
        }
        set(udi, u"busy"_s, false);
        if (error == Solid::NoError) {
            open(udi);
        } else {
            report(udi, error);
        }
    });
    connect(access, &Solid::StorageAccess::teardownDone, this, [this, udi](Solid::ErrorType error) {
        if (!m_ejecting.remove(udi)) {
            return;
        }
        set(udi, u"busy"_s, false);
        if (error != Solid::NoError) {
            report(udi, error);
            return;
        }
        set(udi, u"mounted"_s, false);
        const QVariantMap done = m_drives.value(udi);
        bool safe = true;
        for (const QVariantMap &other : std::as_const(m_drives)) {
            safe = safe && !(other.value(u"disk"_s) == done.value(u"disk"_s) && other.value(u"mounted"_s).toBool());
        }
        Q_EMIT ejected(udi, done.value(u"name"_s).toString(), done.value(u"icon"_s).toString(), safe);
    });

    Q_EMIT drivesChanged();
    if (announce) {
        Q_EMIT connected(udi, name, icon);
    }
}

void Drives::mount(const QString &udi)
{
    auto *access = m_devices.value(udi).as<Solid::StorageAccess>();
    if (!access || m_drives.value(udi).value(u"busy"_s).toBool()) {
        return;
    }
    if (access->isAccessible()) {
        open(udi);
        return;
    }
    m_mounting.insert(udi);
    set(udi, u"busy"_s, true);
    if (!access->setup()) {
        m_mounting.remove(udi);
        set(udi, u"busy"_s, false);
        report(udi, Solid::OperationFailed);
    }
}

void Drives::eject(const QString &udi)
{
    auto *access = m_devices.value(udi).as<Solid::StorageAccess>();
    if (!access || !access->isAccessible() || m_drives.value(udi).value(u"busy"_s).toBool()) {
        return;
    }
    m_ejecting.insert(udi);
    set(udi, u"busy"_s, true);
    if (!access->teardown()) {
        m_ejecting.remove(udi);
        set(udi, u"busy"_s, false);
        report(udi, Solid::OperationFailed);
    }
}

void Drives::set(const QString &udi, const QString &key, const QVariant &value)
{
    auto drive = m_drives.find(udi);
    if (drive == m_drives.end() || drive->value(key) == value) {
        return;
    }
    drive->insert(key, value);
    Q_EMIT drivesChanged();
}

void Drives::open(const QString &udi)
{
    const auto *access = m_devices.value(udi).as<Solid::StorageAccess>();
    if (access && !access->filePath().isEmpty()) {
        auto *job = new KIO::OpenUrlJob(QUrl::fromLocalFile(access->filePath()), u"inode/directory"_s);
        job->start();
    }
}

void Drives::report(const QString &udi, int error)
{
    // Closing a password prompt is a choice, not a fault
    if (error == Solid::UserCanceled) {
        return;
    }
    const QVariantMap drive = m_drives.value(udi);
    const QString reason = error == Solid::DeviceBusy ? u"Still in use. Close its files and try again"_s
        : error == Solid::UnauthorizedOperation ? u"You are not allowed to do that"_s
                                                : u"That did not work"_s;
    Q_EMIT failed(udi, drive.value(u"name"_s).toString(), drive.value(u"icon"_s).toString(), reason);
}

void Drives::remove(const QString &udi)
{
    if (!m_drives.contains(udi)) {
        return;
    }
    const QVariantMap drive = m_drives.take(udi);
    m_devices.remove(udi);
    m_mounting.remove(udi);
    m_ejecting.remove(udi);
    Q_EMIT drivesChanged();
    Q_EMIT removed(udi, drive.value(u"name"_s).toString(), drive.value(u"icon"_s).toString());
}

bool PopupHider::takeOsds() const
{
    return m_takeOsds;
}

void PopupHider::setTakeOsds(bool take)
{
    if (take == m_takeOsds) {
        return;
    }
    m_takeOsds = take;
    applyAll();
    Q_EMIT osdSettingsChanged();
}

QStringList PopupHider::keptOsds() const
{
    return m_keptOsds;
}

void PopupHider::setKeptOsds(const QStringList &icons)
{
    if (icons == m_keptOsds) {
        return;
    }
    m_keptOsds = icons;
    applyAll();
    Q_EMIT osdSettingsChanged();
}

void PopupHider::applyAll()
{
    const QWindowList windows = QGuiApplication::topLevelWindows();
    for (QWindow *window : windows) {
        apply(window);
    }
    updateOsds();
}

// Plasma uses one window for every kind of popup, so look again when it changes
void PopupHider::updateOsds()
{
    for (const QPointer<QWindow> &window : std::as_const(m_osds)) {
        if (auto *quick = qobject_cast<QQuickWindow *>(window.data())) {
            applyOsd(quick);
        }
    }
}

void PopupHider::applyOsd(QQuickWindow *window)
{
    const QString icon = window->property("icon").toString();
    bool wanted = m_takeOsds && !icon.isEmpty();
    for (const QString &start : std::as_const(m_keptOsds)) {
        wanted = wanted && !icon.startsWith(start);
    }
    if (!wanted) {
        // Leave windows alone that were never touched
        if (window->property("islandHidden").toBool()) {
            window->setProperty("islandHidden", false);
            window->contentItem()->setOpacity(1);
            restoreDecoration(window);
        }
        return;
    }
    window->setProperty("islandHidden", true);
    window->contentItem()->setOpacity(0);
    removeDecoration(window);
    // Not at once: while Plasma is still showing it, hiding would be undone
    QMetaObject::invokeMethod(
        this,
        [this, popup = QPointer<QQuickWindow>(window)] {
            if (!popup || !popup->isVisible() || !popup->property("islandHidden").toBool()) {
                return;
            }
            const bool progress = popup->property("showingProgress").toBool();
            const QVariant value = popup->property("osdValue");
            Q_EMIT osdShown(popup->property("icon").toString(), progress, progress ? value.toInt() : 0,
                            popup->property("osdMaxValue").toInt(),
                            progress ? popup->property("osdAdditionalText").toString() : value.toString());
            popup->hide();
        },
        Qt::QueuedConnection);
}

void PopupHider::hide(const QString &id)
{
    m_ids.insert(id);
    const QWindowList windows = QGuiApplication::topLevelWindows();
    for (QWindow *window : windows) {
        apply(window);
    }
}

// Plasma's countdown ends by taking away a notification's buttons. The card on
// the island stays until it is removed, so the countdown is held meanwhile
static void holdCountdown(QQuickWindow *window, bool hold)
{
    QQmlProperty timeout(window, QStringLiteral("modelTimeout"));
    if (!timeout.isValid()) {
        return;
    }
    const QVariant before = window->property("islandTimeout");
    if (hold) {
        if (!before.isValid()) {
            window->setProperty("islandTimeout", timeout.read());
        }
        timeout.write(0);
    } else if (before.isValid()) {
        timeout.write(before);
        window->setProperty("islandTimeout", QVariant());
    }
}

void PopupHider::setInvisible(QQuickWindow *window, bool invisible)
{
    const bool was = window->contentItem()->opacity() == 0;
    window->contentItem()->setOpacity(invisible ? 0 : 1);
    // Clicks must reach whatever is underneath an invisible popup
    window->setFlag(Qt::WindowTransparentForInput, invisible);
    window->setMask(invisible ? QRegion(0, 0, 1, 1) : QRegion());
    holdCountdown(window, invisible);
    if (invisible) {
        removeDecoration(window);
        // Plasma frosts it again whenever it changes size, so answer each time
        if (QQuickItem *background = plasmaBackground(window)) {
            connect(background, SIGNAL(maskChanged()), this, SLOT(onShapeChanged()), Qt::UniqueConnection);
        }
    } else if (was) {
        restoreDecoration(window);
    }
    // The compositor only hears about it with the next frame
    window->update();
}

void PopupHider::onShapeChanged()
{
    auto *background = qobject_cast<QQuickItem *>(sender());
    QQuickWindow *window = background ? background->window() : nullptr;
    if (window && window->contentItem()->opacity() == 0) {
        removeDecoration(window);
    }
}

void PopupHider::restore(const QString &id)
{
    m_ids.remove(id);
    const auto hidden = m_hidden;
    for (const QPointer<QWindow> &window : hidden) {
        auto *quick = qobject_cast<QQuickWindow *>(window.data());
        if (quick && quick->property("notificationId").toString() == id) {
            setInvisible(quick, false);
            m_hidden.removeAll(window);
        }
    }
}

void PopupHider::forget(const QString &id)
{
    // The popup is on its way out, so leave it invisible while it closes
    m_ids.remove(id);
}

void PopupHider::restoreAll()
{
    for (const QPointer<QWindow> &window : std::as_const(m_hidden)) {
        if (auto *quick = qobject_cast<QQuickWindow *>(window.data())) {
            setInvisible(quick, false);
        }
    }
    m_hidden.clear();
    m_ids.clear();
}

bool PopupHider::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::Show || event->type() == QEvent::Expose) {
        if (auto *window = qobject_cast<QWindow *>(watched)) {
            apply(window);
        }
    }
    return false;
}

void PopupHider::apply(QWindow *window)
{
    // Only Plasma's own notification popups, and only the ones asked for
    auto *quick = qobject_cast<QQuickWindow *>(window);
    if (quick && quick->inherits("OsdWindow")) {
        if (!m_osds.contains(window)) {
            if (!m_takeOsds) {
                return;
            }
            m_osds.append(window);
            connect(quick, SIGNAL(iconChanged()), this, SLOT(updateOsds()));
        }
        applyOsd(quick);
        return;
    }
    if (!quick || !quick->inherits("NotificationWindow")
        || !m_ids.contains(quick->property("notificationId").toString())) {
        return;
    }
    // Repeated on purpose: the first time there may be nothing on screen yet
    setInvisible(quick, true);
    if (!m_hidden.contains(window)) {
        m_hidden.append(window);
    }
}

CaptureChoice::CaptureChoice(QObject *parent)
    : QObject(parent)
{
    // The first of these is claimed as soon as Spectacle starts, well before it
    // is ready to capture
    const QString spectacle = u"org.kde.spectacle"_s;
    const QDBusConnection bus = QDBusConnection::sessionBus();
    auto *watcher = new QDBusServiceWatcher(spectacle, bus, QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
            [this](const QString &, const QString &, const QString &owner) {
                m_screenshotting = !owner.isEmpty();
                Q_EMIT screenshottingChanged();
            });
    m_screenshotting = bus.interface() && bus.interface()->isServiceRegistered(spectacle);
}

bool CaptureChoice::screenshotting() const
{
    return m_screenshotting;
}

bool CaptureChoice::leftOut() const
{
    return m_leftOut;
}

void CaptureChoice::setLeftOut(bool leftOut)
{
    if (leftOut == m_leftOut) {
        return;
    }
    m_leftOut = leftOut;
    run(leftOut);
    Q_EMIT leftOutChanged();
}

void CaptureChoice::run(bool leftOut) const
{
    const QString name = u"perch-capture"_s;
    const QString path = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + u"/perch-capture.js"_s;
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return;
    }
    file.write(u"function mark(w) {\n"
               "    if (w.pid === %1 && Math.round(w.frameGeometry.width) === %2 && Math.round(w.frameGeometry.height) === %3)\n"
               "        w.excludeFromCapture = %4;\n"
               "}\n"
               "workspace.windowList().forEach(mark);\n"
               "workspace.windowAdded.connect(mark);\n"_s.arg(QCoreApplication::applicationPid())
                   .arg(m_size.width())
                   .arg(m_size.height())
                   .arg(leftOut ? u"true"_s : u"false"_s)
                   .toUtf8());
    file.close();

    QDBusConnection bus = QDBusConnection::sessionBus();
    const auto call = [&bus](const QString &method, const QVariantList &arguments) {
        QDBusMessage message = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Scripting"_s, u"org.kde.kwin.Scripting"_s, method);
        message.setArguments(arguments);
        bus.asyncCall(message);
    };
    call(u"unloadScript"_s, {name});
    call(u"loadScript"_s, {path, name});
    call(u"start"_s, {});
}

ScreenBrightness::ScreenBrightness(QObject *parent)
    : QObject(parent)
{
    QDBusConnection::sessionBus().connect(brightnessService, brightnessPath, brightnessService, u"BrightnessChanged"_s,
                                          this, SLOT(onBrightnessChanged(QString, int, QString, QString)));
}

void ScreenBrightness::onBrightnessChanged(const QString &display, int brightness, const QString &, const QString &)
{
    const int known = m_maximum.value(display);
    if (known > 0) {
        Q_EMIT changed(qreal(brightness) / known);
        return;
    }
    readProperty(QDBusConnection::sessionBus(), brightnessService, brightnessPath + u'/' + display,
                 u"org.kde.ScreenBrightness.Display"_s, u"MaxBrightness"_s, this, [this, display, brightness](const QVariant &value) {
                     const int maximum = value.toInt();
                     if (maximum > 0) {
                         m_maximum.insert(display, maximum);
                         Q_EMIT changed(qreal(brightness) / maximum);
                     }
                 });
}

Power::Power(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::systemBus();
    bus.connect(powerService, powerPath, propertiesInterface, u"PropertiesChanged"_s,
                this, SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
    readProperty(bus, powerService, powerPath, powerService, u"OnBattery"_s, this, [this](const QVariant &value) {
        m_onBattery = value.toBool() ? 1 : 0;
    });
}

void Power::onPropertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &)
{
    if (interface != powerService || !changed.contains(u"OnBattery"_s)) {
        return;
    }
    const int onBattery = changed.value(u"OnBattery"_s).toBool() ? 1 : 0;
    const bool isNews = m_onBattery >= 0 && onBattery != m_onBattery;
    m_onBattery = onBattery;
    if (isNews) {
        report();
    }
}

void Power::report()
{
    readProperty(QDBusConnection::systemBus(), powerService, batteryPath, u"org.freedesktop.UPower.Device"_s,
                 u"Percentage"_s, this, [this](const QVariant &value) {
                     Q_EMIT plugged(m_onBattery == 0, value.toDouble());
                 });
}

#include "moc_islandplugin.cpp"
