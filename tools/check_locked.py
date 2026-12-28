"""Is a game really locked? check_locked.py <PoopWars.exe> [key file]
Reads the pack at the end of the exe, as anybody could, and looks for things that must not be readable."""
import struct, sys
d = open(sys.argv[1], "rb").read()
at = d.rfind(b"GDPC", 0, len(d) - 4)
size = struct.unpack("<Q", d[-12:-4])[0]
start = len(d) - 12 - size
pack = d[start:-12]
assert pack[:4] == b"GDPC", "no pack found"
version, a, b, c, flags = struct.unpack("<IIIII", pack[4:24])
print("pack %.1f MB, format %d, Godot %d.%d.%d, list of files locked: %s" % (len(pack) / 1e6, version, a, b, c, bool(flags & 1)))
bad = 0
for word in [b"res://", b"scripts/", b".gdc", b"GDSC", b"OggS", b"RSRC", b"GST2", b"RSCC", b"analyzing-spreads", b"192.168.50", b"[gd_scene", b"net_party"]:
    n = pack.count(word)
    if n > (3 if len(word) == 4 else 0):
        bad += 1
        print("  readable:", word.decode(), n)
if len(sys.argv) > 2:
    key = open(sys.argv[2]).read().strip()
    print("key as text in the exe:", key.encode() in d or key.upper().encode() in d)
print("LOCKED" if flags & 1 and not bad else "NOT LOCKED")
