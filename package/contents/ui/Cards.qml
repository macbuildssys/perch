/*
 * Created on Mon Dec  7 23:20:00 2026
 *
 * @author: macbuildssys
 */

// Notifications listed inside the island, the way a phone stacks them. Each one
// stays until it is clicked, closed with its cross or swiped aside. Messages
// that can be answered get a box to type in.
import QtQuick

Item {
    id: stack

    property IslandState model
    property Component iconDelegate: null
    property bool reducedMotion: false
    readonly property alias hovered: hover.hovered
    readonly property int most: 3
    readonly property var cards: model ? model.cards : []
    readonly property int hidden: Math.max(0, cards.length - most)

    width: 374
    height: cards.length > 0 ? column.implicitHeight : 0

    // Only rows that really changed are touched, so a new card does not reset
    // one that is being swiped
    function sync() {
        // The one being answered stays on view whatever else arrives
        const wanted = cards.filter((msg, i) => i < most || msg.key === model.replying).map(msg => String(msg.key))
        for (let i = rows.count - 1; i >= 0; --i) {
            if (wanted.indexOf(rows.get(i).name) < 0)
                rows.remove(i)
        }
        wanted.forEach((name, place) => {
            let at = -1
            for (let i = place; i < rows.count; ++i) {
                if (rows.get(i).name === name)
                    at = i
            }
            if (at < 0)
                rows.insert(place, { name: name })
            else if (at !== place)
                rows.move(at, place, 1)
        })
    }

    onCardsChanged: sync()
    Component.onCompleted: sync()

    ListModel { id: rows }

    HoverHandler { id: hover }

    Column {
        id: column
        width: parent.width
        spacing: 6
        move: Transition {
            enabled: !stack.reducedMotion
            NumberAnimation { properties: "y"; duration: 180; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: rows

            Item {
                id: slot
                required property string name
                readonly property var found: stack.cards.find(msg => String(msg.key) === name)
                // Remembered, so nothing blanks while the row is on its way out
                property var msg: ({ key: "", app: "", title: "", body: "", icon: "", actions: [] })
                readonly property bool answering: stack.model !== null && stack.model.replying === msg.key
                readonly property var actions: (msg.reply ? [{ name: "", label: msg.reply.label, reply: true }] : [])
                    .concat(msg.actions || [])

                function take() {
                    if (found)
                        msg = found
                }

                width: column.width
                height: card.height
                onFoundChanged: take()
                Component.onCompleted: {
                    take()
                    arrive.start()
                }

                NumberAnimation {
                    id: arrive
                    target: slot
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: stack.reducedMotion ? 0 : 180
                }

                Rectangle {
                    id: card
                    objectName: "card"
                    width: parent.width
                    height: words.y + words.height + (slot.actions.length > 0 ? 46 : 13)
                    radius: 18
                    color: cardHover.hovered ? "#26ffffff" : "#17ffffff"
                    border.width: slot.msg.power === true || slot.msg.call === true ? 1 : 0
                    border.color: slot.msg.call === true ? "#cc4cd97b" : "#99ff6b5e"
                    HoverHandler { id: cardHover }
                    opacity: 1 - Math.min(0.8, Math.abs(x) / width)
                    Accessible.role: Accessible.Button
                    Accessible.name: slot.msg.title
                    Accessible.onPressAction: stack.model.activate(slot.msg.key)

                    // Let go far enough to the side and it is gone, otherwise it springs back
                    DragHandler {
                        id: swipe
                        enabled: !slot.answering
                        yAxis.enabled: false
                        onActiveChanged: {
                            if (active)
                                return
                            if (Math.abs(card.x) > 100)
                                stack.model.dismiss(slot.msg.key)
                            else
                                back.start()
                        }
                    }
                    NumberAnimation {
                        id: back
                        target: card
                        property: "x"
                        to: 0
                        duration: stack.reducedMotion ? 0 : 160
                        easing.type: Easing.OutCubic
                    }
                    TapHandler {
                        enabled: !slot.answering
                        gesturePolicy: TapHandler.ReleaseWithinBounds
                        onTapped: stack.model.activate(slot.msg.key)
                    }

                    Rectangle {
                        x: 14
                        y: 14
                        width: 36
                        height: 36
                        radius: 12
                        color: stack.iconDelegate !== null && slot.msg.icon ? "transparent" : "#2f6df6"
                        Text {
                            anchors.centerIn: parent
                            visible: stack.iconDelegate === null || !slot.msg.icon
                            text: slot.msg.app.charAt(0).toUpperCase()
                            color: "white"
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                        Loader {
                            id: icon
                            anchors.fill: parent
                            active: !!slot.msg.icon
                            sourceComponent: stack.iconDelegate
                            onLoaded: item.source = Qt.binding(() => slot.msg.icon || "")
                        }
                    }

                    Column {
                        id: words
                        x: 62
                        y: 11
                        width: parent.width - (openButton.visible ? 138 : 108)
                        spacing: 2
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: slot.msg.app
                            color: "#80ffffff"
                            font.pixelSize: 11
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: slot.msg.title
                            color: "white"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: slot.msg.body || ""
                            color: "#b3ffffff"
                            font.pixelSize: 13
                        }
                    }

                    // Straight to the app that sent it
                    Rectangle {
                        id: openButton
                        objectName: "open"
                        anchors.right: parent.right
                        anchors.rightMargin: 42
                        y: 12
                        width: 24
                        height: 24
                        radius: 12
                        visible: !!slot.msg.desktop
                        color: openHover.hovered ? "#40ffffff" : "#1fffffff"
                        Accessible.role: Accessible.Button
                        Accessible.name: "Open " + slot.msg.app
                        Accessible.onPressAction: stack.model.activate(slot.msg.key)

                        Glyph {
                            anchors.centerIn: parent
                            width: 12
                            height: 12
                            kind: "open"
                        }
                        HoverHandler { id: openHover }
                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: stack.model.activate(slot.msg.key)
                        }
                    }

                    Rectangle {
                        objectName: "close"
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        y: 12
                        width: 24
                        height: 24
                        radius: 12
                        color: closeHover.hovered ? "#40ffffff" : "#1fffffff"
                        Accessible.role: Accessible.Button
                        Accessible.name: "Close"
                        Accessible.onPressAction: stack.model.dismiss(slot.msg.key)

                        Glyph {
                            anchors.centerIn: parent
                            width: 11
                            height: 11
                            kind: "close"
                        }
                        HoverHandler { id: closeHover }
                        TapHandler {
                            gesturePolicy: TapHandler.ReleaseWithinBounds
                            onTapped: stack.model.dismiss(slot.msg.key)
                        }
                    }

                    Row {
                        x: 62
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        spacing: 8
                        visible: !slot.answering

                        Repeater {
                            model: slot.actions

                            Rectangle {
                                id: choice
                                required property var modelData
                                width: Math.min(label.implicitWidth + 26, (300 - 8 * (slot.actions.length - 1)) / slot.actions.length)
                                height: 28
                                radius: 14
                                color: choiceHover.hovered ? "#45ffffff" : "#24ffffff"
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.label
                                Accessible.onPressAction: press()

                                function press() {
                                    if (modelData.reply === true)
                                        stack.model.startReply(slot.msg.key)
                                    else
                                        stack.model.chooseAction(slot.msg.key, modelData.name)
                                }

                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, parent.width - 16)
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: choice.modelData.label
                                    color: "white"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                HoverHandler { id: choiceHover }
                                TapHandler {
                                    gesturePolicy: TapHandler.ReleaseWithinBounds
                                    onTapped: choice.press()
                                }
                            }
                        }
                    }

                    // The reply box takes the place of the buttons
                    Loader {
                        x: 62
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 9
                        width: parent.width - 74
                        height: 30
                        active: slot.answering
                        sourceComponent: Rectangle {
                            objectName: "replyBox"
                            radius: 15
                            color: "#24ffffff"

                            function send() {
                                stack.model.sendReply(slot.msg.key, field.text)
                            }

                            TextInput {
                                id: field
                                objectName: "replyField"
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 62
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                color: "white"
                                font.pixelSize: 13
                                selectByMouse: true
                                maximumLength: 4000
                                Accessible.name: "Reply"
                                Component.onCompleted: forceActiveFocus()
                                onAccepted: parent.send()
                                Keys.onEscapePressed: stack.model.cancelReply()

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: field.text === "" && field.preeditText === ""
                                    textFormat: Text.PlainText
                                    text: slot.msg.reply ? slot.msg.reply.placeholder : ""
                                    color: "#80ffffff"
                                    font: field.font
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Send"
                                color: field.text.trim() === "" ? "#66ffffff" : "white"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                TapHandler {
                                    margin: 8
                                    gesturePolicy: TapHandler.ReleaseWithinBounds
                                    onTapped: field.parent.send()
                                }
                            }
                        }
                    }
                }
            }
        }

        // How many more are waiting, and a way to clear them all
        Rectangle {
            objectName: "clearAll"
            anchors.horizontalCenter: parent.horizontalCenter
            visible: stack.cards.length > 1
            width: footer.implicitWidth + 28
            height: 28
            radius: 14
            color: footerHover.hovered ? "#26ffffff" : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: "Clear all"
            Accessible.onPressAction: stack.model.clearAll()

            Text {
                id: footer
                anchors.centerIn: parent
                text: (stack.hidden > 0 ? stack.hidden + " more  ·  " : "") + "Clear all"
                color: "#b3ffffff"
                font.pixelSize: 12
            }
            HoverHandler { id: footerHover }
            TapHandler {
                gesturePolicy: TapHandler.ReleaseWithinBounds
                onTapped: stack.model.clearAll()
            }
        }
    }
}
