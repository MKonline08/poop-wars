#!/bin/bash
# Puts the online changes together with a newer copy of the scripts. Reads that copy, writes only into the output folder.
#   tools/net_merge.sh <newer game/scripts> <output folder>
T="$(cd "$(dirname "$0")/.." && pwd)"; NEW="$1"; OUT="$2"; mkdir -p "$OUT"; W="$(mktemp -d)"
for f in "$T"/game/scripts/*.gd; do
  b=$(basename "$f")
  if [ ! -f "$T/net_base/$b" ]; then  # a new file, or one that was not touched
    case $b in net*.gd|lobby_online.gd|test_net*.gd) cp "$f" "$OUT/";; esac
    continue
  fi
  for x in "net:$f" "base:$T/net_base/$b" "new:$NEW/$b"; do tr -d '\r' < "${x#*:}" > "$W/${x%%:*}"; done  # other line ends are no change
  git merge-file -q -L newer -L base -L online "$W/new" "$W/base" "$W/net"; echo "$b: $? conflicts"
  cp "$W/new" "$OUT/$b"
done
rm -rf "$W"
