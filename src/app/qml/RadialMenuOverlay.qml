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
    transientParent: null
    title: qsTr("Logitune Action Ring")
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowStaysOnTopHint
           | Qt.WindowDoesNotAcceptFocus

    Component.onCompleted: RadialMenu.configureWindow(overlay)
    onClosing: RadialMenu.cancel()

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
        open: RadialMenu.visible
        sizeScale: RadialMenu.ringScale
        feedbackIndex: RadialMenu.adjustmentIndex
        feedbackChildIndex: RadialMenu.adjustmentChildIndex
        feedbackSteps: RadialMenu.adjustmentSteps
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
