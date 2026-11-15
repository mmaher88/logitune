import QtQuick
import QtTest
import Logitune

TestCase {
    name: "HapticsPage"
    when: windowShown
    width: 600
    height: 600

    Component { id: pageFactory; HapticsPage { anchors.fill: parent } }

    function test_hidesUnsupportedControls() {
        let page = createTemporaryObject(pageFactory, this)
        verify(page !== null)
        compare(DeviceModel.hapticsSupported, false)
        compare(DeviceModel.panelForceSupported, false)
        compare(findChild(page, "hapticFeedbackSection").visible, false)
        compare(findChild(page, "panelForceSection").visible, false)
    }

    function test_emptyForceRangeIsSafe() {
        let page = createTemporaryObject(pageFactory, this)
        verify(page !== null)
        compare(page.forceRange, 1)
        compare(page.forcePercent(0), 0)
    }
}
