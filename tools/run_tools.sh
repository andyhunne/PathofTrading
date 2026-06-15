#!/bin/bash
# Toggle the Path of Trading tools overlay (Notepad, Cheat Sheets, etc.).
# Mirrors the price-check launch pattern. Bind this to a hotkey.

DIR="$(dirname "$(readlink -f "$0")")"

if pgrep -f "quickshell.*Tools.qml" >/dev/null; then
    pkill -f "quickshell.*Tools.qml"
else
    # Ensure the user's editable reference data exists before the UI reads it.
    python3 "$DIR/pot_tools.py" seed-data
    quickshell -p "$DIR/Tools.qml" &
fi
