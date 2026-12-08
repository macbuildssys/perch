/*
 * Created on Tue Dec  8 15:00:00 2026
 *
 * @author: macbuildssys
 */

// USB sticks, external disks and memory cards, and a note when one comes or goes
import QtQuick
import org.macbuildssys.perch

Item {
    id: provider

    property var island

    // plugged is true when the drive has just come or gone
    function note(udi, name, icon, body, actions, plugged) {
        island.notify({
            drive: plugged === true,
            app: "Devices",
            title: name,
            body: body,
            icon: icon,
            urgent: false,
            actions: actions || [],
            key: "drive " + udi
        })
    }

    // The open panel hides cards, so close it to show the answer straight away
    function answer(udi, name, icon, body) {
        island.collapse()
        note(udi, name, icon, body)
    }

    function list() {
        island.drives = Array.from(watch.drives).map(drive => ({
            udi: drive.udi,
            name: drive.name,
            icon: drive.icon,
            detail: drive.mounted ? "Mounted" : "Not mounted",
            action: drive.busy ? "Working" : drive.mounted ? "Eject" : "Mount and Open"
        }))
    }

    Component.onCompleted: list()
    Component.onDestruction: island.drives = []

    Drives {
        id: watch
        onDrivesChanged: provider.list()
        onConnected: (udi, name, icon) => provider.note(udi, name, icon, "Connected, not mounted",
            [{ name: "mount", label: "Mount and Open" }], true)
        onRemoved: (udi, name, icon) => provider.note(udi, name, icon, "Removed", [], true)
        onEjected: (udi, name, icon, safe) => provider.answer(udi, name, icon,
            safe ? "Safe to remove" : "Unmounted. Another part of this drive is still mounted")
        onFailed: (udi, name, icon, reason) => provider.answer(udi, name, icon, reason)
    }

    Connections {
        target: provider.island

        function onActionRequested(key, name) {
            if (name === "mount" && String(key).startsWith("drive "))
                watch.mount(String(key).slice(6))
        }

        function onDriveRequested(udi) {
            const drive = Array.from(watch.drives).find(other => other.udi === udi)
            if (drive && drive.mounted)
                watch.eject(udi)
            else if (drive)
                watch.mount(udi)
        }
    }
}
