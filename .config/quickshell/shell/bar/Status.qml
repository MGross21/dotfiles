import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import qs.services
import qs.ui

Row {
    id: root

    required property ShellScreen screen
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifiNet: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging

    function batteryGlyph(p: real): string {
        if (charging)
            return "battery_charging_full";
        const level = Math.round(p * 7);
        return level === 7 ? "battery_full" : `battery_${level}_bar`;
    }

    spacing: 2

    Tray {
        anchors.verticalCenter: parent.verticalCenter
    }

    BarButton {
        glyph: "coffee"
        active: Caffeine.enabled
        tone: Caffeine.enabled ? Theme.accent : Qt.alpha(Theme.label, 0.55)
        onClicked: Caffeine.enabled = !Caffeine.enabled
    }

    BarButton {
        glyph: Notifs.dnd ? "notifications_off" : "notifications"
        filled: active || Notifs.history.length > 0
        text: Notifs.history.length > 0 ? `${Notifs.history.length}` : ""
        active: Ui.panel === "notifications"
        onClicked: Ui.toggle("notifications", root.screen)
        onRightClicked: Notifs.dnd = !Notifs.dnd
    }

    BarButton {
        glyph: "vital_signs"
        active: Ui.panel === "sysmon"
        onClicked: Ui.toggle("sysmon", root.screen)
        onRightClicked: Quickshell.execDetached(["uwsm", "app", "--", "ghostty", "-e", "btop"])
    }

    BarButton {
        visible: Displays.mode !== "single"
        glyph: Displays.current.glyph
        active: Ui.panel === "displays"
        onClicked: Ui.toggle("displays", root.screen)
        onRightClicked: Displays.apply("toggle")
    }

    BarButton {
        glyph: root.wired ? "lan" : !Networking.wifiEnabled ? "wifi_off" : !root.wifiNet ? "wifi_find" : Ui.wifiGlyph(root.wifiNet.signalStrength)
        active: Ui.panel === "network"
        onClicked: Ui.toggle("network", root.screen)
    }

    BarButton {
        visible: root.adapter !== null
        glyph: !root.adapter?.enabled ? "bluetooth_disabled" : root.adapter.devices.values.some(d => d.connected) ? "bluetooth_connected" : "bluetooth"
        active: Ui.panel === "bluetooth"
        onClicked: Ui.toggle("bluetooth", root.screen)
    }

    BarButton {
        glyph: Audio.glyph
        active: Ui.panel === "audio"
        onClicked: Ui.toggle("audio", root.screen)
        onRightClicked: if (Audio.sink?.audio)
            Audio.sink.audio.muted = !Audio.sink.audio.muted
        onScrolled: d => Audio.setVolume(Audio.sink, Audio.volume + (d > 0 ? 0.05 : -0.05))
    }

    BarButton {
        glyph: root.hasBattery ? root.batteryGlyph(root.battery.percentage) : "power_settings_new"
        text: root.hasBattery ? `${Math.round(root.battery.percentage * 100)}%` : ""
        alert: root.hasBattery && !root.charging && root.battery.percentage <= 0.15
        active: Ui.panel === "power"
        onClicked: Ui.toggle("power", root.screen)
    }
}
