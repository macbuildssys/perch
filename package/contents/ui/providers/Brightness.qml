/*
 * Created on Mon Dec  7 17:50:00 2026
 *
 * @author: macbuildssys
 */

// Screen brightness, as reported by Plasma's power service
import QtQuick
import org.macbuildssys.perch

Item {
    property var island

    ScreenBrightness {
        onChanged: ratio => island.showLevel("brightness", ratio)
    }
}
