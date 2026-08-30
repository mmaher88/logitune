import QtQuick
import QtTest
import Logitune

Item {
    width: 200; height: 600

    SideNav {
        id: nav
        anchors.fill: parent
    }

    TestCase {
        name: "SideNav"
        when: windowShown

        Component {
            id: signalSpyComponent
            SignalSpy {}
        }

        function init() {
            nav.currentPage = "buttons"
        }

        function test_defaultPageIsButtons() {
            compare(nav.currentPage, "buttons")
        }

        // Compute the current centre from the delegate itself so this keeps
        // working when the navigation group is repositioned.
        function navItemCenterY(name) {
            var item = findByObjectName(nav, "navItem-" + name)
            verify(item !== null, "no nav item named " + name)
            return item.mapToItem(nav, item.width / 2, item.height / 2).y
        }

        function test_clickSettingsChangesPage() {
            var spy = createTemporaryObject(signalSpyComponent, this, { target: nav, signalName: "pageSelected" })
            waitForRendering(nav)

            mouseClick(nav, 100, navItemCenterY("settings"))

            compare(nav.currentPage, "settings", "clicking settings should update currentPage")
            compare(spy.count, 1, "pageSelected signal should fire")
        }

        function test_clickPointScrollChangesPage() {
            waitForRendering(nav)

            mouseClick(nav, 100, navItemCenterY("pointscroll"))

            compare(nav.currentPage, "pointscroll", "clicking point & scroll should update currentPage")
        }

        function findByObjectName(root, name) {
            if (root.objectName === name)
                return root
            for (var i = 0; i < root.children.length; i++) {
                var found = findByObjectName(root.children[i], name)
                if (found !== null)
                    return found
            }
            return null
        }

        function test_amberStripeInvisibleByDefault() {
            var stripe = findByObjectName(nav, "editStripe")
            verify(stripe !== null, "editStripe should exist")
            compare(stripe.visible, false, "editStripe should be hidden when EditorModel is undefined")
        }

        // Flow section removed — no longer part of the app
    }
}
