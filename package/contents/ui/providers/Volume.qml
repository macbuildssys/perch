/*
 * Created on Mon Dec  7 17:48:00 2026
 *
 * @author: macbuildssys
 */

// The default speaker or headphones
import QtQuick
import org.kde.plasma.private.volume

Item {
    id: provider

    property var island
    readonly property var sink: PreferredDevice.sink
    // Switching devices changes the numbers without anyone touching the volume
    property bool ready: false

    function show() {
        if (ready && sink)
            island.showLevel("volume", sink.volume / PulseAudio.NormalVolume, sink.muted)
    }

    onSinkChanged: {
        ready = false
        settle.restart()
    }

    Timer {
        id: settle
        interval: 1200
        running: true
        onTriggered: provider.ready = true
    }

    Connections {
        target: provider.sink
        ignoreUnknownSignals: true
        function onVolumeChanged() { provider.show() }
        function onMutedChanged() { provider.show() }
    }

    Connections {
        target: provider.island
        function onVolumeStepRequested(step) {
            if (!provider.sink)
                return
            const wanted = provider.sink.volume + step * PulseAudio.NormalVolume
            // Never push past 100 percent, but leave a higher level where it is
            const ceiling = Math.max(PulseAudio.NormalVolume, provider.sink.volume)
            provider.sink.muted = false
            provider.sink.volume = Math.round(Math.max(0, Math.min(ceiling, wanted)))
            provider.show()
        }
    }
}
