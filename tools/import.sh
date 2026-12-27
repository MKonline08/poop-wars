#!/bin/bash
# Imports new files and shows script mistakes:  tools/import.sh
cd "$(dirname "$0")/../game" && ../tools/heavy.sh "$HOME/Godot-arm64/Godot_v4.8-stable_windows_arm64_console.exe" --path . --headless --import 2>&1 | grep -iE "error|gd:" | head -${1:-30}
