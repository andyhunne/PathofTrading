/*
 * FloatingWidget - an independently draggable, closable module frame for the
 * EE2-style tools overlay. Holds one module's content; its position + open
 * state are persisted by the parent. GPLv3.
 *
 * Usage:
 *   FloatingWidget { title: "Notepad"; open: true
 *       SomeContent { anchors.fill: parent }
 *   }
 */

import QtQuick
import QtQuick.Layouts

Item {
    id: w
    property string title: ""
    property bool open: false
    property bool gate: true     // external visibility gate (e.g. follow-PoE2)
    visible: open && gate

    // emitted when the user finishes dragging or closes — parent persists layout
    signal layoutChanged()
    signal requestClose()

    // content goes into the body area
    default property alias content: body.data

    // Catppuccin Mocha
    readonly property color cBase: "#1e1e2e"
    readonly property color cMantle: "#181825"
    readonly property color cText: "#cdd6f4"
    readonly property color cSurface1: "#45475a"
    readonly property color cSurface2: "#585b70"
    readonly property color cRed: "#f38ba8"

    width: 520
    height: 420

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: w.cBase
        border.color: w.cSurface2
        border.width: 1
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // ---- title bar: drag handle + close ----
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                color: w.cMantle

                MouseArea {
                    anchors.fill: parent
                    property point lp
                    onPressed: (m) => lp = Qt.point(m.x, m.y)
                    onPositionChanged: (m) => {
                        if (pressed) { w.x += m.x - lp.x; w.y += m.y - lp.y; }
                    }
                    onReleased: w.layoutChanged()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 6
                    Text {
                        text: w.title
                        color: w.cText
                        font.family: "JetBrains Mono"
                        font.pixelSize: 12
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 9
                        color: closeHover.hovered ? w.cRed : w.cSurface2
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: w.cBase
                            font.pixelSize: 11
                            font.bold: true
                        }
                        HoverHandler { id: closeHover }
                        MouseArea { anchors.fill: parent; onClicked: w.requestClose() }
                    }
                }
            }

            // ---- body: module content fills this ----
            Item {
                id: body
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}
