pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Logitune

Item {
    id: root
    signal backRequested()
    readonly property bool wideLayout: width >= 850
    property var catalogActions: []

    function editorEntries() {
        var result = DeviceModel.radialItems.slice()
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
                    ToolButton {
                        text: "←"
                        font.pixelSize: 25
                        Accessible.name: qsTr("Back")
                        onClicked: root.backRequested()
                    }
                    Item { Layout.fillWidth: true }
                    ColumnLayout {
                        spacing: 5
                        ToolButton {
                            Layout.alignment: Qt.AlignHCenter
                            Accessible.name: qsTr("Current profile")
                            contentItem: Grid {
                                anchors.centerIn: parent
                                columns: 2
                                spacing: 4
                                Repeater {
                                    model: 4
                                    Rectangle {
                                        width: 8
                                        height: 8
                                        radius: 1
                                        color: "transparent"
                                        border.color: Theme.text
                                        border.width: 2
                                    }
                                }
                            }
                            background: Item {}
                        }
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 40
                            height: 2
                            color: Theme.accent
                        }
                    }
                    Item { Layout.fillWidth: true }
                    ToolButton {
                        text: "+"
                        font.pixelSize: 28
                        enabled: DeviceModel.radialItems.length < 8
                        Accessible.name: qsTr("Add action")
                        onClicked: editor.beginCreate("existing")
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
                            editor.selectedIndex = Math.min(index, DeviceModel.radialItems.length)
                        }
                        onActionDoubleClicked: function(index) {
                            if (index < DeviceModel.radialItems.length)
                                editor.editEntry(index)
                            else
                                editor.beginCreate("existing")
                        }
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
                    ToolButton {
                        text: "↶"
                        enabled: false
                        Accessible.name: qsTr("Undo")
                    }
                    ToolButton {
                        text: "↷"
                        enabled: false
                        Accessible.name: qsTr("Redo")
                    }
                    Item { Layout.fillWidth: true }
                    ToolButton {
                        text: "✎"
                        enabled: editor.selectedIndex < DeviceModel.radialItems.length
                        Accessible.name: qsTr("Edit selected action")
                        onClicked: editor.editEntry(editor.selectedIndex)
                    }
                    ToolButton {
                        text: "⌫"
                        enabled: DeviceModel.radialItems.length > 2
                            && editor.selectedIndex < DeviceModel.radialItems.length
                        Accessible.name: qsTr("Remove selected action")
                        onClicked: {
                            var items = DeviceModel.radialItems.slice()
                            items.splice(editor.selectedIndex, 1)
                            if (editor.persist(items))
                                editor.selectedIndex = Math.min(editor.selectedIndex,
                                                                items.length - 1)
                        }
                    }
                    ToolButton {
                        text: "?"
                        Accessible.name: qsTr("Help")
                        onClicked: helpPopup.open()
                    }
                    ToolButton {
                        text: "⚙"
                        Accessible.name: qsTr("Ring settings")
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
                onChosen: function(entry) { editor.assignCatalogEntry(entry) }
                onCustomRequested: function(kind) { editor.beginCreate(kind) }
            }
        }
    }

    // Keeps the proven persistence and edit dialogs while the page provides
    // the full-size ring and categorized catalog from the original design.
    RadialMenuEditor {
        id: editor
        width: 1
        height: 1
        showPreview: false
        showList: false
        Component.onCompleted: root.catalogActions = catalogEntries()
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
                text: qsTr("Select a position in the ring, then choose an action from the catalog. Click an existing action to edit it.")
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
            Button { Layout.alignment: Qt.AlignRight; text: qsTr("Close"); onClicked: settingsPopup.close() }
        }
    }
}
