/*
 * MapTracker - session/mapping tracker for the tools overlay.
 * Polls pot_tools.py map-stats (parsed from Client.txt) and shows session
 * time, level, maps run, maps/hour, deaths, current area, and recent areas.
 * No auth, no XP number (Client.txt doesn't log raw XP). GPLv3.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io

Item {
    id: panel
    property string helper: ""
    property var stats: ({ "ok": false, "recent": [] })

    // Catppuccin Mocha
    readonly property color cText: "#cdd6f4"
    readonly property color cSub: "#a6adc8"
    readonly property color cMute: "#585b70"
    readonly property color cBlue: "#89b4fa"
    readonly property color cGreen: "#a6e3a1"
    readonly property color cYellow: "#f9e2af"
    readonly property color cRed: "#f38ba8"
    readonly property color cMantle: "#181825"
    readonly property color cSurface1: "#45475a"
    readonly property string mono: "JetBrains Mono"

    function hm(mins) {
        if (mins === null || mins === undefined) return "—";
        var h = Math.floor(mins / 60), m = mins % 60;
        return h > 0 ? (h + "h " + m + "m") : (m + "m");
    }
    function refresh() { proc.running = false; proc.running = true; }

    Process {
        id: proc
        command: ["python3", panel.helper, "map-stats"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { panel.stats = JSON.parse(this.text); } catch (e) { /* keep last */ }
            }
        }
    }
    Timer {
        interval: 5000
        running: panel.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: panel.refresh()
    }

    component Stat: ColumnLayout {
        property string label: ""
        property string value: ""
        property color tint: panel.cText
        spacing: 1
        Text { text: value; color: tint; font.family: panel.mono; font.pixelSize: 20; font.bold: true }
        Text { text: label; color: panel.cMute; font.family: panel.mono; font.pixelSize: 10 }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: panel.stats.char ? ("Tracker · " + panel.stats.char) : "Session Tracker"
                color: panel.cYellow
                font.family: panel.mono
                font.pixelSize: 16
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                text: panel.stats.level ? ("Lv " + panel.stats.level) : ""
                color: panel.cBlue
                font.family: panel.mono
                font.pixelSize: 14
                font.bold: true
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: 18
            rowSpacing: 12
            Stat { label: "session"; value: panel.hm(panel.stats.session_min) }
            Stat { label: "maps run"; value: (panel.stats.maps_run !== undefined ? "" + panel.stats.maps_run : "—") }
            Stat { label: "maps / hr"; value: (panel.stats.maps_per_hour !== undefined ? "" + panel.stats.maps_per_hour : "—"); tint: panel.cGreen }
            Stat { label: "areas"; value: (panel.stats.areas_total !== undefined ? "" + panel.stats.areas_total : "—") }
            Stat { label: "deaths"; value: (panel.stats.deaths !== undefined ? "" + panel.stats.deaths : "—"); tint: panel.stats.deaths > 0 ? panel.cRed : panel.cText }
            Stat { label: "in area"; value: panel.hm(panel.stats.current_area_min) }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: panel.cSurface1 }

        // current area
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { text: "▸"; color: panel.cGreen; font.pixelSize: 14 }
            Text {
                text: panel.stats.current_area ? panel.stats.current_area : "—"
                color: panel.cText
                font.family: panel.mono
                font.pixelSize: 13
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                text: panel.stats.current_area_lvl ? ("lvl " + panel.stats.current_area_lvl) : ""
                color: panel.cSub
                font.family: panel.mono
                font.pixelSize: 11
            }
        }

        Text { text: "Recent"; color: panel.cMute; font.family: panel.mono; font.pixelSize: 11 }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            ColumnLayout {
                width: parent.width
                spacing: 4
                Repeater {
                    model: panel.stats.recent || []
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3
                            color: modelData.map ? panel.cGreen : panel.cMute
                        }
                        Text {
                            text: modelData.area
                            color: modelData.map ? panel.cText : panel.cSub
                            font.family: panel.mono
                            font.pixelSize: 12
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "lvl " + modelData.lvl
                            color: panel.cMute
                            font.family: panel.mono
                            font.pixelSize: 10
                        }
                        Text {
                            text: panel.hm(modelData.min)
                            color: panel.cSub
                            font.family: panel.mono
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }

        Text {
            text: "Session = since game launch. No XP number (not in Client.txt)."
            color: panel.cMute
            font.family: panel.mono
            font.pixelSize: 9
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
    }
}
