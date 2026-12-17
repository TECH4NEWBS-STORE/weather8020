import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

ListPage {
    id: page
    title: qsTr("Add a place")
    description: bannerItem && bannerItem.activeFocus ? qsTr("Type · results appear · OK or Down to pick")
                                                      : qsTr("Up at the top to edit the search")
    emptyText: lastQuery.length > 0 ? qsTr("No places found") : qsTr("Find a place")
    emptyHint: lastQuery.length > 0 ? qsTr("Try the nearest town, or type coordinates") : qsTr("Town or city name, or coordinates like 53.35, -6.26")
    t9Enabled: false
    showThumbs: false
    menuOnZero: false

    property string lastQuery: ""
    property var results: []
    property bool _jump: false

    banner: Component {
        SearchField {
            id: field
            width: page.width
            placeholderText: qsTr("Town, city or coordinates")
            inputMethodHints: Qt.ImhNoPredictiveText
            EnterKey.iconSource: "image://theme/icon-m-search"
            EnterKey.onClicked: page.search(true)
            Keys.onReturnPressed: page.search(true)
            Keys.onEnterPressed: page.search(true)
            Keys.onDownPressed: if (page.items.count > 0) page.list.forceActiveFocus()
            Keys.onEscapePressed: pageStack.pop()
            Keys.onPressed: {
                var k = event.key
                if (k === Qt.Key_Select || k === Qt.Key_Execute || k === Qt.Key_Go || k === Qt.Key_Enter
                        || k === Qt.Key_Return || k === Qt.Key_Search) {
                    event.accepted = true
                    if (!event.isAutoRepeat) page.search(true)
                } else if (text.length === 0 && (k === Qt.Key_Left || k === Qt.Key_Backspace || k === Qt.Key_Back)) {
                    event.accepted = true
                    pageStack.pop()
                }
            }
            onTextChanged: autoSearch.restart()
            Connections {
                target: field._editor !== undefined ? field._editor : null
                ignoreUnknownSignals: true
                onAccepted: page.search(true)
            }
        }
    }

    Timer {
        id: autoSearch
        interval: 900
        onTriggered: {
            var q = page.bannerItem ? page.bannerItem.text.trim() : ""
            if (q.length >= 2 && q !== page.lastQuery && !page.loading) page.search(false)
        }
    }

    onStatusChanged: if (status === PageStatus.Active && items.count === 0 && bannerItem) bannerItem.forceActiveFocus()
    Connections { target: page.list; onUpAtTop: if (page.bannerItem) page.bannerItem.forceActiveFocus() }
    Component.onCompleted: list.wrap = false

    function search(jumpToResults) {
        var q = bannerItem.text.trim()
        if (q.length === 0) return
        autoSearch.stop()
        if (q === lastQuery && loading) { if (jumpToResults) page._jump = true; return }
        if (q === lastQuery && items.count > 0) {
            if (jumpToResults) { list.currentIndex = 0; list.forceActiveFocus() }
            return
        }
        page._jump = jumpToResults
        lastQuery = q
        items.clear()
        errorText = ""
        loading = true
        Store.call("search", [q], function (r) {
            if (page.lastQuery !== q) return
            page.loading = false
            page.results = r
            items.clear()
            for (var i = 0; i < r.length; i++) {
                var p = r[i], admin = []
                if (p.region && p.region !== p.name) admin.push(p.region)
                if (p.admins && p.admins.length > 1 && admin.indexOf(p.admins[1]) < 0 && p.admins[1] !== p.name) admin.push(p.admins[1])
                if (p.country) admin.push(p.country)
                addRow({ itemId: p.id, title: p.name, subtitle: admin.join(", "),
                         chip: Store.locationById(p.id) ? qsTr("saved") : "", chipColor: Theme.secondaryHighlightColor })
            }
            if (items.count > 0 && page._jump) { list.currentIndex = 0; list.forceActiveFocus() }
        }, page.fail)
    }

    onActivated: {
        var p = results[index]
        if (!p) return
        Store.addPlace(p)
        pageStack.pop()
    }
}
