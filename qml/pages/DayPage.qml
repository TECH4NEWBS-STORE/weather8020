import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

// One day: summary on top, then hour by hour. 4 / 6 = previous / next day.
ListPage {
    id: page
    t9Enabled: false
    showThumbs: true

    property string date: ""
    property string hourT: ""
    readonly property var d: Store.weather
    readonly property string nowStr: d ? Util.placeNow(d.offset, Store.now) : ""
    readonly property var day: {
        if (!d) return null
        for (var i = 0; i < d.daily.length; i++) if (d.daily[i].date === date) return d.daily[i]
        return null
    }

    title: date ? Util.dayLong(date, nowStr) + " · " + Util.dateShort(date) : ""
    description: (Store.current ? Store.current.name + " · " : "") + qsTr("4/6 other days")
    emptyText: qsTr("No hourly forecast for this day")

    function build() {
        items.clear()
        if (!d) return
        var u = d.units, sel = 0, nowKey = nowStr.substring(0, 13)
        for (var i = 0; i < d.hourly.length; i++) {
            var h = d.hourly[i]
            if (h.t.substring(0, 10) !== date) continue
            if (h.t.substring(0, 13) < nowKey && date === nowStr.substring(0, 10)) continue   // past hours of today
            var bits = []
            if (h.pop >= 5 || h.precip > 0) bits.push(qsTr("Rain %1%").arg(h.pop) + (h.precip > 0 ? " " + Util.precip(h.precip, u.precip) : ""))
            bits.push(qsTr("Wind %1 %2").arg(Math.round(h.wind)).arg(Util.compass(h.windDir)))
            bits.push(qsTr("Feels %1").arg(Util.deg(h.feels)))
            if (h.uv >= 3) bits.push(qsTr("UV %1").arg(Math.round(h.uv)))
            if (h.aqi !== null && h.aqi !== undefined) bits.push(qsTr("Air %1").arg(Math.round(h.aqi)))
            addRow({ kind: "hour", itemId: h.t, title: Util.hour(h.t) + " · " + Util.codeText(h.code),
                     subtitle: bits.join(" · "),
                     art: Util.icon(h.code, h.isDay), chip: Util.deg(h.temp) })
            if (hourT && h.t.substring(0, 13) === hourT.substring(0, 13)) sel = items.count - 1
        }
        list.currentIndex = sel
        list.positionViewAtIndex(sel, ListView.Center)
    }
    Component.onCompleted: build()
    Connections { target: Store; onDataUpdated: page.build() }

    function otherDay(delta) {
        if (!d) return
        for (var i = 0; i < d.daily.length; i++) {
            if (d.daily[i].date === date) {
                var j = i + delta
                if (j < 0 || j >= d.daily.length || d.daily[j].date < nowStr.substring(0, 10)) return
                hourT = ""
                date = d.daily[j].date
                build()
                return
            }
        }
    }
    onDigitPressed: { if (digit === 4) otherDay(-1); else if (digit === 6) otherDay(1) }
    onActivated: { }

    banner: Component {
        Item {
            width: page.width
            implicitHeight: page.day ? sumCol.height + Theme.paddingLarge : 0
            visible: page.day !== null
            Column {
                id: sumCol
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                y: Theme.paddingMedium
                spacing: Theme.paddingSmall
                Row {
                    spacing: Theme.paddingLarge
                    width: parent.width
                    Image {
                        source: page.day ? Util.icon(page.day.code, true) : ""
                        width: Theme.itemSizeLarge; height: width
                        sourceSize.width: width; sourceSize.height: height
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x
                        Label {
                            width: parent.width
                            text: page.day ? Util.codeText(page.day.code) : ""
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.highlightColor
                            truncationMode: TruncationMode.Fade
                        }
                        Label {
                            text: page.day ? qsTr("Day %1 · Night %2").arg(Util.deg(page.day.max)).arg(Util.deg(page.day.min)) : ""
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.primaryColor
                        }
                        Label {
                            text: page.day ? qsTr("Feels %1 / %2").arg(Util.deg(page.day.feelsMax)).arg(Util.deg(page.day.feelsMin)) : ""
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                        }
                    }
                }
                Grid {
                    columns: 2
                    width: parent.width
                    rowSpacing: 2
                    readonly property real cw: width / 2
                    readonly property var u: page.d ? page.d.units : ({})
                    Label { width: parent.cw; font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.secondaryHighlightColor; truncationMode: TruncationMode.Fade
                            text: page.day ? qsTr("Rain %1 %2%").arg(Util.precip(page.day.precip, parent.u.precip)).arg(page.day.pop) : "" }
                    Label { width: parent.cw; font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.secondaryHighlightColor; truncationMode: TruncationMode.Fade
                            text: page.day ? qsTr("Wind %1, gust %2").arg(Math.round(page.day.wind)).arg(Math.round(page.day.gust)) : "" }
                    Label { width: parent.cw; font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.secondaryHighlightColor; truncationMode: TruncationMode.Fade
                            text: page.day ? qsTr("Sun %1–%2").arg(Util.time(page.day.sunrise)).arg(Util.time(page.day.sunset)) : "" }
                    Label { width: parent.cw; font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.secondaryHighlightColor; truncationMode: TruncationMode.Fade
                            text: page.day ? qsTr("UV %1 %2").arg(Util.num(page.day.uv)).arg(Util.uvText(page.day.uv)) : "" }
                    Label { width: parent.cw; font.pixelSize: Theme.fontSizeExtraSmall; truncationMode: TruncationMode.Fade
                            visible: page.day && page.day.aqi !== null && page.day.aqi !== undefined
                            color: visible ? Util.aqiColor(page.day.aqi, page.d.aqiScale) : Theme.secondaryColor
                            text: visible ? qsTr("Air %1 %2").arg(Math.round(page.day.aqi)).arg(Util.aqiText(page.day.aqi, page.d.aqiScale)) : "" }
                    Label { width: parent.cw; font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.secondaryHighlightColor; truncationMode: TruncationMode.Fade
                            visible: page.day && page.day.snow > 0
                            text: visible ? qsTr("Snow %1 cm").arg(Util.num(page.day.snow, 1)) : "" }
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.rgba(Theme.highlightColor, 0.3) }
        }
    }
}
