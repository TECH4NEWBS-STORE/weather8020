import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

// The weather screen. Keypad: Up/Down move between sections, Left/Right move inside
// the hourly and daily strips (or switch the daily tabs), OK opens details,
// * / # previous / next place, 5 refresh, 3 places, 0 or Options = menu.
Page {
    id: page
    allowedOrientations: Orientation.Portrait

    readonly property var d: Store.weather
    readonly property bool hasData: d !== null && d !== undefined && d.daily !== undefined && d.daily.length > 0
    readonly property string nowStr: hasData ? Util.placeNow(d.offset, Store.now) : ""
    readonly property string todayStr: nowStr.substring(0, 10)

    // hours from the current one onwards (the cached copy may be a few hours old)
    readonly property var hours: {
        if (!hasData) return []
        var key = nowStr.substring(0, 13), out = []
        for (var i = 0; i < d.hourly.length && out.length < 25; i++)
            if (d.hourly[i].t.substring(0, 13) >= key) out.push(d.hourly[i])
        return out
    }
    readonly property var days: {
        if (!hasData) return []
        var out = []
        for (var i = 0; i < d.daily.length; i++) if (d.daily[i].date >= todayStr) out.push(d.daily[i])
        return out
    }
    readonly property var today: days.length > 0 && days[0].date === todayStr ? days[0] : null
    readonly property var alerts: hasData && d.alerts ? d.alerts : []
    readonly property var cur: {
        // after an hour the "current" block is out of date: use the matching hour instead
        if (!hasData) return null
        if (Date.now() / 1000 - d.fetched < 3600 || hours.length === 0) return d.current
        var h = hours[0]
        var c = {}
        for (var k in d.current) c[k] = d.current[k]
        c.temp = h.temp; c.feels = h.feels; c.code = h.code; c.isDay = h.isDay; c.wind = h.wind
        c.windDir = h.windDir; c.gust = h.gust; c.humidity = h.humidity; c.uv = h.uv
        return c
    }

    // ----- keypad sections -----
    property string tab: "conditions"
    readonly property var tabs: ["conditions", "air", "wind"]
    readonly property var stops: {
        var s = []
        for (var i = 0; i < alerts.length; i++) s.push("alert" + i)
        if (hasData) s.push("hourly", "tabs", "daily", "details")
        return s
    }
    property int stopIndex: -1          // -1 = the big temperature at the top
    readonly property string stop: stopIndex >= 0 && stopIndex < stops.length ? stops[stopIndex] : ""
    onStopsChanged: if (stopIndex >= stops.length) stopIndex = stops.length - 1

    function stopItem(s) {
        if (s.indexOf("alert") === 0) return alertRepeater.itemAt(+s.substring(5))
        return ({ hourly: hourBox, tabs: tabRow, daily: dailyBox, details: detailsBox })[s] || null
    }
    function goStop(i) {
        stopIndex = Math.max(-1, Math.min(stops.length - 1, i))
        if (stopIndex < 0) { scrollTo(0); return }
        var it = stopItem(stop)
        if (!it) return
        if (stop === "tabs") it = dailyCard
        var p = it.mapToItem(flick.contentItem, 0, 0)
        var top = p.y - Theme.paddingLarge, bottom = p.y + it.height + Theme.paddingLarge
        if (stop === "details") bottom = flick.contentHeight
        if (top < flick.contentY) scrollTo(top)
        else if (bottom > flick.contentY + flick.height) scrollTo(Math.min(top, bottom - flick.height))
    }
    function scrollTo(y) {
        scrollAnim.to = Math.max(0, Math.min(flick.contentHeight - flick.height, y))
        scrollAnim.restart()
    }
    function openDay(date, hourT) {
        if (!hasData) return
        pageStack.push(Qt.resolvedUrl("DayPage.qml"), { date: date, hourT: hourT || "" })
    }
    function activate() {
        if (!hasData) return
        if (stop === "") openDay(todayStr, nowStr)
        else if (stop.indexOf("alert") === 0) pageStack.push(Qt.resolvedUrl("AlertPage.qml"), { alert: alerts[+stop.substring(5)], offset: d.offset })
        else if (stop === "hourly") { var h = hours[hourStrip.currentIndex]; if (h) openDay(h.t.substring(0, 10), h.t) }
        else if (stop === "tabs") stepTab(1)
        else if (stop === "daily") { var dy = days[dayStrip.currentIndex]; if (dy) openDay(dy.date) }
    }
    function stepTab(dlt) { tab = tabs[(tabs.indexOf(tab) + dlt + tabs.length) % tabs.length] }
    function side(dlt) {
        if (stop === "hourly") hourStrip.currentIndex = Math.max(0, Math.min(hourStrip.count - 1, hourStrip.currentIndex + dlt))
        else if (stop === "daily") dayStrip.currentIndex = Math.max(0, Math.min(dayStrip.count - 1, dayStrip.currentIndex + dlt))
        else if (stop === "tabs") stepTab(dlt)
        else if (dlt > 0 && hasData) activate()
    }
    function openMenu() { pageStack.push(Qt.resolvedUrl("MenuPage.qml")) }

    function isOptionsKey(k) {
        return k === Qt.Key_Menu || k === Qt.Key_Context1 || k === Qt.Key_Context2 || k === Qt.Key_Context3
            || k === Qt.Key_Context4 || k === Qt.Key_Option || k === Qt.Key_Settings
            || k === Qt.Key_F1 || k === Qt.Key_F2 || k === Qt.Key_F3 || k === Qt.Key_F4
    }

    NumberAnimation { id: scrollAnim; target: flick; property: "contentY"; duration: 160; easing.type: Easing.OutQuad }

    onStatusChanged: if (status === PageStatus.Active) focusDefault()
    function focusDefault() {
        if (Store.locations.length === 0 && Store.ready) welcomeGps.forceActiveFocus()
        else keyCatcher.forceActiveFocus()
    }
    Connections {
        target: Store
        onLocationsChanged: if (page.status === PageStatus.Active) page.focusDefault()
        onReadyChanged: if (page.status === PageStatus.Active) page.focusDefault()
        onCurrentIdChanged: { page.stopIndex = -1; page.scrollTo(0); hourStrip.currentIndex = 0; dayStrip.currentIndex = 0 }
        onMessage: if (page.status === PageStatus.Active) toast.show(text)
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        // Holds the focus when no button does; its keys bubble up to keyScope.
        Item { id: keyCatcher; focus: true }

        Keys.onPressed: {
            var k = event.key
            event.accepted = true
            if (k === Qt.Key_Down) page.goStop(page.stopIndex + 1)
            else if (k === Qt.Key_Up) page.goStop(page.stopIndex - 1)
            else if (k === Qt.Key_Left) page.side(-1)
            else if (k === Qt.Key_Right) page.side(1)
            else if (event.isAutoRepeat) return
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select || k === Qt.Key_Space) page.activate()
            else if (k === Qt.Key_0 || page.isOptionsKey(k)) page.openMenu()
            else if (k === Qt.Key_Asterisk) Store.step(-1)
            else if (k === Qt.Key_NumberSign) Store.step(1)
            else if (k === Qt.Key_5) Store.refresh(true)
            else if (k === Qt.Key_3) pageStack.push(Qt.resolvedUrl("LocationsPage.qml"))
            else if (k === Qt.Key_1 || k === Qt.Key_Home) page.goStop(-1)
            else event.accepted = false
        }

        CompactHeader {
            id: header
            title: Store.current ? Store.current.name : "Weather8020"
            description: Store.problem ? Store.problem
                         : Store.locating ? qsTr("Finding your position…")
                         : Store.loading ? qsTr("Updating…")
                         : Store.error && page.hasData ? qsTr("%1 · updated %2").arg(Store.error).arg(Util.ago(page.d.fetched))
                         : Store.error ? Store.error
                         : page.hasData ? qsTr("Updated %1 · 0 menu · */# places").arg(Util.ago(page.d.fetched))
                         : ""
            busy: Store.loading || Store.locating
        }

        SilicaFlickable {
            id: flick
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            contentHeight: col.height + Theme.paddingLarge
            clip: true
            VerticalScrollDecorator {}

            Column {
                id: col
                width: parent.width
                spacing: Theme.paddingLarge

                // ----- first start -----
                Column {
                    width: parent.width
                    visible: Store.ready && Store.locations.length === 0
                    spacing: Theme.paddingMedium
                    Item { width: 1; height: Theme.paddingLarge }
                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: Util.icon(2, true)
                        width: Theme.itemSizeHuge; height: width
                        sourceSize.width: width; sourceSize.height: height
                    }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: qsTr("Where do you want the weather for?")
                        font.pixelSize: Theme.fontSizeLarge
                        color: Theme.highlightColor
                    }
                    KeyButton {
                        id: welcomeGps
                        text: qsTr("Use my position")
                        description: Store.gpsAvailable ? qsTr("Needs Location switched on in Settings")
                                                        : qsTr("Location services not available")
                        onActivated: Store.locate(false)
                        KeyNavigation.down: welcomeSearch
                    }
                    KeyButton {
                        id: welcomeSearch
                        text: qsTr("Search for a place")
                        description: qsTr("Any town or city, or coordinates like 53.35, -6.26")
                        onActivated: pageStack.push(Qt.resolvedUrl("SearchPage.qml"))
                        KeyNavigation.up: welcomeGps
                    }
                }

                // ----- now -----
                Item {
                    id: hero
                    visible: page.hasData
                    width: parent.width
                    height: heroCol.height + Theme.paddingMedium
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -Theme.paddingSmall
                        color: Theme.highlightBackgroundColor
                        opacity: page.stopIndex === -1 && keyScope.activeFocus ? 0.12 : 0
                    }
                    Column {
                        id: heroCol
                        width: parent.width
                        y: Theme.paddingMedium
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: page.cur ? Util.codeText(page.cur.code) : ""
                            font.pixelSize: Theme.fontSizeLarge
                            color: Theme.primaryColor
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Theme.paddingMedium
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                source: page.cur ? Util.icon(page.cur.code, page.cur.isDay) : ""
                                width: Theme.itemSizeHuge * 0.8; height: width
                                sourceSize.width: width; sourceSize.height: height
                            }
                            Label {
                                id: bigTemp
                                anchors.verticalCenter: parent.verticalCenter
                                text: page.cur ? Math.round(page.cur.temp) : ""
                                font.pixelSize: Theme.fontSizeHuge * 2
                                font.family: Theme.fontFamilyHeading
                                color: Theme.highlightColor
                            }
                            Label {
                                anchors.top: bigTemp.top
                                anchors.topMargin: bigTemp.height * 0.18
                                text: page.hasData ? page.d.units.temp : ""
                                font.pixelSize: Theme.fontSizeLarge
                                color: Theme.highlightColor
                            }
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: page.cur ? qsTr("Feels like %1").arg(Util.deg(page.cur.feels)) : ""
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.primaryColor
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: page.today !== null
                            text: page.today ? qsTr("Night %1 · Day %2").arg(Util.deg(page.today.min)).arg(Util.deg(page.today.max)) : ""
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.secondaryColor
                        }
                    }
                }

                // ----- official warnings -----
                Column {
                    width: parent.width
                    spacing: Theme.paddingMedium
                    visible: page.alerts.length > 0
                    Repeater {
                        id: alertRepeater
                        model: page.alerts.length
                        delegate: BackgroundItem {
                            id: alertCard
                            readonly property var a: page.alerts[index]
                            readonly property bool sel: page.stop === "alert" + index && keyScope.activeFocus
                            x: Theme.horizontalPageMargin
                            width: col.width - 2 * x
                            height: alertRow.height + Theme.paddingLarge * 1.5
                            highlighted: down
                            onClicked: { page.stopIndex = page.stops.indexOf("alert" + index); page.activate() }
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.paddingLarge
                                color: Theme.rgba(Util.alertColor(alertCard.a.level), alertCard.sel ? 0.42 : 0.24)
                                border.width: alertCard.sel ? 3 : 0
                                border.color: Util.alertColor(alertCard.a.level)
                            }
                            Row {
                                id: alertRow
                                anchors { left: parent.left; right: parent.right; margins: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
                                spacing: Theme.paddingMedium
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    source: Util.image("alert-" + (alertCard.a.level || "yellow"))
                                    width: Theme.iconSizeSmall * 1.3; height: width
                                    sourceSize.width: width; sourceSize.height: height
                                }
                                Column {
                                    width: parent.width - x
                                    Label {
                                        width: parent.width
                                        text: alertCard.a.title
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        color: Theme.primaryColor
                                    }
                                    Label {
                                        width: parent.width
                                        text: Util.alertSpan(alertCard.a, page.d.offset)
                                        font.pixelSize: Theme.fontSizeExtraSmall
                                        truncationMode: TruncationMode.Fade
                                        color: Theme.secondaryColor
                                    }
                                }
                            }
                        }
                    }
                }

                // ----- hourly -----
                Rectangle {
                    id: hourBox
                    visible: page.hasData
                    x: Theme.paddingMedium
                    width: parent.width - 2 * x
                    height: hourHead.height + hourStrip.height + Theme.paddingMedium
                    radius: Theme.paddingLarge
                    color: Theme.rgba(Theme.primaryColor, 0.06)
                    border.width: page.stop === "hourly" && keyScope.activeFocus ? 2 : 0
                    border.color: Theme.highlightColor
                    Label {
                        id: hourHead
                        x: Theme.paddingLarge
                        height: Theme.itemSizeExtraSmall * 0.7
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("Next hours")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.highlightColor
                    }
                    HourStrip {
                        id: hourStrip
                        anchors { top: hourHead.bottom; left: parent.left; right: parent.right; margins: Theme.paddingSmall; topMargin: 0 }
                        hours: page.hours
                        focused: page.stop === "hourly" && keyScope.activeFocus
                        onPicked: { page.stopIndex = page.stops.indexOf("hourly"); page.activate() }
                    }
                }

                // ----- daily -----
                Rectangle {
                    id: dailyCard
                    visible: page.hasData
                    x: Theme.paddingMedium
                    width: parent.width - 2 * x
                    height: dailyHead.height + tabRow.height + dailyBox.height + Theme.paddingLarge
                    radius: Theme.paddingLarge
                    color: Theme.rgba(Theme.primaryColor, 0.06)
                    border.width: (page.stop === "daily" || page.stop === "tabs") && keyScope.activeFocus ? 2 : 0
                    border.color: Theme.highlightColor
                    Label {
                        id: dailyHead
                        x: Theme.paddingLarge
                        height: Theme.itemSizeExtraSmall * 0.7
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("Daily forecast")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.highlightColor
                    }
                    Row {
                        id: tabRow
                        anchors { top: dailyHead.bottom; left: parent.left; leftMargin: Theme.paddingLarge }
                        spacing: Theme.paddingSmall
                        height: Theme.itemSizeExtraSmall * 0.7
                        Repeater {
                            model: [{ id: "conditions", label: qsTr("Conditions") }, { id: "air", label: qsTr("Air quality") },
                                    { id: "wind", label: qsTr("Wind") }]
                            delegate: BackgroundItem {
                                readonly property bool on: page.tab === modelData.id
                                width: tabLbl.width + Theme.paddingLarge * 1.4
                                height: tabRow.height
                                onClicked: page.tab = modelData.id
                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: parent.on ? Theme.rgba(Theme.highlightBackgroundColor, 0.6) : "transparent"
                                    border.width: page.stop === "tabs" && parent.on && keyScope.activeFocus ? 2 : 0
                                    border.color: Theme.highlightColor
                                }
                                Label {
                                    id: tabLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.pixelSize: Theme.fontSizeExtraSmall
                                    color: parent.on ? Theme.highlightColor : Theme.secondaryColor
                                }
                            }
                        }
                    }
                    Item {
                        id: dailyBox
                        anchors { top: tabRow.bottom; topMargin: Theme.paddingSmall; left: parent.left; right: parent.right; margins: Theme.paddingSmall }
                        height: dayStrip.height
                        DayStrip {
                            id: dayStrip
                            width: parent.width
                            days: page.days
                            today: page.todayStr
                            tab: page.tab
                            aqiScale: page.hasData ? page.d.aqiScale : "eu"
                            windUnits: page.hasData ? page.d.units.wind : ""
                            focused: page.stop === "daily" && keyScope.activeFocus
                            onPicked: { page.stopIndex = page.stops.indexOf("daily"); page.activate() }
                        }
                    }
                }

                // ----- details -----
                Column {
                    id: detailsBox
                    visible: page.hasData && page.cur !== null
                    width: parent.width
                    spacing: Theme.paddingMedium
                    Label {
                        x: Theme.horizontalPageMargin
                        text: qsTr("Details")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.highlightColor
                    }
                    Grid {
                        id: grid
                        x: Theme.paddingMedium
                        width: parent.width - 2 * x
                        columns: 2
                        spacing: Theme.paddingMedium
                        readonly property real tileW: (width - spacing) / 2
                        readonly property var c: page.cur || ({})
                        readonly property var u: page.hasData ? page.d.units : ({})
                        readonly property var air: page.hasData ? page.d.air : null

                        Tile {
                            width: grid.tileW
                            label: qsTr("Wind")
                            value: Util.wind(grid.c.wind, grid.u.wind) + " " + Util.compass(grid.c.windDir)
                            note: qsTr("Gusts %1").arg(Util.wind(grid.c.gust, grid.u.wind))
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("Humidity")
                            value: grid.c.humidity !== undefined && grid.c.humidity !== null ? grid.c.humidity + "%" : "–"
                            note: qsTr("Dew point %1").arg(Util.deg(grid.c.dew))
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("Air quality")
                            value: grid.air && grid.air.aqi !== null && grid.air.aqi !== undefined
                                   ? Math.round(grid.air.aqi) + " · " + Util.aqiText(grid.air.aqi, page.d.aqiScale) : "–"
                            accent: grid.air && grid.air.aqi !== null && grid.air.aqi !== undefined ? Util.aqiColor(grid.air.aqi, page.d.aqiScale) : Theme.primaryColor
                            note: grid.air ? qsTr("PM2.5 %1 · PM10 %2").arg(Util.num(grid.air.pm25)).arg(Util.num(grid.air.pm10)) : ""
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("UV index")
                            value: page.today ? Util.num(page.today.uv) + " · " + Util.uvText(page.today.uv) : "–"
                            note: qsTr("Highest today")
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("Sunrise · sunset")
                            value: page.today ? Util.time(page.today.sunrise) + " – " + Util.time(page.today.sunset) : "–"
                            valueSize: Theme.fontSizeSmall
                            note: page.today && page.today.daylight ? qsTr("Daylight %1").arg(Util.duration(page.today.daylight)) : ""
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("Rain today")
                            value: page.today ? Util.precip(page.today.precip, grid.u.precip) : "–"
                            note: page.today ? qsTr("Chance %1%").arg(page.today.pop) : ""
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("Pressure")
                            value: grid.c.pressure ? Math.round(grid.c.pressure) + " hPa" : "–"
                            note: qsTr("Cloud cover %1%").arg(grid.c.cloud !== undefined && grid.c.cloud !== null ? grid.c.cloud : "–")
                        }
                        Tile {
                            width: grid.tileW
                            label: qsTr("Visibility")
                            value: Util.visibility(grid.c.visibility)
                            note: page.hasData && page.d.tzAbbr ? qsTr("Local time %1 %2").arg(Util.time(page.nowStr)).arg(page.d.tzAbbr) : ""
                        }
                    }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeTiny
                        color: Theme.secondaryColor
                        text: qsTr("Weather data by Open-Meteo.com") + (page.hasData && page.d.alertSource
                              ? " · " + qsTr("warnings: %1").arg(page.d.alertSource) + (page.d.alertsError ? " (" + page.d.alertsError + ")" : "") : "")
                    }
                }
            }
        }

        BusyIndicator {
            anchors.centerIn: parent
            size: BusyIndicatorSize.Large
            running: !page.hasData && (Store.loading || Store.locating || !Store.ready)
        }
        Label {
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.horizontalPageMargin
            visible: !page.hasData && !Store.loading && !Store.locating && Store.error.length > 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: Store.error + "\n\n" + qsTr("Press 5 to try again")
            color: Theme.secondaryHighlightColor
            font.pixelSize: Theme.fontSizeMedium
        }
    }

    Toast { id: toast }
}
