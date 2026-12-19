<p align="center"><img src="logo-preview.png" width="128" alt="Weather8020 logo"></p>

<h1 align="center">Weather8020</h1>

Weather for the Commodore Callback 8020 (Sailfish OS, 480×640, D-pad). QML + PyOtherSide.

<p>
  <img src="screenshots/main.png" width="200">
  <img src="screenshots/daily.png" width="200">
  <img src="screenshots/day.png" width="200">
  <img src="screenshots/alert.png" width="200">
</p>

## Install
On the phone the app is called **Weather**; the package is `harbour-weather8020`.

Download the `.noarch.rpm` from [Releases](https://github.com/TECH4NEWBS-STORE/weather8020/releases), copy it to the phone and open it, or run `pkcon install-local harbour-weather8020-*.noarch.rpm` (developer mode).

- Current conditions, next 24 hours, 10-day forecast with a high/low graph
- Daily tabs: Conditions · Air quality · Wind
- Official warnings: MeteoAlarm (Europe, matched by region name) and US NWS
- Several saved places, phone position (GPS), offline copy of the last forecast
- Data: Open-Meteo (no key), Nominatim for naming the phone's position

## Keys (weather screen)
Up/Down sections · Left/Right hours/days/tabs · OK details · * # previous/next place ·
5 refresh · 3 places · 1 top · 0 or Options menu. Day page: 4/6 previous/next day.
Places: 2/8 move, 7 twice removes.

## Build / test
- `./build.sh` → `dist/harbour-weather8020-*.noarch.rpm` (podman)
- `test/run.sh` → headless Qt 5.6 run with screenshots in `test/out/` (image `localhost/pod8020-qt56`)
- Icons: `tools/make_icon.py` (launcher), `tools/make_weather_icons.py` (in-app, regenerated at build)

## License
MIT. Weather data © [Open-Meteo.com](https://open-meteo.com) (CC BY 4.0); place names © OpenStreetMap contributors; warnings from MeteoAlarm / US NWS.
