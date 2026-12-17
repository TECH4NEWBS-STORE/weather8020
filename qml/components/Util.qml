pragma Singleton
import QtQuick 2.0

// Weather codes, units, time handling. Forecast times are local to the *place*
// ("2026-12-16T14:00"); they are turned into Date objects only for formatting.
QtObject {
    id: util

    // WMO weather interpretation codes (Open-Meteo) -> icon + words
    function codeText(c) {
        var t = {
            0: qsTr("Clear sky"), 1: qsTr("Mainly clear"), 2: qsTr("Partly cloudy"), 3: qsTr("Overcast"),
            45: qsTr("Fog"), 48: qsTr("Freezing fog"),
            51: qsTr("Light drizzle"), 53: qsTr("Drizzle"), 55: qsTr("Heavy drizzle"),
            56: qsTr("Freezing drizzle"), 57: qsTr("Freezing drizzle"),
            61: qsTr("Light rain"), 63: qsTr("Rain"), 65: qsTr("Heavy rain"),
            66: qsTr("Freezing rain"), 67: qsTr("Heavy freezing rain"),
            71: qsTr("Light snow"), 73: qsTr("Snow"), 75: qsTr("Heavy snow"), 77: qsTr("Snow grains"),
            80: qsTr("Light showers"), 81: qsTr("Showers"), 82: qsTr("Violent showers"),
            85: qsTr("Snow showers"), 86: qsTr("Heavy snow showers"),
            95: qsTr("Thunderstorm"), 96: qsTr("Thunderstorm, hail"), 99: qsTr("Thunderstorm, heavy hail")
        }
        return t[c] !== undefined ? t[c] : qsTr("Unknown")
    }
    function iconName(c, isDay) {
        var dn = isDay === false ? "-night" : "-day"
        if (c === 0) return "clear" + dn
        if (c === 1) return "mostly" + dn
        if (c === 2) return "partly" + dn
        if (c === 3) return "overcast"
        if (c === 45 || c === 48) return "fog"
        if (c >= 51 && c <= 55) return "drizzle"
        if (c === 56 || c === 57 || c === 66 || c === 67) return "sleet"
        if (c === 61 || c === 63) return "rain"
        if (c === 65) return "heavy-rain"
        if (c >= 71 && c <= 77) return "snow"
        if (c === 80 || c === 81) return "showers" + dn
        if (c === 82) return "heavy-rain"
        if (c === 85 || c === 86) return "snow-showers" + dn
        if (c >= 95) return "thunder"
        return "cloudy"
    }
    function icon(c, isDay) { return Qt.resolvedUrl("../images/weather/" + iconName(c, isDay) + ".png") }
    function image(name) { return Qt.resolvedUrl("../images/" + name + ".png") }

    // ----- numbers -----
    function deg(v) { return (v === null || v === undefined) ? "–" : Math.round(v) + "°" }
    function num(v, digits) {
        if (v === null || v === undefined) return "–"
        var p = Math.pow(10, digits || 0)
        return String(Math.round(v * p) / p)
    }
    function wind(v, units) { return (v === null || v === undefined) ? "–" : Math.round(v) + " " + (units || "") }
    function precip(v, units) {
        if (!v) return "0 " + (units || "mm")
        return (units === "inch" ? num(v, 2) : num(v, 1)) + " " + (units || "mm")
    }
    function compass(dirDeg) {
        if (dirDeg === null || dirDeg === undefined) return ""
        var n = [qsTr("N"), qsTr("NE"), qsTr("E"), qsTr("SE"), qsTr("S"), qsTr("SW"), qsTr("W"), qsTr("NW")]
        return n[Math.round(((dirDeg % 360) + 360) % 360 / 45) % 8]
    }
    function uvText(v) {
        if (v === null || v === undefined) return ""
        if (v < 3) return qsTr("Low")
        if (v < 6) return qsTr("Moderate")
        if (v < 8) return qsTr("High")
        if (v < 11) return qsTr("Very high")
        return qsTr("Extreme")
    }
    function visibility(m) {
        if (m === null || m === undefined) return "–"
        return m >= 10000 ? Math.round(m / 1000) + " km" : (Math.round(m / 100) / 10) + " km"
    }

    // ----- air quality -----
    function aqiText(v, scale) {
        if (v === null || v === undefined) return ""
        if (scale === "us") {
            if (v <= 50) return qsTr("Good")
            if (v <= 100) return qsTr("Moderate")
            if (v <= 150) return qsTr("Unhealthy for some")
            if (v <= 200) return qsTr("Unhealthy")
            if (v <= 300) return qsTr("Very unhealthy")
            return qsTr("Hazardous")
        }
        if (v <= 20) return qsTr("Good")
        if (v <= 40) return qsTr("Fair")
        if (v <= 60) return qsTr("Moderate")
        if (v <= 80) return qsTr("Poor")
        if (v <= 100) return qsTr("Very poor")
        return qsTr("Extremely poor")
    }
    function aqiColor(v, scale) {
        if (v === null || v === undefined) return "#808080"
        var steps = scale === "us" ? [50, 100, 150, 200, 300] : [20, 40, 60, 80, 100]
        var cols = ["#50c878", "#c8d23c", "#f0c020", "#f08c28", "#e0403c", "#a0386e"]
        for (var i = 0; i < steps.length; i++) if (v <= steps[i]) return cols[i]
        return cols[5]
    }

    // ----- warnings -----
    function alertColor(level) {
        return level === "red" ? "#e0403c" : level === "orange" ? "#f08c28" : "#e6c020"
    }

    function alertSpan(a, offset) {
        var s = a.start ? epochAtPlace(a.start, offset) : null
        var e = a.end ? epochAtPlace(a.end, offset) : null
        if (s && e) {
            if (s.toDateString() === e.toDateString()) return shortDay(s) + " " + time(s) + "–" + time(e)
            return shortDay(s) + " " + time(s) + " – " + shortDay(e) + " " + time(e)
        }
        if (e) return qsTr("Until %1").arg(shortDay(e) + " " + time(e))
        if (s) return qsTr("From %1").arg(shortDay(s) + " " + time(s))
        return a.area || ""
    }
    // Gusts strong enough to colour (about 70 km/h)
    function strongGust(v, units) {
        var lim = { "km/h": 70, "m/s": 19.5, "mp/h": 43, "mph": 43, "kn": 38 }[units] || 70
        return v >= lim
    }

    // ----- time -----
    // "YYYY-MM-DDTHH:MM" -> Date with the same wall-clock fields (for formatting only)
    function parse(s) {
        if (!s) return new Date(NaN)
        var m = /^(\d{4})-(\d\d)-(\d\d)(?:T(\d\d):(\d\d))?/.exec(s)
        if (!m) return new Date(NaN)
        return new Date(+m[1], +m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0))
    }
    function pad(n) { return n < 10 ? "0" + n : String(n) }
    // Current wall-clock time at the place, as "YYYY-MM-DDTHH:MM".
    function placeNow(offsetSec, nowMs) {
        var d = new Date((nowMs || Date.now()) + (offsetSec || 0) * 1000)
        return d.getUTCFullYear() + "-" + pad(d.getUTCMonth() + 1) + "-" + pad(d.getUTCDate())
               + "T" + pad(d.getUTCHours()) + ":" + pad(d.getUTCMinutes())
    }
    // Unix seconds -> Date with the place's wall-clock fields
    function epochAtPlace(t, offsetSec) {
        var d = new Date((t + (offsetSec || 0)) * 1000)
        return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), d.getUTCHours(), d.getUTCMinutes())
    }

    property string clock: "auto"      // auto | 24 | 12 (set from Store)
    function timeFormat() {
        if (clock === "24") return "HH:mm"
        if (clock === "12") return "h:mm AP"
        var f = Qt.locale().timeFormat(Locale.ShortFormat)
        return f.indexOf("AP") >= 0 || f.indexOf("ap") >= 0 ? "h:mm AP" : "HH:mm"
    }
    function hour(s) {
        var d = parse(s)
        if (clock === "12" || (clock === "auto" && timeFormat() !== "HH:mm"))
            return Qt.formatTime(d, "h AP").replace(" ", " ")
        return Qt.formatTime(d, "HH:mm")
    }
    function time(dOrS) { return Qt.formatTime(typeof dOrS === "string" ? parse(dOrS) : dOrS, timeFormat()) }
    function dayShort(dateStr, todayStr) {
        if (todayStr && dateStr === todayStr.substring(0, 10)) return qsTr("Today")
        return Qt.locale().dayName(parse(dateStr).getDay(), Locale.ShortFormat)
    }
    function dayLong(dateStr, todayStr) {
        if (todayStr) {
            var t = parse(todayStr.substring(0, 10))
            var d = parse(dateStr)
            var diff = Math.round((d - t) / 86400000)
            if (diff === 0) return qsTr("Today")
            if (diff === 1) return qsTr("Tomorrow")
        }
        return Qt.locale().dayName(parse(dateStr).getDay(), Locale.LongFormat)
    }
    function dateShort(dateStr) { return Qt.formatDate(parse(dateStr), "d MMM") }
    function shortDay(d) { return Qt.locale().dayName(d.getDay(), Locale.ShortFormat) + " " + d.getDate() }
    function dateTime(d) { return Qt.formatDate(d, "ddd d MMM") + ", " + Qt.formatTime(d, timeFormat()) }
    function ago(sec) {
        var m = Math.floor((Date.now() / 1000 - sec) / 60)
        if (m < 1) return qsTr("just now")
        if (m < 60) return qsTr("%1 min ago").arg(m)
        var h = Math.floor(m / 60)
        if (h < 24) return qsTr("%1 h ago").arg(h)
        return qsTr("%1 d ago").arg(Math.floor(h / 24))
    }
    function duration(sec) {
        var h = Math.floor(sec / 3600), m = Math.round((sec % 3600) / 60)
        return h + " h " + m + " min"
    }
}
