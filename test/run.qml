import QtQuick 2.0
import QtTest 1.0
import "app/components"

Item {
    id: root
    width: 480; height: 640

    Loader { id: appLoader; anchors.fill: parent; active: false; source: "app/harbour-weather8020.qml" }
    Loader { id: coverLoader; active: false; x: 0; y: 0; width: 234; height: 374; source: "app/cover/CoverPage.qml" }

    TestCase {
        id: tc
        name: "flow"
        when: windowShown

        property int shot: 0
        function tv(fn, t) { var e = 0; t = t || 5000; while (!fn() && e < t) { wait(100); e += 100 } verify(fn(), "timed out") }
        function snap(name) {
            wait(500)
            var done = false
            root.grabToImage(function (r) { r.saveToFile("/out/" + (++tc.shot < 10 ? "0" : "") + tc.shot + "-" + name + ".png"); done = true })
            tv(function () { return done }, 5000)
        }
        function ps() { return appLoader.item.pageStack }
        function cur() { return ps().currentPage }
        function log(msg) { console.warn("### " + msg + " | depth=" + ps().depth + " title=" + (cur().title || "?") + " rows=" + (cur().items ? cur().items.count : "-")) }
        function type(s) { for (var i = 0; i < s.length; i++) keyClick(s.charAt(i)) }
        function waitData() { tv(function () { return !Store.loading && Store.weather !== null && Store.weather !== undefined }, 60000); wait(800) }
        function addPlace(q) {
            keyClick(Qt.Key_0); wait(300)               // menu
            cur().list.currentIndex = 2; keyClick(Qt.Key_Return); wait(400)   // Add a place
            log("search"); type(q); wait(300)
            keyClick(Qt.Key_Enter)
            tv(function () { return cur().items && cur().items.count > 0 && !cur().loading }, 30000)
            wait(300); snap("search-" + q)
            keyClick(Qt.Key_Return); wait(300)
            waitData()
        }

        function test_flow() {
            appLoader.active = true
            tv(function () { return appLoader.status === Loader.Ready && ps().depth === 1 }, 5000)
            tv(function () { return Store.ready }, 10000)
            wait(1000)
            log("welcome"); snap("welcome")

            // welcome: Down to "Search for a place", OK
            keyClick(Qt.Key_Down); keyClick(Qt.Key_Return); wait(400)
            log("search"); type("Dublin"); wait(300); keyClick(Qt.Key_Enter)
            tv(function () { return cur().items.count > 0 && !cur().loading }, 30000)
            wait(300); snap("search-dublin")
            keyClick(Qt.Key_Return); wait(300)
            waitData(); log("main"); snap("main-top")
            console.warn("### stops=" + JSON.stringify(cur().stops) + " hours=" + cur().hours.length + " days=" + cur().days.length)

            var main = cur()
            var nAlerts = main.alerts.length
            for (var i = 0; i < nAlerts; i++) keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Down); wait(300); snap("main-hourly")
            keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); wait(200); snap("main-hourly-moved")
            keyClick(Qt.Key_Down); wait(300); snap("main-tabs")
            keyClick(Qt.Key_Down); wait(300); snap("main-daily")
            keyClick(Qt.Key_Up); keyClick(Qt.Key_Right); wait(300); snap("main-air")
            keyClick(Qt.Key_Right); wait(300); snap("main-wind")
            keyClick(Qt.Key_Right); keyClick(Qt.Key_Down); keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); wait(200)
            keyClick(Qt.Key_Down); wait(400); snap("main-details")
            keyClick(Qt.Key_Up); keyClick(Qt.Key_Return); wait(600); log("day"); snap("day")
            keyClick(Qt.Key_6); wait(300); log("next day"); snap("day-next")
            keyClick(Qt.Key_Left); wait(500); log("back")
            keyClick(Qt.Key_1); wait(300)

            // second place, likely to carry a warning somewhere in Europe
            addPlace("Amberg"); log("main amberg"); snap("main-amberg")
            console.warn("### amberg alerts=" + JSON.stringify(Store.weather.alerts.map(function (a) { return a.title })) + " src=" + Store.weather.alertSource)
            if (Store.weather.alerts.length > 0) {
                keyClick(Qt.Key_Down); wait(300); snap("main-alert-focused")
                keyClick(Qt.Key_Return); wait(300)
                tv(function () { return !cur().loading }, 20000); wait(300); log("alert"); snap("alert")
                keyClick(Qt.Key_Left); wait(500)
            }

            keyClick(Qt.Key_NumberSign); wait(500); waitData(); log("switched"); snap("main-switched")
            keyClick(Qt.Key_3); wait(400); log("places"); snap("places")
            keyClick(Qt.Key_Left); wait(500)

            // settings: °F
            keyClick(Qt.Key_0); wait(300); cur().list.currentIndex = 4; keyClick(Qt.Key_Return); wait(400)
            log("settings"); snap("settings")
            keyClick(Qt.Key_Right); wait(200); keyClick(Qt.Key_Down); keyClick(Qt.Key_Right); wait(200); snap("settings-changed")
            ps().pop(); wait(300)
            waitData(); wait(500); log("main F"); snap("main-fahrenheit")
            console.warn("### units=" + JSON.stringify(Store.weather.units) + " settings=" + JSON.stringify(Store.settings))

            appLoader.item.visible = false
            coverLoader.active = true; wait(800); snap("cover")
        }
    }
}
