import QtQuick 2.0
import Sailfish.Silica 1.0

// Loaded by Store.qml through a Loader: the app's data folder as Qt sees it.
QtObject {
    property string data: typeof StandardPaths !== "undefined" && StandardPaths.data ? String(StandardPaths.data) : ""
}
