import QtQuick 2.0
import QtTest 1.0
import "app/components"

// Runs after run.qml on the same data folder: a fresh start must bring back
// the places added there and the place that was shown last.
Item {
    width: 480; height: 640
    Loader { id: appLoader; anchors.fill: parent; source: "app/harbour-weather8020.qml" }
    TestCase {
        name: "restart"
        when: windowShown
        function test_places_kept() {
            var e = 0
            while (!(Store.ready && Store.locations.length > 0) && e < 15000) { wait(100); e += 100 }
            console.warn("### restart: " + Store.locations.length + " places, showing " + Store.currentId
                         + ", storage " + JSON.stringify(Store.storage))
            verify(Store.locations.length >= 2, "places lost after restart")
            compare(Store.currentId, Store.settings.current)
            verify(Store.locationById(Store.currentId) !== null)
        }
    }
}
