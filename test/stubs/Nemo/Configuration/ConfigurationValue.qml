import QtQuick 2.0
// Test stand-in for Nemo.Configuration's dconf-backed value.
QtObject {
    property string key
    property var value: defaultValue
    property var defaultValue
    onValueChanged: if (value) console.warn("### backup " + String(value).substring(0, 120))
}
