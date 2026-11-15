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
    property int hoveredChildIndex: -1
    property int expandedIndex: -1
    readonly property real centreHitRadius: 24
    // Adapted from schultz-dev0/logitune#183: the selectable area is much
    // larger than the painted pill so precise pointer movement is unnecessary.
    readonly property real hoverReach: 162.5
    readonly property real slotRadius: 110
    readonly property real childRadius: 210
    readonly property real submenuBoundary: slotRadius + 0.3 * (childRadius - slotRadius)
    readonly property var expandedChildren: expandedIndex >= 0
        && expandedIndex < entries.length ? (entries[expandedIndex].children || []) : []
    signal activated(int index, int childIndex)
    signal adjusted(int index, int childIndex, int steps)
    signal cancelled()
    signal actionClicked(int index)

    function entryCentre(index) {
        var angle = -Math.PI / 2 + index * 2 * Math.PI
            / Math.max(1, entries.length)
        return Qt.point(width / 2 + Math.cos(angle) * slotRadius,
                        height / 2 + Math.sin(angle) * slotRadius)
    }

    function childCentre(parentIndex, childIndex, childCount) {
        var parentAngle = -Math.PI / 2 + parentIndex * 2 * Math.PI
            / Math.max(1, entries.length)
        var offset = (childIndex - (childCount - 1) / 2) * Math.PI / 8
        var angle = parentAngle + offset
        return Qt.point(width / 2 + Math.cos(angle) * childRadius,
                        height / 2 + Math.sin(angle) * childRadius)
    }

    function hasChildren(index) {
        return index >= 0 && index < entries.length
            && entries[index].children !== undefined
            && entries[index].children.length > 0
    }

    function angleDistance(first, second) {
        var distance = Math.abs(first - second) % (2 * Math.PI)
        return distance > Math.PI ? 2 * Math.PI - distance : distance
    }

    function hitTest(x, y) {
        var dx = x - width / 2
        var dy = y - height / 2
        if (Math.hypot(dx, dy) < centreHitRadius)
            return {index: centreTarget, child: -1}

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
        var childTarget = -1
        var bestChildDistance = hoverReach
        for (var child = 0; child < expandedChildren.length; ++child) {
            var childPoint = childCentre(expandedIndex, child, expandedChildren.length)
            var childDistance = Math.hypot(x - childPoint.x, y - childPoint.y)
            if (childDistance < bestChildDistance) {
                childTarget = child
                bestChildDistance = childDistance
            }
        }

        var fromCentre = Math.hypot(dx, dy)
        if (expandedIndex >= 0 && childTarget >= 0 && fromCentre > submenuBoundary)
            return {index: expandedIndex, child: childTarget}

        if (expandedIndex >= 0 && fromCentre > slotRadius - 27) {
            var parentAngle = -Math.PI / 2 + expandedIndex * 2 * Math.PI
                / Math.max(1, entries.length)
            var pointerAngle = Math.atan2(dy, dx)
            var fanHalfWidth = (expandedChildren.length - 1) / 2 * Math.PI / 8
                + Math.PI / 16
            if (angleDistance(pointerAngle, parentAngle) <= fanHalfWidth)
                return {index: expandedIndex, child: childTarget}
        }
        return {index: target, child: -1}
    }

    function updateHover(x, y) {
        var target = hitTest(x, y)
        hoveredIndex = target.index
        hoveredChildIndex = target.child
        if (hasChildren(hoveredIndex))
            expandedIndex = hoveredIndex
        else if (hoveredIndex >= 0 && hoveredIndex !== expandedIndex)
            expandedIndex = -1
    }

    function chooseHovered() {
        if (hoveredIndex === centreTarget) cancelled()
        else if (hoveredIndex >= 0) activated(hoveredIndex, hoveredChildIndex)
    }

    function hoveredEntry() {
        if (hoveredIndex < 0 || hoveredIndex >= entries.length) return null
        if (hoveredChildIndex >= 0) {
            var children = entries[hoveredIndex].children || []
            return hoveredChildIndex < children.length ? children[hoveredChildIndex] : null
        }
        return entries[hoveredIndex]
    }

    function adjustHovered(steps) {
        var entry = hoveredEntry()
        if (!entry || entry.adjustment !== "volume" || steps === 0) return false
        adjusted(hoveredIndex, hoveredChildIndex, steps > 0 ? 1 : -1)
        return true
    }

    MouseArea {
        anchors.fill: parent
        enabled: !ring.editing
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onPositionChanged: function(mouse) {
            ring.updateHover(mouse.x, mouse.y)
        }
        onExited: {
            ring.hoveredIndex = ring.noTarget
            ring.hoveredChildIndex = -1
        }
        onClicked: ring.chooseHovered()
        onWheel: function(wheel) {
            if (ring.adjustHovered(wheel.angleDelta.y)) wheel.accepted = true
        }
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
                    || ring.expandedIndex === entryDelegate.index
            color: selected ? Theme.accent : Theme.surface
            border.color: Theme.border
            border.width: 1
            RadialActionIcon {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 20; height: 20
                action: entryDelegate.modelData.action
                adjustment: entryDelegate.modelData.adjustment || ""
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
            Text {
                visible: ring.hasChildren(entryDelegate.index)
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: "›"
                color: entryDelegate.selected ? "white" : Theme.textSecondary
                font.pixelSize: 18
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

    Repeater {
        model: ring.expandedChildren
        delegate: Rectangle {
            id: childDelegate
            required property int index
            required property var modelData
            readonly property point centre: ring.childCentre(
                ring.expandedIndex, childDelegate.index, ring.expandedChildren.length)
            readonly property bool selected: ring.hoveredIndex === ring.expandedIndex
                && ring.hoveredChildIndex === childDelegate.index
            width: 104; height: 50; radius: 25
            x: centre.x - width / 2
            y: centre.y - height / 2
            color: selected ? Theme.accent : Theme.surface
            border.color: Theme.border
            border.width: 1
            RadialActionIcon {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                width: 18; height: 18
                action: childDelegate.modelData.action
                adjustment: childDelegate.modelData.adjustment || ""
                color: childDelegate.selected ? "white" : Theme.text
            }
            Text {
                anchors { left: parent.left; leftMargin: 32; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: childDelegate.modelData.label
                color: childDelegate.selected ? "white" : Theme.text
                font.pixelSize: 11
            }
        }
    }
}
