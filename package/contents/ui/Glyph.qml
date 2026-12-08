/*
 * Created on Mon Dec  7 16:57:00 2026
 *
 * @author: macbuildssys
 */

// Small icons drawn as shapes, so they stay sharp at any scaling factor
import QtQuick
import QtQuick.Shapes

Item {
    id: glyph

    property string kind: "play"
    property color color: "white"
    readonly property var paths: ({
        play: "M 6 3.5 L 20.5 12 L 6 20.5 Z",
        pause: "M 6 4 L 10 4 L 10 20 L 6 20 Z M 14 4 L 18 4 L 18 20 L 14 20 Z",
        next: "M 2 5 L 12.5 12 L 2 19 Z M 12.5 5 L 23 12 L 12.5 19 Z",
        prev: "M 22 5 L 11.5 12 L 22 19 Z M 11.5 5 L 1 12 L 11.5 19 Z",
        down: "M 10 4 L 14 4 L 14 12 L 18 12 L 12 19 L 6 12 L 10 12 Z",
        check: "M 4 12.5 L 7 9.5 L 10 12.5 L 17 5.5 L 20 8.5 L 10 18.5 Z",
        speaker: "M 3 9 L 7 9 L 13 4 L 13 20 L 7 15 L 3 15 Z M 16 8 C 19 10 19 14 16 16 L 15 14.6 C 17 13 17 11 15 9.4 Z",
        note: "M 9 4 L 19 2.5 L 19 16 C 19 18 17.5 19.5 15.5 19.5 C 14 19.5 13 18.6 13 17.3 C 13 15.8 14.8 14.6 17 14.9 L 17 7 L 11 8 L 11 18 C 11 20 9.5 21.5 7.5 21.5 C 6 21.5 5 20.6 5 19.3 C 5 17.8 6.8 16.6 9 16.9 Z",
        mute: "M 3 9 L 7 9 L 13 4 L 13 20 L 7 15 L 3 15 Z M 15 9.5 L 16.4 8.1 L 18.5 10.2 L 20.6 8.1 L 22 9.5 L 19.9 11.6 L 22 13.7 L 20.6 15.1 L 18.5 13 L 16.4 15.1 L 15 13.7 L 17.1 11.6 Z",
        sun: "M 12 7.5 C 14.5 7.5 16.5 9.5 16.5 12 C 16.5 14.5 14.5 16.5 12 16.5 C 9.5 16.5 7.5 14.5 7.5 12 C 7.5 9.5 9.5 7.5 12 7.5 Z M 11 1.5 L 13 1.5 L 13 5 L 11 5 Z M 11 19 L 13 19 L 13 22.5 L 11 22.5 Z M 1.5 11 L 5 11 L 5 13 L 1.5 13 Z M 19 11 L 22.5 11 L 22.5 13 L 19 13 Z M 4 5.4 L 5.4 4 L 7.9 6.5 L 6.5 7.9 Z M 16.1 17.5 L 17.5 16.1 L 20 18.6 L 18.6 20 Z M 4 18.6 L 6.5 16.1 L 7.9 17.5 L 5.4 20 Z M 16.1 6.5 L 18.6 4 L 20 5.4 L 17.5 7.9 Z",
        bolt: "M 13.5 2 L 5 13.5 L 11 13.5 L 10 22 L 19 10 L 12.8 10 Z",
        clock: "M 10.9 6.5 L 13.1 6.5 L 13.1 11.6 L 16.8 13.8 L 15.7 15.6 L 10.9 12.8 Z",
        open: "M 7 5 L 19 5 L 19 17 L 16.2 17 L 16.2 9.8 L 7 19 L 5 17 L 14.2 7.8 L 7 7.8 Z",
        close: "M 6 7.5 L 7.5 6 L 12 10.5 L 16.5 6 L 18 7.5 L 13.5 12 L 18 16.5 L 16.5 18 L 12 13.5 L 7.5 18 L 6 16.5 L 10.5 12 Z"
    })

    implicitWidth: 24
    implicitHeight: 24

    Shape {
        width: 24
        height: 24
        scale: glyph.width / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: glyph.color
            PathSvg { path: glyph.paths[glyph.kind] }
        }
    }
}
