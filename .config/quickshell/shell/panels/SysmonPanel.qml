pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.ui

Popout {
    id: root

    readonly property var metrics: ({
            cpu: {
                name: "CPU",
                unit: "%",
                level: Sysmon.cpu,
                history: Sysmon.cpuHistory,
                min: 0,
                max: 100,
                critAt: 90,
                detail: `load  ${Sysmon.loadAvg}`,
                live: true
            },
            mem: {
                name: "Memory",
                unit: "%",
                level: Sysmon.mem,
                history: Sysmon.memHistory,
                min: 0,
                max: 100,
                critAt: 92,
                detail: `${Sysmon.memUsedGib.toFixed(1)} / ${Sysmon.memTotalGib.toFixed(1)} GiB` + (Sysmon.swapUsedGib >= 0.1 ? `  ·  swap ${Sysmon.swapUsedGib.toFixed(1)} GiB` : ""),
                live: true
            },
            temp: {
                name: "Temperature",
                unit: "°C",
                level: Sysmon.temp,
                history: Sysmon.tempHistory,
                min: 30,
                max: 100,
                critAt: 85,
                detail: "CPU package",
                live: true
            },
            gpu: {
                name: "GPU",
                unit: "%",
                level: Sysmon.gpu,
                history: Sysmon.gpuHistory,
                min: 0,
                max: 100,
                critAt: 95,
                detail: !Sysmon.gpuAwake ? "asleep" : `${Sysmon.gpuTemp}°C  ·  ${Sysmon.vramUsedGib.toFixed(1)} / ${Sysmon.vramTotalGib.toFixed(1)} GiB` + (isNaN(Sysmon.gpuWatts) ? "" : `  ·  ${Sysmon.gpuWatts.toFixed(0)} W`),
                live: Sysmon.gpuAwake
            }
        })

    function tone(m: var): color {
        if (!m.live)
            return Theme.dim;
        return m.level >= m.critAt ? Theme.urgent : Theme.text;
    }

    Component.onCompleted: Sysmon.viewers += 1
    Component.onDestruction: Sysmon.viewers -= 1

    contentWidth: 300

    Repeater {
        model: ["cpu", "mem", "temp"].concat(Sysmon.dgpu !== "" ? ["gpu"] : [])

        Column {
            id: stat

            required property string modelData
            readonly property var m: root.metrics[modelData]
            readonly property color tone: root.tone(m)

            width: parent.width
            spacing: 4

            Header {
                text: stat.m.name

                Label {
                    text: stat.m.live ? `${stat.m.level}${stat.m.unit}` : "—"
                    color: stat.tone
                    font.pixelSize: Theme.fontSize.title
                    font.weight: Font.Bold
                }
            }

            Sparkline {
                width: parent.width
                height: 26
                visible: stat.m.live
                values: stat.m.history
                capacity: Sysmon.historyLength
                min: stat.m.min
                max: stat.m.max
                color: stat.tone
            }

            Row {
                visible: stat.modelData === "cpu" && Sysmon.cores.length > 0
                width: parent.width
                height: 14
                spacing: 2

                Repeater {
                    model: Sysmon.cores

                    Item {
                        id: core
                        required property int modelData
                        width: (parent.width - parent.spacing * (Sysmon.cores.length - 1)) / Sysmon.cores.length
                        height: parent.height

                        Rectangle {
                            anchors.fill: parent
                            radius: 1
                            color: Theme.faint
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(1, parent.height * core.modelData / 100)
                            radius: 1
                            color: core.modelData >= 90 ? Theme.urgent : Theme.text
                        }
                    }
                }
            }

            Label {
                text: stat.m.detail
                color: Theme.dim
                font.pixelSize: Theme.fontSize.small
            }
        }
    }

    Entry {
        glyph: "terminal"
        text: "Open btop"
        onClicked: {
            Ui.close();
            Quickshell.execDetached(["uwsm", "app", "--", "ghostty", "-e", "btop"]);
        }
    }
}
