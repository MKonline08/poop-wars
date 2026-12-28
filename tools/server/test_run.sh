#!/bin/bash
# Tests the exported server files with run.sh on this PC: two matches with one person, then a stop signal.  test_run.sh <server.pck> <folder>
T="$(cd "$(dirname "$0")/.." && pwd)"
if [ -z "$NET_INSIDE" ]; then NET_INSIDE=1 exec "$T/heavy.sh" bash "$0" "$@"; fi
. "$T/godot.sh"; OUT="$(cygpath -m "$2" 2>/dev/null || echo "$2")"; mkdir -p "$OUT"
export GAME="$G" GAME_WORDS="--main-pack $(cygpath -m "$1" 2>/dev/null || echo "$1")" GAME_PORT=24660 GAME_NAME="Test server" GAME_MODE=trio GAME_MOST=9 GAME_BIND=127.0.0.1 GAME_FIND=0
export TMPDIR="$OUT"
cd "$OUT"; sh "$T/server/run.sh" > "$OUT/server.txt" 2>&1 &
s=$!
cd "$T/../game"
timeout 150 "$G" --headless --audio-driver Dummy --path . res://netcheck.tscn -- plan=server out="$OUT" name=one role=client port=24660 > "$OUT/one.txt" 2>&1 &
c=$!
for i in $(seq 1 130); do sleep 1; grep -q "came back" "$OUT/one.txt" && break; done
sleep 3
echo "stop signal"; kill -TERM $s; a=$(date +%s); wait $s; echo "server ended with $? after $(( $(date +%s) - a )) s"
wait $c
grep -h "SERVER\|^NET\|ERROR\|gd:" "$OUT/server.txt" "$OUT/one.txt" | grep -v Unreferenced
