/*
 * NotepadEditor - self-contained notepad module for the tools overlay.
 * Autosaves to notes.txt; supports Default / Emacs / Vim editing keybinds
 * (persisted in tools_settings.json). Fills its parent. GPLv3.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io

Item {
    id: ed
    property string helper: ""
    property string cfgDir: ""

    // Type-session state (drives the parent's keyboard grab).
    property bool typing: false
    signal typeRequested()
    signal releaseRequested()
    onTypingChanged: if (typing) notesArea.forceActiveFocus()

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

    property string editorMode: "default"   // default | emacs | vim
    property string vimPending: ""

    function focusEditor() { notesArea.forceActiveFocus(); }

    // ---- persistence ----
    Process {
        id: notesReader
        command: ["cat", ed.cfgDir + "/notes.txt"]
        stdout: StdioCollector {
            onStreamFinished: {
                notesArea.text = this.text;
                notesArea.cursorPosition = notesArea.length;
            }
        }
    }
    Process { id: notesSaver }
    Process { id: modeSaver }
    Timer {
        id: saveDebounce
        interval: 600
        onTriggered: {
            var payload = Qt.btoa(unescape(encodeURIComponent(notesArea.text)));
            notesSaver.command = ["python3", ed.helper, "save-notes", payload];
            notesSaver.running = false;
            notesSaver.running = true;
        }
    }
    Process {
        id: settingsReader
        command: ["cat", ed.cfgDir + "/tools_settings.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var s = JSON.parse(this.text);
                    if (s.editor_mode) ed.editorMode = s.editor_mode;
                } catch (e) { /* none yet */ }
            }
        }
    }
    function saveEditorMode(m) {
        modeSaver.command = ["python3", ed.helper, "set-editor-mode", m];
        modeSaver.running = false;
        modeSaver.running = true;
    }
    Component.onCompleted: {
        notesReader.running = true;
        settingsReader.running = true;
    }

    // ---- editor helpers (shared by emacs + vim) ----
    function clamp(p) { return Math.max(0, Math.min(p, notesArea.length)); }
    function lineBounds(pos) {
        var s = notesArea.text;
        var start = s.lastIndexOf("\n", pos - 1) + 1;
        var nl = s.indexOf("\n", pos);
        return [start, nl === -1 ? s.length : nl];
    }
    function moveH(d) { notesArea.cursorPosition = clamp(notesArea.cursorPosition + d); }
    function lineHome() { notesArea.cursorPosition = lineBounds(notesArea.cursorPosition)[0]; }
    function lineEnd()  { notesArea.cursorPosition = lineBounds(notesArea.cursorPosition)[1]; }
    function moveV(dir) {
        var s = notesArea.text, pos = notesArea.cursorPosition;
        var lb = lineBounds(pos), col = pos - lb[0];
        if (dir < 0) {
            if (lb[0] === 0) return;
            var pStart = s.lastIndexOf("\n", lb[0] - 2) + 1;
            notesArea.cursorPosition = Math.min(pStart + col, lb[0] - 1);
        } else {
            if (lb[1] >= s.length) return;
            var nStart = lb[1] + 1;
            var nl = s.indexOf("\n", nStart);
            notesArea.cursorPosition = Math.min(nStart + col, nl === -1 ? s.length : nl);
        }
    }
    function isWord(c) { return c !== undefined && /\w/.test(c); }
    function wordFwd() {
        var s = notesArea.text, i = notesArea.cursorPosition;
        while (i < s.length && !isWord(s[i])) i++;
        while (i < s.length && isWord(s[i])) i++;
        notesArea.cursorPosition = i;
    }
    function wordBack() {
        var s = notesArea.text, i = notesArea.cursorPosition;
        while (i > 0 && !isWord(s[i - 1])) i--;
        while (i > 0 && isWord(s[i - 1])) i--;
        notesArea.cursorPosition = i;
    }
    function delForward() { var p = notesArea.cursorPosition; if (p < notesArea.length) notesArea.remove(p, p + 1); }
    function killLine() {
        var p = notesArea.cursorPosition, lb = lineBounds(p);
        if (p === lb[1]) { if (lb[1] < notesArea.length) notesArea.remove(p, p + 1); }
        else notesArea.remove(p, lb[1]);
    }
    function deleteLine() {
        var p = notesArea.cursorPosition, lb = lineBounds(p);
        var start = lb[0], end = lb[1];
        if (end < notesArea.length) end++; else if (start > 0) start--;
        notesArea.remove(start, end);
        notesArea.cursorPosition = clamp(start);
    }
    function openBelow() { var lb = lineBounds(notesArea.cursorPosition); notesArea.cursorPosition = lb[1]; notesArea.insert(notesArea.cursorPosition, "\n"); }
    function openAbove() { var lb = lineBounds(notesArea.cursorPosition); notesArea.insert(lb[0], "\n"); notesArea.cursorPosition = lb[0]; }

    // ---- key routing per mode ----
    function handleKey(e) {
        if (e.key === Qt.Key_Escape) {
            // vim mid-edit handles its own Esc; otherwise Esc ends the type session
            var vimBusy = (ed.editorMode === "vim")
                          && (notesArea.vimMode === "insert" || ed.vimPending !== "");
            if (!vimBusy) { ed.releaseRequested(); e.accepted = true; return; }
        }
        if (ed.editorMode === "emacs") handleEmacs(e);
        else if (ed.editorMode === "vim") handleVim(e);
    }
    function handleEmacs(e) {
        if (e.modifiers & Qt.ControlModifier) {
            switch (e.key) {
            case Qt.Key_F: moveH(1);  e.accepted = true; break;
            case Qt.Key_B: moveH(-1); e.accepted = true; break;
            case Qt.Key_N: moveV(1);  e.accepted = true; break;
            case Qt.Key_P: moveV(-1); e.accepted = true; break;
            case Qt.Key_A: lineHome(); e.accepted = true; break;
            case Qt.Key_E: lineEnd();  e.accepted = true; break;
            case Qt.Key_D: delForward(); e.accepted = true; break;
            case Qt.Key_K: killLine();   e.accepted = true; break;
            }
        } else if (e.modifiers & Qt.AltModifier) {
            if (e.key === Qt.Key_F) { wordFwd();  e.accepted = true; }
            else if (e.key === Qt.Key_B) { wordBack(); e.accepted = true; }
        }
    }
    function handleVim(e) {
        if (notesArea.vimMode === "insert") {
            if (e.key === Qt.Key_Escape) { notesArea.vimMode = "normal"; e.accepted = true; }
            return;
        }
        if (e.key === Qt.Key_Escape) {
            if (ed.vimPending !== "") { ed.vimPending = ""; e.accepted = true; }
            return;
        }
        e.accepted = true;
        var pend = ed.vimPending; ed.vimPending = "";
        if (pend === "d") { if (e.key === Qt.Key_D) deleteLine(); return; }
        if (pend === "g") { if (e.key === Qt.Key_G) notesArea.cursorPosition = 0; return; }
        switch (e.key) {
        case Qt.Key_H: moveH(-1); break;
        case Qt.Key_L: moveH(1);  break;
        case Qt.Key_J: moveV(1);  break;
        case Qt.Key_K: moveV(-1); break;
        case Qt.Key_W: wordFwd();  break;
        case Qt.Key_B: wordBack(); break;
        case Qt.Key_0: lineHome(); break;
        case Qt.Key_Dollar: lineEnd(); break;
        case Qt.Key_X: delForward(); break;
        case Qt.Key_I: if (e.modifiers & Qt.ShiftModifier) lineHome(); notesArea.vimMode = "insert"; break;
        case Qt.Key_A: if (e.modifiers & Qt.ShiftModifier) lineEnd(); else moveH(1); notesArea.vimMode = "insert"; break;
        case Qt.Key_O: if (e.modifiers & Qt.ShiftModifier) openAbove(); else openBelow(); notesArea.vimMode = "insert"; break;
        case Qt.Key_G: if (e.modifiers & Qt.ShiftModifier) notesArea.cursorPosition = notesArea.length; else ed.vimPending = "g"; break;
        case Qt.Key_D: ed.vimPending = "d"; break;
        }
    }

    // ---- UI ----
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // type-session toggle / status
            Rectangle {
                Layout.preferredHeight: 22
                Layout.preferredWidth: typeLbl.implicitWidth + 16
                radius: 6
                color: ed.typing ? "#a6e3a1" : ed.cSurface2
                Text {
                    id: typeLbl
                    anchors.centerIn: parent
                    text: ed.typing ? "⌨ Typing — Esc to release" : "⌨ Click to type"
                    color: ed.typing ? ed.cBase : ed.cText
                    font.family: ed.mono
                    font.pixelSize: 10
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { if (ed.typing) ed.releaseRequested(); else ed.typeRequested(); }
                }
            }

            Rectangle {
                visible: ed.editorMode === "vim"
                radius: 4
                color: notesArea.vimMode === "insert" ? ed.cBlue : ed.cSurface2
                Layout.preferredHeight: 18
                Layout.preferredWidth: vimLbl.implicitWidth + 12
                Text {
                    id: vimLbl
                    anchors.centerIn: parent
                    text: notesArea.vimMode === "insert" ? "INSERT" : "NORMAL"
                    color: notesArea.vimMode === "insert" ? ed.cBase : ed.cText
                    font.family: ed.mono
                    font.pixelSize: 9
                    font.bold: true
                }
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [["default", "Def"], ["emacs", "Emacs"], ["vim", "Vim"]]
                delegate: Rectangle {
                    required property var modelData
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: mLbl.implicitWidth + 16
                    radius: 6
                    color: ed.editorMode === modelData[0] ? ed.cSurface2 : "transparent"
                    border.color: ed.cSurface1
                    border.width: 1
                    Text {
                        id: mLbl
                        anchors.centerIn: parent
                        text: modelData[1]
                        color: ed.editorMode === modelData[0] ? ed.cText : ed.cSub
                        font.family: ed.mono
                        font.pixelSize: 10
                        font.bold: ed.editorMode === modelData[0]
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            ed.editorMode = modelData[0];
                            notesArea.vimMode = "normal";
                            ed.saveEditorMode(modelData[0]);
                            notesArea.forceActiveFocus();
                        }
                    }
                }
            }

            Text {
                id: savedHint
                text: "saved"
                color: ed.cMute
                font.family: ed.mono
                font.pixelSize: 10
                opacity: 0
                NumberAnimation on opacity { id: savedFade; running: false; from: 1; to: 0; duration: 1500 }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: ed.cMantle
            radius: 8
            border.color: ed.cSurface1
            border.width: 1

            ScrollView {
                anchors.fill: parent
                anchors.margins: 8
                clip: true

                TextArea {
                    id: notesArea
                    focus: true
                    property string vimMode: "normal"
                    placeholderText: "Type your notes here…  (autosaves)"
                    color: ed.cText
                    placeholderTextColor: ed.cMute
                    font.family: ed.mono
                    font.pixelSize: 13
                    wrapMode: TextArea.Wrap
                    selectByMouse: true
                    background: null
                    onTextChanged: { saveDebounce.restart(); savedHint.opacity = 0; }
                    Keys.onPressed: (e) => ed.handleKey(e)
                }
            }

            // When not in a type session, a click anywhere in the editor starts
            // one (grabs the keyboard); once typing, it yields to the TextArea.
            MouseArea {
                anchors.fill: parent
                enabled: !ed.typing
                onClicked: ed.typeRequested()
            }
        }
    }

    Connections {
        target: notesSaver
        function onExited() { savedHint.opacity = 1; savedFade.restart(); }
    }
}
