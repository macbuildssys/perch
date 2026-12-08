/*
 * Created on Mon Dec  7 17:45:00 2026
 *
 * @author: macbuildssys
 */

// Everything that plays: each player that speaks MPRIS, which includes browsers,
// and any other app that is making sound. One is shown large, the rest in a list
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.private.volume as Pulse
import org.macbuildssys.perch
import "../cover.js" as Cover
import "../sounds.js" as Sounds

Item {
    id: provider

    property var island
    property int serial: 0
    // The one picked from the list. Otherwise Plasma says which player matters
    property string chosen: ""
    property var main: null
    property var entries: []

    function later() {
        Qt.callLater(provider.refresh)
    }

    function iconFor(entry, name, icon) {
        // Plasma answers with a generic note when it cannot find the app
        return icon !== "" && !icon.startsWith("emblem-music") ? icon : apps.find(entry, name)
    }

    function refresh() {
        const players = []
        for (let i = 0; i < playerList.count; ++i) {
            const row = playerList.objectAt(i)
            const player = row ? row.player : null
            if (row && !row.multiplexer && player && player.playbackStatus > Mpris.PlaybackStatus.Stopped && player.track)
                players.push(row)
        }
        const streams = []
        for (let i = 0; i < streamList.count; ++i) {
            const stream = streamList.objectAt(i)
            // Clicks and alert sounds are not something to list
            if (stream && stream.role !== "event" && stream.role !== "a11y")
                streams.push(stream)
        }
        const match = Sounds.assign(
            players.map(row => ({ pids: [row.player.instancePid, row.player.kdePid], names: [row.player.identity, row.player.desktopEntry] })),
            streams.map(stream => ({ pids: stream.pid ? [stream.pid].concat(apps.parents(stream.pid)) : [], names: stream.names })))

        const found = players.map((row, p) => {
            const player = row.player
            return {
                key: row.key,
                player: player,
                streams: match.owned[p].map(s => streams[s]),
                title: player.track,
                artist: player.artist || player.identity,
                app: player.identity,
                icon: iconFor(String(player.desktopEntry || ""), String(player.identity || ""), String(player.iconName || "")),
                art: Cover.resolve(player.artUrl),
                playing: player.playbackStatus === Mpris.PlaybackStatus.Playing
            }
        })
        // Sound with no player behind it, such as a call or a game
        for (const s of match.rest) {
            const stream = streams[s]
            if (stream.corked)
                continue
            const key = "s:" + stream.appName
            const known = found.find(entry => entry.key === key)
            if (known) {
                known.streams.push(stream)
                continue
            }
            found.push({
                key: key,
                player: null,
                streams: [stream],
                title: stream.appName || "Unknown app",
                artist: "Playing sound",
                app: stream.appName,
                icon: iconFor(stream.binary, stream.appName, stream.iconName),
                art: "",
                playing: true
            })
        }

        entries = found
        main = found.find(entry => entry.key === chosen)
            || found.find(entry => entry.player !== null && entry.player === model.currentPlayer)
            || found.find(entry => entry.playing) || found[0] || null
        push()
    }

    function muted(entry) {
        return entry.streams.length > 0 && entry.streams.every(stream => stream.muted)
    }

    function push() {
        if (!main) {
            island.clearMusic()
            return
        }
        const player = main.player
        island.setMusic({
            title: main.title,
            artist: main.artist,
            artUrl: main.art,
            length: player ? player.length / 1000000 : 0,
            playing: main.playing,
            controls: player !== null,
            muted: muted(main),
            canMute: main.streams.length > 0
        })
        island.playerName = main.app
        island.appIcon = main.icon
        island.canNext = player !== null && player.canGoNext
        island.canPrevious = player !== null && player.canGoPrevious
        if (player)
            island.position = player.position / 1000000
        const others = entries.filter(entry => entry !== main).map(entry => ({
            key: entry.key,
            title: entry.title,
            app: entry.app,
            icon: entry.icon,
            art: entry.art,
            playing: entry.playing,
            controls: entry.player !== null,
            muted: muted(entry),
            canMute: entry.streams.length > 0
        }))
        // A new list redraws the rows, so only hand one over when it differs
        if (JSON.stringify(others) !== JSON.stringify(island.others))
            island.others = others
    }

    function find(key) {
        return key === "" ? main : entries.find(entry => entry.key === key)
    }

    function openPlayer() {
        if (!main)
            return
        const player = main.player
        if (player && player.canRaise)
            player.Raise()
        island.openAppRequested(player ? String(player.desktopEntry || "") : "", String(main.app || ""), false)
    }

    function playPause(key) {
        const entry = find(key)
        if (entry && entry.player)
            entry.player.PlayPause()
    }

    Component.onCompleted: later()
    Component.onDestruction: island.clearMusic()

    AppIcons { id: apps }

    Mpris.Mpris2Model {
        id: model
        onCurrentPlayerChanged: provider.later()
    }

    Instantiator {
        id: playerList
        model: model
        delegate: QtObject {
            id: row
            required property var model
            readonly property var player: model.container
            readonly property bool multiplexer: model.isMultiplexer === true
            property string key
            Component.onCompleted: key = "p" + (++provider.serial)
            onPlayerChanged: provider.later()

            property Connections watch: Connections {
                target: row.player || null
                ignoreUnknownSignals: true
                function onTrackChanged() { provider.later() }
                function onArtistChanged() { provider.later() }
                function onArtUrlChanged() { provider.later() }
                function onIconNameChanged() { provider.later() }
                function onDesktopEntryChanged() { provider.later() }
                function onLengthChanged() { provider.later() }
                function onPlaybackStatusChanged() { provider.later() }
                function onCanGoNextChanged() { provider.later() }
                function onPositionChanged() {
                    if (provider.main && provider.main.key === row.key)
                        provider.island.position = row.player.position / 1000000
                }
            }
        }
        onObjectAdded: provider.later()
        onObjectRemoved: provider.later()
    }

    Instantiator {
        id: streamList
        model: Pulse.PulseObjectFilterModel {
            filters: [{ role: "VirtualStream", value: false }]
            sourceModel: Pulse.SinkInputModel {}
        }
        delegate: QtObject {
            required property var model
            readonly property var details: model.Client ? model.Client.properties : ({})
            readonly property int pid: Number(details["application.process.id"] || 0)
            readonly property string appName: details["application.name"] || ""
            readonly property string binary: details["application.process.binary"] || ""
            readonly property string iconName: details["application.icon_name"] || ""
            readonly property var names: [appName, binary, details["pipewire.access.portal.app_id"] || ""]
            readonly property string role: model.PulseObject ? model.PulseObject.properties["media.role"] || "" : ""
            readonly property bool muted: model.Muted
            readonly property bool corked: model.Corked

            function setMuted(value) {
                model.Muted = value
            }

            onMutedChanged: provider.later()
            onCorkedChanged: provider.later()
            onAppNameChanged: provider.later()
        }
        onObjectAdded: provider.later()
        onObjectRemoved: provider.later()
    }

    Connections {
        target: provider.island
        function onPlayerOpenRequested() {
            provider.openPlayer()
        }
        function onPlayPauseRequested() { provider.playPause("") }
        function onSourceToggleRequested(key) { provider.playPause(key) }
        function onNextRequested() { if (provider.main && provider.main.player) provider.main.player.Next() }
        function onPreviousRequested() { if (provider.main && provider.main.player) provider.main.player.Previous() }
        function onSourceChosen(key) {
            provider.chosen = key
            provider.refresh()
        }
        function onMuteRequested(key) {
            const entry = provider.find(key)
            if (!entry)
                return
            const value = !provider.muted(entry)
            for (const stream of entry.streams)
                stream.setMuted(value)
        }
    }

    // Players do not announce every second that passes, so ask while the panel is open
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: provider.island.expanded && provider.main !== null && provider.main.player !== null && provider.main.playing
        onTriggered: provider.main.player.updatePosition()
    }

    Kirigami.ImageColors {
        id: colours
        source: provider.island.artUrl
        // Keep the accent bright enough to read on black
        onPaletteChanged: {
            const c = colours.dominant
            provider.island.tint = provider.island.artUrl === "" || c.a === 0 ? "#ff8f70"
                : Qt.hsla(Math.max(0, c.hslHue), Math.min(0.9, c.hslSaturation + 0.1), Math.max(0.68, Math.min(0.8, c.hslLightness)), 1)
        }
    }
}
