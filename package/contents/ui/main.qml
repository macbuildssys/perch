/*
 * Created on Mon Dec  7 18:02:00 2026
 *
 * @author: macbuildssys
 */

// The Plasma widget. It feeds the island from the providers, and keeps quietly
// under the system tray's arrow, in Status and Notifications
import QtQuick
import org.kde.kirigami as Kirigami
import org.macbuildssys.perch
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property var settings: Plasmoid.configuration

    Plasmoid.icon: "perch-symbolic"
    // No icon of its own on the panel
    Plasmoid.status: PlasmaCore.Types.PassiveStatus
    // A click goes straight to the settings window. A keyboard shortcut, set on
    // the settings' Keyboard Shortcuts page, opens the island itself
    activationTogglesExpanded: false
    Plasmoid.onActivated: islandState.openPanel()

    function openSettings() {
        expanded = false
        Plasmoid.internalAction("configure").trigger()
    }
    toolTipMainText: "Perch"
    toolTipSubText: overlay.supported ? "Click for settings" : "Needs a Plasma Wayland session"

    IslandState {
        id: islandState
        notificationTimeout: root.settings.notificationTimeout
        overFullScreen: ["urgent", "all", "none"][root.settings.overFullScreen] || "urgent"
        levelsOverFullScreen: root.settings.levelsOverFullScreen
        // Only while the tool starts up. Afterwards it has its picture
        holding: root.settings.inCaptures && holdTimer.running
        revealAtTop: root.settings.revealAtTop
        openAtTop: root.settings.openAtTop
        showCopyProgress: root.settings.showCopyProgress
    }

    // Each source is loaded on its own, so a broken one only loses its feature
    component Source: Loader {
        id: source
        property string file
        property bool wanted: true
        property var values: ({})

        function refresh() {
            if (wanted)
                setSource("providers/" + file + ".qml", Object.assign({ island: islandState }, values))
            else
                source.source = ""
        }

        // A changed setting reaches a running source straight away
        onValuesChanged: if (item) Object.assign(item, values)
        onWantedChanged: refresh()
        Component.onCompleted: refresh()
    }

    Item {
        Source { file: "Media"; wanted: root.settings.showMusic }
        Source { id: volumeSource; file: "Volume"; wanted: root.settings.showVolume }
        Source { id: brightnessSource; file: "Brightness"; wanted: root.settings.showBrightness }
        Source { file: "Battery"; wanted: root.settings.showBattery }
        Source {
            file: "Messages"
            wanted: root.settings.showNotifications
            values: ({ onlyHere: root.settings.hidePlasmaPopups && overlay.supported })
        }
        Source { file: "Bluetooth"; wanted: root.settings.showBluetooth }
        Source { file: "Drives"; wanted: root.settings.showDrives }
        Source {
            file: "Jobs"
            wanted: root.settings.showCopies
            values: ({ onlyHere: root.settings.hidePlasmaPopups && overlay.supported })
        }
        Source {
            file: "DevicePopup"
            values: ({
                tray: Plasmoid.containment,
                memory: root.settings,
                onlyHere: root.settings.hidePlasmaPopups && root.settings.showDrives && overlay.supported
            })
        }
        Source { file: "Opener" }
        Source { file: "Keyboard"; wanted: root.settings.showNotifications }
        Source {
            id: windows
            file: "Windows"
            values: ({ shrink: root.settings.tuckWhenMaximised, excludedApps: Array.from(root.settings.excludedApps) })
            onLoaded: {
                item.screenGeometry = Qt.binding(() => overlay.area)
                item.makeRoom = Qt.binding(() => root.settings.makeRoom)
                item.depth = Qt.binding(() => overlay.strip)
                item.middle = Qt.binding(() => overlay.middle)
            }
        }
    }

    Overlay {
        id: overlay
        island: islandState
        makeRoom: root.settings.makeRoom
        position: root.settings.position
        onMoved: place => root.settings.position = place
        // Recordings are left to KWin, screenshots need the island out of the way
        steppedAside: !root.settings.inCaptures && captureChoice.screenshotting
        scrollChangesVolume: root.settings.scrollVolume && root.settings.showVolume
    }

    // Plasma's own popups for volume, microphone, keyboard light and the rest
    // are shown on the island instead
    PopupHider {
        takeOsds: root.settings.hidePlasmaPopups && overlay.supported
        // Switched off on the island means Plasma goes on showing it
        keptOsds: {
            const icons = []
            if (!root.settings.showVolume)
                icons.push("audio-volume")
            if (!root.settings.showBrightness)
                icons.push("video-display-brightness")
            return icons
        }
        onOsdShown: (icon, progress, value, maximum, text) => {
            if (progress && icon.startsWith("audio-volume"))
                islandState.showLevel("volume", value / 100, icon.endsWith("muted"))
            else if (progress && icon.startsWith("video-display-brightness"))
                islandState.showLevel("brightness", value / Math.max(1, maximum), false)
            else
                islandState.showNote(icon, progress ? value / Math.max(1, maximum) : -1, text)
        }
    }

    Timer {
        id: holdTimer
        interval: 4000
    }

    CaptureChoice {
        id: captureChoice
        onScreenshottingChanged: if (screenshotting) holdTimer.restart(); else holdTimer.stop()
        leftOut: !root.settings.inCaptures && overlay.supported
        size: Qt.size(overlay.width, overlay.height)
    }

    // The tray hands its clicks to this. Without it the tray opens a panel
    compactRepresentation: MouseArea {
        Accessible.role: Accessible.Button
        Accessible.name: "Perch settings"
        Accessible.onPressAction: root.openSettings()
        onClicked: root.openSettings()

        Kirigami.Icon {
            anchors.fill: parent
            source: Plasmoid.icon
        }
    }
    fullRepresentation: Item {}
}
