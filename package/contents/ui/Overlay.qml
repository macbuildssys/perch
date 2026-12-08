/*
 * Created on Mon Dec  7 18:05:00 2026
 *
 * @author: macbuildssys
 */

// A transparent layer-shell window at the top of the primary screen. It never
// changes size: the island moves inside it and only the island takes clicks.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.macbuildssys.perch

Window {
    id: overlay

    property alias island: view.model
    property alias scrollChangesVolume: view.scrollChangesVolume
    property bool makeRoom: false
    // Out of sight and out of reach while a screenshot is being taken
    property bool steppedAside: false
    // Where the island sits along the top, from 0 (left) to 1 (right)
    property real position: 0.5
    // The same in pixels, kept far enough from the edges for the resting island
    readonly property int middle: Math.round(Math.max(140, Math.min(area.width - 140, position * area.width)))
    readonly property int leftEdge: Math.round(Math.max(0, Math.min(area.width - 720, middle - 360)))

    signal moved(real position)
    // Gap above, the resting island, and the same gap below
    readonly property int strip: view.topGap * 2 + 34
    readonly property var primary: Qt.application.screens.length > 0 ? Qt.application.screens[0] : null
    readonly property rect area: primary ? Qt.rect(primary.virtualX, primary.virtualY, primary.width, primary.height) : Qt.rect(0, 0, 0, 0)

    // The widget itself is out of sight under the tray arrow, and a window that
    // waits for its parent to be seen would never appear
    transientParent: null
    width: 720
    height: 560
    color: "transparent"
    // Typing a reply is the one time the island needs the keyboard
    readonly property bool typing: view.model.replying !== null
    flags: typing ? Qt.FramelessWindowHint : Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    onTypingChanged: if (typing) Qt.callLater(requestActivate)
    title: "Perch"

    LayerShell.Window.scope: "perch"
    // Above full screen windows only while there is a reason to be: a welcome
    // message, a level, or the sliver of top edge that calls the island back
    LayerShell.Window.layer: view.model.messageShown || view.model.levelShown
        || (view.model.quiet && !view.model.excluded && view.model.revealAtTop)
        ? LayerShell.Window.LayerOverlay : LayerShell.Window.LayerTop
    // Pinned to both sides, and the margins leave exactly the window's width
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.margins.left: leftEdge
    LayerShell.Window.margins.right: Math.max(0, area.width - leftEdge - 720)
    // Sits below a top panel if there is one. A positive number also asks other
    // windows to leave that much room, zero asks for none
    // Room is only asked for while there is something to show
    LayerShell.Window.exclusionZone: makeRoom && view.model.primary !== "" ? strip : 0
    // Otherwise the island never takes the keyboard from the app being used
    LayerShell.Window.keyboardInteractivity: typing ? LayerShell.Window.KeyboardInteractivityOnDemand
        : LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false

    readonly property alias supported: region.supported

    function applyInputRegion() {
        region.apply(overlay, steppedAside ? [] : view.hitRects)
    }

    // A layer surface stays on the screen it was created on, so show it again
    function place() {
        visible = false
        // Elsewhere it would float in the middle of the screen, so stay hidden
        if (!primary || !region.supported)
            return
        screen = primary
        visible = true
        applyInputRegion()
    }

    onPrimaryChanged: Qt.callLater(place)
    Component.onCompleted: Qt.callLater(place)

    onSteppedAsideChanged: applyInputRegion()

    InputRegion { id: region }

    Island {
        id: view
        anchors.fill: parent
        visible: !overlay.steppedAside
        centre: overlay.middle - overlay.leftEdge
        onMovedBy: distance => {
            let target = overlay.middle + distance
            // Close to the middle or a corner means exactly there
            if (Math.abs(target - overlay.area.width / 2) < 40)
                target = overlay.area.width / 2
            else if (target < 200)
                target = 0
            else if (target > overlay.area.width - 200)
                target = overlay.area.width
            overlay.moved(Math.max(0, Math.min(1, target / overlay.area.width)))
            overlay.requestUpdate()
            Qt.callLater(view.settle)
        }
        topGap: overlay.makeRoom ? 3 : 6
        // The island is black, so icons need their light colours
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
        // Follows the animation speed chosen in System Settings
        // No time to animate when the picture is about to be taken
        reducedMotion: Kirigami.Units.longDuration <= 1 || model.holding
        iconDelegate: Component { Kirigami.Icon {} }
        onHitRectsChanged: overlay.applyInputRegion()
    }
}
