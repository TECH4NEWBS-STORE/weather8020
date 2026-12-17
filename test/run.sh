#!/bin/sh
# Headless UI test in a Qt 5.6 + PyOtherSide container (same Qt as Sailfish OS).
# Screenshots land in test/out/, the log in test/out/log.txt.
cd "$(dirname "$0")"
./prepare.sh
mkdir -p out && rm -f out/*.png out/log.txt out/restart.txt
podman run --rm -v "$PWD":/t:Z -v "$PWD/out":/out:Z -w /t \
  -e LANG=C.UTF-8 -e SSL_CERT_FILE=/t/ca.pem -e WEATHER8020_DATA=/tmp/d -e WEATHER8020_CACHE=/tmp/c \
  localhost/pod8020-qt56 sh -c "dbus-uuidgen > /etc/machine-id; timeout ${T:-600} xvfb-run -a -s \"-screen 0 1024x768x24 +extension GLX +render\" stdbuf -oL -eL /usr/lib64/qt5/bin/qmltestrunner -import /t/stubs -input run.qml > /out/log.txt 2>&1; echo EXIT \$?; xvfb-run -a -s \"-screen 0 1024x768x24 +extension GLX +render\" /usr/lib64/qt5/bin/qmltestrunner -import /t/stubs -input restart.qml > /out/restart.txt 2>&1; echo RESTART \$?"
