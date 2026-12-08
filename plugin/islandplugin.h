/*
 * Created on Mon Dec  7 18:10:00 2026
 *
 * @author: macbuildssys
 */

// The few things the widget needs that QML cannot do by itself
#pragma once

#include <Solid/Device>
#include <QDBusVariant>
#include <QHash>
#include <QObject>
#include <QSize>
#include <QPointer>
#include <QSet>
#include <QVariantList>
#include <QQuickWindow>
#include <QStringList>
#include <QWindow>
#include <qqmlregistration.h>

// Tells the compositor which parts of a window take clicks
class InputRegion : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool supported READ supported CONSTANT)

public:
    using QObject::QObject;
    // Only Plasma on Wayland can pin the island to the top of the screen
    bool supported() const;
    Q_INVOKABLE void apply(QWindow *window, const QVariantList &rects) const;
};

// Finds the icon of the app behind a media player. Plasma's own lookup misses
// apps installed for the whole system, which is most of them.
class AppIcons : public QObject
{
    Q_OBJECT
    QML_ELEMENT

public:
    using QObject::QObject;
    // An icon name or file, or nothing if the app is unknown
    // Browsers often give only their name, so that is tried as well
    Q_INVOKABLE QString find(const QString &entry, const QString &name) const;
    // Every application in the menu, as maps with "id" and "name", sorted by name
    Q_INVOKABLE QVariantList installed() const;
    // The processes that started this one, nearest first
    Q_INVOKABLE QList<int> parents(int pid) const;
    // Starts an application from the menu, given its desktop entry
    Q_INVOKABLE void start(const QString &entry) const;
};

// Drives that can be unplugged
class Drives : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // Maps with "udi", "name", "icon", "mounted" and "busy"
    Q_PROPERTY(QVariantList drives READ drives NOTIFY drivesChanged)

public:
    explicit Drives(QObject *parent = nullptr);
    QVariantList drives() const;

    // Mounts if needed, then shows the files
    Q_INVOKABLE void mount(const QString &udi);
    Q_INVOKABLE void eject(const QString &udi);

Q_SIGNALS:
    void drivesChanged();
    void connected(const QString &udi, const QString &name, const QString &icon);
    void removed(const QString &udi, const QString &name, const QString &icon);
    // Unmounted. safe is false while another part of the same disk is mounted
    void ejected(const QString &udi, const QString &name, const QString &icon, bool safe);
    void failed(const QString &udi, const QString &name, const QString &icon, const QString &reason);

private:
    void add(const QString &udi, bool announce);
    void remove(const QString &udi);
    void set(const QString &udi, const QString &key, const QVariant &value);
    void open(const QString &udi);
    void report(const QString &udi, int error);

    QHash<QString, QVariantMap> m_drives;
    // Kept alive, or their signals stop arriving
    QHash<QString, Solid::Device> m_devices;
    // What was asked for here. Other apps' requests are announced too
    QSet<QString> m_mounting;
    QSet<QString> m_ejecting;
};

// Leaves the island out of screen recordings and screen sharing when asked.
// KWin has this switch for any window, and a tiny KWin script can flip it
class CaptureChoice : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool leftOut READ leftOut WRITE setLeftOut NOTIFY leftOutChanged)
    // Size of the island's window, which is how the script recognises it
    Q_PROPERTY(QSize size MEMBER m_size NOTIFY leftOutChanged)
    // True while Spectacle runs. It takes its picture right after starting
    Q_PROPERTY(bool screenshotting READ screenshotting NOTIFY screenshottingChanged)

public:
    explicit CaptureChoice(QObject *parent = nullptr);

    bool screenshotting() const;

    bool leftOut() const;
    void setLeftOut(bool leftOut);

Q_SIGNALS:
    void leftOutChanged();
    void screenshottingChanged();

private:
    void run(bool leftOut) const;

    bool m_leftOut = false;
    bool m_screenshotting = false;
    QSize m_size{720, 300};
};

// Makes Plasma's popup invisible for the notifications the island is showing.
// Nothing is saved: the popups are back as soon as this object is gone.
class PopupHider : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // Take over Plasma's on screen popups (volume, microphone and the like),
    // except those whose icon name begins with one of keptOsds
    Q_PROPERTY(bool takeOsds READ takeOsds WRITE setTakeOsds NOTIFY osdSettingsChanged)
    Q_PROPERTY(QStringList keptOsds READ keptOsds WRITE setKeptOsds NOTIFY osdSettingsChanged)

public:
    explicit PopupHider(QObject *parent = nullptr);
    ~PopupHider() override;

    Q_INVOKABLE void hide(const QString &id);
    Q_INVOKABLE void restore(const QString &id);
    Q_INVOKABLE void forget(const QString &id);
    Q_INVOKABLE void restoreAll();

    bool takeOsds() const;
    void setTakeOsds(bool take);
    QStringList keptOsds() const;
    void setKeptOsds(const QStringList &icons);

Q_SIGNALS:
    void osdSettingsChanged();
    // What the hidden popup was about to say
    void osdShown(const QString &icon, bool progress, int value, int maximum, const QString &text);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private Q_SLOTS:
    void updateOsds();
    void onShapeChanged();

private:
    void apply(QWindow *window);
    void setInvisible(QQuickWindow *window, bool invisible);
    void applyOsd(QQuickWindow *window);
    void applyAll();

    bool m_takeOsds = false;
    QStringList m_keptOsds;
    QList<QPointer<QWindow>> m_osds;

    QSet<QString> m_ids;
    QList<QPointer<QWindow>> m_hidden;
};

// Brightness changes announced by Plasma's power service
class ScreenBrightness : public QObject
{
    Q_OBJECT
    QML_ELEMENT

public:
    explicit ScreenBrightness(QObject *parent = nullptr);

Q_SIGNALS:
    void changed(qreal ratio);

private Q_SLOTS:
    void onBrightnessChanged(const QString &display, int brightness, const QString &client, const QString &context);

private:
    QHash<QString, int> m_maximum;
};

// Charger and battery, read from UPower
class Power : public QObject
{
    Q_OBJECT
    QML_ELEMENT

public:
    explicit Power(QObject *parent = nullptr);

Q_SIGNALS:
    void plugged(bool pluggedIn, qreal percentage);

private Q_SLOTS:
    void onPropertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated);

private:
    void report();
    // Not known until UPower has answered once
    int m_onBattery = -1;
};
