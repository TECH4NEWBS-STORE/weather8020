import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

CoverBackground {
    readonly property var d: Store.weather
    readonly property bool has: d !== null && d !== undefined && d.current !== undefined
    readonly property var today: {
        if (!has) return null
        var t = Util.placeNow(d.offset, Store.now).substring(0, 10)
        for (var i = 0; i < d.daily.length; i++) if (d.daily[i].date === t) return d.daily[i]
        return null
    }

    Column {
        anchors { left: parent.left; right: parent.right; margins: Theme.paddingLarge; verticalCenter: parent.verticalCenter; verticalCenterOffset: -Theme.paddingLarge * 1.5 }
        spacing: 0
        Label {
            width: parent.width
            text: Store.current ? Store.current.name : "Weather8020"
            color: Theme.highlightColor
            font.pixelSize: Theme.fontSizeSmall
            truncationMode: TruncationMode.Fade
            horizontalAlignment: Text.AlignHCenter
        }
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: has
            source: has ? Util.icon(d.current.code, d.current.isDay) : ""
            width: Theme.iconSizeLarge !== undefined ? Theme.iconSizeLarge : 96; height: width
            sourceSize.width: width; sourceSize.height: height
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: has ? Util.deg(d.current.temp) : ""
            font.pixelSize: Theme.fontSizeHuge
            color: Theme.primaryColor
        }
        Label {
            width: parent.width
            text: has ? Util.codeText(d.current.code) : qsTr("Weather")
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
            truncationMode: TruncationMode.Fade
            horizontalAlignment: Text.AlignHCenter
        }
        Label {
            width: parent.width
            visible: today !== null
            text: today ? Util.deg(today.min) + " / " + Util.deg(today.max) : ""
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
            horizontalAlignment: Text.AlignHCenter
        }
        Label {
            width: parent.width
            visible: has && d.alerts && d.alerts.length > 0
            text: visible ? "⚠ " + d.alerts[0].title : ""
            color: visible ? Util.alertColor(d.alerts[0].level) : Theme.secondaryColor
            font.pixelSize: Theme.fontSizeTiny
            truncationMode: TruncationMode.Fade
            horizontalAlignment: Text.AlignHCenter
        }
    }
    CoverActionList {
        enabled: Store.current !== null
        CoverAction {
            iconSource: "image://theme/icon-cover-refresh"
            onTriggered: Store.refresh(true)
        }
    }
}
