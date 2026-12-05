pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Networking
import qs.services
import qs.ui

Popout {
    id: root

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null
    readonly property var networks: (wifi?.networks.values ?? []).filter(n => n.name !== "").sort((a, b) => b.connected - a.connected || b.known - a.known || b.signalStrength - a.signalStrength)
    property string asking: ""

    function strength(s: real): string {
        return s > 0.75 ? "󰤨" : s > 0.5 ? "󰤥" : s > 0.25 ? "󰤢" : "󰤟";
    }

    Component.onCompleted: if (wifi)
        wifi.scannerEnabled = true
    Component.onDestruction: if (wifi)
        wifi.scannerEnabled = false

    Header {
        text: "Wi-Fi"

        Toggle {
            checked: Networking.wifiEnabled
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        }
    }

    Entry {
        visible: root.wired?.hasLink ?? false
        glyph: "󰈀"
        text: "Wired"
        detail: root.wired ? `${root.wired.linkSpeed} Mb/s` : ""
        active: root.wired?.connected ?? false
    }

    Flickable {
        width: parent.width
        height: Math.min(contentHeight, 320)
        contentHeight: list.implicitHeight
        clip: true
        visible: Networking.wifiEnabled

        Column {
            id: list
            width: parent.width
            spacing: 2

            Repeater {
                model: root.networks

                Column {
                    id: net

                    required property var modelData
                    readonly property bool secured: modelData.security !== WifiSecurityType.Open

                    width: list.width
                    spacing: 4

                    Entry {
                        glyph: root.strength(net.modelData.signalStrength)
                        text: net.modelData.name
                        detail: net.modelData.connected ? "Connected" : net.modelData.stateChanging ? "Connecting…" : net.modelData.known ? "Saved" : ""
                        trailing: net.secured ? "󰌾" : ""
                        active: net.modelData.connected
                        onClicked: {
                            if (net.modelData.connected)
                                net.modelData.disconnect();
                            else if (net.modelData.known || !net.secured)
                                net.modelData.connect();
                            else
                                root.asking = root.asking === net.modelData.name ? "" : net.modelData.name;
                        }
                    }

                    Rectangle {
                        visible: root.asking === net.modelData.name
                        width: parent.width
                        height: 34
                        radius: 10
                        color: Theme.faint
                        border.color: Qt.alpha(Theme.accent, 0.5)

                        TextInput {
                            id: psk
                            anchors.fill: parent
                            anchors.margins: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 13
                            echoMode: TextInput.Password
                            focus: parent.visible
                            onAccepted: {
                                net.modelData.connectWithPsk(text);
                                root.asking = "";
                            }
                        }
                    }
                }
            }
        }
    }

    Entry {
        glyph: "󰒓"
        text: "Network settings"
        onClicked: {
            Ui.close();
            Quickshell.execDetached(["uwsm", "app", "--", "ghostty", "-e", "nmtui"]);
        }
    }
}
