pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Logitune

ScrollView {
    id: root
    clip: true
    property int editingIndex: -1
    property int editingChildIndex: -1
    property int directFolderIndex: -1
    property string error: ""
    property string childError: ""
    property var installedApplications: []
    property var editingChildren: []
    property bool showPreview: true
    property bool showList: true
    property int selectedIndex: 0
    property var undoItems: null
    property var redoItems: null

    Connections {
        target: DeviceModel
        function onActiveProfileNameChanged() { root.resetHistory() }
        function onSelectedChanged() { root.resetHistory() }
    }

    function resetHistory() {
        undoItems = null
        redoItems = null
        selectedIndex = 0
        editDialog.close()
        childDialog.close()
    }

    function restoreSnapshot(redo) {
        var snapshot = redo ? redoItems : undoItems
        if (snapshot === null) return
        var before = DeviceModel.radialItems.slice()
        if (!saveItems(snapshot)) return
        undoItems = redo ? before : null
        redoItems = redo ? null : before
        selectedIndex = Math.min(selectedIndex, snapshot.length - 1)
    }

    function refreshApplications() {
        installedApplications = DeviceModel.runningApplications()
    }

    function modelValue(index, role) {
        return RadialActionModel.data(RadialActionModel.index(index, 0), role)
    }

    function serializedAt(index) {
        if (index < 0) return ""
        var type = modelValue(index, 0x103)
        var payload = modelValue(index, 0x104)
        if (type === "none" || type === "default") return "default"
        if (type === "keystroke" || type === "preset") return type + ":" + payload
        return type
    }

    function findAction(serialized) {
        for (var i = 0; i < RadialActionModel.rowCount(); ++i) {
            if (serializedAt(i) === serialized) return i
        }
        return -1
    }

    function findApplication(serialized) {
        if (serialized.indexOf("app-launch:") !== 0) return -1
        var command = serialized.substring(serialized.indexOf(":") + 1)
        for (var i = 0; i < installedApplications.length; ++i) {
            if (installedApplications[i].command === command) return i
        }
        return -1
    }

    function applicationAction(index) {
        if (index < 0 || index >= installedApplications.length) return ""
        return "app-launch:" + installedApplications[index].command
    }

    function catalogEntries() {
        var result = []
        for (var i = 0; i < RadialActionModel.rowCount(); ++i) {
            var serialized = serializedAt(i)
            if (serialized === "default" || serialized === "keystroke:"
                    || serialized === "radial-menu" || serialized === "gesture-trigger")
                continue
            result.push({
                label: qsTranslate("ActionModel", modelValue(i, 0x101)),
                description: qsTranslate("ActionModel", modelValue(i, 0x102)),
                action: serialized,
                category: modelValue(i, 0x105)
            })
        }
        return result
    }

    function beginCreate(kind) {
        editingIndex = Math.min(selectedIndex, DeviceModel.radialItems.length)
        selectedIndex = editingIndex
        labelField.text = ""
        payloadField.text = ""
        refreshApplications()
        editingChildren = []
        applicationCatalog.currentIndex = 0
        catalog.currentIndex = 0
        actionKind.currentIndex = kind === "folder" ? 4
            : kind === "volume" ? 5 : kind === "brightness" ? 6
            : kind === "keyboard" ? 1 : kind === "application" ? 2
            : kind === "command" ? 3 : 0
        error = ""
        editDialog.open()
    }

    function assignCatalogEntry(entry) {
        if (!entry || !entry.action) return
        var items = DeviceModel.radialItems.slice()
        var target = Math.min(selectedIndex, items.length)
        var item = {label: entry.label, action: entry.action}
        if (target === items.length) items.push(item)
        else items[target] = item
        if (persist(items)) selectedIndex = target
    }

    function selectedAction(kind, catalogIndex, applicationIndex, payload) {
        if (kind === 0) return serializedAt(catalogIndex)
        if (kind === 1) return "keystroke:" + payload.trim()
        if (kind === 2) return applicationAction(applicationIndex)
        return "app-launch:" + payload.trim()
    }

    function isFolder(entry) {
        return entry !== undefined && entry.children !== undefined
            && entry.children.length > 0
    }

    function persist(items) {
        var before = DeviceModel.radialItems.slice()
        if (!saveItems(items)) return false
        undoItems = before
        redoItems = null
        return true
    }

    function saveItems(items) {
        error = DeviceModel.saveRadialMenu(items)
            ? "" : qsTr("Enter a name and choose a valid action.")
        return error.length === 0
    }

    function persistEntries(entries, folderIndex) {
        if (folderIndex < 0) return persist(entries)
        var items = DeviceModel.radialItems.slice()
        var folder = items[folderIndex]
        if (!isFolder(folder)) return false
        items[folderIndex] = Object.assign({}, folder, {children: entries})
        return persist(items)
    }

    function editEntry(index) {
        refreshApplications()
        editingIndex = index
        var entry = DeviceModel.radialItems[index]
        labelField.text = entry.label
        var found = findAction(entry.action)
        var app = findApplication(entry.action)
        catalog.currentIndex = Math.max(0, found)
        actionKind.currentIndex = isFolder(entry) ? 4
            : entry.adjustment === "volume" ? 5
            : entry.adjustment === "brightness" ? 6 : found >= 0 ? 0
            : app >= 0 ? 2
            : entry.action.indexOf("app-launch:") === 0 ? 3 : 1
        editingChildren = isFolder(entry) ? entry.children.slice() : []
        applicationCatalog.currentIndex = Math.max(0, app)
        payloadField.text = entry.action.indexOf(":") >= 0
            ? entry.action.substring(entry.action.indexOf(":") + 1) : ""
        error = ""
        editDialog.open()
    }

    function editFolderSlot(folderIndex, index, kind) {
        editingChildren = DeviceModel.radialItems[folderIndex].children.slice()
        editChild(index)
        directFolderIndex = folderIndex
        if (kind) childActionKind.currentIndex = kind === "keyboard" ? 1
            : kind === "application" ? 2 : kind === "command" ? 3
            : kind === "volume" ? 4 : kind === "brightness" ? 5 : 0
    }

    function editChild(index) {
        directFolderIndex = -1
        refreshApplications()
        editingChildIndex = index
        var child = index >= 0 ? editingChildren[index]
                               : {label: "", action: "default"}
        childLabelField.text = child.label
        var found = findAction(child.action)
        var app = findApplication(child.action)
        childCatalog.currentIndex = Math.max(0, found)
        childActionKind.currentIndex = child.adjustment === "volume" ? 4
            : child.adjustment === "brightness" ? 5 : found >= 0 ? 0
            : app >= 0 ? 2
            : child.action.indexOf("app-launch:") === 0 ? 3 : 1
        childApplicationCatalog.currentIndex = Math.max(0, app)
        childPayloadField.text = child.action.indexOf(":") >= 0
            ? child.action.substring(child.action.indexOf(":") + 1) : ""
        childError = ""
        childDialog.open()
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 8

        visible: root.showList

        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 10
            text: qsTr("Choose 2–8 actions. Items run clockwise from the top.")
            wrapMode: Text.Wrap
            color: Theme.textSecondary
        }

        Item {
            visible: root.showPreview
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? Math.min(520, root.availableWidth) : 0

            RadialMenuRing {
                readonly property real previewExtent: Math.min(parent.width,
                                                               parent.height, 520)
                anchors.centerIn: parent
                width: previewExtent / 1.15
                height: width
                entries: DeviceModel.radialItems
                editing: true
                sizeScale: RadialMenu.ringScale
                onActionClicked: function(index) { root.editEntry(index) }
            }
        }

        Repeater {
            model: DeviceModel.radialItems
            delegate: RowLayout {
                id: entryRow
                required property int index
                required property var modelData
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16

                Button {
                    Layout.fillWidth: true
                    text: (entryRow.index + 1) + ". " + entryRow.modelData.label
                        + (root.isFolder(entryRow.modelData)
                           ? qsTr(" (%1 items)").arg(entryRow.modelData.children.length) : "")
                    icon.source: "qrc:/Logitune/qml/assets/actions/"
                        + iconProbe.glyph + ".svg"
                    icon.color: Theme.text
                    onClicked: root.editEntry(entryRow.index)
                    RadialActionIcon {
                        id: iconProbe
                        visible: false
                        action: entryRow.modelData.action
                        adjustment: entryRow.modelData.adjustment || ""
                    }
                }
                ToolButton {
                    text: "↑"
                    enabled: entryRow.index > 0
                    Accessible.name: qsTr("Move up")
                    onClicked: {
                        var items = DeviceModel.radialItems.slice()
                        var item = items.splice(entryRow.index, 1)[0]
                        items.splice(entryRow.index - 1, 0, item)
                        root.persist(items)
                    }
                }
                ToolButton {
                    text: "×"
                    enabled: DeviceModel.radialItems.length > 2
                    Accessible.name: qsTr("Remove item")
                    onClicked: {
                        var items = DeviceModel.radialItems.slice()
                        items.splice(entryRow.index, 1)
                        root.persist(items)
                    }
                }
            }
        }

        Button {
            Layout.leftMargin: 16
            Layout.bottomMargin: 12
            text: qsTr("Add item")
            enabled: DeviceModel.radialItems.length < 8
            onClicked: root.beginCreate("existing")
        }
    }

    Dialog {
        id: editDialog
        objectName: "radialEditDialog"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(440, parent ? parent.width - 32 : 440)
        modal: true
        title: qsTr("Action Ring item")

        ColumnLayout {
            width: parent.width
            TextField {
                id: labelField
                objectName: "radialLabelField"
                Layout.fillWidth: true
                placeholderText: qsTr("Name")
                maximumLength: 80
            }
            ComboBox {
                id: actionKind
                objectName: "radialActionKind"
                Layout.fillWidth: true
                model: [qsTr("Existing action"), qsTr("Keyboard shortcut"),
                        qsTr("Installed application"), qsTr("Launch command"),
                        qsTr("Folder"), qsTr("Volume adjustment"),
                        qsTr("Brightness adjustment")]
            }
            ComboBox {
                id: catalog
                objectName: "radialActionCatalog"
                Layout.fillWidth: true
                visible: actionKind.currentIndex === 0
                model: RadialActionModel
                textRole: "name"
                displayText: qsTranslate("ActionModel", currentText)
                delegate: ItemDelegate {
                    required property string name
                    required property int index
                    width: catalog.width
                    text: qsTranslate("ActionModel", name)
                    highlighted: catalog.highlightedIndex === index
                }
                onActivated: {
                    if (!labelField.text.length)
                        labelField.text = qsTranslate("ActionModel", currentText)
                    if (root.serializedAt(currentIndex) === "keystroke:")
                        actionKind.currentIndex = 1
                }
            }
            ComboBox {
                id: applicationCatalog
                objectName: "radialApplicationCatalog"
                Layout.fillWidth: true
                visible: actionKind.currentIndex === 2
                model: root.installedApplications
                textRole: "title"
                delegate: ItemDelegate {
                    required property var modelData
                    required property int index
                    width: applicationCatalog.width
                    text: modelData.title || ""
                    icon.name: modelData.icon || ""
                    highlighted: applicationCatalog.highlightedIndex === index
                }
                onActivated: {
                    if (!labelField.text.length && currentIndex >= 0)
                        labelField.text = root.installedApplications[currentIndex].title || ""
                }
            }
            TextField {
                id: payloadField
                objectName: "radialPayloadField"
                Layout.fillWidth: true
                visible: actionKind.currentIndex === 1 || actionKind.currentIndex === 3
                placeholderText: actionKind.currentIndex === 1
                    ? "Ctrl+Shift+C" : "firefox --new-window"
            }
            KeystrokeCapture {
                Layout.fillWidth: true
                visible: actionKind.currentIndex === 1
                keystroke: payloadField.text
                onKeystrokeCaptured: function(keystroke) {
                    payloadField.text = keystroke
                }
            }
            Frame {
                Layout.fillWidth: true
                visible: actionKind.currentIndex === 4
                ColumnLayout {
                    width: parent.width
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Folder actions (2–8)")
                        color: Theme.textSecondary
                    }
                    Repeater {
                        model: root.editingChildren
                        delegate: RowLayout {
                            id: childRow
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            Button {
                                Layout.fillWidth: true
                                text: childRow.modelData.label
                                onClicked: root.editChild(childRow.index)
                            }
                            ToolButton {
                                text: "×"
                                Accessible.name: qsTr("Remove folder action")
                                onClicked: {
                                    var children = root.editingChildren.slice()
                                    children.splice(childRow.index, 1)
                                    root.editingChildren = children
                                }
                            }
                        }
                    }
                    Button {
                        text: qsTr("Add folder action")
                        enabled: root.editingChildren.length < 8
                        onClicked: root.editChild(-1)
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                visible: root.error.length > 0
                text: root.error
                color: Theme.text
                wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                Button { text: qsTr("Cancel"); onClicked: editDialog.close() }
                Button {
                    objectName: "saveRadialEntry"
                    text: qsTr("Save")
                    onClicked: {
                        var folder = actionKind.currentIndex === 4
                        var adjustment = actionKind.currentIndex === 5 ? "volume"
                            : actionKind.currentIndex === 6 ? "brightness" : ""
                        var action = folder || adjustment.length ? "default" : root.selectedAction(
                            actionKind.currentIndex, catalog.currentIndex,
                            applicationCatalog.currentIndex, payloadField.text)
                        var entry = {label: labelField.text.trim(), action: action}
                        if (folder) entry.children = root.editingChildren.slice()
                        if (adjustment.length) entry.adjustment = adjustment
                        var items = DeviceModel.radialItems.slice()
                        if (root.editingIndex === items.length) items.push(entry)
                        else items[root.editingIndex] = entry
                        if (root.persist(items)) editDialog.close()
                    }
                }
            }
        }
    }


    Dialog {
        id: childDialog
        objectName: "radialChildEditDialog"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(440, parent ? parent.width - 32 : 440)
        modal: true
        title: qsTr("Folder action")

        ColumnLayout {
            width: parent.width
            TextField {
                id: childLabelField
                objectName: "radialChildLabelField"
                Layout.fillWidth: true
                placeholderText: qsTr("Name")
                maximumLength: 80
            }
            ComboBox {
                id: childActionKind
                objectName: "radialChildActionKind"
                Layout.fillWidth: true
                model: [qsTr("Existing action"), qsTr("Keyboard shortcut"),
                        qsTr("Installed application"), qsTr("Launch command"),
                        qsTr("Volume adjustment"), qsTr("Brightness adjustment")]
            }
            ComboBox {
                id: childCatalog
                objectName: "radialChildActionCatalog"
                Layout.fillWidth: true
                visible: childActionKind.currentIndex === 0
                model: RadialActionModel
                textRole: "name"
                displayText: qsTranslate("ActionModel", currentText)
                delegate: ItemDelegate {
                    required property string name
                    required property int index
                    width: childCatalog.width
                    text: qsTranslate("ActionModel", name)
                    highlighted: childCatalog.highlightedIndex === index
                }
                onActivated: {
                    if (!childLabelField.text.length)
                        childLabelField.text = qsTranslate("ActionModel", currentText)
                    if (root.serializedAt(currentIndex) === "keystroke:")
                        childActionKind.currentIndex = 1
                }
            }
            ComboBox {
                id: childApplicationCatalog
                objectName: "radialChildApplicationCatalog"
                Layout.fillWidth: true
                visible: childActionKind.currentIndex === 2
                model: root.installedApplications
                textRole: "title"
                delegate: ItemDelegate {
                    required property var modelData
                    required property int index
                    width: childApplicationCatalog.width
                    text: modelData.title || ""
                    icon.name: modelData.icon || ""
                    highlighted: childApplicationCatalog.highlightedIndex === index
                }
                onActivated: {
                    if (!childLabelField.text.length && currentIndex >= 0)
                        childLabelField.text = root.installedApplications[currentIndex].title || ""
                }
            }
            TextField {
                id: childPayloadField
                objectName: "radialChildPayloadField"
                Layout.fillWidth: true
                visible: childActionKind.currentIndex === 1
                    || childActionKind.currentIndex === 3
                placeholderText: childActionKind.currentIndex === 1
                    ? "Ctrl+Shift+C" : "firefox --new-window"
            }
            KeystrokeCapture {
                Layout.fillWidth: true
                visible: childActionKind.currentIndex === 1
                keystroke: childPayloadField.text
                onKeystrokeCaptured: function(keystroke) {
                    childPayloadField.text = keystroke
                }
            }
            Label {
                Layout.fillWidth: true
                visible: root.childError.length > 0
                text: root.childError
                color: Theme.text
                wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                Button { text: qsTr("Cancel"); onClicked: childDialog.close() }
                Button {
                    objectName: "saveRadialChildEntry"
                    text: qsTr("Save")
                    onClicked: {
                        var label = childLabelField.text.trim()
                        var adjustment = childActionKind.currentIndex === 4 ? "volume"
                            : childActionKind.currentIndex === 5 ? "brightness" : ""
                        var action = adjustment.length ? "default" : root.selectedAction(
                            childActionKind.currentIndex, childCatalog.currentIndex,
                            childApplicationCatalog.currentIndex, childPayloadField.text)
                        if (!label.length || !action.length
                            || action === "keystroke:" || action === "app-launch:") {
                            root.childError = qsTr("Enter a name and choose a valid action.")
                            return
                        }
                        var children = root.editingChildren.slice()
                        var child = {label: label, action: action}
                        if (adjustment.length) child.adjustment = adjustment
                        if (root.editingChildIndex < 0) children.push(child)
                        else children[root.editingChildIndex] = child
                        if (root.directFolderIndex >= 0
                                && !root.persistEntries(children, root.directFolderIndex)) {
                            root.childError = root.error
                            return
                        }
                        root.editingChildren = children
                        root.childError = ""
                        childDialog.close()
                    }
                }
            }
        }
    }
}
