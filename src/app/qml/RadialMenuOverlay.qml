import QtQuick
import QtQuick.Window
import Logitune

Window {
    id: overlay
    width: RadialMenu.screenGeometry.width
    height: RadialMenu.screenGeometry.height
    x: RadialMenu.overlayPosition.x
    y: RadialMenu.overlayPosition.y
    visible: RadialMenu.visible
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowStaysOnTopHint

    Component.onCompleted: RadialMenu.configureWindow(overlay)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: RadialMenu.cancel()
    }

    RadialMenuRing {
        width: 520
        height: 520
        x: RadialMenu.hubPosition.x - width / 2
        y: RadialMenu.hubPosition.y - height / 2
        entries: RadialMenu.items
        onHoveredIndexChanged: RadialMenu.setHoveredTarget(hoveredIndex, hoveredChildIndex)
        onHoveredChildIndexChanged: RadialMenu.setHoveredTarget(hoveredIndex, hoveredChildIndex)
        onActivated: function(index, childIndex) { RadialMenu.activate(index, childIndex) }
        onAdjusted: function(index, childIndex, steps) {
            RadialMenu.adjust(index, childIndex, steps)
        }
        onCancelled: RadialMenu.cancel()
    }
}
