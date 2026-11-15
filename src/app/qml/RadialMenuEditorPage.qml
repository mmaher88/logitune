pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Logitune

Item {
    id: root
    signal backRequested()
    readonly property bool wideLayout: width >= 850

    Rectangle {
        anchors.fill: parent
        color: Theme.background
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 72
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            spacing: 12

            ToolButton {
                text: "←"
                font.pixelSize: 22
                Accessible.name: qsTr("Back")
                onClicked: root.backRequested()
            }
            ColumnLayout {
                spacing: 1
                Label {
                    text: qsTr("Action Ring")
                    font.pixelSize: 22
                    font.bold: true
                    color: Theme.text
                }
                Label {
                    text: qsTr("Arrange actions clockwise, group them into folders, and preview the result.")
                    color: Theme.textSecondary
                }
            }
            Item { Layout.fillWidth: true }
            Label {
                text: qsTr("Ring size")
                color: Theme.textSecondary
            }
            ComboBox {
                id: sizeSelector
                model: [qsTr("Small"), qsTr("Medium"), qsTr("Large")]
                currentIndex: RadialMenu.sizeIndex
                Accessible.name: qsTr("Action Ring size")
                onActivated: function(index) { RadialMenu.setSizeIndex(index) }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        AppProfileBar {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.topMargin: 8
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 20
            spacing: 20

            Rectangle {
                visible: root.wideLayout
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 390
                radius: 12
                color: Theme.cardBg
                border.color: Theme.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8

                    Label {
                        text: qsTr("Preview")
                        font.pixelSize: 16
                        font.bold: true
                        color: Theme.text
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Select a bubble to edit it. Hover a folder to inspect its contents.")
                        wrapMode: Text.Wrap
                        color: Theme.textSecondary
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        RadialMenuRing {
                            anchors.centerIn: parent
                            readonly property real previewExtent: Math.min(parent.width,
                                                                           parent.height, 520)
                            width: previewExtent / Math.max(1, sizeScale)
                            height: width
                            entries: DeviceModel.radialItems
                            editing: true
                            sizeScale: RadialMenu.ringScale
                            onActionClicked: function(index) { editor.editEntry(index) }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.fillWidth: !root.wideLayout
                Layout.preferredWidth: 430
                Layout.minimumWidth: root.wideLayout ? 380 : 0
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                clip: true

                RadialMenuEditor {
                    id: editor
                    anchors.fill: parent
                    showPreview: !root.wideLayout
                }
            }
        }
    }
}
