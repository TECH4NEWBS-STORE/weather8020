import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

ListPage {
    id: page
    title: qsTr("Menu")
    description: Store.current ? Store.current.name : ""
    t9Enabled: false
    menuOnZero: false

    function sprite(n) { return "image://theme/icon-m-" + n }
    Component.onCompleted: {
        addRow({ itemId: "refresh", title: qsTr("Refresh now"), subtitle: qsTr("Key 5 on the weather screen"), icon: sprite("refresh") })
        addRow({ itemId: "places", title: qsTr("Places"), subtitle: qsTr("%1 saved · key 3, switch with * and #").arg(Store.locations.length), icon: sprite("location") })
        addRow({ itemId: "add", title: qsTr("Add a place"), subtitle: qsTr("Search by name"), icon: sprite("search") })
        addRow({ itemId: "gps", title: qsTr("Use my position"), subtitle: Store.gpsAvailable ? qsTr("Weather where you are") : qsTr("Not available on this phone"),
                 icon: sprite("gps"), dim: !Store.gpsAvailable })
        addRow({ itemId: "settings", title: qsTr("Settings"), subtitle: qsTr("Units, warnings, updates"), icon: sprite("developer-mode") })
    }
    onDigitPressed: if (digit === 0) goBack()
    onActivated: {
        var id = item.itemId
        if (id === "refresh") { Store.refresh(true); pageStack.pop() }
        else if (id === "places") pageStack.replace(Qt.resolvedUrl("LocationsPage.qml"))
        else if (id === "add") pageStack.replace(Qt.resolvedUrl("SearchPage.qml"))
        else if (id === "gps") { if (Store.gpsAvailable) { Store.locate(false); pageStack.pop() } else toast(qsTr("Location services are not available on this phone")) }
        else if (id === "settings") pageStack.replace(Qt.resolvedUrl("SettingsPage.qml"))
    }
}
