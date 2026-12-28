#!/bin/bash
# Imports new files and shows script mistakes:  tools/import.sh
cd "$(dirname "$0")/../game" && . ../tools/godot.sh && ../tools/heavy.sh "$G" --path . --headless --import 2>&1 | grep -iE "error|gd:" | head -${1:-30}
