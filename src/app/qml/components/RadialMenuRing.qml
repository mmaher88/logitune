pragma ComponentBehavior: Bound
import QtQuick
import Logitune

Item {
    id: ring
    property var entries: []
    property bool editing: false
    property int editorSelectedIndex: -1
    property bool open: true
    property real sizeScale: 1
    property int feedbackIndex: -1
    property int feedbackChildIndex: -1
    property int feedbackSteps: 0
    readonly property int noTarget: -2
    readonly property int centreTarget: -1
    property int hoveredIndex: noTarget
    property int hoveredChildIndex: -1
    property int expandedIndex: -1
    property int pressedIndex: noTarget
    property int pressedChildIndex: -1
    property real adjustmentDragX: 0
    property bool adjustedDuringPress: false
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

    opacity: open ? 1 : 0
    scale: (open ? 1 : 0.86) * sizeScale
    Behavior on opacity { NumberAnimation { duration: 125; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 125; easing.type: Easing.OutBack } }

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
            && !entries[index].editorEmpty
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
        if (hoveredIndex === centreTarget || hoveredIndex === noTarget) cancelled()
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

    function entryAt(index, childIndex) {
        if (index < 0 || index >= entries.length) return null
        if (childIndex >= 0) {
            var children = entries[index].children || []
            return childIndex < children.length ? children[childIndex] : null
        }
        return entries[index]
    }

    function feedbackText(index, childIndex, label) {
        if (feedbackSteps === 0 || feedbackIndex !== index
                || feedbackChildIndex !== childIndex)
            return label
        return label + " " + (feedbackSteps > 0 ? "+" : "") + feedbackSteps
    }

    function beginPress(x, y) {
        updateHover(x, y)
        pressedIndex = hoveredIndex
        pressedChildIndex = hoveredChildIndex
        adjustmentDragX = x
        adjustedDuringPress = false
    }

    function dragPressedAdjustment(x) {
        var entry = entryAt(pressedIndex, pressedChildIndex)
        if (!entry || !entry.adjustment) return false
        var steps = Math.trunc((x - adjustmentDragX) / 12)
        if (steps !== 0) {
            adjustmentDragX += steps * 12
            adjustedDuringPress = true
            var direction = steps > 0 ? 1 : -1
            for (var i = 0; i < Math.abs(steps); ++i)
                adjusted(pressedIndex, pressedChildIndex, direction)
        }
        return true
    }

    function finishPress() {
        if (!adjustedDuringPress) chooseHovered()
        pressedIndex = noTarget
        pressedChildIndex = -1
        adjustedDuringPress = false
    }

    function adjustHovered(steps) {
        var entry = hoveredEntry()
        if (!entry || !entry.adjustment || steps === 0) return false
        adjusted(hoveredIndex, hoveredChildIndex, steps > 0 ? 1 : -1)
        return true
    }

    MouseArea {
        anchors.fill: parent
        enabled: !ring.editing
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onPressed: function(mouse) { ring.beginPress(mouse.x, mouse.y) }
        onPositionChanged: function(mouse) {
            if (!pressed || !ring.dragPressedAdjustment(mouse.x))
                ring.updateHover(mouse.x, mouse.y)
        }
        onExited: {
            ring.hoveredIndex = ring.noTarget
            ring.hoveredChildIndex = -1
        }
        onClicked: ring.finishPress()
        onCanceled: {
            ring.pressedIndex = ring.noTarget
            ring.pressedChildIndex = -1
            ring.adjustedDuringPress = false
        }
        onWheel: function(wheel) {
            if (ring.adjustHovered(wheel.angleDelta.y)) wheel.accepted = true
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: ring.editing ? 64 : 32
        height: width
        radius: width / 2
        color: ring.hoveredIndex === ring.centreTarget ? Theme.accent : Theme.surface
        border.color: Theme.border
        border.width: 1
        Text {
            anchors.centerIn: parent
            text: ring.editing ? qsTr("Ring") : "×"
            color: ring.hoveredIndex === ring.centreTarget ? "white" : Theme.text
            font.pixelSize: ring.editing ? 12 : 18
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
            readonly property point centre: ring.entryCentre(entryDelegate.index)
            width: 48; height: 48; radius: 24
            x: centre.x - width / 2
            y: centre.y - height / 2
            readonly property bool selected: ring.editing
                ? hover.hovered || ring.editorSelectedIndex === entryDelegate.index
                : ring.hoveredIndex === entryDelegate.index
                    || ring.expandedIndex === entryDelegate.index
            color: selected ? Theme.accent : Theme.surface
            border.color: Theme.border
            border.width: 1
            RadialActionIcon {
                visible: entryDelegate.modelData.editorEmpty !== true
                anchors.centerIn: parent
                width: 22; height: 22
                action: entryDelegate.modelData.action
                adjustment: entryDelegate.modelData.adjustment || ""
                folder: ring.hasChildren(entryDelegate.index)
                color: entryDelegate.selected ? "white" : Theme.text
            }
            Text {
                visible: entryDelegate.modelData.editorEmpty === true
                anchors.centerIn: parent
                text: "+"
                color: entryDelegate.selected ? "white" : Theme.text
                font.pixelSize: 30
                font.weight: Font.Light
            }
            Text {
                visible: ring.hasChildren(entryDelegate.index)
                anchors { right: parent.right; rightMargin: 1; bottom: parent.bottom; bottomMargin: -2 }
                text: "›"
                color: entryDelegate.selected ? "white" : Theme.textSecondary
                font.pixelSize: 15
            }
            HoverHandler {
                id: hover
                enabled: ring.editing
                onHoveredChanged: {
                    if (hovered && ring.hasChildren(entryDelegate.index))
                        ring.expandedIndex = entryDelegate.index
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: ring.editing
                cursorShape: Qt.PointingHandCursor
                onClicked: ring.actionClicked(entryDelegate.index)
            }

            Rectangle {
                visible: entryDelegate.selected
                    && entryDelegate.modelData.editorEmpty !== true
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height + 6
                width: labelText.implicitWidth + 16
                height: 26
                radius: 13
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92)
                border.color: Theme.border
                Text {
                    id: labelText
                    anchors.centerIn: parent
                    text: ring.feedbackText(entryDelegate.index, -1,
                                            entryDelegate.modelData.label)
                    color: Theme.text
                    font.pixelSize: 11
                }
            }

            Text {
                visible: entryDelegate.selected
                    && entryDelegate.modelData.adjustment
                    && !ring.editing
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height + 36
                text: qsTr("Scroll or drag sideways")
                color: Theme.textSecondary
                style: Text.Outline
                styleColor: Theme.background
                font.pixelSize: 10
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
            width: 48; height: 48; radius: 24
            x: centre.x - width / 2
            y: centre.y - height / 2
            color: selected ? Theme.accent : Theme.surface
            border.color: Theme.border
            border.width: 1
            transformOrigin: Item.Center
            scale: 1
            opacity: 1
            RadialActionIcon {
                anchors.centerIn: parent
                width: 21; height: 21
                action: childDelegate.modelData.action
                adjustment: childDelegate.modelData.adjustment || ""
                color: childDelegate.selected ? "white" : Theme.text
            }

            Rectangle {
                visible: childDelegate.selected
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height + 6
                width: childLabel.implicitWidth + 16
                height: 26
                radius: 13
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92)
                border.color: Theme.border
                Text {
                    id: childLabel
                    anchors.centerIn: parent
                    text: ring.feedbackText(ring.expandedIndex, childDelegate.index,
                                            childDelegate.modelData.label)
                    color: Theme.text
                    font.pixelSize: 11
                }
            }

            Component.onCompleted: {
                var parentPoint = ring.entryCentre(ring.expandedIndex)
                x = parentPoint.x - width / 2
                y = parentPoint.y - height / 2
                scale = 0.25
                opacity = 0
                flyOut.start()
            }
            ParallelAnimation {
                id: flyOut
                NumberAnimation { target: childDelegate; property: "x"; to: childDelegate.centre.x - childDelegate.width / 2; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { target: childDelegate; property: "y"; to: childDelegate.centre.y - childDelegate.height / 2; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { target: childDelegate; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutBack }
                NumberAnimation { target: childDelegate; property: "opacity"; to: 1; duration: 140 }
            }
        }
    }
}
