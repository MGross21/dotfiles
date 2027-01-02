pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Pipewire
import qs.services
import qs.ui

Popout {
    id: root

    component Device: Column {
        id: dev

        property string title
        property PwNode node
        property var nodes: []
        property bool output

        width: parent.width
        spacing: 8

        Header {
            text: dev.title

            Label {
                text: `${Math.round((dev.node?.audio?.volume ?? 0) * 100)}%`
                color: Theme.dim
            }
        }

        Item {
            width: parent.width
            implicitHeight: 26

            BarButton {
                id: mute
                anchors.verticalCenter: parent.verticalCenter
                tone: Theme.text
                glyph: dev.node?.audio?.muted ? (dev.output ? "volume_off" : "mic_off") : (dev.output ? "volume_up" : "mic")
                onClicked: if (dev.node?.audio)
                    dev.node.audio.muted = !dev.node.audio.muted
            }

            Slider {
                anchors.left: mute.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                value: dev.node?.audio?.muted ? 0 : dev.node?.audio?.volume ?? 0
                onMoved: v => Audio.setVolume(dev.node, v)
            }
        }

        Repeater {
            model: dev.nodes.length > 1 ? dev.nodes : []

            Entry {
                required property PwNode modelData
                text: Audio.name(modelData)
                active: modelData === dev.node
                onClicked: {
                    if (dev.output)
                        Pipewire.preferredDefaultAudioSink = modelData;
                    else
                        Pipewire.preferredDefaultAudioSource = modelData;
                }
            }
        }
    }

    Device {
        title: "Output"
        node: Audio.sink
        nodes: Audio.sinks
        output: true
    }

    Device {
        title: "Input"
        node: Audio.source
        nodes: Audio.sources
    }
}
