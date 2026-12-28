#!/bin/sh
# Looks after the game server: starts it, stops it nicely, starts it again after a crash, and does what the panel asks for.
# Words are passed on, for example: run.sh mode=duo most=9. The same things can be set as GAME_PORT, GAME_NAME, GAME_MODE, GAME_MOST.
# With GAME_DESK=<folder> it shares that folder with the panel:  want (on or off), again (start anew), log.txt, state (what it does now).
GAME="${GAME:-$(dirname "$0")/server.x86_64}"
STOP="${TMPDIR:-/tmp}/stop_$$"
DESK="$GAME_DESK"
end=""
pid=""
rm -f "$STOP"
trap 'end=1' TERM INT

say() { [ -n "$DESK" ] && { echo "$1" > "$DESK/state.new" && mv -f "$DESK/state.new" "$DESK/state"; }; }
wanted() { [ -z "$end" ] && { [ -z "$DESK" ] || [ "$(cat "$DESK/want" 2>/dev/null)" != off ]; }; }
short() {  # the log never gets big
	[ -f "$DESK/log.txt" ] && [ "$(wc -c < "$DESK/log.txt")" -gt 400000 ] && tail -c 100000 "$DESK/log.txt" > "$DESK/log.new" && cat "$DESK/log.new" > "$DESK/log.txt" && rm -f "$DESK/log.new"
}
start() {
	rm -f "$STOP"
	if [ -n "$DESK" ]; then
		rm -f "$DESK/again" "$DESK/status.json"
		echo "--- start $(date '+%Y-%m-%d %H:%M:%S')" >> "$DESK/log.txt"
		"$GAME" --headless --audio-driver Dummy ${GAME_WORDS} -- server "$@" "stop=$STOP" >> "$DESK/log.txt" 2>&1 &
	else
		"$GAME" --headless --audio-driver Dummy ${GAME_WORDS} -- server "$@" "stop=$STOP" &
	fi
	pid=$!
	say on
}
stop() {  # everybody hears that it closed. After ten seconds it has to go
	touch "$STOP"
	n=0
	while kill -0 "$pid" 2>/dev/null; do
		n=$((n + 1))
		[ $n -gt 10 ] && kill -9 "$pid" 2>/dev/null
		sleep 1
	done
	wait "$pid" 2>/dev/null; code=$?
	pid=""
	rm -f "$STOP"
}

[ -n "$DESK" ] && mkdir -p "$DESK"
code=0
while [ -z "$end" ]; do
	if ! wanted; then
		say off
		sleep 1
		continue
	fi
	start "$@"
	began=$(date +%s)
	while kill -0 "$pid" 2>/dev/null && wanted && [ ! -f "$DESK/again" ]; do
		sleep 1
		[ -n "$DESK" ] && short
	done
	if kill -0 "$pid" 2>/dev/null; then
		say stopping
		stop
	else  # it ended by itself
		wait "$pid"; code=$?
		pid=""
		[ -z "$DESK" ] && break
		echo "--- ended by itself with $code" >> "$DESK/log.txt"
		say crashed
		[ $(($(date +%s) - began)) -lt 60 ] && sleep 10 || sleep 2
	fi
done
[ -n "$DESK" ] && say off
exit $code
