class_name NetParty
extends Node
## Friends who play together on the server: one gets a code, the others type it in, and then they always go into the same match and the
## same team. It is a part of Net on both sides and has the same name everywhere, so the calls find each other.
## On the server parties is the truth. The others only see their own party, never the codes of somebody else.

const MOST := 3
const TRIES := 8  ## So many wrong codes, then he has to go.

signal changed

var net: Net
# on the server
var parties := {}  ## code -> [peer, ...], the first one leads
var going := {}  ## code -> true: they pressed PLAY
var wrong := {}  ## peer -> how many wrong codes
# on the PC of a player
var code := ""
var members := []  ## [{id, name, looks, playing}], the first one leads
var ready_ := false
var why := ""

func clear() -> void:
	parties = {}
	going = {}
	wrong = {}
	code = ""
	members = []
	ready_ = false

# ------------------------------------------------------------------ the server
func of(peer: int) -> String:
	for c: String in parties:
		if peer in parties[c]:
			return c
	return ""

func idle(peer: int) -> bool:
	## In a party that only stands in the lobby. He does not take a place in the room.
	var c := of(peer)
	return c != "" and not going.has(c) and not net.people[peer].playing

func settle(peer: int) -> void:
	## Whoever is in a party is ready when his party is.
	var c := of(peer)
	if c and net.people.has(peer):
		net.people[peer].ready = going.has(c) and not net.people[peer].playing

func left(peer: int) -> void:
	wrong.erase(peer)
	var c := of(peer)
	if not c:
		return
	parties[c].erase(peer)
	if parties[c].is_empty():
		parties.erase(c)
		going.erase(c)
	else:
		tell(c)

func started(players: Array) -> void:
	## A match begins with these.
	for c: String in going.keys():
		if parties[c].any(func(p): return p in players):
			going.erase(c)
			for p in parties[c]:
				net.people[p].ready = false
			tell(c)

func over() -> void:
	for c: String in parties:
		tell(c)

func tell(c: String) -> void:
	var all := []
	for p in parties[c]:
		all.append({"id": p, "name": net.people[p].name, "looks": net.people[p].looks, "playing": net.people[p].playing})
	for p in parties[c]:
		hear.rpc_id(p, c, all, going.has(c), "")

@rpc("any_peer", "call_remote", "reliable")
func ask(what: Variant, more: Variant) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not net.hosting or not net.server or not net.allowed(peer, 150) or not what is String or not more is String:
		return
	var c := of(peer)
	var p: Dictionary = net.people[peer]
	match what:
		"new", "join":
			if c or p.playing or p.ready:
				return
			if what == "new":
				c = Net.random_code()
				while parties.has(c):
					c = Net.random_code()
				parties[c] = [peer]
			else:
				c = (more as String).substr(0, 8).strip_edges().to_upper()
				var no := ""
				if not parties.has(c):
					wrong[peer] = wrong.get(peer, 0) + 1
					if wrong[peer] >= TRIES:
						net.kick(peer, "Too many wrong codes")
						return
					no = "No party has this code"
				elif parties[c].size() >= MOST:
					no = "This party is full"
				elif going.has(c):
					no = "This party is starting a match right now"
				if no:
					hear.rpc_id(peer, "", [], false, no)
					return
				parties[c].append(peer)
			tell(c)
		"go":  # the first one says when, and what they play
			if not c or parties[c][0] != peer:
				return
			if more in ["solo", "duo", "trio"]:
				p.wish = more
			going[c] = true
			for q in parties[c]:
				settle(q)
			tell(c)
		"stop":
			if not c or not going.has(c):
				return
			going.erase(c)
			for q in parties[c]:
				settle(q)
			tell(c)
		_:
			return
	net.roster()

func seats(teams: int, size: int) -> Array:
	## Who sits where: a list of peers, 0 is a bot, one team after the other. A party is never torn apart if a team has room for it.
	var full := []
	for i in teams:
		full.append([])
	var groups := []
	var seen := []
	for peer in net.ready_ones():
		if peer in seen:
			continue
		var c := of(peer)
		var group: Array = parties[c].filter(func(q): return net.people[q].ready and not net.people[q].playing) if c else [peer]
		seen.append_array(group)
		if group.size() > size:  # the panel has set a smaller mode
			for q in group:
				groups.append([q])
		else:
			groups.append(group)
	var singles := groups.filter(func(g): return g.size() == 1)
	for group in groups.filter(func(g): return g.size() > 1) + singles:
		for t in full:
			if t.size() + group.size() <= size:
				t.append_array(group)
				break
	var out := []
	for t in full:
		for i in size:
			out.append(t[i] if i < t.size() else 0)
	return out

func biggest() -> int:
	var n := 1
	for c in going:
		n = maxi(n, parties[c].size())
	return n

# ------------------------------------------------------------------ the PC of a player
func in_it() -> bool:
	return code != ""

func leads() -> bool:
	return code != "" and not members.is_empty() and members[0].id == net.my_id()

@rpc("authority", "call_remote", "reliable")
func hear(code_: String, all: Array, go: bool, no: String) -> void:
	code = Net.clean(code_, 8)
	members = all
	ready_ = go
	why = Net.clean(no, 80)
	changed.emit()

func say(what: String, more := "") -> void:
	if net.state == "room" and not net.hosting:
		ask.rpc_id(1, what, more)
