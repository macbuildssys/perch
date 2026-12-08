/*
 * Created on Mon Dec  7 18:00:00 2026
 *
 * @author: macbuildssys
 */

// What is connected over Bluetooth, and a short note when that changes
import QtQuick
import org.kde.bluezqt as BluezQt

Item {
    id: provider

    property var island

    function announce(device, connected) {
        const battery = connected && device.battery ? ", battery " + device.battery.percentage + "%" : ""
        island.notify({
            app: "Bluetooth",
            title: device.name,
            body: (connected ? "Connected" : "Disconnected") + battery,
            icon: device.icon || "preferences-system-bluetooth",
            urgent: false,
            key: "bluetooth " + device.address
        })
    }

    function list() {
        const found = []
        for (let i = 0; i < watcher.count; ++i) {
            const entry = watcher.objectAt(i)
            if (!entry || !entry.connected)
                continue
            const device = entry.modelData
            found.push({
                name: device.name,
                icon: device.icon || "preferences-system-bluetooth",
                detail: entry.charge >= 0 ? "Battery " + entry.charge + "%" : "Bluetooth"
            })
        }
        island.bluetoothDevices = found
    }

    Component.onDestruction: island.bluetoothDevices = []

    Instantiator {
        id: watcher
        onObjectAdded: Qt.callLater(provider.list)
        onObjectRemoved: Qt.callLater(provider.list)
        model: BluezQt.Manager.devices
        delegate: QtObject {
            id: entry
            required property var modelData
            readonly property bool connected: modelData.connected
            readonly property int charge: modelData.battery ? modelData.battery.percentage : -1
            onChargeChanged: Qt.callLater(provider.list)
            // The first value is how things already were, not a change
            property bool seen: false
            Component.onCompleted: seen = true
            onConnectedChanged: {
                Qt.callLater(provider.list)
                if (seen)
                    provider.announce(entry.modelData, entry.connected)
            }
        }
    }
}
