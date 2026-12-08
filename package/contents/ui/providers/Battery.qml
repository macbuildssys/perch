/*
 * Created on Mon Dec  7 17:51:00 2026
 *
 * @author: macbuildssys
 */

// A short glance at the battery when the charger is plugged in or pulled out
import QtQuick
import org.macbuildssys.perch

Item {
    property var island

    Power {
        onPlugged: (pluggedIn, percentage) => {
            if (pluggedIn)
                island.clearPowerWarnings()
            island.showLevel("battery", percentage / 100)
        }
    }
}
