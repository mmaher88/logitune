pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Logitune

Rectangle {
    id: root
    property var actions: []
    property string expandedCategory: "launch"
    property string query: ""
    property bool allowFolders: true
    signal chosen(var entry)
    signal customRequested(string kind)
    signal dragFinished(var entry, real sceneX, real sceneY)

    color: Theme.dark ? "#080909" : Theme.background

    readonly property var categories: [
        {key: "launch", title: qsTr("Launch")},
        {key: "keyboard", title: qsTr("Keyboard and editing")},
        {key: "media", title: qsTr("Media and volume")},
        {key: "navigation", title: qsTr("Navigation")},
        {key: "system", title: qsTr("System")},
        {key: "windows", title: qsTr("Windows and desktops")},
        {key: "device", title: qsTr("Device")},
        {key: "folders", title: qsTr("Folders")}
    ]

    function categoryFor(category) {
        var mapping = {"Edit": "keyboard", "Media": "media",
            "Navigation": "navigation", "System": "system",
            "Window": "windows", "Workspace": "windows",
            "Device": "device", "Other": "keyboard"}
        return mapping[category] || "system"
    }

    function buildRows() {
        var buckets = {}
        var result = []
        for (var category of categories) buckets[category.key] = []
        buckets.launch.push({label: qsTr("Launch application"), kind: "application",
                             action: "", description: qsTr("Choose an installed application")})
        buckets.launch.push({label: qsTr("Launch command"), kind: "command",
                             action: "", description: qsTr("Run a command directly")})
        buckets.keyboard.unshift({label: qsTr("Keyboard shortcut"), kind: "keyboard",
                                  action: "", description: qsTr("Record a custom shortcut")})
        buckets.media.unshift({label: qsTr("Volume adjustment"), kind: "volume",
                               action: "", description: qsTr("Scroll or drag to adjust")})
        buckets.system.unshift({label: qsTr("Brightness adjustment"), kind: "brightness",
                                action: "", description: qsTr("Scroll or drag to adjust")})
        if (allowFolders) buckets.folders.push({label: qsTr("New folder"), kind: "folder",
                              action: "", description: qsTr("Group related actions")})

        for (var i = 0; i < actions.length; ++i) {
            var entry = actions[i]
            buckets[categoryFor(entry.category)].push(entry)
        }
        var needle = query.trim().toLowerCase()
        for (var c of categories) {
            var matches = buckets[c.key].filter(function(entry) {
                return (entry.label + " " + (entry.description || "") + " " + c.title)
                    .toLowerCase().indexOf(needle) >= 0
            })
            if (!matches.length) continue
            var expanded = needle.length > 0 || expandedCategory === c.key
            result.push({header: true, key: c.key, title: c.title, expanded: expanded})
            if (expanded) {
                for (var match of matches)
                    result.push({header: false, entry: match})
            }
        }
        return result
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Item {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: 4
                    Repeater {
                        model: 4
                        Rectangle {
                            width: 7
                            height: 7
                            radius: 1
                            color: "transparent"
                            border.color: Theme.text
                            border.width: 2
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: qsTr("All actions")
                color: Theme.text
                font.pixelSize: 17
                font.bold: true
            }
            ToolButton {
                id: searchButton
                text: "⌕"
                font.pixelSize: 24
                Accessible.name: qsTr("Search actions")
                onClicked: {
                    searchField.visible = !searchField.visible
                    if (searchField.visible) searchField.forceActiveFocus()
                    else searchField.clear()
                }
            }
        }

        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }

        TextField {
            id: searchField
            visible: false
            Layout.fillWidth: true
            placeholderText: qsTr("Search actions…")
            onTextChanged: root.query = text
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 7
            model: root.buildRows()
            ScrollBar.vertical: ScrollBar {}
            delegate: Item {
                id: row
                required property var modelData
                readonly property var entry: row.modelData.header
                    ? ({}) : (row.modelData.entry || ({}))
                width: list.width
                height: 58

                Button {
                    id: categoryButton
                    anchors.fill: parent
                    visible: row.modelData.header
                    hoverEnabled: true
                    background: Rectangle {
                        radius: 8
                        color: row.modelData.expanded
                            ? (Theme.dark ? "#203634" : "#e7f7f5")
                            : categoryButton.hovered ? Theme.hoverBg : Theme.surface
                        border.color: Theme.border
                    }
                    contentItem: RowLayout {
                        spacing: 10
                        Text {
                            text: row.modelData.expanded ? "⌃" : "⌄"
                            color: Theme.text
                            font.pixelSize: 16
                        }
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.title || ""
                            color: Theme.text
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }
                    onClicked: root.expandedCategory = row.modelData.expanded
                        ? "" : row.modelData.key
                }

                Button {
                    id: actionButton
                    objectName: row.modelData.header ? "" : "radialCatalogAction"
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    visible: !row.modelData.header
                    hoverEnabled: true
                    background: Rectangle {
                        radius: 8
                        color: actionButton.hovered ? Theme.hoverBg : Theme.cardBg
                        border.color: Theme.cardBorder
                    }
                    contentItem: RowLayout {
                        spacing: 12
                        RadialActionIcon {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            action: row.entry.action || "default"
                            adjustment: row.entry.kind === "volume" ? "volume"
                                : row.entry.kind === "brightness" ? "brightness" : ""
                            folder: row.entry.kind === "folder"
                            color: Theme.text
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: row.entry.label || ""
                                color: Theme.text
                                font.pixelSize: 13
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: row.entry.description || ""
                                color: Theme.textSecondary
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                    }
                    onClicked: {
                        var entry = row.entry
                        if (entry.kind) root.customRequested(entry.kind)
                        else root.chosen(entry)
                    }
                    DragHandler {
                        id: catalogDrag
                        target: null
                        acceptedDevices: PointerDevice.Mouse
                        onGrabChanged: function(transition, point) {
                            if (transition === PointerDevice.UngrabExclusive)
                                root.dragFinished(row.entry, point.scenePosition.x,
                                                  point.scenePosition.y)
                        }
                    }
                }
            }
        }
    }
}
