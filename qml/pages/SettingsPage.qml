import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.Portrait

    onStatusChanged: if (status === PageStatus.Active && !_focused) { _focused = true; tempBtn.forceActiveFocus() }
    property bool _focused: false

    function ensureVisible(item) {
        var p = item.mapToItem(flick.contentItem, 0, 0)
        if (p.y < flick.contentY) flick.contentY = Math.max(0, p.y - Theme.paddingLarge)
        else if (p.y + item.height > flick.contentY + flick.height)
            flick.contentY = Math.min(flick.contentHeight - flick.height, p.y + item.height - flick.height + Theme.paddingLarge)
    }
    function step(list, cur, d) {
        var i = list.indexOf(cur)
        if (i < 0) i = 0
        return list[(i + d + list.length) % list.length]
    }
    function label(map, v) { var l = map[String(v)]; return l !== undefined ? l : String(v) }

    function goBack() { if (!backTimer.running) backTimer.start() }
    Timer { id: backTimer; interval: 200
            onTriggered: if (page.status === PageStatus.Active && pageStack.currentPage === page) pageStack.pop() }
    Keys.onPressed: {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back || event.key === Qt.Key_Backspace) { goBack(); event.accepted = true }
    }

    SilicaFlickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.height + Theme.paddingLarge
        VerticalScrollDecorator {}

        Column {
            id: col
            width: parent.width

            CompactHeader { title: qsTr("Settings"); description: qsTr("Up/Down move · Left/Right or OK change") }

            KeyButton {
                id: tempBtn
                text: qsTr("Temperature")
                value: "‹ " + page.label(({ celsius: "°C", fahrenheit: "°F" }), Store.settings.tempUnit) + " ›"
                
                onActivated: stepRight()
                onStepRight: Store.setSetting("tempUnit", page.step(["celsius", "fahrenheit"], Store.settings.tempUnit, 1))
                onStepLeft: Store.setSetting("tempUnit", page.step(["celsius", "fahrenheit"], Store.settings.tempUnit, -1))
                KeyNavigation.down: windBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(tempBtn)
            }
            KeyButton {
                id: windBtn
                text: qsTr("Wind speed")
                value: "‹ " + page.label(({ kmh: "km/h", ms: "m/s", mph: "mph", kn: qsTr("knots") }), Store.settings.windUnit) + " ›"
                
                onActivated: stepRight()
                onStepRight: Store.setSetting("windUnit", page.step(["kmh", "ms", "mph", "kn"], Store.settings.windUnit, 1))
                onStepLeft: Store.setSetting("windUnit", page.step(["kmh", "ms", "mph", "kn"], Store.settings.windUnit, -1))
                KeyNavigation.up: tempBtn; KeyNavigation.down: rainBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(windBtn)
            }
            KeyButton {
                id: rainBtn
                text: qsTr("Rain")
                value: "‹ " + page.label(({ mm: "mm", inch: qsTr("inches") }), Store.settings.precipUnit) + " ›"
                
                onActivated: stepRight()
                onStepRight: Store.setSetting("precipUnit", page.step(["mm", "inch"], Store.settings.precipUnit, 1))
                onStepLeft: Store.setSetting("precipUnit", page.step(["mm", "inch"], Store.settings.precipUnit, -1))
                KeyNavigation.up: windBtn; KeyNavigation.down: aqiBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(rainBtn)
            }
            KeyButton {
                id: aqiBtn
                text: qsTr("Air quality index")
                value: "‹ " + page.label(({ auto: qsTr("Auto"), eu: qsTr("European"), us: qsTr("US") }), Store.settings.aqi) + " ›"
                description: qsTr("Auto uses the US index in North America, the European one elsewhere")
                onActivated: stepRight()
                onStepRight: Store.setSetting("aqi", page.step(["auto", "eu", "us"], Store.settings.aqi, 1))
                onStepLeft: Store.setSetting("aqi", page.step(["auto", "eu", "us"], Store.settings.aqi, -1))
                KeyNavigation.up: rainBtn; KeyNavigation.down: alertBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(aqiBtn)
            }
            KeyButton {
                id: alertBtn
                text: qsTr("Official warnings")
                value: "‹ " + page.label(({ "true": qsTr("On"), "false": qsTr("Off") }), Store.settings.alerts) + " ›"
                description: qsTr("MeteoAlarm in Europe, National Weather Service in the US")
                onActivated: stepRight()
                onStepRight: Store.setSetting("alerts", page.step([true, false], Store.settings.alerts, 1))
                onStepLeft: Store.setSetting("alerts", page.step([true, false], Store.settings.alerts, -1))
                KeyNavigation.up: aqiBtn; KeyNavigation.down: clockBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(alertBtn)
            }
            KeyButton {
                id: clockBtn
                text: qsTr("Clock")
                value: "‹ " + page.label(({ auto: qsTr("Auto"), "24": qsTr("24-hour"), "12": qsTr("12-hour") }), Store.settings.clock) + " ›"
                
                onActivated: stepRight()
                onStepRight: Store.setSetting("clock", page.step(["auto", "24", "12"], Store.settings.clock, 1))
                onStepLeft: Store.setSetting("clock", page.step(["auto", "24", "12"], Store.settings.clock, -1))
                KeyNavigation.up: alertBtn; KeyNavigation.down: refreshBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(clockBtn)
            }
            KeyButton {
                id: refreshBtn
                text: qsTr("Update after")
                value: "‹ " + Store.settings.refreshMins + " min ›"
                description: qsTr("Fetches a new forecast when you open the app and it is older than this")
                onActivated: stepRight()
                onStepRight: Store.setSetting("refreshMins", page.step([15, 30, 60, 120, 240], Store.settings.refreshMins, 1))
                onStepLeft: Store.setSetting("refreshMins", page.step([15, 30, 60, 120, 240], Store.settings.refreshMins, -1))
                KeyNavigation.up: clockBtn; KeyNavigation.down: keyTestBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(refreshBtn)
            }
            KeyButton {
                id: keyTestBtn
                text: qsTr("Key tester")
                description: qsTr("Shows what each phone key sends — handy if a key doesn't work")
                onActivated: pageStack.push(Qt.resolvedUrl("KeyTestPage.qml"))
                KeyNavigation.up: refreshBtn; KeyNavigation.down: doneBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(keyTestBtn)
            }
            KeyButton {
                id: doneBtn
                text: qsTr("Done")
                onActivated: pageStack.pop()
                onStepLeft: pageStack.pop()
                KeyNavigation.up: keyTestBtn
                onActiveFocusChanged: if (activeFocus) page.ensureVisible(doneBtn)
            }

            Item { width: 1; height: Theme.paddingLarge }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: qsTr("Weather8020 %1 · made for the Commodore Callback 8020").arg(Store.version)
                      + "\n\n" + qsTr("Weather screen: Up/Down move between sections · Left/Right move along the hours and days, or switch the daily tabs · OK opens details · * and # previous / next place · 5 refresh · 3 places · 1 top · 0 or Options menu")
                      + "\n\n" + qsTr("Places saved in: %1 · backup copy: %2")
                            .arg((Store.storage.dirs || []).join(", ") || "?")
                            .arg(Store.backupOn ? qsTr("on") : qsTr("off"))
                      + "\n\n" + qsTr("Forecasts and air quality: Open-Meteo.com (CC BY 4.0). Warnings: MeteoAlarm (Europe) and the US National Weather Service. Place names: OpenStreetMap Nominatim.")
            }
        }
    }
}
