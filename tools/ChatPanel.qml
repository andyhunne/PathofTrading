/*
 * ChatPanel - chat-command buttons for the tools overlay (EE2 parity).
 * Reads an editable JSON list and types each command into the game via
 * pot_tools.py (ydotool). `@last` is substituted from Client.txt. GPLv3.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io

Item {
    id: panel
    property string dataPath: ""
    property string helper: ""
    property string title: "Chat Commands"
    property var commands: []

    // Catppuccin Mocha
    readonly property color cBase: "#1e1e2e"
    readonly property color cMantle: "#181825"
    readonly property color cText: "#cdd6f4"
    readonly property color cSub: "#a6adc8"
    readonly property color cMute: "#585b70"
    readonly property color cBlue: "#89b4fa"
    readonly property color cYellow: "#f9e2af"
    readonly property color cSurface1: "#45475a"
    readonly property color cSurface2: "#585b70"
    readonly property string mono: "JetBrains Mono"

    function reload() { reader.running = false; reader.running = true; }
    function send(text) {
        sender.command = ["python3", panel.helper, "chat",
                          Qt.btoa(unescape(encodeURIComponent(text)))];
        sender.running = false;
        sender.running = true;
    }

    Process {
        id: reader
        command: ["cat", panel.dataPath]
        stdout: StdioCollector {
            onStreamFinished: {
                var t = (this.text || "").trim();
                if (t === "") return;
                try {
                    var d = JSON.parse(t);
                    panel.title = d.title || "Chat Commands";
                    panel.commands = d.commands || [];
                } catch (e) { panel.commands = []; }
            }
        }
    }
    Process { id: sender }
    Component.onCompleted: reader.running = true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: panel.title
                color: panel.cYellow
                font.family: panel.mono
                font.pixelSize: 16
                font.bold: true
                Layout.fillWidth: true
            }
            Rectangle {
                Layout.preferredHeight: 24
                Layout.preferredWidth: rl.implicitWidth + 18
                radius: 6
                color: "transparent"
                border.color: panel.cSurface1
                border.width: 1
                Text { id: rl; anchors.centerIn: parent; text: "⟳ Reload"; color: panel.cSub; font.family: panel.mono; font.pixelSize: 11 }
                MouseArea { anchors.fill: parent; onClicked: panel.reload() }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            ColumnLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: panel.commands
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 8
                        color: cmdHover.hovered ? panel.cSurface2 : Qt.alpha(panel.cSurface2, 0.25)
                        border.color: panel.cSurface1
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8
                            Text {
                                text: modelData.label || modelData.text
                                color: panel.cText
                                font.family: panel.mono
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: modelData.text
                                color: panel.cMute
                                font.family: panel.mono
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        HoverHandler { id: cmdHover }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: panel.send(modelData.text)
                        }
                    }
                }
            }
        }

        Text {
            text: "Click sends into game chat. @last = last whisperer. Edit data/chat_commands.json."
            color: panel.cMute
            font.family: panel.mono
            font.pixelSize: 10
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
    }
}
