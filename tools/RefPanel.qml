/*
 * RefPanel - generic reference renderer for the Path of Trading tools overlay.
 * Reads a JSON file ({ title, groups:[{label, tone, items[]}] }) and renders
 * grouped, colour-coded reference lists. Used for Cheat Sheets / Map Mods /
 * Dump Sorting. GPLv3.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io

Item {
    id: panel
    property string dataPath: ""
    property string title: ""
    property string note: ""
    property var groups: []

    // Catppuccin Mocha
    readonly property color cText: "#cdd6f4"
    readonly property color cSub: "#a6adc8"
    readonly property color cMute: "#585b70"
    readonly property color cSurface: "#45475a"
    readonly property color cYellow: "#f9e2af"

    function tone(t) {
        if (t === "good") return "#a6e3a1";
        if (t === "bad")  return "#f38ba8";
        if (t === "warn") return "#f9e2af";
        return "#89b4fa"; // info / default
    }

    function reload() { reader.running = false; reader.running = true; }

    Process {
        id: reader
        command: ["cat", panel.dataPath]
        stdout: StdioCollector {
            onStreamFinished: {
                var t = (this.text || "").trim();
                if (t === "") return; // not seeded yet — leave empty quietly
                try {
                    var d = JSON.parse(t);
                    panel.title = d.title || "";
                    panel.groups = d.groups || [];
                    panel.note = "";
                } catch (e) {
                    panel.note = "Parse error in " + panel.dataPath;
                    panel.groups = [];
                }
            }
        }
    }
    Component.onCompleted: reader.running = true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: panel.title || "—"
                color: panel.cYellow
                font.family: "JetBrains Mono"
                font.pixelSize: 16
                font.bold: true
                Layout.fillWidth: true
            }
            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: rl.implicitWidth + 18
                radius: 6
                color: "transparent"
                border.color: panel.cSurface
                border.width: 1
                Text {
                    id: rl
                    anchors.centerIn: parent
                    text: "⟳ Reload"
                    color: panel.cSub
                    font.family: "JetBrains Mono"
                    font.pixelSize: 11
                }
                MouseArea { anchors.fill: parent; onClicked: panel.reload() }
            }
        }

        Text {
            visible: panel.note !== ""
            text: panel.note
            color: "#f38ba8"
            font.family: "JetBrains Mono"
            font.pixelSize: 12
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            ColumnLayout {
                width: parent.width
                spacing: 16

                Repeater {
                    model: panel.groups
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 6

                        RowLayout {
                            spacing: 8
                            Rectangle {
                                Layout.preferredWidth: 4
                                Layout.preferredHeight: ghl.implicitHeight
                                radius: 2
                                color: panel.tone(modelData.tone)
                            }
                            Text {
                                id: ghl
                                text: modelData.label || ""
                                color: panel.tone(modelData.tone)
                                font.family: "JetBrains Mono"
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        Repeater {
                            model: modelData.items || []
                            delegate: Text {
                                required property string modelData
                                text: "•  " + modelData
                                color: panel.cText
                                font.family: "JetBrains Mono"
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                                Layout.leftMargin: 12
                            }
                        }
                    }
                }
            }
        }

        Text {
            text: "Edit the JSON in ~/.config/pathoftrading-v1.0/data/ then Reload."
            color: panel.cMute
            font.family: "JetBrains Mono"
            font.pixelSize: 10
        }
    }
}
