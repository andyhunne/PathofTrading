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

PanelWindow {
    id: win
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0

    // Non-modal: only the toolbar + open widgets capture mouse input; everything
    // else falls through to the game.
    // Keyboard: OnDemand on Hyprland retains the keyboard even after you click
    // back to the game (per Quickshell docs), so default to None (game keeps the
    // keyboard) and only grab OnDemand during an explicit type session, dropping
    // back to None to hand the keyboard back.
    property bool typing: false
    WlrLayershell.keyboardFocus: win.typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // Ending a type session: setting None does NOT evict an existing keyboard
    // grab on Hyprland, so also dispatch focus straight back to the game window.
    Process { id: refocusGame }
    function endTyping() {
        win.typing = false;
        refocusGame.command = ["hyprctl", "dispatch", "focuswindow", "class:steam_app_2694490"];
        refocusGame.running = false;
        refocusGame.running = true;
    }
    // Hide/show the whole layer surface as one unit (remaps cleanly) rather than
    // gating each item + emptying the mask (which left the surface mapped-but-
    // blank and failed to repaint on return).
    visible: win.overlayShown
    mask: Region {
        Region { item: toolbar }
        Region { item: notepadW.open ? notepadW : null }
        Region { item: cheatW.open ? cheatW : null }
        Region { item: mapW.open ? mapW : null }
        Region { item: dumpW.open ? dumpW : null }
        Region { item: chatW.open ? chatW : null }
        Region { item: trackerW.open ? trackerW : null }
    }

    // --- Follow-PoE2 toggle: when on, the overlay only shows while the game is
    // the focused window (and stays up while you're interacting with it). ---
    property bool followGame: false
    // Set by the focus probe (keys off the focused workspace's last window).
    // The whole layer surface's visibility is bound to this.
    property bool overlayShown: true
    onFollowGameChanged: if (!followGame) overlayShown = true;

    // Quickshell.Hyprland's activeToplevel doesn't refresh on a bare workspace
    // switch, so poll `hyprctl activewindow` directly. Show only while the GAME
    // is the focused window, on whatever workspace it's on.
    Process {
        id: focusProbe
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var cls = "", ttl = "";
                try { var o = JSON.parse(this.text); cls = o.class || ""; ttl = o.title || ""; }
                catch (e) { /* no focused window */ }
                var isGame = (cls === "steam_app_2694490") || (ttl === "Path of Exile 2");
                win.overlayShown = (!win.followGame) || isGame;
            }
        }
    }
    Timer {
        interval: 350
        running: win.followGame
        repeat: true
        triggeredOnStart: true
        onTriggered: { focusProbe.running = false; focusProbe.running = true; }
    }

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

    // Module buttons shown on the menu bar.
    readonly property var modules: [
        { id: "notepad",     label: "Notepad",      ready: true  },
        { id: "cheatsheets", label: "Cheat Sheets", ready: true  },
        { id: "mapmods",     label: "Map Mods",     ready: true  },
        { id: "dump",        label: "Dump Sort",    ready: true  },
        { id: "chat",        label: "Chat",         ready: true  },
        { id: "tracker",     label: "Tracker",      ready: true  }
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
    function wstate(w) { return { x: Math.round(w.x), y: Math.round(w.y), open: w.open }; }
    function applyW(w, s) {
        if (!s) return;
        if (s.x !== undefined) w.x = s.x;
        if (s.y !== undefined) w.y = s.y;
        w.open = !!s.open;
    }
    function widgetFor(id) {
        if (id === "notepad") return notepadW;
        if (id === "cheatsheets") return cheatW;
        if (id === "mapmods") return mapW;
        if (id === "dump") return dumpW;
        if (id === "chat") return chatW;
        if (id === "tracker") return trackerW;
        return null;
    }
    function toggleModule(id) {
        var w = widgetFor(id);
        if (!w) return;
        w.open = !w.open;
        saveLayout();
    }
    function saveLayout() {
        var L = {
            toolbar: { x: Math.round(toolbar.x), y: Math.round(toolbar.y) },
            widgets: {
                notepad: wstate(notepadW),
                cheatsheets: wstate(cheatW),
                mapmods: wstate(mapW),
                dump: wstate(dumpW),
                chat: wstate(chatW),
                tracker: wstate(trackerW)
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
                    var ws = L.widgets || {};
                    win.applyW(notepadW, ws.notepad);
                    win.applyW(cheatW, ws.cheatsheets);
                    win.applyW(mapW, ws.mapmods);
                    win.applyW(dumpW, ws.dump);
                    win.applyW(chatW, ws.chat);
                    win.applyW(trackerW, ws.tracker);
                } catch (e) { /* no layout yet — keep defaults */ }
            }
        }
    }
    // Seed reference data, then refresh the panels once it lands.
    Process {
        id: seeder
        command: ["python3", win.helper, "seed-data"]
        onExited: { cheatRef.reload(); mapRef.reload(); dumpRef.reload(); chatRef.reload(); }
    }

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
                    property bool active: {
                        var w = win.widgetFor(modelData.id);
                        return w ? w.open : false;
                    }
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
                        onClicked: win.toggleModule(modelData.id)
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
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }
        onOpenChanged: if (!open) win.endTyping()   // closing releases keyboard

        NotepadEditor {
            id: notepadEditor
            anchors.fill: parent
            helper: win.helper
            cfgDir: win.cfgDir
            typing: win.typing
            onTypeRequested: win.typing = true
            onReleaseRequested: win.endTyping()
        }
    }

    FloatingWidget {
        id: cheatW
        title: "Cheat Sheets"
        width: 460
        height: 480
        x: 600
        y: 110
        open: false
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }
        RefPanel { id: cheatRef; anchors.fill: parent; dataPath: win.cfgDir + "/data/cheatsheets.json" }
    }

    FloatingWidget {
        id: mapW
        title: "Map Mods"
        width: 460
        height: 480
        x: 60
        y: 560
        open: false
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }
        RefPanel { id: mapRef; anchors.fill: parent; dataPath: win.cfgDir + "/data/map_mods.json" }
    }

    FloatingWidget {
        id: dumpW
        title: "Dump Sort"
        width: 460
        height: 480
        x: 600
        y: 560
        open: false
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }
        RefPanel { id: dumpRef; anchors.fill: parent; dataPath: win.cfgDir + "/data/dump_sorting.json" }
    }

    FloatingWidget {
        id: chatW
        title: "Chat Commands"
        width: 420
        height: 440
        x: 1140
        y: 110
        open: false
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }
        ChatPanel { id: chatRef; anchors.fill: parent; dataPath: win.cfgDir + "/data/chat_commands.json"; helper: win.helper }
    }

    FloatingWidget {
        id: trackerW
        title: "Tracker"
        width: 440
        height: 470
        x: 1140
        y: 580
        open: false
        onLayoutChanged: win.saveLayout()
        onRequestClose: { open = false; win.saveLayout(); }
        MapTracker { anchors.fill: parent; helper: win.helper }
    }
}
