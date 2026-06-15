#!/usr/bin/env python3
# Path of Trading - Tools helper (notepad, chat, xp, ...)
# GPLv3, same as the rest of the project.
#
# Thin IO/action helper invoked by Tools.qml via Quickshell Process calls.
# Mirrors the backend.py pattern: QML stays logic-light, Python does the work.

import sys
import os
import json
import base64
import shutil

CONFIG_DIR = os.path.expanduser("~/.config/pathoftrading-v1.0")
os.makedirs(CONFIG_DIR, exist_ok=True)
NOTES_PATH = os.path.join(CONFIG_DIR, "notes.txt")
SETTINGS_PATH = os.path.join(CONFIG_DIR, "tools_settings.json")
LAYOUT_PATH = os.path.join(CONFIG_DIR, "layout.json")

# Reference data: shipped defaults live next to this script in data/;
# the user's editable copies live under the config dir.
DATA_DIR_REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
DATA_DIR_USER = os.path.join(CONFIG_DIR, "data")

VALID_EDITOR_MODES = {"default", "emacs", "vim"}


def _decode(b64):
    """Decode a UTF-8 base64 payload produced on the QML side with
    Qt.btoa(unescape(encodeURIComponent(text)))."""
    try:
        return base64.b64decode(b64).decode("utf-8", "replace")
    except Exception:
        return ""


def save_notes(b64):
    data = _decode(b64)
    tmp = NOTES_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(data)
    os.replace(tmp, NOTES_PATH)  # atomic, avoids truncation races


def load_settings():
    try:
        with open(SETTINGS_PATH, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def set_editor_mode(mode):
    if mode not in VALID_EDITOR_MODES:
        return
    s = load_settings()
    s["editor_mode"] = mode
    tmp = SETTINGS_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(s, f)
    os.replace(tmp, SETTINGS_PATH)


def save_layout(b64):
    """Persist widget positions / open-state (JSON). Validated before write."""
    data = _decode(b64)
    try:
        json.loads(data)
    except Exception:
        return
    tmp = LAYOUT_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(data)
    os.replace(tmp, LAYOUT_PATH)


def set_follow_game(v):
    s = load_settings()
    s["follow_game"] = str(v).lower() in ("1", "true", "yes")
    tmp = SETTINGS_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(s, f)
    os.replace(tmp, SETTINGS_PATH)


def seed_data():
    """Copy any missing default reference files into the user's editable
    data dir. Never overwrites — user edits are preserved across updates."""
    os.makedirs(DATA_DIR_USER, exist_ok=True)
    if not os.path.isdir(DATA_DIR_REPO):
        return
    for fn in os.listdir(DATA_DIR_REPO):
        if not fn.endswith(".json"):
            continue
        dst = os.path.join(DATA_DIR_USER, fn)
        if not os.path.exists(dst):
            shutil.copyfile(os.path.join(DATA_DIR_REPO, fn), dst)


def main():
    if len(sys.argv) < 2:
        return
    cmd = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else ""
    if cmd == "save-notes":
        save_notes(arg)
    elif cmd == "set-editor-mode":
        set_editor_mode(arg)
    elif cmd == "seed-data":
        seed_data()
    elif cmd == "save-layout":
        save_layout(arg)
    elif cmd == "set-follow-game":
        set_follow_game(arg)
    elif cmd == "notes-path":
        print(NOTES_PATH)


if __name__ == "__main__":
    main()
