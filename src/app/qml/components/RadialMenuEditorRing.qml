pragma ComponentBehavior: Bound
import QtQuick
import Logitune

Item {
    id: root
    property var entries: []
    property int selectedIndex: -1
    signal actionClicked(int index)
    signal actionDoubleClicked(int index)

    Item {
        id: stage
        width: 680
        height: 560
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)

        Repeater {
            model: root.entries
            delegate: Item {
                id: bubble
                required property int index
                required property var modelData
                readonly property bool selected: root.selectedIndex === bubble.index
                readonly property bool empty: bubble.modelData.editorEmpty === true
                readonly property real angle: bubble.index * 2 * Math.PI
                    / Math.max(1, root.entries.length) - Math.PI / 2
                x: 340 + Math.cos(angle) * 134 - width / 2
                y: 270 + Math.sin(angle) * 134 - height / 2
                width: 64
                height: 64

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 14
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.accent
                    opacity: bubble.selected ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: bubble.empty ? (Theme.dark ? "#222425" : "#f2f2f2")
                        : Theme.dark ? "#283735" : "#252334"
                    border.width: bubble.selected ? 2 : 1
                    border.color: bubble.selected ? Theme.accent : Theme.cardBorder
                    Behavior on color { ColorAnimation { duration: 100 } }

                    RadialActionIcon {
                        visible: !bubble.empty
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        action: bubble.modelData.action || "default"
                        adjustment: bubble.modelData.adjustment || ""
                        folder: bubble.modelData.children !== undefined
                            && bubble.modelData.children.length > 0
                        color: "white"
                    }
                    Text {
                        visible: bubble.empty
                        anchors.centerIn: parent
                        text: "+"
                        color: Theme.text
                        font.pixelSize: 38
                        font.weight: Font.Light
                    }
                }

                Rectangle {
                    id: labelChip
                    readonly property real direction: Math.cos(bubble.angle)
                    visible: !bubble.empty
                    width: Math.min(170, labelText.implicitWidth + 24)
                    height: 38
                    x: direction > 0.3 ? bubble.width + 14
                        : direction < -0.3 ? -width - 14 : (bubble.width - width) / 2
                    y: Math.abs(direction) > 0.3 ? (bubble.height - height) / 2
                        : Math.sin(bubble.angle) < 0 ? -height - 14 : bubble.height + 14
                    radius: 4
                    color: Theme.surface
                    border.width: 1
                    border.color: bubble.selected ? Theme.accent : Theme.border

                    Text {
                        id: labelText
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        text: bubble.modelData.label || ""
                        color: Theme.text
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.actionClicked(bubble.index)
                        onDoubleClicked: root.actionDoubleClicked(bubble.index)
                    }
                }

                Rectangle {
                    visible: !bubble.empty && bubble.modelData.children !== undefined
                        && bubble.modelData.children.length > 0
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 20
                    height: 20
                    radius: 10
                    color: Theme.surface
                    border.color: Theme.cardBorder
                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        color: Theme.text
                        font.pixelSize: 15
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.actionClicked(bubble.index)
                    onDoubleClicked: root.actionDoubleClicked(bubble.index)
                }
            }
        }
    }
}
