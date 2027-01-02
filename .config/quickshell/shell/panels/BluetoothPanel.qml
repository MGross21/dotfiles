pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Bluetooth
import qs.services
import qs.ui

Popout {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: (adapter?.devices.values ?? []).filter(d => d.paired || (adapter.discovering && !/^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/i.test(d.name))).sort((a, b) => b.connected - a.connected || b.paired - a.paired)

    Component.onCompleted: if (adapter?.enabled)
        adapter.discovering = true
    Component.onDestruction: if (adapter)
        adapter.discovering = false

    Header {
        text: "Bluetooth"

        Toggle {
            checked: root.adapter?.enabled ?? false
            onToggled: if (root.adapter)
                root.adapter.enabled = !root.adapter.enabled
        }
    }

    Label {
        visible: !root.adapter
        text: "No adapter"
        color: Theme.dim
    }

    Flickable {
        width: parent.width
        height: Math.min(contentHeight, 360)
        contentHeight: list.implicitHeight
        clip: true

        Column {
            id: list
            width: parent.width
            spacing: 2

            Repeater {
                model: root.adapter?.enabled ? root.devices : []

                Entry {
                    required property var modelData

                    glyph: modelData.icon.includes("audio") || modelData.icon.includes("headset") ? "headphones" : modelData.icon.includes("input") ? "keyboard" : "bluetooth"
                    text: modelData.name
                    detail: modelData.connected ? "Connected" : modelData.pairing ? "Pairing…" : modelData.paired ? "Paired" : "Available"
                    trailing: modelData.batteryAvailable ? `${Math.round(modelData.battery * 100)}%` : ""
                    active: modelData.connected
                    onClicked: {
                        if (modelData.connected)
                            modelData.disconnect();
                        else if (modelData.paired)
                            modelData.connect();
                        else
                            modelData.pair();
                    }
                }
            }
        }
    }

    Label {
        visible: root.adapter?.discovering ?? false
        text: "Scanning…"
        color: Theme.dim
        font.pixelSize: Theme.fontSize.small
    }
}
