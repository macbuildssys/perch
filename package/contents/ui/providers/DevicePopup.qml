/*
 * Created on Tue Dec  8 19:30:00 2026
 *
 * @author: macbuildssys
 */

// Stops Disks & Devices opening by itself when something is plugged in, since the
// island offers the same button. This is that widget's own "Show popup when new
// device is plugged in" setting, so unlike other popups the change is saved
import QtQuick

Item {
    id: provider

    property var island
    // The system tray, which holds both Perch and Disks & Devices
    property var tray: null
    property bool onlyHere: false
    // Perch's settings, to remember that it was Perch that switched the popup off
    property var memory: null

    function apply() {
        if (!tray || !memory)
            return
        const applet = Array.from(tray.applets || []).find(other => other.pluginName === "org.kde.plasma.devicenotifier")
        const config = applet ? applet.configuration : null
        if (!config)
            return
        if (onlyHere && config.popupOnNewDevice !== false) {
            config.popupOnNewDevice = false
            memory.turnedOffDevicePopup = true
        } else if (!onlyHere && memory.turnedOffDevicePopup) {
            // Only put back what Perch changed
            config.popupOnNewDevice = true
            memory.turnedOffDevicePopup = false
        }
    }

    onTrayChanged: later.restart()
    onOnlyHereChanged: later.restart()
    onMemoryChanged: later.restart()

    Connections {
        target: provider.tray
        ignoreUnknownSignals: true
        function onAppletsChanged() {
            later.restart()
        }
    }

    // A moment for the tray to finish loading its widgets
    Timer {
        id: later
        interval: 1000
        running: true
        onTriggered: provider.apply()
    }
}
