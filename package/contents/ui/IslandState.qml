/*
 * Created on Mon Dec  7 16:52:00 2026
 *
 * @author: macbuildssys
 */

// What the island should be showing. Nothing here draws or talks to the system:
// providers push facts in, and requests go out as signals. That keeps the rules
// testable on their own.
import QtQuick

QtObject {
    id: state

    property bool hasMusic: false
    // False for plain sound that has no player to control
    property bool controls: true
    property bool muted: false
    property bool canMute: false
    // Whatever else is playing: key, title, app, icon, art, playing, controls, muted, canMute
    property var others: []
    property bool playing: false
    property string title: ""
    property string playerName: ""
    property string appIcon: ""
    property string artist: ""
    property string artUrl: ""
    property real length: 0
    property real position: 0
    property bool canNext: true
    property bool canPrevious: true
    property color tint: "#ff8f70"

    // Notifications waiting to be read, newest first. They stay until removed
    property var messages: []
    // Seconds before an ordinary one leaves by itself, or 0 to keep it
    property real notificationTimeout: 0
    // The pointer is on the cards, so nothing leaves from under it
    property bool reading: false
    readonly property bool expiring: notificationTimeout > 0 && cards.some(msg => !stays(msg))

    property string levelKind: "volume"
    property real level: 0
    property bool levelMuted: false
    property real levelLeft: 0
    // For popups taken over from Plasma: their icon, and words instead of a bar
    property string levelIcon: ""
    property string levelText: ""

    property bool expanded: false
    // How long the open panel waits for a pointer before closing
    property real patience: 2.5
    // Resting the pointer at the top edge opens the panel when nothing is showing
    property bool openAtTop: true
    // Set when the pointer arrives at an empty top edge, so closing the panel
    // does not open it again under a pointer that never left
    property bool atTop: false
    // Connected things, from Bluetooth and from plugged in drives
    property var bluetoothDevices: []
    property var drives: []
    readonly property var devices: bluetoothDevices.concat(drives)
    // File copies under way: key, title, what, percent, paused, left, canPause, canCancel
    property var jobs: []
    readonly property bool copying: jobs.length > 0
    // True keeps the progress on screen, even over a window that would otherwise
    // push the island out of the way. False leaves the copy in the background:
    // it is listed in the open panel, and a card tells when it ends
    property bool showCopyProgress: true
    readonly property bool copyShown: copying && showCopyProgress
    // The panel has something to show: what is playing, a copy, or a connected device
    readonly property bool hasContent: hasMusic || copying || devices.length > 0
    onHasContentChanged: if (!hasContent) expanded = false
    property bool hovered: false
    property bool pointerInside: false
    property real hoverTime: 0
    property real awayTime: 0
    property bool covered: false
    // A screenshot is about to be taken: full size, and nothing closes or leaves
    property bool holding: false

    // A full screen window, or an app the user wants left alone, is in front
    property bool fullScreen: false
    property bool excluded: false
    // Which messages may appear then: "urgent", "all" or "none"
    property string overFullScreen: "urgent"
    property bool levelsOverFullScreen: true
    property bool revealAtTop: true
    // Called back by resting the pointer at the top edge
    property bool revealed: false
    readonly property bool quiet: fullScreen || excluded

    signal muteRequested(string key)
    signal sourceToggleRequested(string key)
    signal sourceChosen(string key)
    signal playPauseRequested()
    signal nextRequested()
    signal previousRequested()
    signal volumeStepRequested(real step)
    signal messageActivated(var key)
    signal actionRequested(var key, string name)
    signal closeRequested(var key)
    signal playerOpenRequested()
    // The button beside a drive: mount it, or eject it
    signal driveRequested(string udi)
    signal jobPauseRequested(string key)
    signal jobCancelRequested(string key)
    // Bring an app forward, starting it if it has no window and mayStart is set
    signal openAppRequested(string entry, string name, bool mayStart)

    readonly property string primary: hasMusic ? "music" : ""
    // Notifications listed inside the island. They wait while the panel is open, so
    // nothing changes under the pointer
    readonly property var cards: expanded ? [] : messages.filter(msg => revealed || allowedNow(msg) || msg.key === replying)
    // The key of the notification being answered, or null
    property var replying: null
    signal replyRequested(var key, string text)
    readonly property bool messageShown: cards.length > 0
    readonly property bool levelShown: levelLeft > 0 && (!quiet || revealed || levelsOverFullScreen)
    readonly property bool peeking: hovered && hoverTime > 0.33

    readonly property string mode: {
        if (expanded)
            return "expanded"
        if (messageShown)
            return "notifications"
        if (quiet && !revealed && !levelShown)
            return "away"
        // Nothing going on means nothing on screen
        if (primary === "" && !levelShown && !copyShown)
            return "hidden"
        if (covered && !holding && !hovered && !revealed && !levelShown && !copyShown)
            return "tucked"
        if (primary === "")
            return copyShown ? "copy" : "idle"
        return peeking ? "peek" : "compact"
    }
    // Nothing but a thin line, or nothing at all
    readonly property bool folded: mode === "tucked" || mode === "away" || mode === "hidden"
    readonly property string capsule: folded ? "" : primary
    // True while something needs the clock
    readonly property bool active: (hasMusic && playing)
        || levelLeft > 0 || hovered || expanded || revealed || expiring

    onPointerInsideChanged: setHovered(pointerInside)
    onQuietChanged: {
        revealed = false
        hoverTime = 0
        expanded = false
    }

    function allowedNow(msg) {
        return !quiet || overFullScreen === "all"
            || (overFullScreen === "urgent" && (msg.urgent === true || msg.power === true))
    }

    function setMusic(info) {
        if (info.title !== title || info.artist !== artist)
            position = 0
        title = info.title
        artist = info.artist
        artUrl = info.artUrl || ""
        length = info.length || 0
        playing = info.playing
        controls = info.controls !== false
        muted = info.muted === true
        canMute = info.canMute === true
        hasMusic = true
    }

    function clearMusic() {
        hasMusic = false
        playing = false
        position = 0
        others = []
        closeIfEmpty()
    }

    // Opened with the keyboard shortcut or from the top edge
    function openPanel(wait) {
        if (replying !== null || !hasContent)
            return
        patience = wait || 8
        awayTime = 0
        expanded = true
    }

    function openPlayer() {
        if (primary === "")
            return
        collapse()
        playerOpenRequested()
    }

    // Plasma announces a plugged in drive as a "USB device" too. The drive's own
    // card says more and has the button, so it stands for both. Each drive card
    // takes the place of one such notice, arriving shortly before or after it
    readonly property int samePlugWithin: 10000
    property real driveAt: 0

    // msg: app, title, body, icon, urgent, sticky, power, call, actions, reply, desktop, key,
    // usb (Plasma's notice about a USB device), drive (the island's own drive card)
    // The same key again replaces the card and brings it to the top
    function notify(msg) {
        const now = Date.now()
        if (msg.usb && now - driveAt < samePlugWithin) {
            driveAt = 0
            closeRequested(msg.key)
            return
        }
        if (msg.drive) {
            const twin = messages.find(other => other.usb && now - other.at < samePlugWithin)
            if (twin)
                dismiss(twin.key)
            driveAt = twin ? 0 : now
        }
        const list = [Object.assign({ at: now }, msg)].concat(messages.filter(other => other.key !== msg.key))
        // Twenty is plenty. The oldest ordinary one makes way
        while (list.length > 20) {
            let last = list.length - 1
            while (last > 0 && stays(list[last]))
                --last
            list.splice(last > 0 ? last : list.length - 1, 1)
        }
        messages = list
    }

    function stays(msg) {
        return msg.urgent === true || msg.sticky === true
    }

    function find(key) {
        return messages.find(msg => msg.key === key)
    }

    // The notification was closed somewhere else
    function closeMessage(key) {
        if (key === replying)
            replying = null
        messages = messages.filter(msg => msg.key !== key)
    }

    // Its application no longer listens, so its buttons would do nothing
    function dropActions(key) {
        const msg = find(key)
        if (!msg || !(msg.reply || (msg.actions && msg.actions.length > 0)))
            return
        if (key === replying)
            replying = null
        messages = messages.map(other => other.key === key ? Object.assign({}, other, { actions: [], reply: null }) : other)
    }

    function startReply(key) {
        const msg = find(key)
        if (msg && msg.reply)
            replying = key
    }

    function cancelReply() {
        replying = null
    }

    function sendReply(key, text) {
        if (String(text).trim() === "" || !find(key))
            return
        closeMessage(key)
        replyRequested(key, text)
    }

    // The charger is in, so battery warnings no longer apply
    function clearPowerWarnings() {
        messages = messages.filter(msg => msg.power !== true)
    }

    // A click on a card opens it
    function activate(key) {
        const msg = find(key)
        // A battery warning goes only when closed, or when the charger is in
        if (!msg || msg.power === true)
            return
        messageActivated(key)
        closeMessage(key)
        if (msg.desktop)
            openAppRequested(msg.desktop, msg.app, true)
    }

    function chooseAction(key, name) {
        closeMessage(key)
        actionRequested(key, name)
    }

    // Closed with the cross or swiped away
    function dismiss(key) {
        closeMessage(key)
        closeRequested(key)
    }

    // Everything on view, apart from battery warnings
    function clearAll() {
        for (const msg of cards.filter(other => other.power !== true))
            dismiss(msg.key)
    }

    function showLevel(kind, value, muted) {
        levelKind = kind
        level = Math.max(0, Math.min(1, value))
        levelMuted = muted === true
        levelIcon = ""
        levelText = ""
        levelLeft = kind === "battery" ? 3 : 1.5
    }

    // value from 0 to 1 draws a bar, below 0 shows the words
    function showNote(icon, value, text) {
        levelKind = "note"
        level = Math.max(0, Math.min(1, value))
        levelMuted = false
        levelIcon = icon
        levelText = value < 0 ? text : ""
        levelLeft = 1.8
    }

    function setHovered(inside) {
        atTop = inside && mode === "hidden"
        hovered = inside
        if (inside)
            awayTime = 0
        else
            hoverTime = 0
    }

    function click() {
        // Opening the player would throw away what is being typed
        if (replying !== null)
            return
        if (expanded)
            collapse()
        else if (primary !== "" || copying)
            openPanel(2.5)
    }

    function collapse() {
        expanded = false
        awayTime = 0
    }

    function closeIfEmpty() {
        if (!hasContent)
            expanded = false
    }

    function reset() {
        replying = null
        clearMusic()
        messages = []
        jobs = []
        driveAt = 0
        levelLeft = 0
        expanded = false
        covered = false
        fullScreen = false
        excluded = false
        revealed = false
    }

    function advance(dt) {
        if (holding) {
            if (hasMusic && playing)
                position = length > 0 ? Math.min(length, position + dt) : position + dt
            return
        }
        if (hovered)
            hoverTime += dt
        else if (expanded || revealed)
            awayTime += dt
        // A short rest, so a pointer passing through a game does not call it up
        if (quiet && !excluded && revealAtTop && hovered && hoverTime > 0.4)
            revealed = true
        if (atTop && openAtTop && !quiet && mode === "hidden" && hoverTime > 0.6) {
            atTop = false
            openPanel()
        }
        if (expanded && hovered)
            patience = 2.5
        if (expanded && awayTime > patience)
            collapse()
        if (revealed && !expanded && awayTime > 0.6)
            revealed = false
        if (hasMusic && playing)
            position = length > 0 ? Math.min(length, position + dt) : position + dt
        if (expiring && !reading && replying === null) {
            for (const msg of cards.filter(other => !stays(other))) {
                msg.age = (msg.age || 0) + dt
                if (msg.age >= notificationTimeout)
                    dismiss(msg.key)
            }
        }
        if (levelLeft > 0)
            levelLeft = Math.max(0, levelLeft - dt)
    }
}
