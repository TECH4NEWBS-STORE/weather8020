import QtQuick 2.0
import Nemo.Configuration 1.0

// Loaded by Store.qml through a Loader. Keeps a second copy of the places and
// settings in dconf, which lives outside the app's sandbox, so they come back
// even if the app's own files are lost.
ConfigurationValue {
    key: "/apps/harbour-weather8020/state"
    defaultValue: ""
}
