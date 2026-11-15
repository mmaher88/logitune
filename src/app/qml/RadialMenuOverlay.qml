import QtQuick
import QtQuick.Window
import Logitune

Window {
    id: overlay
    width: 520
    height: 520
    x: RadialMenu.overlayPosition.x
    y: RadialMenu.overlayPosition.y
    visible: RadialMenu.visible
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowStaysOnTopHint

    Component.onCompleted: RadialMenu.configureWindow(overlay)

    RadialMenuRing {
        anchors.fill: parent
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
