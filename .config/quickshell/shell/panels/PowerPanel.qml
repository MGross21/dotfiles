pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.services
import qs.ui

Popout {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property var actions: [
        {
            id: "lock",
            name: "Lock",
            glyph: "lock",
            argv: ["idlectl", "lock"]
        },
        {
            id: "suspend",
            name: "Suspend",
            glyph: "bedtime",
            argv: ["systemctl", "suspend"]
        },
        {
            id: "logout",
            name: "Log out",
            glyph: "logout",
            argv: ["uwsm", "stop"],
            danger: true
        },
        {
            id: "reboot",
            name: "Reboot",
            glyph: "restart_alt",
            argv: ["systemctl", "reboot"],
            danger: true
        },
        {
            id: "shutdown",
            name: "Shut down",
            glyph: "power_settings_new",
            argv: ["systemctl", "poweroff"],
            danger: true
        }
    ]

    // Id of the dangerous action awaiting a second click.
    property string armed: ""

    function duration(seconds: real): string {
        const m = Math.round(seconds / 60);
        return m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} min` : `${m} min`;
    }

    function run(action: var): void {
        if (action.danger && armed !== action.id) {
            armed = action.id;
            return;
        }
        Ui.close();
        Quickshell.execDetached(action.argv);
    }

    contentWidth: 260

    Header {
        visible: root.hasBattery
        text: "Battery"

        Label {
            text: `${Math.round(root.battery?.percentage * 100)}%`
            font.weight: Font.Bold
        }
    }

    Label {
        visible: root.hasBattery
        width: parent.width
        color: Theme.dim
        text: {
            const b = root.battery;
            if (!b)
                return "";
            if (b.state === UPowerDeviceState.Charging)
                return b.timeToFull > 0 ? `Charging, full in ${root.duration(b.timeToFull)}` : "Charging";
            if (b.state === UPowerDeviceState.FullyCharged || b.state === UPowerDeviceState.PendingCharge)
                return "Plugged in";
            return b.timeToEmpty > 0 ? `${root.duration(b.timeToEmpty)} left` : "On battery";
        }
    }

    Header {
        text: "Session"
    }

    Repeater {
        model: root.actions

        Entry {
            required property var modelData
            readonly property bool armed: root.armed === modelData.id

            glyph: modelData.glyph
            text: armed ? `${modelData.name}? Click again` : modelData.name
            alert: armed
            onClicked: root.run(modelData)
        }
    }
}
