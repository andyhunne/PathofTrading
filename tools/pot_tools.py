#!/usr/bin/env python3
# Path of Trading - Tools helper (notepad, chat, xp, ...)
# GPLv3, same as the rest of the project.
#
# Thin IO/action helper invoked by Tools.qml via Quickshell Process calls.
# Mirrors the backend.py pattern: QML stays logic-light, Python does the work.

import sys
import os
import re
import json
import time
import base64
import shutil
import subprocess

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


# ---------------- chat commands (EE2 parity) ----------------

CLIENT_TXT_CANDIDATES = [
    "~/.local/share/Steam/steamapps/common/Path of Exile 2/logs/Client.txt",
    "~/.steam/steam/steamapps/common/Path of Exile 2/logs/Client.txt",
    "~/Games/Steam/steamapps/common/Path of Exile 2/logs/Client.txt",
]


def find_client_txt():
    """Locate PoE2 Client.txt; cache the path in settings once found."""
    s = load_settings()
    p = s.get("client_txt")
    if p and os.path.exists(p):
        return p
    import glob
    cands = [os.path.expanduser(c) for c in CLIENT_TXT_CANDIDATES]
    for root in ("~/.local/share/Steam", "~/.steam/steam", "~/Games/Steam"):
        cands += glob.glob(os.path.expanduser(root + "/steamapps/common/Path of Exile 2/logs/Client.txt"))
    for c in cands:
        if os.path.exists(c):
            s["client_txt"] = c
            try:
                tmp = SETTINGS_PATH + ".tmp"
                with open(tmp, "w", encoding="utf-8") as f:
                    json.dump(s, f)
                os.replace(tmp, SETTINGS_PATH)
            except Exception:
                pass
            return c
    return None


_WHISPER_RE = re.compile(r'@(?:From|To) (?:<[^>]+> )?([^\s:]+):')


def get_last_whisperer():
    """Character name from the most recent whisper (received or sent). Scans
    backward from EOF in chunks, so it works even on a multi-MB Client.txt."""
    p = find_client_txt()
    if not p:
        return None
    try:
        size = os.path.getsize(p)
        with open(p, "rb") as f:
            chunk = 1_000_000
            pos = size
            buf = b""
            while pos > 0 and (size - pos) <= 20_000_000:
                step = min(chunk, pos)
                pos -= step
                f.seek(pos)
                buf = f.read(step) + buf
                matches = list(_WHISPER_RE.finditer(buf.decode("utf-8", "replace")))
                if matches:
                    return matches[-1].group(1)
    except Exception:
        return None
    return None


def apply_last(text):
    """EE2 rules: leading @last -> whisper ('@Name ...'); trailing/other @last
    -> bare character name. Returns None if @last is needed but no whisperer."""
    if "@last" not in text:
        return text
    name = get_last_whisperer()
    if not name:
        return None
    if text.startswith("@last"):
        return "@" + name + text[len("@last"):]
    return text.replace("@last", name)


def _ydotool_env():
    runtime = os.environ.get("XDG_RUNTIME_DIR", "/run/user/%d" % os.getuid())
    return {**os.environ, "YDOTOOL_SOCKET": os.path.join(runtime, ".ydotool_socket")}


def chat(b64):
    """Send a chat command into the game: Enter (open chat) -> type -> Enter."""
    text = _decode(b64).strip()
    if not text:
        return
    if "@last" in text:
        text = apply_last(text)
        if text is None:
            subprocess.run(["notify-send", "Path of Trading", "No recent whisper for @last"])
            return
    env = _ydotool_env()
    subprocess.run(["ydotool", "key", "28:1", "28:0"], env=env)   # Enter = open chat
    time.sleep(0.08)
    subprocess.run(["ydotool", "type", "-d", "12", "--", text], env=env)
    time.sleep(0.08)
    subprocess.run(["ydotool", "key", "28:1", "28:0"], env=env)   # Enter = send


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
    elif cmd == "chat":
        chat(arg)
    elif cmd == "notes-path":
        print(NOTES_PATH)


if __name__ == "__main__":
    main()
