/*
 * Created on Mon Dec  7 17:58:00 2026
 *
 * @author: macbuildssys
 */

// Where the windows are: one under the island, one filling the screen, or one
// belonging to an app the island should leave alone
import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    id: provider

    property var island
    property rect screenGeometry
    property bool makeRoom: false
    // Shrink while a window sits underneath
    property bool shrink: true
    // App ids the island stays away from
    property var excludedApps: []
    // Height of the space the island rests in
    property int depth: 40
    // Where the island's middle is, measured from the left of the screen
    property int middle: screenGeometry.width / 2

    // The resting island. This also catches windows that a
    // window rule always opens at the very top
    function underIsland(window) {
        const centre = screenGeometry.x + middle
        return window !== undefined && window.width > 0
            && window.y < screenGeometry.y + depth - 2 && window.y + window.height > screenGeometry.y
            && window.x < centre + 120 && window.x + window.width > centre - 120
    }

    // A screenshot tool fills the screen while it takes the picture. Reacting to
    // it would remove the island from the very picture being taken
    function isCaptureTool(appId) {
        return /spectacle|flameshot|ksnip/i.test(appId)
    }

    function plainId(appId) {
        return String(appId).replace(/\.desktop$/, "").toLowerCase()
    }

    function refresh() {
        let covered = false
        let front = null
        let filling = false
        for (let i = 0; i < watcher.count; ++i) {
            const task = watcher.objectAt(i)
            if (task === null)
                continue
            if (isCaptureTool(task.appId)) {
                // Leave everything as it was
                if (task.inFront)
                    return
                continue
            }
            covered = covered || task.covering
            filling = filling || task.fullScreen
            if (task.inFront)
                front = task
        }
        island.covered = shrink && covered
        // A full screen window stays on top unless another one here is in use
        island.fullScreen = front !== null ? front.fullScreen : filling
        island.excluded = front !== null && excludedApps.some(id => plainId(id) === plainId(front.appId))
    }

    onShrinkChanged: Qt.callLater(refresh)
    onExcludedAppsChanged: Qt.callLater(refresh)
    Component.onDestruction: {
        island.covered = false
        island.fullScreen = false
        island.excluded = false
    }

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        virtualDesktop: desktops.currentDesktop
        filterByActivity: true
        activity: activities.currentActivity
        filterByScreen: true
        screenGeometry: provider.screenGeometry
        filterMinimized: true
    }

    Instantiator {
        id: watcher
        model: tasks
        delegate: QtObject {
            required property var model
            readonly property bool fullScreen: model.IsFullScreen === true
            readonly property bool inFront: model.IsActive === true
            readonly property string appId: String(model.AppId || "")
            // Without room made for it, a maximised window counts even below a top panel
            readonly property bool covering: provider.underIsland(model.Geometry)
                || (!provider.makeRoom && (model.IsMaximized === true || fullScreen))
            onCoveringChanged: Qt.callLater(provider.refresh)
            onFullScreenChanged: Qt.callLater(provider.refresh)
            onInFrontChanged: Qt.callLater(provider.refresh)
            onAppIdChanged: Qt.callLater(provider.refresh)
        }
        onObjectAdded: Qt.callLater(provider.refresh)
        onObjectRemoved: Qt.callLater(provider.refresh)
    }
}
