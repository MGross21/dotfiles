pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.ui

Popout {
    id: root

    property date month: new Date(Time.now.getFullYear(), Time.now.getMonth(), 1)
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    // Monday-first grid of 6 weeks.
    readonly property var days: {
        const first = new Date(month.getFullYear(), month.getMonth(), 1);
        const start = new Date(first);
        start.setDate(1 - (first.getDay() + 6) % 7);
        return Array.from({
            length: 42
        }, (_, i) => new Date(start.getFullYear(), start.getMonth(), start.getDate() + i));
    }

    function shift(n: int): void {
        month = new Date(month.getFullYear(), month.getMonth() + n, 1);
    }

    align: "center"
    contentWidth: 300

    Header {
        text: Qt.formatDate(root.month, "MMMM yyyy")

        BarButton {
            tone: Theme.text
            glyph: "chevron_left"
            onClicked: root.shift(-1)
        }

        BarButton {
            tone: Theme.text
            glyph: "chevron_right"
            onClicked: root.shift(1)
        }
    }

    Grid {
        id: grid
        columns: 7
        width: parent.width

        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

            Label {
                required property string modelData
                width: grid.width / 7
                height: 24
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: Theme.dim
                font.pixelSize: Theme.fontSize.small
            }
        }

        Repeater {
            model: root.days

            Item {
                id: day

                required property date modelData
                readonly property bool today: modelData.toDateString() === Time.now.toDateString()

                width: grid.width / 7
                height: 32

                Rectangle {
                    anchors.centerIn: parent
                    width: 30
                    height: 30
                    radius: height / 2
                    visible: day.today
                    color: Theme.accent
                }

                Label {
                    anchors.centerIn: parent
                    text: day.modelData.getDate()
                    color: day.today ? Theme.colors.bg ?? "black" : day.modelData.getMonth() === root.month.getMonth() ? Theme.text : Qt.alpha(Theme.text, 0.3)
                    font.weight: day.today ? Font.Bold : Font.Normal
                }
            }
        }
    }

    Rectangle {
        visible: root.player !== null
        width: parent.width
        height: 72
        radius: Theme.radius.medium
        color: Theme.faint

        Image {
            id: art
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 52
            height: 52
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(104, 104)
            visible: status === Image.Ready
        }

        Column {
            anchors.left: art.visible ? art.right : parent.left
            anchors.leftMargin: 12
            anchors.right: controls.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter

            Label {
                width: parent.width
                text: root.player?.trackTitle || root.player?.identity || ""
                font.weight: Font.DemiBold
            }

            Label {
                width: parent.width
                text: root.player?.trackArtist ?? ""
                color: Theme.dim
                font.pixelSize: Theme.fontSize.small
            }
        }

        Row {
            id: controls
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter

            BarButton {
                tone: Theme.text
                glyph: "skip_previous"
                onClicked: root.player?.previous()
            }

            BarButton {
                tone: Theme.text
                glyph: root.player?.isPlaying ? "pause" : "play_arrow"
                onClicked: root.player?.togglePlaying()
            }

            BarButton {
                tone: Theme.text
                glyph: "skip_next"
                onClicked: root.player?.next()
            }
        }
    }
}
