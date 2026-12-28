#!/bin/bash
# Several games at once that play together on this PC, over 127.0.0.1 only. No sound, no mouse, low priority.
#   tools/net_test.sh <plan> <folder for what they write>       plans are game/scripts/test_net_<plan>.gd
# PEOPLE=2 clients, MODE=duo, SERVER=1 a headless server instead of a host that plays, LAG=80 LOSS=3 a bad line (tools/bad_line.py),
# PICTURES=1 small hidden windows instead of no window, TIME=150 seconds at most, POWERS="a b c" for the clients
T="$(cd "$(dirname "$0")" && pwd)"
if [ -z "$NET_INSIDE" ]; then NET_INSIDE=1 exec "$T/heavy.sh" bash "$0" "$@"; fi  # all of them together are one job
PLAN="$1"; OUT="$(cygpath -m "$2" 2>/dev/null || echo "$2")"; mkdir -p "$OUT"; rm -f "$OUT"/*.json "$OUT"/*.png "$OUT"/*.txt
cd "$T/../game" || exit 1
printf '[display]\nwindow/size/no_focus=true\n' > override.cfg
. "$T/godot.sh"
PORT=${PORT:-24560}; N=${PEOPLE:-2}; TIME=${TIME:-150}
VIEW="--headless"; [ -n "$PICTURES" ] && VIEW="--position 6000,6000 --resolution 640x400 --max-fps 40"
pids=()
stop() { for p in "${pids[@]}"; do kill "$p" 2>/dev/null; done; }
trap stop EXIT; trap 'exit 130' INT TERM
run() { # name, words...
  local who=$1; shift
  timeout "$TIME" "$G" $VIEW --audio-driver Dummy --path . res://netcheck.tscn -- plan=$PLAN out="$OUT" people=$N mode=${MODE:-duo} pictures=${PICTURES:-0} name=$who ${WORLD:+world=$WORLD} ${FILM:+film=$FILM} "$@" > "$OUT/$who.txt" 2>&1 &
  pids+=($!)
}
if [ -n "$SERVER" ]; then
  timeout "$TIME" "$G" --headless --audio-driver Dummy --path . res://netcheck.tscn -- server role=server plan=$PLAN out="$OUT" name=server port=$PORT mode=${MODE:-duo} bind=127.0.0.1 code=TEST ${WORLD:+world=$WORLD} ${SERVER_WORDS} > "$OUT/server.txt" 2>&1 &
  server=$!; pids+=($server)
else
  run host role=host port=$PORT
fi
TO=$PORT
if [ -n "$LAG$LOSS" ]; then
  TO=$((PORT + 1))
  python -I "$T/bad_line.py" $TO $PORT ${LAG:-0} ${LOSS:-0} > "$OUT/line.txt" 2>&1 &
  pids+=($!)
fi
sleep 2
clients=()
w=($POWERS)
for i in $(seq 1 $N); do run c$i role=client port=$TO power=${w[$((i-1))]}; clients+=($!); done
wait "${clients[@]}"
[ -z "$SERVER" ] && wait "${pids[0]}"
stop
wait 2>/dev/null
grep -h -E "^NET |^SERVER" "$OUT"/*.txt
for f in "$OUT"/*.txt; do grep -E "ERROR|WRONG|FAIL|gd:" "$f" | grep -v -i wasapi | sort | uniq -c | sort -rn | head -${LINES_MAX:-12} | sed "s|^|$(basename "$f" .txt): |"; done
python -I "$T/net_compare.py" "$OUT"
