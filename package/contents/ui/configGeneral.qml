/*
 * Created on Mon Dec  7 18:07:00 2026
 *
 * @author: macbuildssys
 */

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.macbuildssys.perch

KCM.SimpleKCM {
    id: page

    property alias cfg_showMusic: music.checked
    property alias cfg_showVolume: volume.checked
    property alias cfg_showBrightness: brightness.checked
    property alias cfg_showBattery: battery.checked
    property alias cfg_showNotifications: notifications.checked
    property alias cfg_showBluetooth: bluetooth.checked
    property alias cfg_showDrives: drives.checked
    property alias cfg_showCopies: copies.checked
    property alias cfg_showCopyProgress: copyProgress.checked
    property alias cfg_openAtTop: openTop.checked
    property alias cfg_hidePlasmaPopups: popups.checked
    property alias cfg_makeRoom: room.checked
    property real cfg_position
    property alias cfg_tuckWhenMaximised: tuck.checked
    property alias cfg_scrollVolume: scroll.checked
    property alias cfg_overFullScreen: over.currentIndex
    property alias cfg_levelsOverFullScreen: levels.checked
    property alias cfg_revealAtTop: reveal.checked
    property var cfg_excludedApps: []
    property alias cfg_inCaptures: captures.checked
    property int cfg_notificationTimeout

    // Plasma also hands every page the default values
    property bool cfg_showMusicDefault
    property bool cfg_showVolumeDefault
    property bool cfg_showBrightnessDefault
    property bool cfg_showBatteryDefault
    property bool cfg_showNotificationsDefault
    property bool cfg_showBluetoothDefault
    property bool cfg_showDrivesDefault
    property bool cfg_showCopiesDefault
    property bool cfg_showCopyProgressDefault
    property bool cfg_openAtTopDefault
    property bool cfg_hidePlasmaPopupsDefault
    property bool cfg_makeRoomDefault
    property real cfg_positionDefault
    property bool cfg_tuckWhenMaximisedDefault
    property bool cfg_scrollVolumeDefault
    property int cfg_overFullScreenDefault
    property bool cfg_levelsOverFullScreenDefault
    property bool cfg_revealAtTopDefault
    property var cfg_excludedAppsDefault
    property bool cfg_inCapturesDefault
    property int cfg_notificationTimeoutDefault

    property var applications: []

    function nameOf(id) {
        const app = applications.find(other => other.id === id)
        return app ? app.name : id
    }

    Component.onCompleted: applications = apps.installed()

    AppIcons { id: apps }

    Kirigami.FormLayout {
        CheckBox { id: music; Kirigami.FormData.label: "Show:"; text: "Music and videos" }
        CheckBox { id: volume; text: "Volume" }
        CheckBox { id: brightness; text: "Brightness" }
        CheckBox { id: battery; text: "Charging" }
        CheckBox { id: notifications; text: "Notifications" }
        CheckBox { id: bluetooth; text: "Bluetooth devices" }
        CheckBox { id: drives; text: "USB drives and memory cards" }
        CheckBox { id: copies; text: "File copies" }
        // Unticked, a copy runs in the background and only its end is announced
        CheckBox {
            id: copyProgress
            text: "Keep progress on screen while copying"
            enabled: copies.checked
            leftPadding: Kirigami.Units.gridUnit * 1.5
        }

        Item { Kirigami.FormData.isSection: true }

        CheckBox {
            id: popups
            Kirigami.FormData.label: "Notifications:"
            text: "Show them only in Perch"
        }
        RadioButton {
            Kirigami.FormData.label: "Keep them:"
            text: "Until I close them"
            checked: page.cfg_notificationTimeout <= 0
            onToggled: if (checked) page.cfg_notificationTimeout = 0
        }
        RowLayout {
            RadioButton {
                text: "For"
                checked: page.cfg_notificationTimeout > 0
                onToggled: if (checked) page.cfg_notificationTimeout = seconds.value
            }
            SpinBox {
                id: seconds
                from: 1
                to: 3600
                editable: true
                enabled: page.cfg_notificationTimeout > 0
                value: page.cfg_notificationTimeout > 0 ? page.cfg_notificationTimeout : 10
                onValueModified: page.cfg_notificationTimeout = value
            }
            Label { text: "seconds" }
        }
        ComboBox {
            id: over
            Kirigami.FormData.label: "In full screen apps, show:"
            model: ["Urgent notifications only", "All notifications", "No notifications"]
        }

        Item { Kirigami.FormData.isSection: true }

        RowLayout {
            Kirigami.FormData.label: "Position:"
            Repeater {
                model: [{ name: "Top left", place: 0 }, { name: "Top centre", place: 0.5 }, { name: "Top right", place: 1 }]
                delegate: Button {
                    required property var modelData
                    text: modelData.name
                    checkable: true
                    checked: Math.abs(page.cfg_position - modelData.place) < 0.001
                    onClicked: {
                        page.cfg_position = modelData.place
                        checked = Qt.binding(() => Math.abs(page.cfg_position - modelData.place) < 0.001)
                    }
                }
            }
        }
        Slider {
            Kirigami.FormData.label: "Or anywhere along the top:"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 18
            from: 0
            to: 1
            value: page.cfg_position
            onMoved: page.cfg_position = value
        }
        Label {
            text: "You can also drag the island sideways"
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }
        CheckBox { id: room; text: "Keep maximised windows below the island" }
        CheckBox { id: tuck; text: "Shrink the island when a window is behind it" }

        Item { Kirigami.FormData.isSection: true }

        CheckBox { id: levels; Kirigami.FormData.label: "Also in full screen:"; text: "Show volume and brightness changes" }
        CheckBox { id: reveal; text: "Show the island when the pointer is at the top" }
        CheckBox { id: scroll; Kirigami.FormData.label: "Mouse:"; text: "Scroll over it to change the volume" }
        CheckBox { id: openTop; text: "Rest the pointer at the top to see connected devices" }

        Item { Kirigami.FormData.isSection: true }

        RowLayout {
            Kirigami.FormData.label: "Hide in these apps:"
            ComboBox {
                id: picker
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                model: page.applications
                textRole: "name"
                valueRole: "id"
                onModelChanged: currentIndex = -1
                displayText: currentIndex < 0 ? "Choose an app" : currentText
            }
            Button {
                text: "Add"
                icon.name: "list-add"
                enabled: picker.currentIndex >= 0 && Array.from(page.cfg_excludedApps).indexOf(picker.currentValue) < 0
                onClicked: page.cfg_excludedApps = Array.from(page.cfg_excludedApps).concat([picker.currentValue])
            }
        }
        // One box for the whole list: the form does not lay out rows added later
        ColumnLayout {
            spacing: 0
            Label {
                visible: page.cfg_excludedApps.length === 0
                text: "None"
                opacity: 0.7
            }
            Repeater {
                model: page.cfg_excludedApps
                delegate: RowLayout {
                    required property string modelData
                    Label {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                        elide: Text.ElideRight
                        text: page.nameOf(modelData)
                    }
                    ToolButton {
                        icon.name: "edit-delete-remove"
                        text: "Remove"
                        onClicked: page.cfg_excludedApps = Array.from(page.cfg_excludedApps).filter(id => id !== modelData)
                    }
                }
            }
        }

        Item { Kirigami.FormData.isSection: true }

        CheckBox { id: captures; Kirigami.FormData.label: "Privacy:"; text: "Include the island in screenshots and screen recordings" }
        Label {
            text: "When off, it also hides while Spectacle is open"
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }
    }
}
