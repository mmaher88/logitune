import QtQuick
import QtQuick.Window
import QtTest
import Logitune

TestCase {
    name: "RadialMenuEditor"
    when: windowShown

    Component {
        id: iconComponent
        RadialActionIcon { width: 24; height: 24 }
    }

    Component {
        id: ringComponent
        RadialMenuRing {
            width: 400
            height: 400
            editing: true
            entries: [
                {label: "Clipboard", action: "default", children: [
                    {label: "Copy", action: "keystroke:Ctrl+C"},
                    {label: "Paste", action: "keystroke:Ctrl+V"}
                ]},
                {label: "Paste", action: "keystroke:Ctrl+V"}
            ]
        }
    }

    Component {
        id: editorComponent
        RadialMenuEditor { width: 420; height: 600 }
    }

    Component {
        id: editorPageComponent
        RadialMenuEditorPage { width: 1000; height: 700 }
    }

    Component {
        id: draggableRingComponent
        Window {
            width: 240
            height: 240
            visible: true
            RadialMenuEditorRing {
                objectName: "draggableRing"
                anchors.fill: parent
                entries: [
                    {label: "Copy", action: "keystroke:Ctrl+C"},
                    {label: "Paste", action: "keystroke:Ctrl+V"}
                ]
            }
        }
    }

    Component {
        id: catalogDragComponent
        Window {
            width: 660
            height: 380
            visible: true
            RadialMenuEditorRing {
                id: targetRing
                objectName: "targetRing"
                width: 320
                height: parent.height
                entries: [{label: "Copy", action: "keystroke:Ctrl+C"}]
            }
            RadialActionCatalog {
                objectName: "draggableCatalog"
                x: targetRing.width
                width: 340
                height: parent.height
                onDragFinished: function(entry, x, y) { targetRing.dropCatalog(entry, x, y) }
            }
        }
    }

    function test_iconMapping() {
        var icon = createTemporaryObject(iconComponent, this,
                                         {action: "keystroke:Ctrl+C"})
        verify(icon)
        compare(icon.glyph, "copy")
        icon.action = "app-launch:konsole"
        compare(icon.glyph, "terminal")
        icon.action = "default"
        compare(icon.glyph, "circle-off")
        icon.folder = true
        compare(icon.glyph, "folder")
        icon.folder = false
        icon.adjustment = "brightness"
        compare(icon.glyph, "sun")
    }

    function test_iconRendersTintedPixels() {
        var icon = createTemporaryObject(iconComponent, this, {
            action: "keystroke:Ctrl+C",
            color: "#ff00ff",
            width: 48,
            height: 48
        })
        verify(icon)
        waitForRendering(icon)
        var image = grabImage(icon)
        var tintedPixels = 0
        for (var y = 0; y < image.height; ++y) {
            for (var x = 0; x < image.width; ++x) {
                var pixel = image.pixel(x, y)
                if (pixel.a > 0.1 && pixel.r > 0.8 && pixel.b > 0.8)
                    ++tintedPixels
            }
        }
        verify(tintedPixels > 20)
    }

    function test_fullPageEditorInstantiates() {
        var page = createTemporaryObject(editorPageComponent, this)
        verify(page)
        verify(page.wideLayout)
        compare(page.editorEntries().length, 8)
        verify(page.catalogActions.length > 0)
        verify(findChild(page, "editorRing"))
        verify(findChild(page, "actionCatalog"))
        page.width = 700
        verify(!page.wideLayout)
    }

    function test_editorAndPreviewInstantiate() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        compare(ring.entries.length, 2)

        var editor = createTemporaryObject(editorComponent, this)
        verify(editor)
        compare(editor.error, "")
        verify(DeviceModel.radialItems.length >= 2)
    }

    function test_editorReorderingAndHistoryPreserveFolderAndAdjustment() {
        var page = createTemporaryObject(editorPageComponent, this)
        var editor = findChild(page, "editorModel")
        var original = DeviceModel.radialItems.slice()
        try {
            verify(editor.persist([
                {label: "Folder", action: "default", children: [
                    {label: "Paste", action: "keystroke:Ctrl+V"},
                    {label: "Volume", action: "default", adjustment: "volume"}
                ]},
                {label: "Copy", action: "keystroke:Ctrl+C"}
            ]))
            page.folderIndex = 0
            page.moveAction(1, 0)
            compare(DeviceModel.radialItems[0].children[0].adjustment, "volume")
            page.leaveFolder()
            page.moveAction(0, 1)
            compare(DeviceModel.radialItems[1].children[0].adjustment, "volume")
            editor.restoreSnapshot(false)
            compare(DeviceModel.radialItems[0].label, "Folder")
            editor.restoreSnapshot(true)
            compare(DeviceModel.radialItems[1].label, "Folder")
        } finally {
            verify(DeviceModel.saveRadialMenu(original))
        }
    }

    function test_editorDragRequestsSwap() {
        var host = createTemporaryObject(draggableRingComponent, this)
        var ring = findChild(host.contentItem, "draggableRing")
        verify(waitForRendering(ring))
        var first = findChild(ring, "editorSlot0")
        var second = findChild(ring, "editorSlot1")
        verify(first)
        verify(second)
        var result = []
        ring.entryMoved.connect(function(source, destination) { result = [source, destination] })
        var from = first.mapToItem(ring, first.width / 2, first.height / 2)
        var to = second.mapToItem(ring, second.width / 2, second.height / 2)
        var target = ring.mapToItem(null, to.x, to.y)
        compare(ring.slotAt(target.x, target.y), 1)
        mousePress(ring, from.x, from.y)
        mouseMove(ring, to.x, to.y, 30, Qt.LeftButton)
        mouseRelease(ring, to.x, to.y)
        compare(result, [0, 1])
    }

    function test_forkPresetsUseValidCurrentFormat() {
        var page = createTemporaryObject(editorPageComponent, this)
        var original = DeviceModel.radialItems.slice()
        try {
            for (var index = 0; index < 4; ++index)
                verify(DeviceModel.saveRadialMenu(page.preset(index)), "Preset " + index)
        } finally {
            verify(DeviceModel.saveRadialMenu(original))
        }
    }

    function test_editorReceivesCatalogDrag() {
        var host = createTemporaryObject(catalogDragComponent, this)
        var ring = findChild(host.contentItem, "targetRing")
        verify(waitForRendering(ring))
        var slot = findChild(ring, "editorSlot0")
        var catalog = findChild(host.contentItem, "draggableCatalog")
        var row = findChild(catalog, "radialCatalogAction")
        verify(row)
        var result = -1
        ring.catalogDropped.connect(function(entry, index) { result = index })
        var from = row.mapToItem(host.contentItem, row.width / 2, row.height / 2)
        var to = slot.mapToItem(host.contentItem, slot.width / 2, slot.height / 2)
        mousePress(host.contentItem, from.x, from.y)
        mouseMove(host.contentItem, from.x - 25, from.y, 30, Qt.LeftButton)
        mouseMove(host.contentItem, to.x, to.y, 30, Qt.LeftButton)
        mouseRelease(host.contentItem, to.x, to.y)
        compare(result, 0)
    }

    function test_ringHitZonesAreLargerThanPaintedButtons() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        verify(ring.open)
        compare(ring.sizeScale, 1)

        compare(ring.hitTest(200, 200).index, ring.centreTarget)
        compare(ring.hitTest(200, 90).index, 0)
        compare(ring.hitTest(0, 0).index, ring.noTarget)
    }

    function test_emptyRingClickCancels() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        var cancelled = false
        ring.cancelled.connect(function() { cancelled = true })

        ring.updateHover(0, 0)
        compare(ring.hoveredIndex, ring.noTarget)
        ring.chooseHovered()

        verify(cancelled)
    }

    function test_submenuOwnsOuterThirtyPercentAndParentDoesNotActivateChild() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)

        ring.updateHover(200, 90)
        compare(ring.expandedIndex, 0)
        compare(ring.hoveredChildIndex, -1)

        var child = ring.childCentre(0, 0, 2)
        var dx = child.x - 200
        var dy = child.y - 200
        var scale = (ring.submenuBoundary + 2) / ring.childRadius
        ring.updateHover(200 + dx * scale, 200 + dy * scale)
        compare(ring.hoveredIndex, 0)
        compare(ring.hoveredChildIndex, 0)
    }

    function test_installedApplicationBuildsLaunchAction() {
        var editor = createTemporaryObject(editorComponent, this)
        verify(editor)
        editor.installedApplications = [{
            title: "Test Browser",
            icon: "test-browser",
            desktopFile: "/tmp/Test Browser.desktop",
            command: "gio launch \"/tmp/Test Browser.desktop\""
        }]

        compare(editor.applicationAction(0),
                "app-launch:gio launch \"/tmp/Test Browser.desktop\"")
        compare(editor.findApplication(editor.applicationAction(0)), 0)
        compare(editor.findApplication("app-launch:firefox --new-window"), -1)
    }

    function test_folderEditorUsesLeafActionsOnly() {
        var editor = createTemporaryObject(editorComponent, this)
        verify(editor)
        var folder = {
            label: "Clipboard",
            action: "default",
            children: [
                {label: "Copy", action: "keystroke:Ctrl+C"},
                {label: "Paste", action: "keystroke:Ctrl+V"}
            ]
        }

        verify(editor.isFolder(folder))
        editor.editingChildren = folder.children.slice()
        compare(editor.editingChildren.length, 2)
        compare(editor.selectedAction(1, 0, 0, "Ctrl+Shift+C"),
                "keystroke:Ctrl+Shift+C")
        compare(editor.selectedAction(3, 0, 0, "konsole"),
                "app-launch:konsole")
    }

    function test_volumeAdjustmentUsesTypedSignal() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        ring.entries = [
            {label: "Volume", action: "default", adjustment: "volume"},
            {label: "Paste", action: "keystroke:Ctrl+V"}
        ]
        ring.updateHover(200, 90)
        var emitted = false
        ring.adjusted.connect(function(index, child, steps) {
            compare(index, 0)
            compare(child, -1)
            compare(steps, 1)
            emitted = true
        })
        verify(ring.adjustHovered(120))
        verify(emitted)
    }

    function test_volumeAdjustmentSupportsHorizontalDrag() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        ring.entries = [
            {label: "Volume", action: "default", adjustment: "volume"},
            {label: "Paste", action: "keystroke:Ctrl+V"}
        ]
        var emittedSteps = 0
        ring.adjusted.connect(function(index, child, steps) {
            compare(index, 0)
            compare(child, -1)
            emittedSteps += steps
        })

        ring.beginPress(200, 90)
        verify(ring.dragPressedAdjustment(225))
        compare(emittedSteps, 2)
        verify(ring.adjustedDuringPress)
        ring.finishPress()
        compare(ring.pressedIndex, ring.noTarget)
    }

    function test_volumeAdjustmentShowsStepFeedback() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        compare(ring.feedbackText(0, -1, "Volume"), "Volume")
        ring.feedbackIndex = 0
        ring.feedbackChildIndex = -1
        ring.feedbackSteps = 3
        compare(ring.feedbackText(0, -1, "Volume"), "Volume +3")
        ring.feedbackSteps = -2
        compare(ring.feedbackText(0, -1, "Volume"), "Volume -2")
        compare(ring.feedbackText(0, 1, "Child volume"), "Child volume")
    }

    function test_volumeAdjustmentIsRecognizedByEditor() {
        var editor = createTemporaryObject(editorComponent, this)
        verify(editor)
        var adjustment = {label: "Volume", action: "default", adjustment: "volume"}
        verify(!editor.isFolder(adjustment))
        compare(adjustment.adjustment, "volume")

        var icon = createTemporaryObject(iconComponent, this,
                                         {action: "default", adjustment: "volume"})
        verify(icon)
        compare(icon.glyph, "volume-2")
    }

    function test_brightnessAdjustmentUsesTypedSignal() {
        var ring = createTemporaryObject(ringComponent, this)
        verify(ring)
        ring.entries = [
            {label: "Brightness", action: "default", adjustment: "brightness"},
            {label: "Paste", action: "keystroke:Ctrl+V"}
        ]
        ring.updateHover(200, 90)
        var emitted = false
        ring.adjusted.connect(function(index, child, steps) {
            compare(index, 0)
            compare(child, -1)
            compare(steps, 1)
            emitted = true
        })
        verify(ring.adjustHovered(120))
        verify(emitted)
    }
}
