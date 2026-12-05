import QtQuick
import QtQuick.Controls
import Logitune

Item {
    Column {
        anchors { left: parent.left; top: parent.top; margins: 32 }
        spacing: 24
        width: 400

        Text {
            text: "Device"
            font { pixelSize: 22; bold: true }
            color: Theme.text
        }

        Column {
            spacing: 12
            width: parent.width

            Row {
                width: parent.width
                Text { text: "Device name"; width: 160; color: Theme.textSecondary; font.pixelSize: 13 }
                Text { text: DeviceModel.deviceName || "MX Master 3S"; color: Theme.text; font.pixelSize: 13 }
            }
            Row {
                width: parent.width
                Text { text: "Firmware version"; width: 160; color: Theme.textSecondary; font.pixelSize: 13 }
                Text { text: DeviceModel.firmwareVersion; color: Theme.text; font.pixelSize: 13 }
            }
            Row {
                width: parent.width
                Text { text: "Serial number"; width: 160; color: Theme.textSecondary; font.pixelSize: 13 }
                Text { text: DeviceModel.deviceSerial; color: Theme.text; font.pixelSize: 13 }
            }
            Row {
                width: parent.width
                Text { text: "Per-app profiles"; width: 160; color: Theme.textSecondary; font.pixelSize: 13 }
                Text { text: "Active"; color: Theme.batteryGreen; font.pixelSize: 13 }
            }
            // Off plus the four Logi Options+ strengths; picking one plays a short pulse
            Row {
                width: parent.width
                visible: DeviceModel.hapticSupported
                Text {
                    text: "Haptic feedback"; width: 160; color: Theme.textSecondary; font.pixelSize: 13
                    anchors.verticalCenter: parent.verticalCenter
                }
                Row {
                    spacing: 4
                    Repeater {
                        model: ["Off", "Subtle", "Low", "Medium", "High"]
                        delegate: Rectangle {
                            readonly property bool current: DeviceModel.hapticLevel === index
                            width: label.implicitWidth + 16
                            height: 26
                            radius: 4
                            color: current ? Theme.accent : levelHover.hovered ? Theme.hoverBg : Theme.inputBg
                            Text {
                                id: label
                                anchors.centerIn: parent
                                text: modelData
                                font.pixelSize: 12
                                color: parent.current ? Theme.activeTabText : Theme.text
                            }
                            HoverHandler { id: levelHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DeviceModel.setHapticLevel(index)
                            }
                        }
                    }
                }
            }
        }
    }
}
