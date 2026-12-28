#!/bin/bash
# Keeps this PC calm: at most two heavy jobs at once, all at low priority.
#   tools/heavy.sh cmd args...      waits for a free slot, then runs the command
#   tools/heavy.sh -x cmd args...   waits until nothing else runs (speed tests, big Blender jobs)
Q="${TEMP:-/tmp}/survival_slots"; mkdir -p "$Q"
want=1; [ "$1" = "-x" ] && { want=2; shift; }
mine=()
free() { for s in "${mine[@]}"; do rm -rf "$s"; done; [ -n "$beat" ] && kill $beat 2>/dev/null; }
trap free EXIT; trap 'exit 130' INT TERM
while [ ${#mine[@]} -lt $want ]; do
  for i in 1 2; do
    s="$Q/$i"
    if [ -d "$s" ] && [ -n "$(find "$s" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then rm -rf "$s"; fi  # its owner is gone
    if [ ${#mine[@]} -lt $want ] && mkdir "$s" 2>/dev/null; then mine+=("$s"); fi
  done
  if [ ${#mine[@]} -lt $want ]; then
    # an exclusive job that holds one slot keeps it alive while it waits for the other
    for s in "${mine[@]}"; do touch -c "$s"; done
    if [ $want = 2 ] && [ ${#mine[@]} = 1 ] && [ "${mine[0]}" = "$Q/2" ]; then rm -rf "$Q/2"; mine=(); fi  # two of these never block each other
    sleep 1
  fi
done
( while sleep 10; do for s in "${mine[@]}"; do touch -c "$s" 2>/dev/null; done; done ) & beat=$!
nice -n 10 "$@"
