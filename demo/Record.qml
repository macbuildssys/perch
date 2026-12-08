/*
 * Created on Tue Dec  8 09:05:00 2026
 *
 * @author: macbuildssys
 */

// Draws the tour one frame at a time on a plain backdrop and saves each frame.
// Run it through record.sh, which turns the frames into a video
import QtQuick
import QtQuick.Window
import "../package/contents/ui"

Window {
    id: window

    width: 800
    height: 450
    visible: true

    readonly property string folder: Qt.application.arguments[Qt.application.arguments.length - 1]
    // A picture given before the frame folder is used as the desktop background
    readonly property string picture: Qt.application.arguments[Qt.application.arguments.length - 2]
    readonly property url wallpaper: /\.(png|jpe?g)$/i.test(picture) ? "file://" + picture : ""
    readonly property int rate: 30
    property int frame: 0
    property string wholeText: ""
    property real typingFrom: 0

    function search(item, name) {
        if (item.objectName === name)
            return item
        for (const child of item.children) {
            const found = search(child, name)
            if (found)
                return found
        }
        return null
    }

    function draw() {
        const step = 1 / rate
        tour.advance(step)
        island.advance(step)
        if (wholeText !== "") {
            const field = search(island, "replyField")
            if (field)
                field.text = wholeText.slice(0, Math.floor((tour.time - typingFrom) * 12))
            else if (tour.time - typingFrom > 1)
                wholeText = ""
        }
        stage.grabToImage(result => {
            result.saveToFile(folder + "/" + String(frame).padStart(5, "0") + ".png")
            frame += 1
            if (tour.time < tour.length)
                Qt.callLater(draw)
            else
                Qt.quit()
        }, Qt.size(1920, 1080))
    }

    Component.onCompleted: begin.start()

    Timer {
        id: begin
        interval: 500
        onTriggered: window.draw()
    }

    Tour {
        id: tour
        island: island
        artwork: Qt.resolvedUrl("cover.svg")
        avatar: Qt.resolvedUrl("../icons/perch.svg")
        onTyped: text => {
            window.typingFrom = tour.time
            window.wholeText = text
        }
    }

    Item {
        id: stage
        width: 800
        height: 450

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#8fa8a0" }
                GradientStop { position: 1; color: "#26343a" }
            }
        }

        Image {
            anchors.fill: parent
            source: window.wallpaper
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1920
        }

        Island {
            id: island
            manual: true
            anchors.horizontalCenter: parent.horizontalCenter
            iconDelegate: Component {
                Image { sourceSize: Qt.size(96, 96) }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 398
            text: tour.caption
            color: "white"
            font.pixelSize: 19
            font.weight: Font.DemiBold
            style: Text.Raised
            styleColor: "#b3000000"
            opacity: Math.min(1, tour.captionAge * 4) * (tour.time < 38 ? 1 : 0)
        }

        Item {
            id: arrow
            x: tour.pointer.x
            y: tour.pointer.y
            opacity: tour.time > 2 && tour.time < 37 ? 1 : 0
            scale: tour.pressed >= 0 && tour.time - tour.pressed < 0.18 ? 0.8 : 1
            Behavior on x { NumberAnimation { duration: 600; easing.type: Easing.InOutCubic } }
            Behavior on y { NumberAnimation { duration: 600; easing.type: Easing.InOutCubic } }

            Canvas {
                width: 18
                height: 24
                onPaint: {
                    const c = getContext("2d")
                    c.beginPath()
                    c.moveTo(1, 1)
                    c.lineTo(1, 18)
                    c.lineTo(5.5, 14)
                    c.lineTo(8.5, 21)
                    c.lineTo(12, 19.5)
                    c.lineTo(9, 13)
                    c.lineTo(15, 13)
                    c.closePath()
                    c.fillStyle = "white"
                    c.strokeStyle = "black"
                    c.fill()
                    c.stroke()
                }
            }
        }

        // The closing card, over a darkened desktop
        Rectangle {
            anchors.fill: parent
            color: window.wallpaper != "" ? "#bf101318" : "#16191f"
            opacity: Math.max(0, Math.min(1, (tour.time - 39) * 1.6))

            Image {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("../logo/perch-logo-dark.svg")
                width: 480
                fillMode: Image.PreserveAspectFit
                sourceSize.width: 1200
            }
        }
    }
}
