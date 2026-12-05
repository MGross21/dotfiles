import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: root

    // "left", "center" or "right" of the bar.
    property string align: "right"
    property int contentWidth: 320
    default property alias content: column.data

    screen: Ui.screen
    WlrLayershell.namespace: "quickshell:panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        left: align === "left"
        right: align === "right"
    }
    margins {
        top: Theme.bar.gap * 2 + Theme.bar.height
        left: Theme.bar.margin
        right: Theme.bar.margin
    }
    implicitWidth: contentWidth + 36
    implicitHeight: column.implicitHeight + 36
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.panelRadius
        color: Qt.rgba(0, 0, 0, 0.01)
        focus: true
        Keys.onEscapePressed: Ui.close()
    }

    Column {
        id: column
        x: 18
        y: 18
        width: root.contentWidth
        spacing: 10
    }
}
