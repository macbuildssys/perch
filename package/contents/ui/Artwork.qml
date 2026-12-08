/*
 * Created on Mon Dec  7 17:42:00 2026
 *
 * @author: macbuildssys
 */

// The album cover with rounded corners and the player's icon in its corner.
// Without a cover the player's icon takes its place, or a drawn note.
import QtQuick
import QtQuick.Effects

Item {
    id: art

    property string source: ""
    property color tint: "#ff8f70"
    property string appIcon: ""
    property Component iconDelegate: null
    readonly property bool hasIcon: appIcon !== "" && iconDelegate !== null
    readonly property bool hasImage: picture.status === Image.Ready

    Rectangle {
        anchors.fill: parent
        radius: width * 0.26
        visible: !art.hasImage && !art.hasIcon
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(art.tint, 1.15) }
            GradientStop { position: 1; color: Qt.darker(art.tint, 2.2) }
        }
        Glyph {
            anchors.centerIn: parent
            width: parent.width * 0.6
            height: width
            kind: "note"
        }
    }

    Image {
        id: picture
        anchors.fill: parent
        source: art.source
        sourceSize: Qt.size(192, 192)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        layer.enabled: true
    }

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: width * 0.26
        visible: false
        layer.enabled: true
        layer.smooth: true
    }

    MultiEffect {
        anchors.fill: parent
        visible: art.hasImage
        source: picture
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    Loader {
        anchors.fill: parent
        active: art.hasIcon && !art.hasImage
        sourceComponent: art.iconDelegate
        onLoaded: item.source = Qt.binding(() => art.appIcon)
    }

    Rectangle {
        readonly property real size: Math.min(24, Math.max(13, art.width * 0.46))
        x: art.width - size * 0.78
        y: art.height - size * 0.78
        width: size
        height: size
        radius: size / 2
        color: "black"
        visible: art.hasIcon && art.hasImage

        Loader {
            anchors.fill: parent
            anchors.margins: 1
            active: parent.visible
            sourceComponent: art.iconDelegate
            onLoaded: item.source = Qt.binding(() => art.appIcon)
        }
    }
}
