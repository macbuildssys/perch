/*
 * Created on Mon Dec  7 17:10:00 2026
 *
 * @author: macbuildssys
 */

// The island itself. Every shape and every shared item (cover, sound bars) is
// moved by springs driven from one clock, so they travel together between the
// pill, the open panel and the list of notifications.
import QtQuick
import QtQuick.Effects

Item {
    id: island

    property IslandState model: IslandState {}
    property real topGap: 6
    property real timeScale: 1
    property bool reducedMotion: false
    // When true the owner calls advance() itself, used for rendering frame by frame
    property bool manual: false
    property real clock: 0
    property real modeAge: 1
    property var hitRects: []
    // Given by the Plasma widget to draw real application icons
    property Component iconDelegate: null
    property bool scrollChangesVolume: true
    // Middle of the island within this item
    property real centre: width / 2
    property real dragX: 0

    signal movedBy(real distance)

    readonly property string mode: model.mode
    readonly property color tint: model.tint
    readonly property bool volumeShown: model.levelShown
    readonly property bool settledIn: modeAge > 0.06

    readonly property real edgeDepth: 4
    // What is playing keeps a line of its own above the notifications
    readonly property real headerSpace: model.primary !== "" ? 46 : 8

    // The open panel: the player on top, then a row for everything else playing
    readonly property real playerHeight: model.controls ? 176 : 140
    readonly property int rows: Math.min(5, model.others.length)
    // Then the file copy under way, if there is one
    readonly property real jobTop: (model.primary !== "" ? playerHeight : 12) + (rows > 0 ? rows * 48 + 6 : 0)
    // Below that: whatever is connected, and nothing when nothing is
    readonly property real footerTop: jobTop + (model.copying ? 50 : 0)
    readonly property var job: model.copying ? model.jobs[0] : null
    // The small shapes show the copy as a percentage and a thin line
    readonly property bool jobBadge: model.copyShown && (mode === "copy" || mode === "compact" || mode === "peek")
    // Fewer devices are listed when the list of players is long, so it all fits
    readonly property var shownDevices: model.devices.slice(0, rows > 3 ? 1 : 3)
    readonly property real panelHeight: footerTop + (shownDevices.length > 0 ? shownDevices.length * 34 + 8 : 0)

    // Target geometry for the current situation
    readonly property size baseSize: {
        switch (mode) {
        case "tucked": return Qt.size(96, 6)
        case "away": return Qt.size(180, 6)
        case "expanded": return Qt.size(390, panelHeight)
        case "notifications": return Qt.size(390, headerSpace + cards.height + 8)
        case "peek": return Qt.size(320, 44)
        case "compact": return Qt.size(model.playing ? 232 : 270, 34)
        case "copy": return Qt.size(232, 34)
        default: return Qt.size(128, 30)
        }
    }
    readonly property real wantWidth: volumeShown ? Math.max(model.levelText !== "" ? 260 : 232, baseSize.width) : baseSize.width
    // Big shapes have round corners, so the volume row needs to sit further in there
    readonly property bool roomy: mode === "expanded" || mode === "notifications"
    readonly property real levelSpace: roomy ? 30 : 25
    readonly property real wantHeight: baseSize.height + (volumeShown ? levelSpace : 0)
    readonly property real wantRadius: Math.min(wantHeight / 2, mode === "expanded" ? 36 : mode === "notifications" ? 26 : volumeShown ? 19 : 22)
    // Near an edge, or when dragged far, the shape stays inside the window
    readonly property real wantLeft: Math.max(6, Math.min(width - wantWidth - 6, centre + dragX - wantWidth / 2))

    // With the volume row out the capsule is a rounded box, so move items off its corners
    readonly property real nudge: volumeShown && !roomy ? 5 : 0

    // Where the cover wants to be: x, y, size
    readonly property vector3d coverSpot: {
        if (mode === "expanded")
            return Qt.vector3d(wantLeft + 22, topGap + 20, 64)
        if (mode === "peek" || mode === "notifications")
            return Qt.vector3d(wantLeft + 8 + nudge, topGap + 7, 30)
        return Qt.vector3d(wantLeft + 6 + nudge, topGap + 5 + nudge / 2, 24)
    }

    // Paused media says what it is, in place of the moving bars
    readonly property bool pausedShown: mode === "compact" && model.capsule === "music" && !model.playing
    readonly property bool barsWanted: model.capsule === "music" && !model.folded && !pausedShown && !jobBadge
    readonly property point barsSpot: {
        if (mode === "expanded")
            return Qt.point(wantLeft + wantWidth - 50, topGap + 34)
        return Qt.point(wantLeft + wantWidth - 33 - nudge, topGap + (mode === "peek" || mode === "notifications" ? 13 : 8 + nudge / 2))
    }

    readonly property var springs: [sw, sh, sr, left, barsX, barsY, barsShow, compactShow, peekShow,
        musicShow, hubShow, volumeShow, glow, press, level]
    readonly property var travellers: [cover]
    readonly property bool morphing: modeAge < 0.2 || springs.some(s => s.moving) || travellers.some(t => t.moving)
    readonly property bool busy: model.active || morphing

    // Used when the window itself has moved, so nothing should glide
    function settle() {
        for (const s of springs)
            s.snap()
        for (const t of travellers)
            t.advance(0, true)
        updateHitRects()
    }

    function advance(dt) {
        const step = dt * timeScale
        clock += step
        modeAge += step
        model.advance(step)
        for (const s of springs) {
            if (reducedMotion)
                s.snap()
            else
                s.advance(step)
        }
        for (const t of travellers)
            t.advance(step, reducedMotion)
        updateHitRects()
    }

    // Only the island itself takes clicks, everything around it passes through
    function updateHitRects() {
        const box = (x, y, w, h) => ({ x: Math.floor(x), y: Math.floor(y), width: Math.ceil(w), height: Math.ceil(h) })
        let rects = [box(capsule.x, 0, capsule.width, model.folded ? edgeDepth : topGap + capsule.height)]
        // Out of the way: only a sliver of the very top edge, or nothing at all
        // With a device connected, a sliver of the top edge can still open it
        if (mode === "hidden")
            rects = model.openAtTop && !model.quiet && model.hasContent ? [box(capsule.x, 0, capsule.width, 2)] : []
        else if (mode === "away")
            rects = model.excluded || !model.revealAtTop ? [] : [box(capsule.x, 0, capsule.width, 2)]
        if (JSON.stringify(rects) !== JSON.stringify(hitRects))
            hitRects = rects
    }

    // Something that was not visible starts small, just inside the left end
    Traveller {
        id: cover
        spot: island.coverSpot
        wanted: island.model.capsule === "music"
        onWantedChanged: if (wanted) cover.startAt(capsule.x + 6, island.topGap + 9, 12)
    }

    function clockText(seconds) {
        const whole = Math.max(0, Math.floor(seconds))
        const hours = Math.floor(whole / 3600)
        const minutes = Math.floor(whole / 60) % 60
        const rest = String(whole % 60).padStart(2, "0")
        return hours > 0 ? hours + ":" + String(minutes).padStart(2, "0") + ":" + rest : minutes + ":" + rest
    }

    implicitWidth: 720
    implicitHeight: 560
    onModeChanged: modeAge = 0
    Component.onCompleted: updateHitRects()
    onWidthChanged: updateHitRects()

    Connections {
        target: island.model
        function onHasContentChanged() {
            Qt.callLater(island.updateHitRects)
        }
    }

    // Full frame rate while the shape is changing
    FrameAnimation {
        running: !island.manual && island.morphing
        onTriggered: island.advance(frameTime)
    }

    // Half that is plenty for the music bars and countdowns, and kinder to the battery
    Timer {
        property real last: 0
        interval: 33
        repeat: true
        running: !island.manual && island.model.active && !island.morphing
        onRunningChanged: last = Date.now()
        onTriggered: {
            const now = Date.now()
            island.advance(Math.min(0.1, (now - last) / 1000))
            last = now
        }
    }

    Spring { id: sw; target: island.wantWidth }
    Spring { id: sh; target: island.wantHeight }
    Spring { id: sr; target: island.wantRadius }
    Spring { id: left; target: island.wantLeft }
    Spring { id: barsX; target: island.barsSpot.x; frozen: !island.barsWanted }
    Spring { id: barsY; target: island.barsSpot.y; frozen: !island.barsWanted }
    Spring { id: barsShow; target: island.barsWanted ? 1 : 0; damping: 36; tolerance: 0.002 }
    // Words and buttons arrive just after the shape starts moving, and leave quickly
    Spring { id: compactShow; target: island.mode === "compact" && island.settledIn ? 1 : 0; stiffness: target > 0 ? 260 : 700; damping: target > 0 ? 33 : 53; tolerance: 0.002 }
    Spring { id: peekShow; target: (island.mode === "peek" || (island.mode === "notifications" && island.model.capsule === "music")) && island.settledIn ? 1 : 0; stiffness: target > 0 ? 260 : 700; damping: target > 0 ? 33 : 53; tolerance: 0.002 }
    Spring { id: musicShow; target: island.mode === "expanded" && island.model.capsule === "music" && island.settledIn ? 1 : 0; stiffness: target > 0 ? 220 : 700; damping: target > 0 ? 30 : 53; tolerance: 0.002 }
    Spring { id: hubShow; target: island.mode === "expanded" && island.settledIn ? 1 : 0; stiffness: target > 0 ? 220 : 700; damping: target > 0 ? 30 : 53; tolerance: 0.002 }
    Spring { id: volumeShow; target: island.volumeShown ? 1 : 0; damping: 36; tolerance: 0.002 }
    Spring { id: level; target: island.model.level; stiffness: 500; damping: 45; tolerance: 0.001 }
    Spring { id: glow; target: island.model.playing && island.model.hasMusic && !island.model.folded ? 1 : 0; stiffness: 60; damping: 16; tolerance: 0.005 }
    Spring { id: press; target: island.roomy ? 1 : tap.pressed ? 0.965 : island.model.hovered ? 1.025 : 1; stiffness: 520; damping: 30; tolerance: 0.001 }

    Item {
        id: stage
        width: parent.width
        height: parent.height
        scale: press.value
        transformOrigin: Item.Top
        // Fades and slides up and out of the way, and comes back the same way
        readonly property bool gone: island.mode === "away" || island.mode === "hidden"
        opacity: gone ? 0 : 1
        y: gone ? -12 : 0
        Behavior on opacity { NumberAnimation { duration: island.reducedMotion ? 0 : 180; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: island.reducedMotion ? 0 : 180; easing.type: Easing.OutCubic } }

        // The cover's colour spills softly under the island while music plays
        RectangularShadow {
            anchors.fill: capsule
            radius: capsule.radius
            blur: 26
            spread: 1
            offset.y: 5
            color: Qt.alpha(island.tint, 0.38 * glow.value)
        }

        RectangularShadow {
            anchors.fill: capsule
            radius: capsule.radius
            blur: 18
            offset.y: 4
            color: island.model.folded ? "transparent" : "#66000000"
        }

        Rectangle {
            id: capsule
            objectName: "capsule"
            Accessible.role: Accessible.Button
            Accessible.name: island.model.primary === "" ? "Perch" : island.model.title
            Accessible.onPressAction: island.model.click()
            x: left.value
            y: island.topGap
            width: sw.value
            height: sh.value
            radius: Math.min(sr.value, height / 2)
            color: "black"
            border.width: 1
            border.color: "#22ffffff"
            clip: true

            HoverHandler { id: capsuleHover }
            TapHandler {
                id: tap
                // A tap among the notifications or the rows belongs to them
                onTapped: eventPoint => {
                    if (island.mode === "expanded" && eventPoint.position.y > (island.model.primary !== "" ? island.playerHeight : 0))
                        return
                    if (island.mode === "notifications" && eventPoint.position.y >= island.headerSpace)
                        return
                    // Twice goes to the app that is playing
                    if (tap.tapCount === 2 && island.model.primary !== "")
                        island.model.openPlayer()
                    else
                        island.model.click()
                }
            }
            // Dragging sideways moves the island
            DragHandler {
                id: drag
                target: null
                // Swiping a notification must not move the island
                enabled: active || !cards.hovered
                property real across: 0
                onActiveTranslationChanged: {
                    if (!active)
                        return
                    across = activeTranslation.x
                    island.dragX = across
                }
                onActiveChanged: {
                    if (active)
                        return
                    island.dragX = 0
                    if (Math.abs(across) > 12)
                        island.movedBy(across)
                    across = 0
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                enabled: island.scrollChangesVolume
                onWheel: event => island.model.volumeStepRequested(event.angleDelta.y / 2400)
            }

            // Paused: the title and a pause mark
            Item {
                width: parent.width
                height: 34
                opacity: compactShow.value
                visible: island.pausedShown && opacity > 0.01

                Text {
                    x: 40
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 76
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: island.model.title
                    color: "#ccffffff"
                    font.pixelSize: 12
                }
                Glyph {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    color: "#99ffffff"
                    kind: "pause"
                    visible: !island.jobBadge
                }
            }

            // Peek: one line more on hover
            Item {
                width: parent.width
                height: 44
                opacity: peekShow.value
                visible: opacity > 0.01

                Column {
                    x: 48
                    y: 6
                    width: parent.width - 96
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: island.model.title
                        color: "white"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: island.model.artist
                        color: "#99ffffff"
                        font.pixelSize: 11
                    }
                }
            }

            // How many more are playing, next to the bars
            Text {
                anchors.right: parent.right
                anchors.rightMargin: island.jobBadge ? 48 : 36
                y: 10
                opacity: compactShow.value
                visible: island.mode === "compact" && island.model.others.length > 0 && opacity > 0.01
                text: "+" + island.model.others.length
                color: "#b3ffffff"
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }

            // A copy with nothing playing gets the pill to itself
            Item {
                width: parent.width
                height: 34
                visible: island.mode === "copy"

                Loader {
                    x: 12
                    y: 8
                    width: 17
                    height: 17
                    sourceComponent: island.iconDelegate
                    onLoaded: item.source = "edit-copy"
                }
                Text {
                    x: 38
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 92
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: island.job ? island.job.title : ""
                    color: "#ccffffff"
                    font.pixelSize: 12
                }
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 12
                y: island.mode === "peek" ? 15 : 10
                visible: island.jobBadge
                text: island.job ? island.job.percent + "%" : ""
                color: "white"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Rectangle {
                x: 18
                y: (island.mode === "peek" ? 44 : 34) - 4
                width: parent.width - 36
                height: 2
                radius: 1
                visible: island.jobBadge
                color: "#2effffff"
                Rectangle {
                    width: island.job ? parent.width * island.job.percent / 100 : 0
                    height: parent.height
                    radius: 1
                    color: "white"
                }
            }

            // The copy in the open panel
            Item {
                x: (parent.width - 390) / 2 + 28
                y: island.jobTop
                width: 334
                height: 46
                opacity: hubShow.value
                visible: island.model.copying && opacity > 0.01

                Text {
                    width: pause.x - 8
                    elide: Text.ElideMiddle
                    textFormat: Text.PlainText
                    text: island.job ? island.job.title + " " + island.job.what : ""
                    color: "white"
                    font.pixelSize: 12
                }
                Text {
                    y: 17
                    textFormat: Text.PlainText
                    text: !island.job ? "" : island.job.percent + "%"
                        + (island.job.left !== "" ? ", " + island.job.left : "")
                        + (island.model.jobs.length > 1 ? ", " + (island.model.jobs.length - 1) + " more" : "")
                    color: "#80ffffff"
                    font.pixelSize: 11
                }
                Rectangle {
                    y: 38
                    width: parent.width
                    height: 4
                    radius: 2
                    color: "#2effffff"
                    Rectangle {
                        width: island.job ? parent.width * island.job.percent / 100 : 0
                        height: parent.height
                        radius: 2
                        color: "white"
                    }
                }
                RoundButton {
                    id: pause
                    x: 270
                    width: 30
                    height: 30
                    visible: !!island.job && island.job.canPause
                    kind: island.job && island.job.paused ? "play" : "pause"
                    label: island.job && island.job.paused ? "Resume" : "Pause"
                    onClicked: island.model.jobPauseRequested(island.job.key)
                }
                Rectangle {
                    x: 304
                    width: 30
                    height: 30
                    radius: 15
                    visible: !!island.job && island.job.canCancel
                    color: cancel.containsMouse ? "#2effffff" : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: "Cancel"
                    Accessible.onPressAction: island.model.jobCancelRequested(island.job.key)
                    Text {
                        anchors.centerIn: parent
                        text: "\u2715"
                        color: "white"
                        font.pixelSize: 13
                    }
                    MouseArea {
                        id: cancel
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: island.model.jobCancelRequested(island.job.key)
                    }
                }
            }

            // Expanded music panel
            Item {
                width: 390
                height: island.panelHeight
                x: (parent.width - width) / 2
                opacity: musicShow.value
                visible: opacity > 0.01
                scale: 0.94 + 0.06 * musicShow.value
                transformOrigin: Item.Top

                Column {
                    x: 102
                    y: 31
                    width: parent.width - 170
                    spacing: 3
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: island.model.title
                        color: "white"
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: island.model.artist
                        color: "#99ffffff"
                        font.pixelSize: 14
                    }
                }

                Text {
                    x: 22
                    y: 99
                    visible: island.model.length > 0
                    text: island.clockText(island.model.position)
                    color: "#99ffffff"
                    font.pixelSize: 11
                    font.features: { "tnum": 1 }
                }
                Rectangle {
                    visible: island.model.controls
                    x: 62
                    y: 103
                    width: 266
                    height: 6
                    radius: 3
                    color: "#2effffff"
                    Rectangle {
                        width: island.model.length > 0 ? Math.max(height, parent.width * island.model.position / island.model.length) : 0
                        height: parent.height
                        radius: 3
                        color: island.tint
                    }
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 22
                    y: 99
                    visible: island.model.length > 0
                    text: "-" + island.clockText(island.model.length - island.model.position)
                    color: "#99ffffff"
                    font.pixelSize: 11
                    font.features: { "tnum": 1 }
                }

                RoundButton {
                    x: 22
                    y: 122
                    visible: island.model.controls
                    kind: "open"
                    label: "Open " + island.model.playerName
                    onClicked: island.model.openPlayer()
                }

                RoundButton {
                    x: island.model.controls ? parent.width - width - 22 : (parent.width - width) / 2
                    y: island.model.controls ? 122 : 92
                    visible: island.model.canMute
                    kind: island.model.muted ? "mute" : "speaker"
                    active: island.model.muted
                    label: island.model.muted ? "Unmute" : "Mute"
                    onClicked: island.model.muteRequested("")
                }

                Row {
                    visible: island.model.controls
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 122
                    spacing: 28
                    RoundButton { kind: "prev"; enabled: island.model.canPrevious; label: "Previous track"; onClicked: island.model.previousRequested() }
                    RoundButton { kind: island.model.playing ? "pause" : "play"; label: "Play or pause"; onClicked: island.model.playPauseRequested() }
                    RoundButton { kind: "next"; enabled: island.model.canNext; label: "Next track"; onClicked: island.model.nextRequested() }
                }

                Repeater {
                    model: island.model.others.slice(0, 5)
                    delegate: Rectangle {
                        id: other
                        required property var modelData
                        required property int index
                        x: 14
                        y: island.playerHeight + index * 48
                        width: 362
                        height: 44
                        radius: 16
                        color: pick.containsMouse ? "#26ffffff" : "#17ffffff"

                        // A click on the row shows that one large
                        MouseArea {
                            id: pick
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: island.model.sourceChosen(other.modelData.key)
                        }
                        Artwork {
                            x: 7
                            y: 6
                            width: 32
                            height: 32
                            source: other.modelData.art
                            tint: island.tint
                            appIcon: other.modelData.icon
                            iconDelegate: island.iconDelegate
                        }
                        Column {
                            x: 50
                            anchors.verticalCenter: parent.verticalCenter
                            width: 232
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                text: other.modelData.title
                                color: "white"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                text: other.modelData.app + (other.modelData.muted ? " (muted)" : other.modelData.playing ? "" : " (paused)")
                                color: "#80ffffff"
                                font.pixelSize: 11
                            }
                        }
                        RoundButton {
                            x: 288
                            y: 6
                            width: 32
                            height: 32
                            visible: other.modelData.controls
                            kind: other.modelData.playing ? "pause" : "play"
                            label: "Play or pause " + other.modelData.app
                            onClicked: island.model.sourceToggleRequested(other.modelData.key)
                        }
                        RoundButton {
                            x: 324
                            y: 6
                            width: 32
                            height: 32
                            visible: other.modelData.canMute
                            kind: other.modelData.muted ? "mute" : "speaker"
                            active: other.modelData.muted
                            label: (other.modelData.muted ? "Unmute " : "Mute ") + other.modelData.app
                            onClicked: island.model.muteRequested(other.modelData.key)
                        }
                    }
                }
            }

            // Connected devices, at the foot of the open panel
            Item {
                width: 390
                x: (parent.width - width) / 2
                y: island.footerTop
                height: island.panelHeight - island.footerTop
                opacity: hubShow.value
                visible: opacity > 0.01

                Repeater {
                    model: island.shownDevices
                    delegate: Item {
                        id: device
                        required property var modelData
                        required property int index
                        x: 28
                        y: index * 34
                        width: 334
                        height: 30

                        Loader {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20
                            sourceComponent: island.iconDelegate
                            onLoaded: item.source = Qt.binding(() => device.modelData.icon)
                        }
                        Text {
                            x: 30
                            anchors.verticalCenter: parent.verticalCenter
                            width: status.x - x - 10
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: device.modelData.name
                            color: "white"
                            font.pixelSize: 12
                        }
                        Text {
                            id: status
                            x: (action.visible ? action.x - 10 : parent.width) - width
                            anchors.verticalCenter: parent.verticalCenter
                            text: device.modelData.detail
                            color: "#80ffffff"
                            font.pixelSize: 11
                        }
                        Rectangle {
                            id: action
                            visible: !!device.modelData.action
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: actionLabel.implicitWidth + 20
                            height: 24
                            radius: 12
                            color: actionArea.pressed ? "#40ffffff" : actionArea.containsMouse ? "#2effffff" : "#1fffffff"
                            Accessible.role: Accessible.Button
                            Accessible.name: actionLabel.text + " " + device.modelData.name
                            Accessible.onPressAction: island.model.driveRequested(device.modelData.udi)

                            Text {
                                id: actionLabel
                                anchors.centerIn: parent
                                text: device.modelData.action || ""
                                color: "white"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: actionArea
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: island.model.driveRequested(device.modelData.udi)
                            }
                        }
                    }
                }
            }

            // Notifications are part of the island, under whatever is playing
            Cards {
                id: cards
                model: island.model
                iconDelegate: island.iconDelegate
                reducedMotion: island.reducedMotion
                x: (parent.width - width) / 2
                y: island.headerSpace
                visible: island.mode === "notifications"
            }

            // Volume slides out underneath whatever is already there
            Item {
                x: island.roomy ? 14 : 0
                width: parent.width - 2 * x
                height: 20
                y: parent.height - height - (island.roomy ? 14 : 4)
                opacity: volumeShow.value
                visible: opacity > 0.01

                Glyph {
                    x: 14
                    y: 2
                    width: 15
                    height: 15
                    color: "#ccffffff"
                    visible: island.model.levelIcon === "" || island.iconDelegate === null
                    kind: island.model.levelKind === "brightness" ? "sun" : island.model.levelKind === "battery" ? "bolt"
                        : island.model.levelMuted ? "mute" : "speaker"
                }
                Loader {
                    id: noteIcon
                    x: 13
                    y: 1
                    width: 17
                    height: 17
                    active: island.model.levelIcon !== ""
                    sourceComponent: island.iconDelegate
                    onLoaded: item.source = Qt.binding(() => island.model.levelIcon)
                }
                Text {
                    x: 38
                    y: 2
                    width: parent.width - 52
                    visible: island.model.levelText !== ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: island.model.levelText
                    color: "white"
                    font.pixelSize: 12
                }
                Rectangle {
                    visible: island.model.levelText === ""
                    x: 36
                    y: 7
                    width: parent.width - 76
                    height: 5
                    radius: 2.5
                    color: "#2effffff"
                    Rectangle {
                        width: parent.width * level.value
                        height: parent.height
                        radius: 2.5
                        color: island.model.levelKind === "battery" ? (island.model.level <= 0.2 ? "#ff6b5e" : "#4cd97b")
                            : island.model.levelMuted ? "#66ffffff" : "white"
                    }
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 13
                    y: 2
                    visible: island.model.levelText === ""
                    text: Math.round(island.model.level * 100)
                    color: "#ccffffff"
                    font.pixelSize: 11
                    font.features: { "tnum": 1 }
                }
            }

        }

        // Shared items sit above the shape so they can travel across it
        Artwork {
            x: cover.x
            y: cover.y
            width: cover.size
            height: cover.size
            source: island.model.artUrl
            tint: island.tint
            appIcon: island.model.appIcon
            iconDelegate: island.iconDelegate
            opacity: cover.show
            scale: 0.3 + 0.7 * cover.show
            visible: opacity > 0.01 && island.model.hasMusic
        }


        Row {
            x: barsX.value
            y: barsY.value
            height: 18
            spacing: 2
            opacity: barsShow.value
            visible: opacity > 0.01 && !island.model.muted

            Repeater {
                model: 5

                Rectangle {
                    required property int index
                    readonly property real wave: Math.abs(Math.sin(island.clock * (3.1 + index * 0.9) + index * 1.7))
                    width: 2.6
                    height: island.model.playing ? 4 + 14 * (0.2 + 0.8 * wave) * (index === 2 ? 1 : 0.75) : 3
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 1.3
                    color: island.tint
                }
            }
        }
    }

    // Muted: a crossed speaker where the bars were
    Glyph {
        x: barsX.value + 2
        y: barsY.value + 1
        width: 16
        height: 16
        color: "#99ffffff"
        kind: "mute"
        opacity: barsShow.value
        visible: opacity > 0.01 && island.model.muted && !stage.gone
    }

    // The strip between the screen edge and the island, so pushing the pointer
    // to the very top still reaches it
    Item {
        x: capsule.x
        width: capsule.width
        height: island.mode === "hidden" ? (island.model.openAtTop && island.model.hasContent ? 2 : 0) : island.mode === "away" ? 2 : island.mode === "tucked" ? island.edgeDepth : island.topGap

        HoverHandler { id: edgeHover }
        TapHandler { onTapped: island.model.click() }
    }

    Binding {
        target: island.model
        property: "reading"
        value: cards.hovered
    }

    Binding {
        target: island.model
        property: "pointerInside"
        // Holding it counts too, so it keeps its shape while being moved
        value: capsuleHover.hovered || edgeHover.hovered || drag.active
    }

    component RoundButton: Item {
        id: button
        property string kind
        property string label
        property bool active: false
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: clicked()
        opacity: enabled ? 1 : 0.35
        signal clicked()
        width: 40
        height: 40

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "white"
            opacity: area.pressed ? 0.24 : area.containsMouse ? 0.16 : button.active ? 0.12 : 0
        }
        Glyph {
            anchors.centerIn: parent
            width: button.width < 40 || button.kind === "speaker" || button.kind === "mute" ? 18 : 24
            height: width
            kind: button.kind
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
    }
}
