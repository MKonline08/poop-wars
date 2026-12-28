#!/bin/bash
# Makes the locked Windows versions: build_games.sh <folder for them> [x64] [arm64]
# KEY_FILE: the key. ENGINES: folder with engine_x86_64.exe and engine_arm64.exe, made with that same key (Actions > Engine).
cd "$(dirname "$0")/.." || exit 1
. tools/godot.sh
KEY_FILE="${KEY_FILE:-../secret/game.key}"; ENGINES="$(cd "${ENGINES:-../build}" && pwd)"
export GODOT_SCRIPT_ENCRYPTION_KEY="$(cat "$KEY_FILE")"
[ ${#GODOT_SCRIPT_ENCRYPTION_KEY} = 64 ] || { echo "no key"; exit 1; }
out="$1"; shift; [ $# = 0 ] && set -- x64 arm64
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cp -r game/. "$work/"; rm -f "$work/override.cfg"
win() { command -v cygpath > /dev/null && cygpath -m "$1" || echo "$1"; }
python - "$(win "$work")/export_presets.cfg" "$(win "$ENGINES")" <<'P'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
s = re.sub(r'(binary_format/architecture="(x86_64|arm64)")(?=\n(?:(?!\[preset)[\s\S])*application/product_name)', lambda m: 'custom_template/release="%s/engine_%s.exe"\n%s' % (sys.argv[2], m[2], m[1]), s)
open(sys.argv[1], "w", encoding="utf-8").write(s)
P
for a in "$@"; do
	[ "$a" = x64 ] && name="Windows x64" || name="Windows ARM"
	mkdir -p "$out/$a"
	"$G" --headless --path "$(win "$work")" --export-release "$name" "$(win "$(cd "$out/$a" && pwd)")/PoopWars.exe" > "$out/$a.log" 2>&1
	[ -s "$out/$a/PoopWars.exe" ] && echo "$a made" || echo "$a FAILED"; grep -E "Parse Error|SCRIPT ERROR|ERROR: .*(ncrypt|emplate)" "$out/$a.log" | head -5
done
