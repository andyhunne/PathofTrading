/*
 * Path of Trading - Tools overlay (EE2-style).
 * A draggable menu bar spawns independent, draggable module widgets. Each
 * widget's position + open state persists to layout.json and is restored on
 * reopen. Always non-modal: keyboard focus on click, input masked to the
 * toolbar + open widgets so the game stays playable around them. GPLv3.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland

PanelWindow {
    id: win
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    focusable: true

    // Non-modal: only the toolbar + open widgets capture input; everything else
    // falls through to the game. Keyboard is grabbed only when you click in.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    mask: Region {
        Region { item: win.overlayShown ? toolbar : null }
        Region { item: (win.overlayShown && notepadW.open) ? notepadW : null }
    }

    // --- Follow-PoE2 toggle: when on, the overlay only shows while the game is
    // the focused window (and stays up while you're interacting with it). ---
    property bool followGame: false
    property bool gameFocused: false
    property bool activeEmpty: true
    // Show unless follow is on AND a *different* real app holds focus. Empty
    // (our own layer surface / nothing) keeps us visible while interacting.
    readonly property bool overlayShown: !followGame || gameFocused || activeEmpty

    function recomputeFocus() {
        var tl = Hyprland.activeToplevel;
        var ttl = tl ? (tl.title || "") : "";
        var cls = (tl && tl.lastIpcObject) ? (tl.lastIpcObject["class"] || "") : "";
        win.gameFocused = (ttl === "Path of Exile 2") || (cls === "steam_app_2694490");
        win.activeEmpty = (ttl === "" && cls === "");
    }
    // The deep activeToplevel.lastIpcObject binding doesn't re-fire on a bare
    // workspace switch, so recompute imperatively on the focus signals...
    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { win.recomputeFocus(); }
        function onFocusedWorkspaceChanged() { win.recomputeFocus(); }
        function onFocusedMonitorChanged() { win.recomputeFocus(); }
    }
    // ...plus a cheap safety-net poll while following, so it always re-shows
    // within ~0.4s of returning to the game even if a signal is missed.
    Timer { interval: 400; running: win.followGame; repeat: true; onTriggered: win.recomputeFocus() }

    // Catppuccin Mocha
    readonly property color base: "#1e1e2e"
    readonly property color mantle: "#181825"
    readonly property color text: "#cdd6f4"
    readonly property color blue: "#89b4fa"
    readonly property color yellow: "#f9e2af"
    readonly property color surface1: "#45475a"
    readonly property color surface2: "#585b70"
    readonly property color subtext0: "#a6adc8"
    readonly property color red: "#f38ba8"
    readonly property string mono: "JetBrains Mono"

    readonly property string cfgDir: Quickshell.env("HOME") + "/.config/pathoftrading-v1.0"
    readonly property string helper: Quickshell.env("HOME") + "/code/PathofTrading/tools/pot_tools.py"

    // Module buttons shown on the menu bar. Only "notepad" is wired this pass;
    // the rest convert to widgets next.
    readonly property var modules: [
        { id: "notepad",     label: "Notepad",      ready: true  },
        { id: "cheatsheets", label: "Cheat Sheets", ready: false },
        { id: "mapmods",     label: "Map Mods",     ready: false },
        { id: "dump",        label: "Dump Sort",    ready: false },
        { id: "chat",        label: "Chat",         ready: false }
    ]

    // ---------------- layout persistence ----------------
    Process { id: layoutSaver }
    Timer {
        id: layoutSaveDebounce
        interval: 400
        property string payload: ""
        onTriggered: {
            layoutSaver.command = ["python3", win.helper, "save-layout",
                                   Qt.btoa(unescape(encodeURIComponent(payload)))];
            layoutSaver.running = false;
            layoutSaver.running = true;
        }
    }
    function saveLayout() {
        var L = {
            toolbar: { x: Math.round(toolbar.x), y: Math.round(toolbar.y) },
            widgets: {
                notepad: { x: Math.round(notepadW.x), y: Math.round(notepadW.y), open: notepadW.open }
            }
        };
        layoutSaveDebounce.payload = JSON.stringify(L);
        layoutSaveDebounce.restart();
    }
    Process {
        id: layoutReader
        command: ["cat", win.cfgDir + "/layout.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var L = JSON.parse(this.text);
                    if (L.toolbar) { toolbar.x = L.toolbar.x; toolbar.y = L.toolbar.y; }
                    var nw = L.widgets && L.widgets.notepad;
                    if (nw) { notepadW.x = nw.x; notepadW.y = nw.y; notepadW.open = !!nw.open; }
                } catch (e) { /* no layout yet — keep defaults */ }
            }
        }
    }
    // Seed reference data (used once those modules become widgets)
    Process { id: seeder; command: ["python3", win.helper, "seed-data"] }

    // Follow-PoE2 setting persistence
    Process { id: followSaver }
    function saveFollowGame() {
        followSaver.command = ["python3", win.helper, "set-follow-game", win.followGame ? "1" : "0"];
        followSaver.running = false;
        followSaver.running = true;
    }
    Process {
        id: settingsReader
        command: ["cat", win.cfgDir + "/tools_settings.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var s = JSON.parse(this.text);
                    win.followGame = !!s.follow_game;
                } catch (e) { /* none yet */ }
            }
        }
    }

    Component.onCompleted: {
        seeder.running = true;
        layoutReader.running = true;
        settingsReader.running = true;
        recomputeFocus();
    }

    // ======================= MENU BAR =======================
    Rectangle {
        id: toolbar
        x: 40
        y: 40
        width: barRow.implicitWidth + 24
        height: 44
        radius: 12
        color: win.base
        border.color: win.surface2
        border.width: 1
        visible: win.overlayShown

        // drag handle (beneath the buttons)
        MouseArea {
            anchors.fill: parent
            property point lp
            onPressed: (m) => lp = Qt.point(m.x, m.y)
            onPositionChanged: (m) => {
                if (pressed) { toolbar.x += m.x - lp.x; toolbar.y += m.y - lp.y; }
            }
            onReleased: win.saveLayout()
        }

        RowLayout {
            id: barRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: "PoT"
                color: win.blue
                font.family: win.mono
                font.pixelSize: 13
                font.weight: Font.Black
                Layout.leftMargin: 2
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: win.surface2 }

            Repeater {
                model: win.modules
                delegate: Rectangle {
                    id: modBtn
                    required property var modelData
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: bLbl.implicitWidth + 20
                    radius: 8
                    property bool active: modelData.id === "notepad" && notepadW.open
                    color: modBtn.active ? win.surface2 : (bHover.hovered && modelData.ready ? win.surface1 : "transparent")
                    opacity: modelData.ready ? 1.0 : 0.45

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            id: bLbl
                            text: modelData.label
                            color: win.text
                            font.family: win.mono
                            font.pixelSize: 12
                            font.bold: modBtn.active
                        }
                        Text {
                            visible: !modelData.ready
                            text: "•"
                            color: win.yellow
                            font.pixelSize: 14
                        }
                    }

                    HoverHandler { id: bHover }
                    MouseArea {
                        anchors.fill: parent
                        enabled: modelData.ready
                        onClicked: {
                            if (modelData.id === "notepad") {
                                notepadW.open = !notepadW.open;
                                win.saveLayout();
                                if (notepadW.open) notepadEditor.focusEditor();
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: win.surface2 }

            // Follow-PoE2 toggle
            Rectangle {
                Layout.preferredHeight: 28
                Layout.preferredWidth: lockLbl.implicitWidth + 20
                radius: 8
                color: win.followGame ? win.blue : (lockHover.hovered ? win.surface1 : "transparent")
                border.color: win.surface2
                border.width: 1
                Text {
                    id: lockLbl
                    anchors.centerIn: parent
                    text: win.followGame ? "Follow PoE2 ✓" : "Follow PoE2"
                    color: win.followGame ? win.base : win.subtext0
                    font.family: win.mono
                    font.pixelSize: 11
                    font.bold: win.followGame
                }
                HoverHandler { id: lockHover }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { win.followGame = !win.followGame; win.saveFollowGame(); }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 22; color: win.surface2 }

            // close the whole overlay
            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 12
                color: closeHover.hovered ? win.red : "transparent"
                border.color: win.surface2
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "✕"
                    color: closeHover.hovered ? win.base : win.subtext0
                    font.pixelSize: 12
                    font.bold: true
                }
                HoverHandler { id: closeHover }
                MouseArea { anchors.fill: parent; onClicked: Qt.quit() }
            }
        }
    }

    // ======================= MODULE WIDGETS =======================
    FloatingWidget {
        id: notepadW
        title: "Notepad"
        width: 520
        height: 420
        x: 60
        y: 110
        open: false
        gate: win.overlayShown
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }

        NotepadEditor {
            id: notepadEditor
            anchors.fill: parent
            helper: win.helper
            cfgDir: win.cfgDir
        }
    }
}
