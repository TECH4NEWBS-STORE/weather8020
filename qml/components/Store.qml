pragma Singleton
import QtQuick 2.0

// App state + bridge to python/weather8020.py.
Item {
    id: store

    property bool ready: false
    property string problem: bridge.status === Loader.Error
        ? qsTr("Weather8020 needs PyOtherSide. Install it with: devel-su pkcon install pyotherside-qml-plugin-python3-qt5")
        : ""
    property string version: ""
    property var settings: ({ tempUnit: "celsius", windUnit: "kmh", precipUnit: "mm", aqi: "auto",
                              alerts: true, refreshMins: 30, current: "", clock: "auto" })
    property var locations: []
    property var cache: ({})            // location id -> last forecast
    property string currentId: settings.current || ""
    readonly property var current: locationById(currentId)
    readonly property var weather: cache[currentId] || null
    property bool loading: false
    property string error: ""
    property double now: Date.now()     // ticks every 30 s so "today" and the hourly strip move on

    // phone position
    readonly property bool gpsAvailable: gpsLoader.status === Loader.Ready
    property bool locating: false

    signal message(string text)
    signal dataUpdated()

    Loader { id: bridge; source: "PyBridge.qml" }
    Loader { id: gpsLoader; source: "Gps.qml" }
    Loader { id: backupLoader; source: "Backup.qml" }
    Loader { id: pathsLoader; source: "Paths.qml" }
    property var storage: ({})
    readonly property bool backupOn: backupLoader.status === Loader.Ready

    // Copy of places + settings in dconf (see Backup.qml).
    function _readBackup() {
        if (backupLoader.status !== Loader.Ready) return null
        try { var v = backupLoader.item.value; return v ? JSON.parse(v) : null } catch (e) { return null }
    }
    function _saveBackup() {
        if (backupLoader.status !== Loader.Ready || !_initDone) return
        backupLoader.item.value = JSON.stringify({ saved: Date.now() / 1000, locations: locations, settings: settings })
    }
    property bool _initDone: false
    function _py() { return bridge.status === Loader.Ready ? bridge.item : null }

    Timer {
        interval: 30000; repeat: true; running: Qt.application.state === Qt.ApplicationActive
        onTriggered: { store.now = Date.now(); store.refreshIfStale() }
    }
    Connections {
        target: Qt.application
        onStateChanged: if (Qt.application.state === Qt.ApplicationActive) { store.now = Date.now(); store.refreshIfStale() }
    }

    // Generic call: cb(result) on success, err(message) on failure.
    function call(name, args, cb, err) {
        var p = _py()
        if (!p || !ready) {
            var m = problem || qsTr("Still starting up, try again")
            if (err) err(m); else message(m)
            return
        }
        p.api(name, args, function (res) {
            if (res && res.ok) { if (cb) cb(res.result) }
            else { var e = res ? res.error : qsTr("Unknown error"); if (err) err(e); else message(e) }
        })
    }
    function _clone(o) { var n = {}; for (var k in o) n[k] = o[k]; return n }

    function _ready() {
        ready = true
        var dirs = []
        if (pathsLoader.status === Loader.Ready && pathsLoader.item.data) dirs.push(pathsLoader.item.data)
        call("init", [dirs, _readBackup()], function (r) {
            var s = _clone(settings)
            for (var k in r.settings) s[k] = r.settings[k]
            settings = s
            locations = r.locations
            cache = r.cache
            version = r.version
            storage = r.storage || {}
            console.log("weather8020: storage " + JSON.stringify(storage))
            _initDone = true
            _saveBackup()
            if (!locationById(currentId) && locations.length > 0) currentId = locations[0].id
            dataUpdated()
            refreshIfStale()
        })
    }
    onLocationsChanged: _saveBackup()
    onSettingsChanged: _saveBackup()
    function _pyError(tb) { console.log("python error: " + tb) }

    // ----- locations -----
    function locationById(id) {
        for (var i = 0; i < locations.length; i++) if (locations[i].id === id) return locations[i]
        return null
    }
    function placeLabel(p) {
        if (!p) return ""
        var parts = []
        if (p.region && p.region !== p.name) parts.push(p.region)
        if (p.country) parts.push(p.country)
        return parts.join(", ")
    }
    function select(id) {
        if (!locationById(id)) return
        currentId = id
        error = ""
        setSetting("current", id)
        dataUpdated()
        refreshIfStale()
    }
    function step(d) {
        if (locations.length < 2) return
        var i = 0
        for (var j = 0; j < locations.length; j++) if (locations[j].id === currentId) i = j
        select(locations[(i + d + locations.length) % locations.length].id)
    }
    function addPlace(place, cb) {
        call("add_location", [place], function (locs) {
            currentId = place.id
            var s = _clone(settings); s.current = place.id; settings = s
            locations = locs
            error = ""
            dataUpdated()
            refresh(true)
            if (cb) cb()
        })
    }
    function removeLocation(id, cb) {
        call("remove_location", [id], function (r) {
            var c = _clone(cache); delete c[id]; cache = c
            locations = r.locations
            currentId = r.current
            var s = _clone(settings); s.current = r.current; settings = s
            dataUpdated()
            refreshIfStale()
            if (cb) cb()
        })
    }
    function moveLocation(id, delta) { call("move_location", [id, delta], function (locs) { locations = locs }) }

    // ----- forecast -----
    function isStale(d) {
        if (!d) return true
        return Date.now() / 1000 - d.fetched > (settings.refreshMins || 30) * 60
    }
    function refreshIfStale() {
        if (ready && current && !loading && isStale(weather)) refresh(false)
    }
    property var _queued: null
    function refresh(force) {
        var loc = current
        if (!loc) return
        if (loading) { _queued = loc.id; return }
        if (loc.gps && gpsAvailable && force) { locate(true); return }
        loading = true
        error = ""
        call("forecast", [loc, !!force], function (d) {
            loading = false
            var c = _clone(cache); c[loc.id] = d; cache = c
            if (d.stale) error = d.error
            now = Date.now()
            dataUpdated()
            _next()
        }, function (e) {
            loading = false
            error = e
            _next()
        })
    }
    function _next() {
        if (_queued && _queued === currentId && isStale(weather)) { _queued = null; refresh(false) }
        _queued = null
    }

    // ----- phone position -----
    // silent: re-locating the saved "My position" during a refresh
    function locate(silent) {
        if (!gpsAvailable) { message(qsTr("Location services are not available on this phone")); return }
        if (locating) return
        locating = true
        if (!silent) message(qsTr("Finding your position…"))
        gpsLoader.item.fix(function (lat, lon) {
            locating = false
            var old = locationById("gps")
            if (old && Math.abs(old.lat - lat) < 0.01 && Math.abs(old.lon - lon) < 0.01) {
                // hardly moved: keep the name, just fetch the weather
                if (currentId !== "gps") { currentId = "gps"; setSetting("current", "gps") }
                _forceForecast(old)
                return
            }
            call("reverse", [lat, lon], function (place) {
                place.id = "gps"
                place.gps = true
                addPlace(place)
            })
        }, function (why) {
            locating = false
            message(why)
            if (silent && current) _forceForecast(current)
        })
    }
    function _forceForecast(loc) {
        loading = true
        error = ""
        call("forecast", [loc, true], function (d) {
            loading = false
            var c = _clone(cache); c[loc.id] = d; cache = c
            if (d.stale) error = d.error
            now = Date.now()
            dataUpdated()
        }, function (e) { loading = false; error = e })
    }

    // ----- settings -----
    function setSetting(name, value) {
        var s = _clone(settings); s[name] = value; settings = s
        call("set_setting", [name, value], function () {
            if (["tempUnit", "windUnit", "precipUnit", "aqi", "alerts"].indexOf(name) >= 0) refresh(true)
        }, function () {})
    }
}
