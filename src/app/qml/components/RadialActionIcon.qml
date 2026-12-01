import QtQuick
import QtQuick.Effects

Item {
    id: root
    property string action: "default"
    property string adjustment: ""
    property bool folder: false
    property color color: "white"
    property string glyphOverride: ""

    readonly property string glyph: {
        if (glyphOverride.length) return glyphOverride
        if (folder) return "folder"
        if (adjustment === "volume") return "volume-2"
        if (adjustment === "brightness") return "sun"
        var names = {
            "keystroke:Ctrl+C": "copy",
            "keystroke:Ctrl+V": "clipboard-paste",
            "keystroke:Ctrl+X": "scissors",
            "keystroke:Ctrl+Z": "undo-2",
            "keystroke:Ctrl+Shift+Z": "redo-2",
            "keystroke:Ctrl+Y": "redo-2",
            "keystroke:Play": "play",
            "keystroke:Next": "skip-forward",
            "keystroke:Previous": "skip-back",
            "keystroke:VolumeUp": "volume-2",
            "keystroke:VolumeDown": "volume-1",
            "keystroke:Mute": "volume-x",
            "keystroke:Alt+Left": "arrow-left",
            "keystroke:Alt+Right": "arrow-right",
            "keystroke:BrightnessUp": "sun",
            "keystroke:BrightnessDown": "sun",
            "preset:screenshot": "camera",
            "preset:show-desktop": "monitor",
            "preset:switch-desktop-left": "arrow-left",
            "preset:switch-desktop-right": "arrow-right",
            "preset:calculator": "calculator",
            "preset:close-window": "x",
            "dpi-cycle": "gauge",
            "smartshift-toggle": "mouse",
            "default": "circle-off"
        }
        var key = action.replace(/^media:/, "keystroke:")
        if (names[key]) return names[key]
        if (key.indexOf("keystroke:") === 0) return "keyboard"
        if (key.indexOf("app-launch:") === 0) return "terminal"
        return "sparkles"
    }

    Image {
        id: sourceImage
        anchors.fill: parent
        source: "qrc:/Logitune/qml/assets/actions/" + root.glyph + ".svg"
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectFit
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: sourceImage
        colorization: 1
        colorizationColor: root.color
    }
}
