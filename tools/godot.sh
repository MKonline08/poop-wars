# Finds Godot on this PC, the ARM or the normal one. Used by the other scripts.
for G in "$HOME/Godot-arm64/Godot_v4.8-stable_windows_arm64_console.exe" "$HOME/Godot/Godot_v4.8-stable_win64_console.exe"; do [ -f "$G" ] && break; done
