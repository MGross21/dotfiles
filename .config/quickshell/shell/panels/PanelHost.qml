import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

Scope {
    id: root

    required property ShellScreen screen
    readonly property bool open: Ui.panel !== "" && Ui.screen === screen

    // Click-away catcher under the panel; Normal exclusion keeps it off the bar's zone.
    LazyLoader {
        active: root.open

        PanelWindow {
            screen: root.screen
            WlrLayershell.namespace: "quickshell:scrim"
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "transparent"

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: Ui.close()
            }
        }
    }

    LazyLoader {
        active: root.open && Ui.panel === "network"

        NetworkPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "bluetooth"

        BluetoothPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "audio"

        AudioPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "power"

        PowerPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "sysmon"

        SysmonPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "displays"

        DisplaysPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "calendar"

        CalendarPanel {}
    }

    LazyLoader {
        active: root.open && Ui.panel === "notifications"

        NotificationsPanel {}
    }
}
