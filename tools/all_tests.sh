#!/bin/bash
# Runs every test, two at a time, and keeps what each one says:  tools/all_tests.sh [folder] [test ...]
T="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$T/../previews/logs}"; shift
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
[ $# = 0 ] && set -- walk worlds icons menu pause break animals ways stand keys guns held food powers powers2 blocked bots buildings climbs clipping flight flow inside items loot match moves newguns paths pieces powers3 storm sounds inventory slide grip overlap reload roof aim
printf '%s\n' "$@" | xargs -P 2 -I{} bash -c 'LINES_MAX=400 TIME=${TIME:-170} "'"$T"'/hidden_test.sh" {} > "'"$OUT"'/{}.txt" 2>&1; echo "{} $(grep -c -E "ERROR|WRONG|FAIL" "'"$OUT"'/{}.txt") problems, $(wc -l < "'"$OUT"'/{}.txt") lines"'
