/*
 * Created on Mon Dec  7 17:53:00 2026
 *
 * @author: macbuildssys
 */

// New notifications. Plasma still keeps the history, and nothing is saved by the
// island. Chat messages can be answered from the island too.
import QtQuick
import org.kde.notificationmanager as NM
import org.macbuildssys.perch

Item {
    id: provider

    property var island
    property bool onlyHere: false
    property bool ready: false
    // Text of each notification already dealt with, to notice replacements
    property var seen: ({})
    property var arrivals: []

    function plain(text) {
        return String(text || "").replace(/<[^>]*>/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&").replace(/\s+/g, " ").trim()
    }

    function read(row, role) {
        return feed.data(feed.index(row, 0), role)
    }

    function textOf(row) {
        return plain(read(row, NM.Notifications.SummaryRole)) + " " + plain(read(row, NM.Notifications.BodyRole))
    }

    function replyOf(row) {
        if (read(row, NM.Notifications.HasReplyActionRole) !== true)
            return null
        return {
            label: plain(read(row, NM.Notifications.ReplyActionLabelRole)) || "Reply",
            placeholder: plain(read(row, NM.Notifications.ReplyPlaceholderTextRole)) || "Write a reply"
        }
    }

    // Calling apps label their notification as a call. KDE Connect, which passes
    // on calls from a phone, is known by its ringing icon
    function isCall(row) {
        const category = String(read(row, NM.Notifications.CategoryRole) || "")
        if (category === "call.ended" || category === "call.unanswered")
            return false
        return category === "call" || category.startsWith("call.") || iconOf(row) === "call-start"
    }

    function actionsOf(row) {
        const names = read(row, NM.Notifications.ActionNamesRole) || []
        const labels = read(row, NM.Notifications.ActionLabelsRole) || []
        return Array.from(names).slice(0, 3).map((name, i) => ({ name: name, label: plain(labels[i]) || name }))
    }

    function iconOf(row) {
        return read(row, NM.Notifications.IconNameRole) || read(row, NM.Notifications.ApplicationIconNameRole) || ""
    }

    // Plasma's warnings to plug in the charger
    function isPowerWarning(row) {
        return /^battery-(caution|low|empty)/.test(iconOf(row))
            || (read(row, NM.Notifications.NotifyRcNameRole) === "powerdevil" && isUrgent(row))
    }

    // Plasma's "USB Device Detected" and "USB Device Removed". Known by the sender
    // and icon, since the words change with the language
    function isUsbNotice(row) {
        return iconOf(row) === "drive-removable-media-usb"
            && [NM.Notifications.ApplicationNameRole, NM.Notifications.NotifyRcNameRole]
                .some(role => /^kded/i.test(String(read(row, role) || "")))
    }

    function isUrgent(row) {
        return read(row, NM.Notifications.UrgencyRole) === NM.Notifications.CriticalUrgency
    }

    // Do not disturb covers screen sharing too, but a dying battery gets through
    function muted(row) {
        return NM.Server.inhibited && !isPowerWarning(row) && !(isUrgent(row) && settings.criticalPopupsInDoNotDisturbMode)
    }

    // A music player announcing its own song, which the island already shows
    function aboutTheSong(row) {
        const name = island.playerName.toLowerCase()
        const app = String(read(row, NM.Notifications.ApplicationNameRole) || "").toLowerCase()
        return name !== "" && app === name && island.title !== "" && textOf(row).includes(island.title)
    }

    function arrive(row) {
        const key = read(row, NM.Notifications.IdRole)
        seen[key] = textOf(row)
        if (muted(row))
            return
        if (onlyHere)
            popups.hide(key)
        // The player may report a new song a moment after announcing it
        arrivals.push(key)
        settle.start()
    }

    function announce(row) {
        const app = read(row, NM.Notifications.ApplicationNameRole) || "Notification"
        const icon = iconOf(row)
        const power = isPowerWarning(row)
        const call = isCall(row)
        const endless = read(row, NM.Notifications.TimeoutRole) === 0
        island.notify({
            app: app,
            title: plain(read(row, NM.Notifications.SummaryRole)) || app,
            body: plain(read(row, NM.Notifications.BodyRole)),
            icon: icon,
            // A ringing call also gets through to a full screen app
            urgent: isUrgent(row) || call,
            sticky: power || endless || call,
            power: power,
            call: call,
            usb: isUsbNotice(row),
            // Without a desktop entry the app's name still finds its window
            desktop: String(read(row, NM.Notifications.DesktopEntryRole) || "")
                || (read(row, NM.Notifications.HasDefaultActionRole) ? app : ""),
            actions: actionsOf(row),
            reply: replyOf(row),
            key: read(row, NM.Notifications.IdRole)
        })
    }

    function rowOf(key) {
        for (let row = 0; row < feed.rowCount(); ++row) {
            if (read(row, NM.Notifications.IdRole) === key)
                return row
        }
        return -1
    }

    onOnlyHereChanged: if (!onlyHere) popups.restoreAll()

    NM.Settings { id: settings }

    PopupHider { id: popups }

    Timer {
        id: settle
        interval: 250
        onTriggered: {
            for (const key of provider.arrivals.splice(0)) {
                const row = provider.rowOf(key)
                if (row >= 0 && !provider.aboutTheSong(row))
                    provider.announce(row)
            }
        }
    }

    NM.Notifications {
        id: feed
        showNotifications: true
        showJobs: false
        // Kept in the list after Plasma's countdown, so a removal means it was closed
        showExpired: true
        showDismissed: false
        groupMode: NM.Notifications.GroupDisabled
        sortMode: NM.Notifications.SortByDate
        urgencies: NM.Notifications.CriticalUrgency | NM.Notifications.NormalUrgency
            | (settings.lowPriorityPopups ? NM.Notifications.LowUrgency : 0)
        // Applications muted in System Settings stay muted here
        blacklistedDesktopEntries: settings.popupBlacklistedApplications
        blacklistedNotifyRcNames: settings.popupBlacklistedServices
    }

    Connections {
        target: feed
        function onRowsInserted(parent, first, last) {
            if (!provider.ready)
                return
            for (let row = first; row <= last; ++row)
                provider.arrive(row)
        }
        // Closed by its application, or cleared from Plasma's history
        function onRowsAboutToBeRemoved(parent, first, last) {
            for (let row = first; row <= last; ++row) {
                const key = provider.read(row, NM.Notifications.IdRole)
                delete provider.seen[key]
                popups.forget(key)
                provider.island.closeMessage(key)
            }
        }
        // An application replaced the text of an earlier notification
        function onDataChanged(topLeft, bottomRight) {
            if (!provider.ready)
                return
            for (let row = topLeft.row; row <= bottomRight.row; ++row) {
                const key = provider.read(row, NM.Notifications.IdRole)
                if (provider.read(row, NM.Notifications.ExpiredRole) === true) {
                    // A call that ran out has stopped ringing
                    if (provider.isCall(row))
                        provider.island.closeMessage(key)
                    else
                        provider.island.dropActions(key)
                }
                else if (provider.seen[key] !== undefined && provider.seen[key] !== provider.textOf(row))
                    provider.arrive(row)
            }
        }
    }

    Connections {
        target: provider.island
        function onMessageActivated(key) {
            const row = provider.rowOf(key)
            if (row < 0)
                return
            if (provider.read(row, NM.Notifications.HasDefaultActionRole))
                feed.invokeDefaultAction(feed.index(row, 0))
            else
                feed.expire(feed.index(row, 0))
        }

        function onActionRequested(key, name) {
            const row = provider.rowOf(key)
            if (row >= 0)
                feed.invokeAction(feed.index(row, 0), name)
        }

        function onReplyRequested(key, text) {
            const row = provider.rowOf(key)
            if (row >= 0)
                feed.reply(feed.index(row, 0), text, NM.Notifications.Close)
        }

        // Closed with the cross or swiped away. Plasma keeps it in the history
        function onCloseRequested(key) {
            const row = provider.rowOf(key)
            if (row >= 0)
                feed.expire(feed.index(row, 0))
        }
    }

    // Notifications that were already there at login are not news
    Timer {
        interval: 1500
        running: true
        onTriggered: provider.ready = true
    }
}
