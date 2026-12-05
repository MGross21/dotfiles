import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: root

    default property alias content: row.data
    readonly property real padding: Theme.bar.height / 2 - 6

    visible: Ui.barVisible
    WlrLayershell.namespace: "quickshell:island"
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    margins.top: Theme.bar.gap
    implicitHeight: Theme.bar.height
    implicitWidth: Math.max(row.implicitWidth + 2 * padding, implicitHeight * 2)
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.islandFill
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
    }
}
