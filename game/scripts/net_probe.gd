class_name NetProbe
extends Node
## Asks the server every few seconds if it is there. It knocks like somebody who wants to come in, hears the server's first words
## and goes away again, so the server needs no second port for it. Two silent times in a row mean it is off: one can get lost.

signal told

const OFTEN := 4.0
const PATIENCE := 2.5

var state := ""  ## "" (does not know yet), "on" or "off"
var people := 0
var busy := false  ## A match is going on.
var rest := false  ## Somebody is connecting for real, so it keeps quiet.
var wire: SceneMultiplayer
var wait := 0.0
var age := 0.0
var silent := 0
var at := ""  ## Who is asked now.
var asking := -1  ## The number of a host name that is being looked up.

func _process(delta: float) -> void:
	if asking >= 0:
		age += delta
		var how := IP.get_resolve_item_status(asking)
		if how == IP.RESOLVER_STATUS_WAITING and age < 5.0:
			return
		var number := IP.get_resolve_item_address(asking) if how == IP.RESOLVER_STATUS_DONE else ""
		IP.erase_resolve_item(asking)
		asking = -1
		if number:
			Net.numbers[at.get_slice(":", 0)] = number
			call_at(number)
		else:
			heard(false)
		return
	if not wire:
		wait -= delta
		if wait <= 0.0 and not rest:
			knock()
		return
	age += delta
	wire.poll()
	if wire and (age > (1.0 if at.begins_with("192.168.") else PATIENCE) or wire.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED):
		done(false)

func now() -> void:
	## Do not wait for the next time.
	wait = 0.0

func knock() -> void:
	age = 0.0
	var all := places()
	at = Net.official if state == "on" and silent < 2 else all[silent % all.size()]
	var host := at.get_slice(":", 0)
	if host.is_valid_ip_address() or host == "localhost" or Net.numbers.has(host):
		call_at(Net.numbers.get(host, host))
	else:  # looking up a name can take seconds, and the game must not stop for it
		asking = IP.resolve_hostname_queue_item(host, IP.TYPE_IPV4)
		if asking < 0:
			heard(false)

func places() -> Array:
	return Net.places if Net.official in Net.places else [Net.official]

func call_at(number: String) -> void:
	var line := ENetMultiplayerPeer.new()
	age = 0.0
	if line.create_client(number, int(at.get_slice(":", 1))) != OK:
		heard(false)
		return
	line.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	wire = SceneMultiplayer.new()
	wire.server_relay = false
	wire.auth_callback = hear
	wire.multiplayer_peer = line

func hear(_peer: int, data: PackedByteArray) -> void:
	var said: Variant = bytes_to_var(data) if data.size() < 2000 else null
	if said is Dictionary and said.get("salt") is String:
		people = clampi(int(said.n), 0, 99) if said.get("n") is int else 0
		busy = said.get("busy") == true
		done.call_deferred(true)

func done(there: bool) -> void:
	if not wire:
		return
	wire.multiplayer_peer.close()
	wire = null
	heard(there)

func heard(there: bool) -> void:
	silent = 0 if there else silent + 1
	if there:
		Net.official = at
	else:
		Net.numbers.erase(at.get_slice(":", 0))  # maybe it has moved
	var sure := there or silent >= 2 * places().size()
	wait = OFTEN if sure else 0.3
	if sure:
		state = "on" if there else "off"
	told.emit()

func _exit_tree() -> void:
	if asking >= 0:
		IP.erase_resolve_item(asking)
	if wire:
		wire.multiplayer_peer.close()
		wire = null
