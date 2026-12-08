/*
 * Created on Tue Dec  8 09:00:00 2026
 *
 * @author: macbuildssys
 */

// A scripted tour with pretend events. Each step has a time in seconds, a
// caption (empty keeps the last one) and what happens
import QtQuick

QtObject {
    id: tour

    property Item island
    property url artwork
    property url avatar
    property real time: 0
    property int next: 0
    readonly property real length: 42
    property string caption: ""
    property real captionAge: 0
    // Where the pretend pointer is heading, and when it last pressed
    property point pointer: Qt.point(560, 300)
    property real pressed: -1

    signal typed(string text)

    function press() {
        pressed = time
    }

    readonly property var steps: [
        [0.8, "Music, at a glance", m => m.setMusic({ title: "Night Drive", artist: "The Harbour Lights", artUrl: tour.artwork, length: 214, playing: true })],
        [2.4, "", m => tour.pointer = Qt.point(420, 26)],
        [3.2, "Rest the pointer to peek", m => m.setHovered(true)],
        [4.8, "Click to open", m => { tour.press(); m.click() }],
        [7.6, "", m => { m.collapse(); m.setHovered(false); tour.pointer = Qt.point(560, 300) }],
        [9.0, "Volume, without interrupting", m => m.showLevel("volume", 0.55, false)],
        [9.4, "", m => m.showLevel("volume", 0.65, false)],
        [9.8, "", m => m.showLevel("volume", 0.75, false)],
        [12.4, "macbuildssys is calling", m => m.notify({ app: "Calls", title: "macbuildssys", body: "Incoming call", icon: String(tour.avatar), urgent: true, sticky: true, call: true, desktop: "calls", actions: [{ name: "answer", label: "Answer" }, { name: "decline", label: "Decline" }], key: 1 })],
        [15.4, "Answer from the island", m => tour.pointer = Qt.point(300, 148)],
        [16.8, "", m => tour.press()],
        [17.1, "", m => { m.chooseAction(1, "answer"); tour.pointer = Qt.point(560, 300) }],
        [19.4, "A message arrives", m => m.notify({ app: "Messages", title: "macbuildssys", body: "Is Perch going out today?", icon: String(tour.avatar), urgent: false, desktop: "messages", reply: { label: "Reply", placeholder: "Write a reply" }, actions: [], key: 2 })],
        [21.4, "", m => tour.pointer = Qt.point(292, 148)],
        [22.6, "Reply without leaving your work", m => { tour.press(); m.startReply(2) }],
        [23.4, "", m => tour.typed("Yes, version 0.0.1 is ready")],
        [26.8, "", m => { m.sendReply(2, "Yes, version 0.0.1 is ready"); tour.pointer = Qt.point(560, 300) }],
        [28.4, "Connected devices", m => { m.bluetoothDevices = [{ name: "Headphones", icon: String(Qt.resolvedUrl("headphones.svg")), detail: "Battery 80%" }]; m.drives = [{ name: "USB drive", icon: String(Qt.resolvedUrl("drive.svg")), detail: "Removable drive" }] }],
        [29.0, "", m => tour.pointer = Qt.point(420, 26)],
        [29.9, "", m => { m.setHovered(true); tour.press(); m.click() }],
        [33.6, "", m => { m.collapse(); m.setHovered(false); tour.pointer = Qt.point(560, 300) }],
        [34.6, "Charger plugged in", m => m.showLevel("battery", 0.64)],
        [38.0, "", m => { m.clearMusic(); m.bluetoothDevices = []; m.drives = [] }]
    ]

    function advance(dt) {
        time += dt
        captionAge += dt
        while (next < steps.length && steps[next][0] <= time) {
            if (steps[next][1] !== "") {
                caption = steps[next][1]
                captionAge = 0
            }
            steps[next][2](island.model)
            next += 1
        }
    }
}
