/*
 * Created on Mon Dec  7 16:55:00 2026
 *
 * @author: macbuildssys
 */

// A value that follows its target like something on a spring. If the target
// changes halfway, it keeps its speed, so interrupted animations stay smooth.
import QtQuick

QtObject {
    property real target: 0
    property real value: 0
    property real velocity: 0
    property real stiffness: 320
    property real damping: 28
    property real tolerance: 0.05
    // A frozen value stays where it is, used for things that are fading away
    property bool frozen: false
    readonly property bool moving: !frozen && (Math.abs(target - value) > tolerance || Math.abs(velocity) > tolerance * 10)

    function advance(dt) {
        if (frozen) {
            velocity = 0
            return
        }
        let v = velocity
        let x = value
        let left = Math.min(dt, 0.1)
        while (left > 0) {
            const h = Math.min(left, 1 / 240)
            v += (stiffness * (target - x) - damping * v) * h
            x += v * h
            left -= h
        }
        if (Math.abs(target - x) <= tolerance && Math.abs(v) <= tolerance * 10) {
            x = target
            v = 0
        }
        velocity = v
        value = x
    }

    function snap() {
        velocity = 0
        if (!frozen)
            value = target
    }

    Component.onCompleted: snap()
}
