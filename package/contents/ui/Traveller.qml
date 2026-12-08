/*
 * Created on Mon Dec  7 17:40:00 2026
 *
 * @author: macbuildssys
 */

// Position and size of an item that travels as the island changes shape, such
// as the album cover
import QtQuick

QtObject {
    id: traveller

    property vector3d spot
    property bool wanted: false
    readonly property alias x: sx.value
    readonly property alias y: sy.value
    readonly property alias size: ss.value
    readonly property alias show: so.value
    readonly property bool moving: sx.moving || sy.moving || ss.moving || so.moving

    property Spring sx: Spring { id: sx; target: traveller.spot.x; frozen: !traveller.wanted }
    property Spring sy: Spring { id: sy; target: traveller.spot.y; frozen: !traveller.wanted }
    property Spring ss: Spring { id: ss; target: traveller.spot.z; frozen: !traveller.wanted }
    property Spring so: Spring { id: so; target: traveller.wanted ? 1 : 0; damping: 30; tolerance: 0.002 }

    function advance(dt, snap) {
        for (const spring of [sx, sy, ss, so]) {
            if (snap)
                spring.snap()
            else
                spring.advance(dt)
        }
    }

    // Used when something appears, so that it grows from a sensible place
    function startAt(x, y, size) {
        if (so.value > 0.02)
            return
        sx.value = x
        sy.value = y
        ss.value = size
    }
}
