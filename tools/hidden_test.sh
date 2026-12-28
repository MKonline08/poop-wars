#!/bin/bash
# Tests never make a sound on the speakers (the Dummy driver).
# Runs a game test in a hidden window that cannot take over the mouse:  tools/hidden_test.sh held
# WORLD=123 tools/hidden_test.sh walk    plays random world 123 instead of the first map
# LINES_MAX=90 shows more lines, TIME=90 gives it more seconds, ALONE=1 waits until nothing else runs (for speed tests)
# PART=look goes to the test as a second word
T="$(cd "$(dirname "$0")" && pwd)"
cd "$T/../game" || exit 1
printf '[display]\nwindow/size/no_focus=true\n' > override.cfg
# override.cfg stays (git ignores it): tests that wait for their turn need it too
. "$T/godot.sh"
"$T/heavy.sh" ${ALONE:+-x} timeout ${TIME:-55} "$G" --audio-driver Dummy --path . --position 6000,6000 ${2:+--resolution $2} res://check.tscn -- "$1" $PART ${WORLD:+world=$WORLD} 2>&1 | grep -v -i wasapi | grep -E "ERROR|SCRIPT|SHADER|gd:|^[A-Z]+ " | grep -v "^WARNING" | uniq -c | head -${LINES_MAX:-40}
