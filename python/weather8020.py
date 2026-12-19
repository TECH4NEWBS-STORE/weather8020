# Weather8020 backend: runs inside the app through PyOtherSide.
# Forecasts and air quality from Open-Meteo, place search (Open-Meteo geocoding),
# reverse geocoding (OpenStreetMap Nominatim) and official warnings from
# MeteoAlarm (Europe) or the US National Weather Service.
# Written for Python 3.5+ (no f-strings, no fromisoformat).

import gzip
import json
import os
import re
import threading
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

try:
    import pyotherside
except ImportError:  # allows testing outside the app
    class _Stub:
        @staticmethod
        def send(*args):
            print("send", *args)
    pyotherside = _Stub()

VERSION = "0.1.2"
UA = "Weather8020/%s (Sailfish OS; Commodore Callback 8020)" % VERSION
HOME = os.path.expanduser("~")
DATA_DIR = os.environ.get("WEATHER8020_DATA") or os.path.join(HOME, ".local/share/org.weather8020/harbour-weather8020")
CACHE_DIR = os.environ.get("WEATHER8020_CACHE") or os.path.join(HOME, ".cache/org.weather8020/harbour-weather8020")

DEFAULT_SETTINGS = {
    "tempUnit": "celsius",      # celsius | fahrenheit
    "windUnit": "kmh",          # kmh | ms | mph | kn
    "precipUnit": "mm",         # mm | inch
    "aqi": "auto",              # auto | eu | us
    "alerts": True,
    "refreshMins": 30,
    "current": "",              # id of the shown location
    "clock": "auto",            # auto | 24 | 12
}

FORECAST_DAYS = 10

_lock = threading.RLock()
_settings = dict(DEFAULT_SETTINGS)
_locations = []
_loaded = False


# ---------------------------------------------------------------- storage
# Places and settings are written to every folder in _dirs: the app's own
# folder and the one Qt reports for the app (normally the same). Each write is
# flushed to disk at once, so killing the app can't lose it. The QML side also
# keeps a copy in dconf and hands it back in init() if the files are gone.
_dirs = [DATA_DIR]
_storage = {"dirs": [], "source": "", "error": ""}


def _path(name):
    return os.path.join(_dirs[0], name)


def _read_json(path, default):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def _write_one(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)
    try:
        fd = os.open(os.path.dirname(path), os.O_RDONLY)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)
    except OSError:
        pass


def _write_json(path, data):
    with _lock:
        text = json.dumps(data, ensure_ascii=False)
    _write_one(path, text)


def _write_data(name, data):
    """Write a data file to every storage folder; fail only if none took it."""
    with _lock:
        text = json.dumps(data, ensure_ascii=False)
    err = None
    ok = 0
    for d in _dirs:
        try:
            _write_one(os.path.join(d, name), text)
            ok += 1
        except OSError as e:
            err = e
            pyotherside.send("log", "cannot save %s in %s: %s" % (name, d, e))
    if not ok and err is not None:
        _storage["error"] = str(err)
        raise err


def _cache_file(loc_id):
    safe = re.sub(r"[^A-Za-z0-9_.-]", "_", str(loc_id))
    return os.path.join(CACHE_DIR, "forecast-" + safe + ".json")


def _mtime(path):
    try:
        return os.path.getmtime(path)
    except OSError:
        return 0


def _load(extra_dirs=None, backup=None):
    """Read places/settings from the newest copy: any storage folder or the backup."""
    global _loaded, _locations
    if _loaded:
        return
    for d in extra_dirs or []:
        if d and os.path.abspath(d) not in [os.path.abspath(x) for x in _dirs]:
            _dirs.append(d)
    best, best_t, src = None, -1, ""
    for d in _dirs:
        locs = _read_json(os.path.join(d, "locations.json"), None)
        if isinstance(locs, list):
            t = _mtime(os.path.join(d, "locations.json"))
            if (len(locs) > 0, t) > (best is not None and len(best[0]) > 0, best_t):
                best = (locs, _read_json(os.path.join(d, "settings.json"), {}))
                best_t, src = t, d
    restore = False
    if isinstance(backup, dict) and isinstance(backup.get("locations"), list):
        bt = float(backup.get("saved") or 0)
        have = best is not None and len(best[0]) > 0
        if backup["locations"] and (not have or bt > best_t + 2):
            best = (backup["locations"], backup.get("settings") or {})
            src, restore = "backup", True
    if best is None:
        best = ([], _read_json(_path("settings.json"), {}))
    s = best[1] if isinstance(best[1], dict) else {}
    for k in DEFAULT_SETTINGS:
        if k in s:
            _settings[k] = s[k]
    _locations = best[0]
    _storage["dirs"] = list(_dirs)
    _storage["source"] = src
    _loaded = True
    if restore or (src and len(_dirs) > 1):
        # put the copy we used back in every folder, so they all agree again
        try:
            _save_locations()
            _save_settings()
        except OSError:
            pass


def _save_settings():
    _write_data("settings.json", _settings)


def _save_locations():
    _write_data("locations.json", _locations)


# ---------------------------------------------------------------- network
def _get(url, headers=None, timeout=20):
    h = {"User-Agent": UA, "Accept-Encoding": "gzip"}
    if headers:
        h.update(headers)
    req = urllib.request.Request(url, headers=h)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        data = r.read()
        if r.headers.get("Content-Encoding", "").lower() == "gzip":
            data = gzip.decompress(data)
    return data


def _get_json(url, headers=None, timeout=20):
    return json.loads(_get(url, headers, timeout).decode("utf-8"))


def _nice_error(e):
    s = str(e)
    if isinstance(e, urllib.error.HTTPError):
        return "Server error %d" % e.code
    if "timed out" in s or "Name or service not known" in s or "Temporary failure" in s \
            or "Network is unreachable" in s or "No address" in s:
        return "No connection"
    return s or e.__class__.__name__


# ---------------------------------------------------------------- places
def _place_from_geocoding(r):
    admins = [r.get(k) for k in ("admin1", "admin2", "admin3", "admin4") if r.get(k)]
    return {
        "id": "g%s" % r.get("id"),
        "name": r.get("name", ""),
        "region": r.get("admin1", ""),
        "admins": admins,
        "country": r.get("country", ""),
        "cc": (r.get("country_code") or "").upper(),
        "lat": round(float(r["latitude"]), 4),
        "lon": round(float(r["longitude"]), 4),
        "tz": r.get("timezone", ""),
        "pop": r.get("population") or 0,
    }


def search(query):
    q = (query or "").strip()
    if not q:
        return []
    # "lat, lon" typed directly
    m = re.match(r"^\s*(-?\d+(?:\.\d+)?)\s*[, ]\s*(-?\d+(?:\.\d+)?)\s*$", q)
    if m:
        return [reverse(float(m.group(1)), float(m.group(2)))]
    url = "https://geocoding-api.open-meteo.com/v1/search?" + urllib.parse.urlencode(
        {"name": q, "count": 20, "language": "en", "format": "json"})
    res = _get_json(url).get("results") or []
    return [_place_from_geocoding(r) for r in res]


def reverse(lat, lon):
    """Name for a coordinate (used for the phone's own position)."""
    place = {"id": "gps", "name": "", "region": "", "admins": [], "country": "", "cc": "",
             "lat": round(lat, 4), "lon": round(lon, 4), "tz": "", "pop": 0}
    try:
        url = "https://nominatim.openstreetmap.org/reverse?" + urllib.parse.urlencode(
            {"lat": lat, "lon": lon, "format": "jsonv2", "zoom": 12, "accept-language": "en"})
        r = _get_json(url, timeout=15)
        a = r.get("address") or {}
        name = (a.get("city") or a.get("town") or a.get("village") or a.get("suburb")
                or a.get("municipality") or a.get("hamlet") or r.get("name") or "")
        admins = []
        for k in ("state", "region", "county", "state_district", "city_district", "municipality", "city"):
            if a.get(k) and a[k] not in admins:
                admins.append(a[k])
        place.update({"name": name, "region": a.get("state") or a.get("region") or a.get("county") or "",
                      "admins": admins, "country": a.get("country", ""),
                      "cc": (a.get("country_code") or "").upper()})
    except Exception as e:  # name is optional
        pyotherside.send("log", "reverse geocoding failed: %s" % e)
    if not place["name"]:
        place["name"] = "%.3f, %.3f" % (lat, lon)
    return place


# ---------------------------------------------------------------- forecast
CURRENT_VARS = ["temperature_2m", "apparent_temperature", "relative_humidity_2m", "is_day", "precipitation",
                "weather_code", "cloud_cover", "pressure_msl", "wind_speed_10m", "wind_direction_10m",
                "wind_gusts_10m", "dew_point_2m", "visibility", "uv_index"]
HOURLY_VARS = ["temperature_2m", "apparent_temperature", "precipitation_probability", "precipitation",
               "weather_code", "wind_speed_10m", "wind_direction_10m", "wind_gusts_10m", "is_day",
               "relative_humidity_2m", "uv_index"]
DAILY_VARS = ["weather_code", "temperature_2m_max", "temperature_2m_min", "apparent_temperature_max",
              "apparent_temperature_min", "sunrise", "sunset", "daylight_duration", "uv_index_max",
              "precipitation_sum", "precipitation_probability_max", "snowfall_sum", "wind_speed_10m_max",
              "wind_gusts_10m_max", "wind_direction_10m_dominant"]


def _fetch_forecast(loc, st):
    params = {
        "latitude": loc["lat"], "longitude": loc["lon"], "timezone": "auto",
        "forecast_days": FORECAST_DAYS, "past_hours": 1,
        "current": ",".join(CURRENT_VARS), "hourly": ",".join(HOURLY_VARS), "daily": ",".join(DAILY_VARS),
        "temperature_unit": st["tempUnit"], "wind_speed_unit": st["windUnit"], "precipitation_unit": st["precipUnit"],
    }
    return _get_json("https://api.open-meteo.com/v1/forecast?" + urllib.parse.urlencode(params), timeout=25)


def _fetch_air(loc):
    params = {"latitude": loc["lat"], "longitude": loc["lon"], "timezone": "auto", "forecast_days": 5,
              "current": "european_aqi,us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide,sulphur_dioxide,carbon_monoxide",
              "hourly": "european_aqi,us_aqi"}
    return _get_json("https://air-quality-api.open-meteo.com/v1/air-quality?" + urllib.parse.urlencode(params), timeout=20)


def _col(block, name, i, default=None):
    try:
        v = block[name][i]
        return default if v is None else v
    except (KeyError, IndexError, TypeError):
        return default


def _process(loc, raw, air, alerts, st):
    cur = raw.get("current") or {}
    h = raw.get("hourly") or {}
    d = raw.get("daily") or {}
    units = raw.get("current_units") or {}
    out = {
        "fetched": int(time.time()),
        "offset": raw.get("utc_offset_seconds", 0),
        "tzAbbr": raw.get("timezone_abbreviation", ""),
        "units": {"temp": units.get("temperature_2m", "°C"), "wind": units.get("wind_speed_10m", "km/h"),
                  "precip": units.get("precipitation", "mm")},
        "current": {
            "time": cur.get("time", ""),
            "temp": cur.get("temperature_2m"), "feels": cur.get("apparent_temperature"),
            "code": cur.get("weather_code", 0), "isDay": cur.get("is_day", 1) == 1,
            "humidity": cur.get("relative_humidity_2m"), "precip": cur.get("precipitation"),
            "cloud": cur.get("cloud_cover"), "pressure": cur.get("pressure_msl"),
            "wind": cur.get("wind_speed_10m"), "windDir": cur.get("wind_direction_10m"),
            "gust": cur.get("wind_gusts_10m"), "dew": cur.get("dew_point_2m"),
            "visibility": cur.get("visibility"), "uv": cur.get("uv_index"),
        },
        "hourly": [], "daily": [], "air": None, "alerts": alerts or [],
    }
    for i, t in enumerate(h.get("time") or []):
        out["hourly"].append({
            "t": t, "temp": _col(h, "temperature_2m", i), "feels": _col(h, "apparent_temperature", i),
            "pop": _col(h, "precipitation_probability", i, 0), "precip": _col(h, "precipitation", i, 0),
            "code": _col(h, "weather_code", i, 0), "wind": _col(h, "wind_speed_10m", i, 0),
            "windDir": _col(h, "wind_direction_10m", i, 0), "gust": _col(h, "wind_gusts_10m", i, 0),
            "isDay": _col(h, "is_day", i, 1) == 1, "humidity": _col(h, "relative_humidity_2m", i),
            "uv": _col(h, "uv_index", i, 0), "aqi": None,
        })
    for i, t in enumerate(d.get("time") or []):
        out["daily"].append({
            "date": t, "code": _col(d, "weather_code", i, 0),
            "max": _col(d, "temperature_2m_max", i), "min": _col(d, "temperature_2m_min", i),
            "feelsMax": _col(d, "apparent_temperature_max", i), "feelsMin": _col(d, "apparent_temperature_min", i),
            "sunrise": _col(d, "sunrise", i, ""), "sunset": _col(d, "sunset", i, ""),
            "daylight": _col(d, "daylight_duration", i, 0), "uv": _col(d, "uv_index_max", i, 0),
            "precip": _col(d, "precipitation_sum", i, 0), "pop": _col(d, "precipitation_probability_max", i, 0),
            "snow": _col(d, "snowfall_sum", i, 0), "wind": _col(d, "wind_speed_10m_max", i, 0),
            "gust": _col(d, "wind_gusts_10m_max", i, 0), "windDir": _col(d, "wind_direction_10m_dominant", i, 0),
            "aqi": None,
        })

    # Air quality: current values, plus hourly and daily worst readings in the chosen index.
    scale = st["aqi"]
    if scale == "auto":
        scale = "us" if loc.get("cc") in ("US", "CA", "MX", "PR") else "eu"
    out["aqiScale"] = scale
    if air:
        key = "us_aqi" if scale == "us" else "european_aqi"
        ac = air.get("current") or {}
        out["air"] = {"aqi": ac.get(key), "pm25": ac.get("pm2_5"), "pm10": ac.get("pm10"),
                      "o3": ac.get("ozone"), "no2": ac.get("nitrogen_dioxide"),
                      "so2": ac.get("sulphur_dioxide"), "co": ac.get("carbon_monoxide")}
        ah = air.get("hourly") or {}
        by_hour, by_day = {}, {}
        for i, t in enumerate(ah.get("time") or []):
            v = _col(ah, key, i)
            if v is None:
                continue
            by_hour[t] = v
            day = t[:10]
            by_day[day] = max(by_day.get(day, 0), v)
        for row in out["hourly"]:
            row["aqi"] = by_hour.get(row["t"])
        for row in out["daily"]:
            row["aqi"] = by_day.get(row["date"])
    return out


def forecast(loc, force=False):
    """Fresh forecast for a location; falls back to the cached copy when offline."""
    _load()
    st = dict(_settings)
    cache = _cache_file(loc["id"])
    want = [st["tempUnit"], st["windUnit"], st["precipUnit"], st["aqi"], bool(st["alerts"]), loc["lat"], loc["lon"]]
    old = _read_json(cache, None)
    if old and not force and old.get("key") == want and time.time() - old.get("fetched", 0) < 300:
        return old

    results = {}

    def run(name, fn):
        try:
            results[name] = fn()
        except Exception as e:
            results[name + "_err"] = e

    jobs = [threading.Thread(target=run, args=("raw", lambda: _fetch_forecast(loc, st))),
            threading.Thread(target=run, args=("air", lambda: _fetch_air(loc)))]
    if st["alerts"]:
        jobs.append(threading.Thread(target=run, args=("alerts", lambda: alerts_for(loc))))
    for j in jobs:
        j.start()
    for j in jobs:
        j.join(40)

    if "raw" not in results:
        err = _nice_error(results.get("raw_err", Exception("timed out")))
        if old:
            old["stale"] = True
            old["error"] = err
            return old
        raise RuntimeError(err)
    alerts = results.get("alerts")
    if alerts is None and st["alerts"] and old and old.get("key") == want:
        alerts = old.get("alerts")          # keep the last known warnings if that source failed
    out = _process(loc, results["raw"], results.get("air"), alerts, st)
    if "air_err" in results:
        pyotherside.send("log", "air quality failed: %s" % results["air_err"])
    if "alerts_err" in results:
        pyotherside.send("log", "warnings failed: %s" % results["alerts_err"])
        out["alertsError"] = _nice_error(results["alerts_err"])
    out["alertSource"] = alert_source(loc.get("cc", "")) if st["alerts"] else ""
    out["key"] = want
    out["locId"] = loc["id"]
    try:
        _write_json(cache, out)
    except OSError:
        pass
    return out


def cached(loc_id):
    return _read_json(_cache_file(loc_id), None)


# ---------------------------------------------------------------- warnings
METEOALARM = {
    "AT": "austria", "BE": "belgium", "BA": "bosnia-herzegovina", "BG": "bulgaria", "HR": "croatia",
    "CY": "cyprus", "CZ": "czechia", "DK": "denmark", "EE": "estonia", "FI": "finland", "FR": "france",
    "DE": "germany", "GR": "greece", "HU": "hungary", "IS": "iceland", "IE": "ireland", "IL": "israel",
    "IT": "italy", "LV": "latvia", "LT": "lithuania", "LU": "luxembourg", "MT": "malta", "MD": "moldova",
    "ME": "montenegro", "NL": "netherlands", "NO": "norway", "PL": "poland", "PT": "portugal",
    "RO": "romania", "RS": "serbia", "SK": "slovakia", "SI": "slovenia", "ES": "spain", "SE": "sweden",
    "CH": "switzerland", "UA": "ukraine", "GB": "united-kingdom",
}
NWS = ("US", "PR", "GU", "VI", "AS", "MP")

ATOM = "{http://www.w3.org/2005/Atom}"
CAP = "{urn:oasis:names:tc:emergency:cap:1.2}"
LEVELS = {"yellow": 1, "orange": 2, "red": 3}


def alert_source(cc):
    if cc in NWS:
        return "US National Weather Service"
    if cc in METEOALARM:
        return "MeteoAlarm"
    return ""


def _parse_time(s):
    """ISO 8601 with offset -> unix seconds (None if unreadable)."""
    m = re.match(r"(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)(?::(\d\d))?(?:\.\d+)?(Z|[+-]\d\d:?\d\d)?", s or "")
    if not m:
        return None
    import calendar
    t = calendar.timegm((int(m.group(1)), int(m.group(2)), int(m.group(3)), int(m.group(4)),
                         int(m.group(5)), int(m.group(6) or 0), 0, 0, 0))
    z = m.group(7)
    if z and z != "Z":
        sign = -1 if z[0] == "-" else 1
        z = z[1:].replace(":", "")
        t -= sign * (int(z[:2]) * 3600 + int(z[2:]) * 60)
    return t


_STRIP_WORDS = set("""kreis landkreis kreisfreie universitatsstadt hansestadt stadt stadtkreis county city of district borough metropolitan
municipality region province provincia departement department comarca the and und de la le les del
des du di il kommune kommun gemeente regierungsbezirk bezirk okres powiat""".split())


def _norm(s):
    s = unicodedata.normalize("NFKD", s or "").encode("ascii", "ignore").decode("ascii").lower()
    return " ".join(w for w in re.split(r"[^a-z0-9]+", s) if w)


def _core(s):
    return " ".join(w for w in _norm(s).split() if w not in _STRIP_WORDS)


def _area_matches(area, names):
    a = " " + _norm(area) + " "
    for n in names:
        c = _core(n)
        if len(c) >= 3 and (" " + c + " ") in a:
            return True
    return False


def _meteoalarm(loc):
    slug = METEOALARM[loc["cc"]]
    data = _get("https://feeds.meteoalarm.org/feeds/meteoalarm-legacy-atom-" + slug, timeout=30)
    root = ET.fromstring(data)
    names = [loc.get("name", "")] + list(loc.get("admins") or [])
    now = time.time()
    found = {}
    for e in root.findall(ATOM + "entry"):
        area = e.findtext(CAP + "areaDesc", "")
        if not _area_matches(area, names):
            continue
        expires = _parse_time(e.findtext(CAP + "expires", ""))
        if expires and expires < now:
            continue
        title = e.findtext(ATOM + "title", "") or e.findtext(CAP + "event", "")
        level = title.split(" ", 1)[0].lower()
        if level not in LEVELS:
            sev = e.findtext(CAP + "severity", "")
            level = {"Extreme": "red", "Severe": "orange"}.get(sev, "yellow")
        # "Yellow Fog Warning issued for Germany - Kreis X" -> "Yellow Fog Warning"
        short = re.sub(r"\s+issued for .*$", "", title, flags=re.S).strip()
        onset = _parse_time(e.findtext(CAP + "onset", "")) or _parse_time(e.findtext(CAP + "effective", ""))
        cap_url = ""
        for l in e.findall(ATOM + "link"):
            if l.get("type") == "application/cap+xml":
                cap_url = l.get("href", "")
        k = (short, onset, expires)
        if k in found:
            continue
        found[k] = {"id": e.findtext(CAP + "identifier", "") or cap_url, "title": short, "level": level,
                    "area": area, "start": onset, "end": expires, "event": e.findtext(CAP + "event", ""),
                    "severity": e.findtext(CAP + "severity", ""), "desc": "", "instruction": "",
                    "detailUrl": cap_url, "sender": "", "source": "MeteoAlarm"}
    return list(found.values())


def _nws(loc):
    url = "https://api.weather.gov/alerts/active?point=%.4f,%.4f" % (loc["lat"], loc["lon"])
    data = _get_json(url, headers={"Accept": "application/geo+json"})
    out = []
    for f in data.get("features") or []:
        p = f.get("properties") or {}
        sev = p.get("severity", "")
        level = {"Extreme": "red", "Severe": "orange"}.get(sev, "yellow")
        out.append({"id": p.get("id", ""), "title": p.get("event", "Alert"), "level": level,
                    "area": p.get("areaDesc", ""), "event": p.get("event", ""), "severity": sev,
                    "start": _parse_time(p.get("onset") or p.get("effective") or ""),
                    "end": _parse_time(p.get("ends") or p.get("expires") or ""),
                    "desc": ((p.get("headline") or "") + "\n\n" + (p.get("description") or "")).strip(),
                    "instruction": p.get("instruction") or "", "sender": p.get("senderName", ""),
                    "detailUrl": "", "source": "US National Weather Service"})
    return out


def alerts_for(loc):
    cc = loc.get("cc", "")
    if cc in NWS:
        out = _nws(loc)
    elif cc in METEOALARM:
        out = _meteoalarm(loc)
    else:
        return []
    out.sort(key=lambda a: (-LEVELS.get(a["level"], 0), a["start"] or 0))
    return out


def alert_detail(url):
    """Full text of a MeteoAlarm warning (CAP XML), English when available."""
    root = ET.fromstring(_get(url, timeout=20))
    infos = root.findall(CAP + "info")
    if not infos:
        return {}
    best = infos[0]
    for i in infos:
        if (i.findtext(CAP + "language", "") or "").lower().startswith("en"):
            best = i
            break
    return {"headline": best.findtext(CAP + "headline", "") or "",
            "desc": best.findtext(CAP + "description", "") or "",
            "instruction": best.findtext(CAP + "instruction", "") or "",
            "sender": best.findtext(CAP + "senderName", "") or "",
            "web": best.findtext(CAP + "web", "") or ""}


# ---------------------------------------------------------------- locations / settings
def add_location(place):
    with _lock:
        for i, l in enumerate(_locations):
            if l["id"] == place["id"]:
                _locations[i] = place
                break
        else:
            _locations.append(place)
        _settings["current"] = place["id"]
    _save_locations()
    _save_settings()
    return _locations


def remove_location(loc_id):
    with _lock:
        _locations[:] = [l for l in _locations if l["id"] != loc_id]
        if _settings["current"] == loc_id:
            _settings["current"] = _locations[0]["id"] if _locations else ""
    _save_locations()
    _save_settings()
    try:
        os.remove(_cache_file(loc_id))
    except OSError:
        pass
    return {"locations": _locations, "current": _settings["current"]}


def move_location(loc_id, delta):
    with _lock:
        for i, l in enumerate(_locations):
            if l["id"] == loc_id:
                j = max(0, min(len(_locations) - 1, i + delta))
                _locations.insert(j, _locations.pop(i))
                break
    _save_locations()
    return _locations


def set_setting(name, value):
    if name in DEFAULT_SETTINGS:
        _settings[name] = value
        _save_settings()
    return _settings


def init(extra_dirs=None, backup=None):
    _load(extra_dirs, backup)
    caches = {}
    for l in _locations:
        c = cached(l["id"])
        if c:
            caches[l["id"]] = c
    return {"settings": _settings, "locations": _locations, "cache": caches, "version": VERSION,
            "storage": _storage}


# ---------------------------------------------------------------- dispatcher
_API = {
    "init": init, "search": search, "reverse": reverse, "forecast": forecast, "cached": cached,
    "add_location": add_location, "remove_location": remove_location, "move_location": move_location,
    "set_setting": set_setting, "alert_detail": alert_detail,
}


def api(name, args):
    try:
        return {"ok": True, "result": _API[name](*args)}
    except Exception as e:  # report to QML instead of raising
        import traceback
        pyotherside.send("log", traceback.format_exc())
        return {"ok": False, "error": _nice_error(e)}
