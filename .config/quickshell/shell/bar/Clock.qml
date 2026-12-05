import QtQuick
import Quickshell
import qs.services
import qs.ui

BarButton {
    required property ShellScreen screen

    text: Qt.formatDateTime(Time.now, "ddd d  h:mm AP")
    active: Ui.panel === "calendar"
    onClicked: Ui.toggle("calendar", screen)
}
