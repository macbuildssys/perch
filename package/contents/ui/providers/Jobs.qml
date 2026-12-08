/*
 * Created on Tue Dec  8 21:00:00 2026
 *
 * @author: macbuildssys
 */

// Files being copied, moved or deleted, as Plasma tracks them. Only file tools
// are listened to, so browser downloads stay in the browser
import QtQuick
import org.kde.notificationmanager as NM
import org.macbuildssys.perch

Item {
    id: provider

    property var island
    property bool onlyHere: false
    // Jobs seen running, by key, so their end can be told apart from old history
    property var running: ({})

    readonly property var fileTools: /dolphin|plasmashell|krusader|gwenview|konqueror|org\.kde\.ark|^ark$/i

    function read(row, role) {
        return feed.data(feed.index(row, 0), role)
    }

    function lastPart(url) {
        const parts = decodeURIComponent(String(url || "")).split("/").filter(part => part !== "")
        return parts.length > 0 && parts[parts.length - 1] !== "file:" ? parts[parts.length - 1] : ""
    }

    function timeLeft(seconds) {
        if (seconds < 60)
            return Math.max(1, Math.round(seconds)) + " s left"
        if (seconds < 3600)
            return Math.round(seconds / 60) + " min left"
        return Math.round(seconds / 3600) + " h left"
    }

    function describe(row) {
        const details = read(row, NM.Notifications.JobDetailsRole)
        const files = details ? Number(details.totalFiles) : 0
        const name = files > 1 ? files + " files" : details ? lastPart(details.descriptionValue1) : ""
        const target = details ? String(details.destUrl || "") : ""
        const to = lastPart(target)
        const speed = details ? Number(details.speed) : 0
        const left = details ? Number(details.totalBytes) - Number(details.processedBytes) : 0
        const paused = read(row, NM.Notifications.JobStateRole) === NM.Notifications.JobStateSuspended
        return {
            key: String(read(row, NM.Notifications.IdRole)),
            title: String(read(row, NM.Notifications.SummaryRole) || "Working"),
            what: name !== "" && to !== "" && to !== name ? name + " to " + to : name,
            percent: Math.max(0, Math.min(100, Number(read(row, NM.Notifications.PercentageRole)) || 0)),
            paused: paused,
            left: paused ? "Paused" : speed > 0 && left > 0 ? timeLeft(left / speed) : "",
            canPause: read(row, NM.Notifications.SuspendableRole) === true,
            canCancel: read(row, NM.Notifications.KillableRole) === true,
            onDrive: /^(file:\/\/)?(\/run)?\/media\//.test(target)
        }
    }

    function finished(row, job) {
        const error = Number(read(row, NM.Notifications.JobErrorRole)) || 0
        // 1 means it was cancelled on purpose
        if (error === 1)
            return
        const reason = String(read(row, NM.Notifications.BodyRole) || "")
        island.notify({
            app: "Files",
            title: job.title + (error ? " failed" : " finished"),
            // Finished copying is not the same as ready to unplug
            body: error ? reason || "That did not work"
                : (job.onDrive ? "Eject before unplugging. " : "") + job.what,
            icon: error ? "dialog-error" : "dialog-ok",
            urgent: false,
            sticky: error !== 0,
            actions: [],
            key: "job " + job.key
        })
    }

    function refresh() {
        const list = []
        const still = {}
        for (let row = 0; row < feed.rowCount(); ++row) {
            const tool = [NM.Notifications.DesktopEntryRole, NM.Notifications.ApplicationNameRole]
                .some(role => fileTools.test(String(read(row, role) || "")))
            if (!tool)
                continue
            const job = describe(row)
            if (read(row, NM.Notifications.JobStateRole) === NM.Notifications.JobStateStopped) {
                if (running[job.key])
                    finished(row, running[job.key])
                continue
            }
            if (onlyHere)
                popups.hide(job.key)
            still[job.key] = job
            list.push(job)
        }
        running = still
        island.jobs = list
    }

    function indexOf(key) {
        for (let row = 0; row < feed.rowCount(); ++row) {
            if (String(read(row, NM.Notifications.IdRole)) === key)
                return feed.index(row, 0)
        }
        return null
    }

    onOnlyHereChanged: {
        if (!onlyHere)
            popups.restoreAll()
        Qt.callLater(refresh)
    }
    Component.onCompleted: Qt.callLater(refresh)
    Component.onDestruction: island.jobs = []

    NM.Settings { id: settings }

    PopupHider { id: popups }

    NM.Notifications {
        id: feed
        showNotifications: false
        // Off in System Settings means off here too
        showJobs: settings.jobsInNotifications
        // Plasma's hidden popup may time out, which must not end the progress here
        showExpired: true
        showDismissed: true
        groupMode: NM.Notifications.GroupDisabled
    }

    Connections {
        target: feed
        function onRowsInserted() { Qt.callLater(provider.refresh) }
        function onRowsRemoved() { Qt.callLater(provider.refresh) }
        function onDataChanged() { Qt.callLater(provider.refresh) }
        function onModelReset() { Qt.callLater(provider.refresh) }
    }

    Connections {
        target: provider.island

        function onJobPauseRequested(key) {
            const index = provider.indexOf(key)
            const job = provider.running[key]
            if (!index || !job)
                return
            if (job.paused)
                feed.resumeJob(index)
            else
                feed.suspendJob(index)
        }

        function onJobCancelRequested(key) {
            const index = provider.indexOf(key)
            if (index)
                feed.killJob(index)
        }
    }
}
