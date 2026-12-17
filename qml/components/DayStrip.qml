import QtQuick 2.0
import Sailfish.Silica 1.0
import "."

// Daily forecast columns with three views, like a weather widget:
//   conditions: icon, high/low temperature graph, chance of rain
//   air:        worst air-quality index of the day
//   wind:       strongest wind, its direction and gusts
ListView {
    id: strip
    property var days: []
    property string today: ""
    property string tab: "conditions"
    property string aqiScale: "eu"
    property string windUnits: ""
    property bool focused: false
    property int cellWidth: Math.floor(width / 5)
    signal picked(int index)

    // temperature range for the graph
    readonly property var range: {
        var lo = 1e9, hi = -1e9
        for (var i = 0; i < days.length; i++) {
            if (days[i].min !== null && days[i].min < lo) lo = days[i].min
            if (days[i].max !== null && days[i].max > hi) hi = days[i].max
        }
        if (hi <= lo) { hi = lo + 1 }
        return { lo: lo, hi: hi }
    }
    readonly property int graphHeight: Theme.itemSizeLarge * 1.6
    readonly property int headHeight: Theme.fontSizeExtraSmall * 2.6 + Theme.iconSizeMedium + Theme.paddingSmall

    orientation: ListView.Horizontal
    height: headHeight + graphHeight + Theme.fontSizeSmall * 1.6
    clip: true
    model: days.length
    boundsBehavior: Flickable.StopAtBounds
    highlightMoveDuration: 80
    highlightRangeMode: ListView.ApplyRange
    preferredHighlightBegin: cellWidth
    preferredHighlightEnd: width - cellWidth
    highlight: Rectangle {
        radius: Theme.paddingMedium
        color: Theme.highlightBackgroundColor
        opacity: strip.focused ? 0.45 : 0
    }

    function yFor(v) {
        var top = Theme.fontSizeSmall * 1.3, bottom = graphHeight - Theme.fontSizeSmall * 1.3
        return bottom - (v - range.lo) / (range.hi - range.lo) * (bottom - top)
    }

    delegate: BackgroundItem {
        id: cell
        readonly property var d: strip.days[index]
        readonly property bool sel: strip.focused && strip.currentIndex === index
        width: strip.cellWidth
        height: strip.height
        highlighted: down
        onClicked: { strip.currentIndex = index; strip.picked(index) }

        Column {
            id: head
            width: parent.width
            y: Theme.paddingSmall
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Util.dayShort(cell.d.date, strip.today)
                font.pixelSize: Theme.fontSizeExtraSmall
                font.bold: true
                color: cell.sel ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Util.dateShort(cell.d.date)
                font.pixelSize: Theme.fontSizeTiny
                color: cell.sel ? Theme.secondaryHighlightColor : Theme.secondaryColor
            }
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: Util.icon(cell.d.code, true)
                width: Theme.iconSizeMedium; height: width
                sourceSize.width: width; sourceSize.height: height
            }
        }

        // ----- conditions: temperature graph -----
        Item {
            id: graph
            visible: strip.tab === "conditions"
            y: strip.headHeight
            width: parent.width
            height: strip.graphHeight
            readonly property real cx: width / 2
            readonly property real yMax: strip.yFor(cell.d.max)
            readonly property real yMin: strip.yFor(cell.d.min)

            Canvas {
                id: canvas
                anchors.fill: parent
                property var prev: index > 0 ? strip.days[index - 1] : null
                property var next: index < strip.days.length - 1 ? strip.days[index + 1] : null
                onPrevChanged: requestPaint()
                onNextChanged: requestPaint()
                Connections { target: strip; onRangeChanged: canvas.requestPaint(); onTabChanged: canvas.requestPaint() }
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var w = width, cx = w / 2
                    function line(key, col) {
                        var y = strip.yFor(cell.d[key])
                        ctx.strokeStyle = col
                        ctx.lineWidth = Math.max(2, Theme.paddingSmall / 2)
                        ctx.beginPath()
                        if (prev) ctx.moveTo(0, (strip.yFor(prev[key]) + y) / 2); else ctx.moveTo(cx, y)
                        ctx.lineTo(cx, y)
                        if (next) ctx.lineTo(w, (strip.yFor(next[key]) + y) / 2)
                        ctx.stroke()
                        ctx.fillStyle = col
                        ctx.beginPath()
                        ctx.arc(cx, y, Theme.paddingSmall, 0, Math.PI * 2)
                        ctx.fill()
                    }
                    line("max", "#ffb84d")
                    line("min", "#7ab8ff")
                }
            }
            Label {
                x: graph.cx - width / 2
                y: graph.yMax - height - Theme.paddingSmall / 2
                text: Util.deg(cell.d.max)
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                color: cell.sel ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                x: graph.cx - width / 2
                y: graph.yMin + Theme.paddingSmall
                text: Util.deg(cell.d.min)
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }
        Label {
            visible: strip.tab === "conditions"
            anchors { horizontalCenter: parent.horizontalCenter; top: graph.bottom }
            text: cell.d.pop >= 5 ? cell.d.pop + "%" : " "
            font.pixelSize: Theme.fontSizeExtraSmall
            color: "#58acff"
        }

        // ----- air quality -----
        Column {
            visible: strip.tab === "air"
            y: strip.headHeight + Theme.paddingLarge
            width: parent.width
            spacing: Theme.paddingMedium
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(cell.width - Theme.paddingMedium, Theme.itemSizeSmall)
                height: width
                radius: width / 2
                color: cell.d.aqi !== null && cell.d.aqi !== undefined ? Util.aqiColor(cell.d.aqi, strip.aqiScale) : "transparent"
                border.width: cell.d.aqi === null || cell.d.aqi === undefined ? 1 : 0
                border.color: Theme.secondaryColor
                Label {
                    anchors.centerIn: parent
                    text: cell.d.aqi === null || cell.d.aqi === undefined ? "–" : Math.round(cell.d.aqi)
                    font.pixelSize: Theme.fontSizeMedium
                    font.bold: true
                    color: cell.d.aqi === null || cell.d.aqi === undefined ? Theme.secondaryColor : "#1a1a1a"
                }
            }
            Label {
                width: parent.width - Theme.paddingSmall
                anchors.horizontalCenter: parent.horizontalCenter
                horizontalAlignment: Text.AlignHCenter
                text: Util.aqiText(cell.d.aqi, strip.aqiScale)
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }
        }

        // ----- wind -----
        Column {
            visible: strip.tab === "wind"
            y: strip.headHeight + Theme.paddingLarge
            width: parent.width
            spacing: Theme.paddingSmall
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: Util.image("arrow")
                width: Theme.iconSizeMedium * 0.75; height: width
                sourceSize.width: width; sourceSize.height: height
                rotation: (cell.d.windDir || 0) + 180    // arrow shows where the wind blows to
                opacity: 0.85
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Util.compass(cell.d.windDir)
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Math.round(cell.d.wind)
                font.pixelSize: Theme.fontSizeMedium
                font.bold: true
                color: cell.sel ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: strip.windUnits
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("gust %1").arg(Math.round(cell.d.gust))
                font.pixelSize: Theme.fontSizeTiny
                color: Util.strongGust(cell.d.gust, strip.windUnits) ? "#f08c28" : Theme.secondaryColor
            }
        }
    }
}
