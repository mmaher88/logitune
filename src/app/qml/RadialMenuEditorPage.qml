pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Logitune

Item {
    id: root
    signal backRequested()
    signal buttonsRequested()
    readonly property bool wideLayout: width >= 850
    readonly property var catalogActions: editor.catalogEntries()
    property var copiedRing: null
    property var pendingRing: null
    property int folderIndex: -1
    readonly property var folder: folderIndex >= 0 ? DeviceModel.radialItems[folderIndex] : null
    readonly property var activeEntries: folder && folder.children ? folder.children : DeviceModel.radialItems
    readonly property bool hasSelection: editor.selectedIndex < activeEntries.length

    component ToolbarButton: ToolButton {
        id: button
        property string glyph
        property string hint
        Accessible.name: hint
        ToolTip.visible: hovered
        ToolTip.text: hint
        contentItem: RadialActionIcon {
            implicitWidth: 24
            implicitHeight: 24
            glyphOverride: button.glyph
            color: Theme.text
        }
    }

    function removeSelected() {
        if (!hasSelection || activeEntries.length <= 2) return
        var items = activeEntries.slice()
        items.splice(editor.selectedIndex, 1)
        if (editor.persistEntries(items, folderIndex))
            editor.selectedIndex = Math.min(editor.selectedIndex, items.length - 1)
    }

    function leaveFolder() {
        editor.selectedIndex = Math.max(0, folderIndex)
        folderIndex = -1
    }

    function editSelected(kind) {
        if (folderIndex >= 0) {
            editor.editFolderSlot(folderIndex, hasSelection ? editor.selectedIndex : -1,
                                  kind || "")
        } else if (hasSelection && !kind) {
            editor.editEntry(editor.selectedIndex)
        } else {
            editor.beginCreate(kind || "existing")
        }
    }

    function preset(index) {
        function key(label, shortcut) {
            return {label: label, action: "keystroke:" + shortcut}
        }
        var clipboard = {label: qsTr("Clipboard"), action: "default", children: [
            key(qsTr("Copy"), "Ctrl+C"), key(qsTr("Paste"), "Ctrl+V"), key(qsTr("Cut"), "Ctrl+X")
        ]}
        if (index === 1)
            return [key(qsTr("New tab"), "Ctrl+T"), key(qsTr("Reopen tab"), "Ctrl+Shift+T"),
                key(qsTr("Next tab"), "Ctrl+Tab"), key(qsTr("Previous tab"), "Ctrl+Shift+Tab"),
                key(qsTr("Address bar"), "Ctrl+L"), key(qsTr("Find"), "Ctrl+F"),
                key(qsTr("Reload"), "Ctrl+R"), clipboard]
        if (index === 2)
            return [key(qsTr("New folder"), "Ctrl+Shift+N"), key(qsTr("Rename"), "F2"),
                key(qsTr("Parent folder"), "Alt+Up"), key(qsTr("Hidden files"), "Ctrl+H"),
                key(qsTr("Address bar"), "Ctrl+L"), key(qsTr("Select all"), "Ctrl+A"),
                key(qsTr("New tab"), "Ctrl+T"), clipboard]
        if (index === 3)
            return [key(qsTr("Open file"), "Ctrl+P"), key(qsTr("Command palette"), "Ctrl+Shift+P"),
                key(qsTr("Save"), "Ctrl+S"), key(qsTr("Find"), "Ctrl+F"),
                key(qsTr("Find in files"), "Ctrl+Shift+F"), key(qsTr("Undo"), "Ctrl+Z"),
                key(qsTr("Redo"), "Ctrl+Shift+Z"), clipboard]
        return [clipboard, key(qsTr("Undo"), "Ctrl+Z"), key(qsTr("Redo"), "Ctrl+Shift+Z"),
            {label: qsTr("Volume"), action: "default", adjustment: "volume"},
            {label: qsTr("Brightness"), action: "default", adjustment: "brightness"},
            key(qsTr("Play / pause"), "Play"), key(qsTr("Mute"), "Mute"), key(qsTr("Find"), "Ctrl+F")]
    }

    function confirmReplace(items) {
        pendingRing = items
        replaceDialog.open()
    }

    function moveAction(from, to) {
        var items = activeEntries.slice()
        if (from < 0 || from >= items.length || from === to) return
        if (to >= items.length) {
            items.push(items.splice(from, 1)[0])
            to = items.length - 1
        } else {
            var old = items[to]
            items[to] = items[from]
            items[from] = old
        }
        if (editor.persistEntries(items, folderIndex)) editor.selectedIndex = to
    }

    function chooseAction(entry, index) {
        editor.selectedIndex = Math.min(index, activeEntries.length)
        if (entry.kind) {
            if (entry.kind !== "folder" || folderIndex < 0) editSelected(entry.kind)
        } else if (folderIndex >= 0) {
            var children = activeEntries.slice()
            children[editor.selectedIndex] = {label: entry.label, action: entry.action}
            editor.persistEntries(children, folderIndex)
        } else if (editor.isFolder(DeviceModel.radialItems[editor.selectedIndex])) {
            var items = DeviceModel.radialItems.slice()
            items[editor.selectedIndex] = {label: entry.label, action: entry.action}
            root.confirmReplace(items)
        } else {
            editor.assignCatalogEntry(entry)
        }
    }

    function editorEntries() {
        var result = activeEntries.slice()
        while (result.length < 8)
            result.push({label: "", action: "default", editorEmpty: true})
        return result
    }

    Rectangle { anchors.fill: parent; color: Theme.background }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: root.wideLayout ? 560 : 0
            color: Theme.dark ? "#141416" : "#fafafa"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    ToolbarButton {
                        glyph: "arrow-left"
                        hint: qsTr("Back")
                        onClicked: root.folderIndex >= 0 ? root.leaveFolder() : root.backRequested()
                    }
                    AppProfileBar {
                        Layout.fillWidth: true
                        compact: true
                    }
                }

                RowLayout {
                    visible: root.folderIndex >= 0
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: root.folder ? root.folder.label : ""
                        color: Theme.text
                    }
                    ToolbarButton {
                        glyph: "edit"
                        hint: qsTr("Edit folder")
                        onClicked: editor.editEntry(root.folderIndex)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 450

                    RadialMenuEditorRing {
                        id: previewRing
                        objectName: "editorRing"
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        entries: root.editorEntries()
                        selectedIndex: editor.selectedIndex
                        onActionClicked: function(index) {
                            editor.selectedIndex = Math.min(index, root.activeEntries.length)
                        }
                        onActionDoubleClicked: function(index) {
                            editor.selectedIndex = Math.min(index, root.activeEntries.length)
                            if (root.folderIndex < 0 && editor.isFolder(root.activeEntries[index])) {
                                root.folderIndex = index
                                editor.selectedIndex = 0
                            } else root.editSelected()
                        }
                        onContextRequested: function(index) {
                            editor.selectedIndex = Math.min(index, root.activeEntries.length)
                            slotMenu.popup()
                        }
                        onEntryMoved: function(from, to) { root.moveAction(from, to) }
                        onCatalogDropped: function(entry, index) { root.chooseAction(entry, index) }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    visible: editor.error.length > 0
                    text: editor.error
                    color: Theme.text
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    ToolbarButton {
                        glyph: "undo-2"
                        enabled: editor.undoItems !== null
                        hint: qsTr("Undo")
                        onClicked: { if (root.folderIndex >= 0) root.leaveFolder(); editor.restoreSnapshot(false) }
                    }
                    ToolbarButton {
                        glyph: "redo-2"
                        enabled: editor.redoItems !== null
                        hint: qsTr("Redo")
                        onClicked: { if (root.folderIndex >= 0) root.leaveFolder(); editor.restoreSnapshot(true) }
                    }
                    Item { Layout.fillWidth: true }
                    ToolbarButton {
                        glyph: "edit"
                        hint: qsTr("Edit selected action")
                        onClicked: root.editSelected()
                    }
                    ToolbarButton {
                        glyph: "trash"
                        enabled: root.hasSelection && root.activeEntries.length > 2
                        hint: qsTr("Remove selected action")
                        onClicked: removeDialog.open()
                    }
                    ToolbarButton {
                        id: moreButton
                        glyph: "more"
                        hint: qsTr("More actions")
                        onClicked: ringMenu.popup(moreButton, 0, -ringMenu.height)
                        enabled: root.folderIndex < 0
                    }
                    ToolbarButton {
                        visible: !root.wideLayout
                        glyph: "grid"
                        hint: qsTr("All actions")
                        onClicked: catalogPopup.open()
                    }
                    ToolbarButton {
                        glyph: "help"
                        hint: qsTr("Help")
                        onClicked: helpPopup.open()
                    }
                    ToolbarButton {
                        glyph: "settings"
                        hint: qsTr("Ring settings")
                        onClicked: settingsPopup.open()
                    }
                }
            }
        }

        Rectangle {
            visible: root.wideLayout
            Layout.preferredWidth: 450
            Layout.fillHeight: true
            color: Theme.background
            border.color: Theme.border

            RadialActionCatalog {
                objectName: "actionCatalog"
                anchors.fill: parent
                actions: root.catalogActions
                allowFolders: root.folderIndex < 0
                onChosen: function(entry) { root.chooseAction(entry, editor.selectedIndex) }
                onCustomRequested: function(kind) { root.editSelected(kind) }
                onDragFinished: function(entry, x, y) { previewRing.dropCatalog(entry, x, y) }
            }
        }
    }

    // Keeps the proven persistence and edit dialogs while the page provides
    // the full-size ring and categorized catalog from the original design.
    RadialMenuEditor {
        id: editor
        objectName: "editorModel"
        width: 1
        height: 1
        showPreview: false
        showList: false
    }

    Connections {
        target: DeviceModel
        function onActiveProfileNameChanged() { root.resetNavigation() }
        function onSelectedChanged() { root.resetNavigation() }
    }

    function resetNavigation() {
        folderIndex = -1
        replaceDialog.close()
        removeDialog.close()
        presetsDialog.close()
        slotMenu.close()
    }

    onFolderChanged: {
        if (folderIndex >= 0 && !editor.isFolder(folder)) leaveFolder()
    }

    Menu {
        id: slotMenu
        MenuItem {
            text: root.hasSelection ? qsTr("Edit action") : qsTr("Add action")
            onTriggered: root.editSelected()
        }
        MenuItem {
            text: qsTr("Clear slot")
            enabled: root.hasSelection && root.activeEntries.length > 2
            onTriggered: removeDialog.open()
        }
    }

    Menu {
        id: ringMenu
        MenuItem { text: qsTr("Copy ring"); onTriggered: root.copiedRing = DeviceModel.radialItems.slice() }
        MenuItem {
            text: qsTr("Paste ring")
            enabled: root.copiedRing !== null
            onTriggered: root.confirmReplace(root.copiedRing)
        }
        MenuItem { text: qsTr("Apply preset"); onTriggered: presetsDialog.open() }
    }

    Dialog {
        id: presetsDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        title: qsTr("Apply preset")
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        ComboBox {
            id: presets
            model: [qsTr("Productivity"), qsTr("Browser"), qsTr("Files"), qsTr("Development")]
        }
        onAccepted: root.confirmReplace(root.preset(presets.currentIndex))
    }

    Dialog {
        id: replaceDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        title: qsTr("Replace the current profile’s ring?")
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: {
            if (editor.persist(root.pendingRing)) editor.selectedIndex = 0
        }
        onClosed: root.pendingRing = null
    }

    Dialog {
        id: removeDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        title: qsTr("Remove selected action?")
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: root.removeSelected()
    }

    Popup {
        id: catalogPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        width: Math.min(450, parent.width - 32)
        height: parent.height - 48
        padding: 0
        contentItem: RadialActionCatalog {
            actions: root.catalogActions
            allowFolders: root.folderIndex < 0
            onChosen: function(entry) { catalogPopup.close(); root.chooseAction(entry, editor.selectedIndex) }
            onCustomRequested: function(kind) { catalogPopup.close(); root.editSelected(kind) }
        }
    }

    Popup {
        id: helpPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(390, parent ? parent.width - 32 : 390)
        modal: true
        padding: 24
        background: Rectangle { color: Theme.surface; radius: 12; border.color: Theme.border }
        contentItem: ColumnLayout {
            spacing: 14
            Label { text: qsTr("Action Ring"); font.pixelSize: 20; font.bold: true }
            Label {
                Layout.fillWidth: true
                text: qsTr("Choose an action from the catalog or drag it onto the ring. Double-click an action to edit it. Drag actions within the ring to reorder them.")
                wrapMode: Text.Wrap
                color: Theme.textSecondary
            }
            Button { Layout.alignment: Qt.AlignRight; text: qsTr("Close"); onClicked: helpPopup.close() }
        }
    }

    Popup {
        id: settingsPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(360, parent ? parent.width - 32 : 360)
        modal: true
        padding: 24
        background: Rectangle { color: Theme.surface; radius: 12; border.color: Theme.border }
        contentItem: ColumnLayout {
            spacing: 14
            Label { text: qsTr("Ring settings"); font.pixelSize: 20; font.bold: true }
            Label { text: qsTr("Ring size"); color: Theme.textSecondary }
            ComboBox {
                Layout.fillWidth: true
                model: [qsTr("Small"), qsTr("Medium"), qsTr("Large")]
                currentIndex: RadialMenu.sizeIndex
                onActivated: function(index) { RadialMenu.setSizeIndex(index) }
            }
            Button {
                Layout.fillWidth: true
                text: qsTr("Button settings")
                onClicked: { settingsPopup.close(); root.buttonsRequested() }
            }
            Button { Layout.alignment: Qt.AlignRight; text: qsTr("Close"); onClicked: settingsPopup.close() }
        }
    }
}
