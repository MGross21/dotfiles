pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool barVisible: true
    property string panel: ""
    property ShellScreen screen: null

    function toggle(name: string, screen: ShellScreen): void {
        if (panel === name && root.screen === screen) {
            close();
            return;
        }
        root.screen = screen;
        panel = name;
    }

    function wifiGlyph(strength: real): string {
        return strength > 0.6 ? "wifi" : strength > 0.3 ? "wifi_2_bar" : "wifi_1_bar";
    }

    function close(): void {
        panel = "";
    }

    IpcHandler {
        target: "shell"

        function bar(): void {
            root.barVisible = !root.barVisible;
        }

        function panel(name: string): void {
            root.toggle(name, Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]);
        }

        function dnd(state: string): string {
            Notifs.dnd = state === "toggle" ? !Notifs.dnd : state === "on" ? true : state === "off" ? false : Notifs.dnd;
            return Notifs.dnd ? "on" : "off";
        }

        function caffeine(state: string): string {
            Caffeine.enabled = state === "toggle" ? !Caffeine.enabled : state === "on" ? true : state === "off" ? false : Caffeine.enabled;
            return Caffeine.enabled ? "on" : "off";
        }
    }
}
