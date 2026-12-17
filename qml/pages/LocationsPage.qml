import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

ListPage {
    id: page
    title: qsTr("Places")
    description: qsTr("OK show · 2/8 move · 7 remove")
    emptyText: qsTr("No places yet")
    t9Enabled: false

    property string armed: ""      // id waiting for a second press of 7

    function build() {
        var keep = list.currentIndex
        items.clear()
        for (var i = 0; i < Store.locations.length; i++) {
            var l = Store.locations[i], c = Store.cache[l.id]
            var cur = c && c.current ? c.current : null
            addRow({ kind: "place", itemId: l.id, title: (l.gps ? "⌖ " : "") + l.name,
                     subtitle: (l.id === Store.currentId ? qsTr("Showing · ") : "") + (l.gps ? qsTr("My position") + " · " : "") + Store.placeLabel(l),
                     art: cur ? Util.icon(cur.code, cur.isDay) : "", icon: cur ? "" : "image://theme/icon-m-location",
                     chip: cur ? Util.deg(cur.temp) : "" })
        }
        addRow({ kind: "action", itemId: "add", title: qsTr("Add a place"), icon: "image://theme/icon-m-add" })
        if (Store.gpsAvailable && !Store.locationById("gps"))
            addRow({ kind: "action", itemId: "gps", title: qsTr("Use my position"), icon: "image://theme/icon-m-gps" })
        list.currentIndex = Math.max(0, Math.min(keep, items.count - 1))
    }
    Component.onCompleted: {
        build()
        for (var i = 0; i < Store.locations.length; i++) if (Store.locations[i].id === Store.currentId) list.currentIndex = i
    }
    Connections { target: Store; onLocationsChanged: page.build(); onCacheChanged: page.build() }

    onActivated: {
        if (item.itemId === "add") pageStack.replace(Qt.resolvedUrl("SearchPage.qml"))
        else if (item.itemId === "gps") { Store.locate(false); pageStack.pop() }
        else { Store.select(item.itemId); pageStack.pop() }
    }
    Timer { id: armTimer; interval: 3000; onTriggered: page.armed = "" }
    onDigitPressed: {
        var it = items.get(list.currentIndex)
        if (!it || it.kind !== "place") return
        if (digit === 7) {
            if (armed === it.itemId) { armed = ""; Store.removeLocation(it.itemId, function () { page.toast(qsTr("Removed %1").arg(it.title)) }) }
            else { armed = it.itemId; armTimer.restart(); toast(qsTr("Press 7 again to remove %1").arg(it.title)) }
        } else if (digit === 2 || digit === 8) {
            var to = list.currentIndex + (digit === 2 ? -1 : 1)
            if (to < 0 || to >= Store.locations.length) return
            Store.moveLocation(it.itemId, digit === 2 ? -1 : 1)
            list.currentIndex = to
        }
    }
    onOptionsRequested: {
        var it = items.get(index)
        if (it && it.kind === "place") { list.currentIndex = index; digitPressed(7) }
    }
}
