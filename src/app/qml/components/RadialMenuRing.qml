pragma ComponentBehavior: Bound
import QtQuick
import Logitune

Item {
    id: ring
    property var entries: []
    property bool editing: false
    readonly property int noTarget: -2
    readonly property int centreTarget: -1
    property int hoveredIndex: noTarget
    readonly property real centreHitRadius: 24
    // Adapted from schultz-dev0/logitune#183: the selectable area is much
    // larger than the painted pill so precise pointer movement is unnecessary.
    readonly property real hoverReach: 162.5
    signal activated(int index)
    signal cancelled()
    signal actionClicked(int index)

    function entryCentre(index) {
        var angle = -Math.PI / 2 + index * 2 * Math.PI
            / Math.max(1, entries.length)
        return Qt.point(width / 2 + Math.cos(angle) * 132,
                        height / 2 + Math.sin(angle) * 132)
    }

    function hitTest(x, y) {
        var dx = x - width / 2
        var dy = y - height / 2
        if (Math.hypot(dx, dy) < centreHitRadius)
            return centreTarget

        var target = noTarget
        var bestDistance = hoverReach
        for (var i = 0; i < entries.length; ++i) {
            var centre = entryCentre(i)
            var distance = Math.hypot(x - centre.x, y - centre.y)
            if (distance < bestDistance) {
                target = i
                bestDistance = distance
            }
        }
        return target
    }

    function chooseHovered() {
        if (hoveredIndex === centreTarget) cancelled()
        else if (hoveredIndex >= 0) activated(hoveredIndex)
    }

    MouseArea {
        anchors.fill: parent
        enabled: !ring.editing
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onPositionChanged: function(mouse) {
            ring.hoveredIndex = ring.hitTest(mouse.x, mouse.y)
        }
        onExited: ring.hoveredIndex = ring.noTarget
        onClicked: ring.chooseHovered()
    }

    Rectangle {
        anchors.centerIn: parent
        width: 96; height: 96; radius: 48
        color: Theme.surface
        border.color: Theme.border
        border.width: 1
        Text {
            anchors.centerIn: parent
            text: ring.editing ? qsTr("Action Ring") : qsTr("Cancel")
            color: Theme.text
            font.pixelSize: 13
        }
        MouseArea {
            anchors.fill: parent
            enabled: !ring.editing
            cursorShape: Qt.PointingHandCursor
            onClicked: ring.cancelled()
        }
    }

    Repeater {
        model: ring.entries
        delegate: Rectangle {
            id: entryDelegate
            required property int index
            required property var modelData
            readonly property real angle: -Math.PI / 2 + entryDelegate.index * 2 * Math.PI
                / Math.max(1, ring.entries.length)
            width: 112; height: 54; radius: 27
            x: ring.width / 2 + Math.cos(angle) * 132 - width / 2
            y: ring.height / 2 + Math.sin(angle) * 132 - height / 2
            readonly property bool selected: ring.editing
                ? hover.hovered : ring.hoveredIndex === entryDelegate.index
            color: selected ? Theme.accent : Theme.surface
            border.color: Theme.border
            border.width: 1
            RadialActionIcon {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 20; height: 20
                action: entryDelegate.modelData.action
                color: entryDelegate.selected ? "white" : Theme.text
            }
            Text {
                anchors { left: parent.left; leftMargin: 38; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: entryDelegate.modelData.label
                color: entryDelegate.selected ? "white" : Theme.text
                font.pixelSize: 12
            }
            HoverHandler { id: hover; enabled: ring.editing }
            MouseArea {
                anchors.fill: parent
                enabled: ring.editing
                cursorShape: Qt.PointingHandCursor
                onClicked: ring.actionClicked(entryDelegate.index)
            }
        }
    }
}
