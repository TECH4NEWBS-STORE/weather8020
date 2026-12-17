#!/bin/sh
# Builds the noarch RPM. Run on the host: ./build.sh  (uses podman)
set -e
cd "$(dirname "$0")"
if [ -z "$IN_BUILD" ]; then
  podman image exists weather8020-build || podman build -t weather8020-build -f Containerfile .
  exec podman run --rm -e IN_BUILD=1 -v "$PWD":/src:Z weather8020-build sh /src/build.sh
fi
V=0.1.1
W=/tmp/rpmbuild
rm -rf $W /tmp/harbour-weather8020-$V
mkdir -p $W/SOURCES /tmp/harbour-weather8020-$V
python3 /src/tools/make_icon.py /tmp/harbour-weather8020-$V >/dev/null
python3 /src/tools/make_weather_icons.py /tmp/harbour-weather8020-$V/qml/images >/dev/null
cp -r /src/qml /src/python /src/harbour-weather8020.desktop /tmp/harbour-weather8020-$V/
find /tmp/harbour-weather8020-$V -name '__pycache__' -prune -exec rm -rf {} +
rm -f /tmp/harbour-weather8020-$V/logo-preview.png
tar -C /tmp -czf $W/SOURCES/harbour-weather8020-$V.tar.gz harbour-weather8020-$V
rpmbuild --define "_topdir $W" -bb /src/rpm/harbour-weather8020.spec
mkdir -p /src/dist
cp $W/RPMS/noarch/*.rpm /src/dist/
echo "built: $(ls /src/dist)"
