import QtQuick 2.0
import QtPositioning 5.2

// Loaded by Store.qml through a Loader: a phone without QtPositioning just has no "My position".
Item {
    id: gps
    property var _ok: null
    property var _fail: null

    function fix(ok, fail) {
        _ok = ok; _fail = fail
        if (!src.valid) { _done(false, qsTr("Location services are not available")); return }
        src.active = true
        src.update()
        timeout.restart()
        // a recent fix is good enough
        var p = src.position
        if (p && p.latitudeValid && p.longitudeValid && p.timestamp
                && (Date.now() - p.timestamp.getTime()) < 10 * 60 * 1000)
            _done(true, p.coordinate)
    }
    function _done(good, v) {
        timeout.stop()
        src.active = false
        var ok = _ok, fail = _fail
        _ok = null; _fail = null
        if (good) { if (ok) ok(v.latitude, v.longitude) }
        else if (fail) fail(v)
    }

    PositionSource {
        id: src
        active: false
        updateInterval: 1000
        preferredPositioningMethods: PositionSource.AllPositioningMethods
        onPositionChanged: {
            var p = position
            if (gps._ok && p.latitudeValid && p.longitudeValid) gps._done(true, p.coordinate)
        }
        onSourceErrorChanged: {
            if (gps._ok && sourceError !== PositionSource.NoError)
                gps._done(false, sourceError === PositionSource.AccessError
                          ? qsTr("Location is switched off or not allowed for Weather8020")
                          : qsTr("Could not get your position"))
        }
    }
    Timer {
        id: timeout
        interval: 60000
        onTriggered: if (gps._ok) gps._done(false, qsTr("No position found — try outdoors, or add a place by name"))
    }
}
