import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components"

// Full text of an official warning. Up/Down scroll, Left or Back return.
Page {
    id: page
    allowedOrientations: Orientation.Portrait
    focus: true

    property var alert: ({})
    property int offset: 0
    property var detail: null
    property bool loading: false

    Component.onCompleted: {
        if (alert.detailUrl && !alert.desc) {
            loading = true
            Store.call("alert_detail", [alert.detailUrl], function (r) { page.loading = false; page.detail = r },
                       function (e) { page.loading = false; page.detail = { desc: qsTr("Could not load the full text: %1").arg(e) } })
        }
    }
    onStatusChanged: if (status === PageStatus.Active) page.forceActiveFocus()

    function goBack() { if (!backTimer.running) backTimer.start() }
    Timer { id: backTimer; interval: 200
            onTriggered: if (page.status === PageStatus.Active && pageStack.currentPage === page) pageStack.pop() }
    function scroll(dy) {
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + dy))
    }
    Keys.onPressed: {
        var k = event.key
        if (k === Qt.Key_Down) scroll(Theme.itemSizeSmall)
        else if (k === Qt.Key_Up) scroll(-Theme.itemSizeSmall)
        else if (k === Qt.Key_NumberSign || k === Qt.Key_PageDown) scroll(flick.height * 0.8)
        else if (k === Qt.Key_Asterisk || k === Qt.Key_PageUp) scroll(-flick.height * 0.8)
        else if (k === Qt.Key_1) flick.contentY = 0
        else return
        event.accepted = true
    }
    Keys.onReleased: {
        var k = event.key
        if (!event.isAutoRepeat && (k === Qt.Key_Left || k === Qt.Key_Escape || k === Qt.Key_Back || k === Qt.Key_Backspace)) {
            event.accepted = true
            goBack()
        }
    }

    CompactHeader {
        id: header
        title: qsTr("Weather warning")
        description: alert.source || ""
        busy: page.loading
    }

    SilicaFlickable {
        id: flick
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        contentHeight: col.height + Theme.paddingLarge * 2
        clip: true
        VerticalScrollDecorator {}

        Column {
            id: col
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            y: Theme.paddingLarge
            spacing: Theme.paddingMedium

            Row {
                width: parent.width
                spacing: Theme.paddingMedium
                Image {
                    source: Util.image("alert-" + (alert.level || "yellow"))
                    width: Theme.iconSizeMedium; height: width
                    sourceSize.width: width; sourceSize.height: height
                }
                Label {
                    width: parent.width - x
                    anchors.verticalCenter: parent.verticalCenter
                    text: alert.title || ""
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    color: Util.alertColor(alert.level)
                }
            }
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                text: Util.alertSpan(alert, page.offset)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.highlightColor
            }
            Label {
                width: parent.width
                visible: text.length > 0
                wrapMode: Text.Wrap
                text: alert.area ? qsTr("Area: %1").arg(alert.area) : ""
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
            Label {
                width: parent.width
                visible: text.length > 0
                wrapMode: Text.Wrap
                text: page.detail && page.detail.headline ? page.detail.headline : ""
                font.pixelSize: Theme.fontSizeMedium
                font.bold: true
                color: Theme.primaryColor
            }
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                text: alert.desc || (page.detail ? page.detail.desc : "") || (page.loading ? qsTr("Loading…") : "")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primaryColor
            }
            Label {
                width: parent.width
                visible: text.length > 0
                wrapMode: Text.Wrap
                text: alert.instruction || (page.detail ? page.detail.instruction : "") || ""
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
            }
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                text: [alert.sender || (page.detail ? page.detail.sender : ""), alert.source].filter(function (s) { return !!s }).join(" · ")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }
    }
}
