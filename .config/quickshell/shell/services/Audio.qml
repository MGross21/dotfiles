pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property var sources: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio && !n.name.endsWith(".monitor"))
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true

    readonly property string glyph: muted ? "volume_off" : volume > 0.5 ? "volume_up" : volume > 0 ? "volume_down" : "volume_mute"

    function name(node: PwNode): string {
        return node?.nickname || node?.description || node?.name || "";
    }

    function setVolume(node: PwNode, value: real): void {
        if (node?.audio) {
            node.audio.muted = false;
            node.audio.volume = Math.max(0, Math.min(1.5, value));
        }
    }

    PwObjectTracker {
        objects: [root.sink, root.source]
    }
}
