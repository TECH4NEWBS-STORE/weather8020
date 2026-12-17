import QtQuick 2.0
import Sailfish.Silica 1.0
import "components"
import "pages"

ApplicationWindow {
    id: app
    initialPage: Component { MainPage {} }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: Orientation.Portrait

    // Store can't see the Util singleton (two singletons importing "." deadlock
    // Qt 5.6), so the clock format is passed across here.
    Binding { target: Util; property: "clock"; value: Store.settings.clock || "auto" }

    // Touch the singleton so the Python backend starts right away.
    Component.onCompleted: Store.ready
}
