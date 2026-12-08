/*
 * Created on Tue Dec  8 00:10:00 2026
 *
 * @author: macbuildssys
 */

// Gives the keyboard back to the window it came from once a reply is done
import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    id: provider

    property var island
    readonly property bool typing: !!island && island.replying !== null
    property var last: null

    function remember() {
        if (tasks.activeTask.valid)
            last = tasks.makePersistentModelIndex(tasks.activeTask.row)
    }

    // Nothing to do if another window was picked in the meantime
    function restore() {
        if (last !== null && last.valid && !tasks.activeTask.valid)
            tasks.requestActivate(last)
        last = null
    }

    onTypingChanged: {
        if (typing) {
            last = null
            remember()
        } else {
            Qt.callLater(restore)
        }
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: if (provider.typing) provider.remember()
    }
}
