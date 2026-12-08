/*
 * Created on Tue Dec  8 15:02:00 2026
 *
 * @author: macbuildssys
 */

// Takes you from the island to an app: its window comes forward, or it is started
import QtQuick
import org.kde.taskmanager as TaskManager
import org.macbuildssys.perch

Item {
    id: provider

    property var island
    property var wanted: null

    function plainId(id) {
        return String(id || "").replace(/\.desktop$/, "").toLowerCase()
    }

    function windowOf(entry, name) {
        const id = plainId(entry)
        const tail = id.split(".").pop()
        const label = String(name || "").toLowerCase()
        for (let row = 0; row < tasks.count; ++row) {
            const index = tasks.makeModelIndex(row)
            const app = plainId(tasks.data(index, TaskManager.AbstractTasksModel.AppId))
            if (app !== "" && (app === id || app === tail || app === label || app.split(".").pop() === tail))
                return index
        }
        return null
    }

    function bring() {
        if (wanted === null)
            return
        const index = windowOf(wanted.entry, wanted.name)
        if (index !== null)
            tasks.requestActivate(index)
        else if (wanted.mayStart)
            apps.start(wanted.entry)
        wanted = null
    }

    AppIcons { id: apps }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    // A moment for the app to react first, so it can open the right chat
    Timer {
        id: wait
        interval: 400
        onTriggered: provider.bring()
    }

    Connections {
        target: provider.island
        function onOpenAppRequested(entry, name, mayStart) {
            provider.wanted = { entry: entry, name: name, mayStart: mayStart }
            wait.restart()
        }
    }
}
