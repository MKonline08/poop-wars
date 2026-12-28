class_name NetGhost
extends RefCounted
## The body here of somebody who plays on another PC. His own game moves him, this puts him where he says he is.
##
## On the host it is a guest: his game sends where he stands and which buttons he holds. The host checks that, and does everything
## else himself: shooting, eating, reloading, powers. On all other games it is a puppet: it shows what the host tells,
## a moment later, so there is always a next place to glide to.

enum {RUN = 1, AIM = 2, UP = 4, FLOOR = 8, SLIDE = 16, FLY = 32, GLIDE = 64, BUSY = 128, FILL = 256, EAT = 512, LOAD = 1024, BLIND = 2048, COUGH = 4096,
	SHOVED = 8192, SPUN = 16384, STUCK = 32768, SLOW = 65536, TRIGGER = 131072, LIFT = 262144, OUT = 524288}
const AIR := 1 << 20  ## From here on three bits: walking, seat, on his way out, falls, parachute, has landed.
const HANDS := 62  ## Bytes of one message from a player.
const FAST := 15.0  ## Metres a second nobody gets over by himself.
const THROWN := 32.0  ## And when something threw or pulled him.

var p: Player
var match_: NetMatch
var guest := false
var peer := 0
var fighter := {}
var said := []  ## Puppet: what the host told, oldest first. Guest: only the last one.
var now := {}  ## What he does at this moment.
var aim := Vector3.INF  ## Guest: what his crosshair is on.
var was_floor := true
var air := 0.0
# guest
var clicks := -1
var reloads := -1
var heard := -9.0  ## When he said something last, on the clock of the host.
var sent := -9.0  ## When his game sent that.
var warp := 0  ## Goes up when the host puts him somewhere else. What he said before that does not count.
var rough := 0.0  ## Seconds in which he may be faster, because something threw him.
var left_at := Vector3.INF  ## Where this left him.
var behind := 0.1  ## How old the picture is that he sees.
var lies := 0  ## How often his place could not be true.
var rev := 0  ## Counts the changes of his bag by the host.
var told_bag := ""
var told_slot := 0
var acked := 0  ## The last change he made himself.
var chest := -1  ## Which place he looks into.
var felt := {}  ## What he was told he feels, and until when.

func _init(player: Player, of: NetMatch, is_guest: bool) -> void:
	p = player
	match_ = of
	guest = is_guest
	p.ghost = self

# ---------------------------------------------------------------------- packing
static func flags_of(p_: Player, flight: Flight) -> int:
	var f := 0
	var flat := Vector2(p_.velocity.x, p_.velocity.z).length()
	for one in [[RUN, flat > 5.6 and p_.sliding == 0.0], [AIM, p_.aiming], [UP, p_.ready_gun > 0.0], [FLOOR, p_.air == 0.0], [SLIDE, p_.sliding > 0.0], [FLY, p_.flying], [GLIDE, p_.gliding],
			[BUSY, p_.busy > 0.0], [FILL, p_.filling > 0.0], [EAT, p_.eating > 0.0], [LOAD, p_.reloading > 0.0], [BLIND, p_.blind > 0.0], [COUGH, p_.cough > 0.0], [SHOVED, p_.shoved > 0.0],
			[SPUN, p_.spun > 0.0], [STUCK, p_.stuck > 0.0], [SLOW, p_.slow > 0.0], [TRIGGER, p_.trigger], [LIFT, p_.lift], [OUT, p_.knocked_out]]:
		if one[1]:
			f |= one[0]
	if p_.flight and flight and flight.flyers.has(p_):
		var a: Dictionary = flight.flyers[p_]
		f |= AIR * ({"seat": 1, "fall": 3, "chute": 4, "down": 5}[a.state] if a.state != "seat" or a.run < 0.0 else 2)
	return f

static func put_angle(b: StreamPeerBuffer, a: float) -> void:
	b.put_u16(roundi(wrapf(a, 0.0, TAU) / TAU * 65535.0))

static func get_angle(b: StreamPeerBuffer) -> float:
	return b.get_u16() / 65535.0 * TAU

static func put_small(b: StreamPeerBuffer, v: Vector3) -> void:
	for k in 3:
		b.put_16(clampi(roundi(v[k] * 100.0), -32767, 32767))

static func get_small(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_16(), b.get_16(), b.get_16()) / 100.0

static func pack(b: StreamPeerBuffer, id: int, p_: Player, flight: Flight) -> void:
	## One person in the picture of the host.
	b.put_u8(id)
	put_small(b, p_.global_position)
	put_small(b, p_.velocity)
	put_angle(b, p_.pivot.rotation.y)
	b.put_8(clampi(roundi(p_.pivot.rotation.x * 80.0), -127, 127))
	put_angle(b, p_.facing)
	b.put_32(flags_of(p_, flight))
	b.put_u8(clampi(ceili(p_.health * 2.0), 0, 255))
	b.put_u8(clampi(roundi(Guns.loaded(p_.bag[p_.slot])), 0, 255) if p_.gun() else 0)
	b.put_u8(clampi(roundi(p_.reloading * 60.0), 0, 255))
	b.put_u16(clampi(roundi(p_.bag[p_.slot].n), 0, 65535) if p_.thing() else 0)

static func unpack(b: StreamPeerBuffer, time: float) -> Dictionary:
	var s := {"t": time, "id": b.get_u8()}
	s.pos = get_small(b)
	s.vel = get_small(b)
	s.yaw = get_angle(b)
	s.pitch = b.get_8() / 80.0
	s.facing = get_angle(b)
	s.flags = b.get_32()
	s.health = b.get_u8() / 2.0
	s.clip = b.get_u8()
	s.load = b.get_u8() / 60.0
	s.n = b.get_u16()
	return s

static func hands(p_: Player, m: NetMatch) -> PackedByteArray:
	## What my game tells the host about me.
	var b := StreamPeerBuffer.new()
	b.put_double(Net.now())
	b.put_float(m.behind)
	b.put_u8(m.warp)
	for k in 3:
		b.put_float(p_.global_position[k])
	put_small(b, p_.velocity)
	b.put_float(p_.pivot.rotation.y)
	b.put_float(p_.pivot.rotation.x)
	put_angle(b, p_.facing)
	var to := p_.aim_point()
	for k in 3:
		b.put_float(to[k])
	b.put_32(flags_of(p_, m.flight()))
	b.put_u8(m.clicks & 255)
	b.put_u8(m.reloads & 255)
	b.put_u8(p_.slot)
	b.put_u16(m.rev & 65535)
	return b.data_array

func hear(data: PackedByteArray, here: float) -> bool:
	## A guest said something. False when it makes no sense.
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var s := {"t": b.get_double(), "behind": b.get_float(), "warp": b.get_u8()}
	s.pos = Vector3(b.get_float(), b.get_float(), b.get_float())
	s.vel = get_small(b)
	s.yaw = b.get_float()
	s.pitch = b.get_float()
	s.facing = get_angle(b)
	s.aim = Vector3(b.get_float(), b.get_float(), b.get_float())
	s.flags = b.get_32()
	s.clicks = b.get_u8()
	s.reloads = b.get_u8()
	s.slot = b.get_u8()
	s.rev = b.get_u16()
	for n in [s.t, s.behind, s.yaw, s.pitch]:
		if not is_finite(n):
			return false
	if not s.pos.is_finite() or not s.aim.is_finite() or s.pos.length() > 700.0 or s.t <= sent:
		return false
	s.yaw = wrapf(s.yaw, -PI, PI)
	s.pitch = clampf(s.pitch, -1.1, 0.9)
	s.vel = (s.vel as Vector3).limit_length(60.0)
	behind = clampf(s.behind, 0.0, 0.5)
	var gap := clampf(s.t - sent, 0.0, 1.0)
	sent = s.t
	heard = here
	if clicks < 0:
		clicks = s.clicks
		reloads = s.reloads
	if s.warp == warp & 255 and may_be(s.pos, gap):
		s.fits = true
	elif now:
		s.pos = now.pos  # he stays where he was, but his hands count
		s.vel = Vector3.ZERO
	now = s
	aim = s.aim
	return true

func may_be(at: Vector3, gap: float) -> bool:
	## Could he get there since the last time? If not he is put back.
	if p.flight or left_at == Vector3.INF or not now or p.knocked_out:
		return true
	var way: Vector3 = at - now.pos
	var most := (THROWN if rough > 0.0 or p.beard or p.spun > 0.0 or p.shoved > 0.0 else FAST) * (gap + 0.05) + 0.8
	var far := Vector2(way.x, way.z).length()
	var wrong := far > most or way.y > most + 6.0 * gap
	if not wrong and far > 0.05 and gap < 0.06 and p.under == 0.0:  # through a wall
		var q := PhysicsRayQueryParameters3D.create(now.pos + Vector3.UP * 1.1, at + Vector3.UP * 1.1, 1)
		q.exclude = match_.game.bodies()
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		wrong = not r.is_empty() and r.collider is StaticBody3D
	if wrong:
		lies += 1
		put_back(now.pos)
	return not wrong

func put_back(at: Vector3, vel := Vector3.ZERO) -> void:
	## The host puts him here, and his own game follows.
	warp += 1
	p.global_position = at
	p.velocity = vel
	left_at = at
	if now:
		now.pos = at
		now.vel = vel
	match_.own(self, ["warp", warp & 255, at, vel])

# ----------------------------------------------------------------- what he does right now
func pick(time: float) -> void:
	## Puppet: the moment between two pictures.
	if said.is_empty():
		return
	while said.size() > 2 and said[1].t <= time:
		said.pop_front()
	var a: Dictionary = said[0]
	var b: Dictionary = said[1] if said.size() > 1 else a
	now = (b if time >= b.t else a).duplicate()
	if b.t > a.t and time < b.t:
		var k := clampf((time - a.t) / (b.t - a.t), 0.0, 1.0)
		if (a.pos as Vector3).distance_to(b.pos) < 6.0:
			var long: float = b.t - a.t
			now.pos = (a.pos as Vector3).cubic_interpolate(b.pos, a.pos - a.vel * long, b.pos + b.vel * long, k) if long < 0.3 else (a.pos as Vector3).lerp(b.pos, k)
			now.vel = (a.vel as Vector3).lerp(b.vel, k)
		now.yaw = lerp_angle(a.yaw, b.yaw, k)
		now.pitch = lerpf(a.pitch, b.pitch, k)
		now.facing = lerp_angle(a.facing, b.facing, k)
	elif time > now.t:  # nothing new came: he goes on like that for a moment
		now.pos += now.vel * minf(time - now.t, 0.2) * Vector3(1, 0 if now.flags & FLOOR else 1, 1)

func on(flag: int) -> bool:
	return now and now.flags & flag != 0

func in_air() -> int:
	return (now.flags / AIR) & 7 if now else 0

func before(delta: float) -> void:
	## Called by the player at the start of every step: the buttons somebody holds far away.
	p.auto = Vector2.ZERO
	p.trigger = false
	if not now:
		return
	rough = maxf(rough - delta, 0.0)
	var flat := Vector2(now.vel.x, now.vel.z)
	if flat.length() > 0.35:
		p.auto = flat.normalized() * (2.0 if on(RUN) else 1.0)
	p.pivot.rotation = Vector3(now.pitch, now.yaw, 0)
	p.facing = now.facing
	p.aiming = on(AIM) and p.gun() != "" and p.cough == 0.0
	p.lift = on(LIFT)
	if was_floor and not on(FLOOR) and now.vel.y > 3.0:
		p.moves.leap = "n/leap" if on(RUN) and flat.length() > 5.6 else "jump_start"
	was_floor = on(FLOOR)
	if guest:
		work(delta)
		return
	p.thirst = 100.0
	p.stamina = 100.0
	p.tired = false
	p.fresh = false
	p.ready_gun = maxf(p.ready_gun, 0.12) if on(UP) else minf(p.ready_gun, 0.12)
	p.busy = 0.2 if on(BUSY) else 0.0
	p.eating = 0.4 if on(EAT) else 0.0
	for f in [["blind", BLIND], ["cough", COUGH], ["shoved", SHOVED], ["spun", SPUN], ["stuck", STUCK], ["slow", SLOW]]:
		if on(f[1]):
			p.set(f[0], maxf(p.get(f[0]), 0.12))
	if on(FILL):
		if p.filling == 0.0:
			p.wet_at = match_.main.water_spot(p.global_position)
			p.deep = clampf(0.55 - (p.wet_at.y - p.global_position.y) * 0.45, 0.10, 0.55)
		p.filling = 0.12
	p.health = now.health
	if p.gun():
		p.bag[p.slot].n = maxf(now.n, now.clip)
		p.bag[p.slot].clip = float(now.clip)
		if on(LOAD):
			if p.reloading == 0.0 or absf(p.reloading - now.load) > 0.2:
				if p.reloading == 0.0:
					Sounds.at("empty", p.global_position + Vector3.UP * 1.4)
				p.reloading = now.load
			p.reloading = maxf(p.reloading, 0.05)
		elif p.reloading > 0.0:
			p.reloading = 0.0
			Sounds.at("equip", p.global_position + Vector3.UP * 1.4)

func work(delta: float) -> void:
	## Guest: what his hands do. The rest of the player does it, as if he sat here.
	if match_.clock() - heard > 0.6:  # his line hangs: he lets go of everything
		p.auto = Vector2.ZERO
		p.aiming = false
		now.vel = Vector3.ZERO
		return
	if match_.game.over or not match_.game.awake(p):
		p.aiming = false
		clicks = now.clicks
		return
	p.trigger = on(TRIGGER)
	if now.clicks != clicks:
		clicks = now.clicks
		p.fresh = true
	if now.reloads != reloads:
		reloads = now.reloads
		p.reload()
	if now.rev == rev & 65535 and now.slot < p.bag.size() and now.slot != p.slot:
		p.select(now.slot)
		told_slot = p.slot
	if on(FILL) and match_.by_water(p):
		p.at_the_water(delta, match_.main.water_spot(p.global_position))

func slip() -> void:
	## Instead of his own sliding.
	if on(SLIDE):
		if p.sliding == 0.0 and not p.camel:
			p.fit(0.36, 1.15)
		p.sliding = 0.2
		var flat := Vector2(now.vel.x, now.vel.z)
		p.slide_way = flat if flat.length() > 1.0 else Vector2(sin(p.facing), cos(p.facing)) * 2.6
	elif p.sliding > 0.0:
		p.sliding = 0.0
		if not p.camel:
			p.fit(0.36, 2.2)
	p.filling = maxf(p.filling - 1.0 / Engine.physics_ticks_per_second, 0.0)

func fly(delta: float) -> void:
	## Instead of his own flying.
	p.flying = on(FLY) and p.power == "water_flyer"
	p.gliding = on(GLIDE) and p.power == "water_flyer"
	if guest:  # the host counts his water as well. A little more is fine, the line may be late
		p.fuel = clampf(p.fuel + (delta / Powers.ALL.water_flyer.rest if on(FLOOR) else -delta / Powers.ALL.water_flyer.lasts if p.flying else 0.0), -0.4, 1.0)
		if p.flying and p.fuel <= -0.4:
			lies += 1
			p.flying = false
			put_back(match_.game.ground(p.global_position, 0.5))

func move(delta: float) -> void:
	## Instead of walking.
	if not now:
		return
	if not guest:
		p.global_position = now.pos
		p.velocity = now.vel
		return
	if left_at != Vector3.INF:
		var off := p.global_position - left_at
		if Vector2(off.x, off.z).length() > 1.0 or absf(off.y) > 2.2:  # somebody else put him there: the trade with his mirage, the fire
			rough = 1.0
			put_back(p.global_position)
			return
	var old := clampf(match_.clock() - heard, 0.0, 0.1)
	var to: Vector3 = now.pos + now.vel * old * Vector3(1, 0 if on(FLOOR) else 1, 1)
	p.velocity = now.vel
	p.global_position = to if p.global_position.distance_to(to) > 2.0 else p.global_position.lerp(to, 1.0 - exp(-30.0 * delta))
	left_at = p.global_position

func air_now(delta: float) -> float:
	air = 0.0 if on(FLOOR) or not now else air + delta
	return air

# ------------------------------------------------------------------- in the plane and under the parachute
func in_flight(flight: Flight, f: Dictionary, delta: float) -> void:
	## Instead of steering himself. Called by the plane.
	var want := in_air()
	match f.state:
		"seat":
			flight.pose(p, delta, "ride" if f.run < 0.0 else "sprint", 1.0, Callable())
			if f.run < 0.0 and (want >= 2 or now and want == 0 and flight.time > 2.0 or flight.time > Flight.CROSS + 4.0):
				flight.jump(p)
		"fall", "chute":
			if not now:
				return
			var falls: bool = f.state == "fall"
			if falls and (want == 4 or want in [0, 5]):
				flight.open_chute(p)
			if want in [0, 5]:
				p.global_position = now.pos
				flight.touch(p, f, p.global_position)
				left_at = p.global_position
				return
			if want >= 3:
				p.velocity = now.vel
				p.global_position = p.global_position.lerp(now.pos, 1.0 - exp(-12.0 * delta)) if p.global_position.distance_to(now.pos) < 25.0 else now.pos as Vector3
			p.pivot.rotation = Vector3(now.pitch, now.yaw, 0)
			var turn := p.facing
			p.facing = lerp_angle(p.facing, now.facing, 1.0 - exp(-12.0 * delta))
			f.dive = move_toward(f.dive, clampf(inverse_lerp(-21.0, -35.0, p.velocity.y), 0.0, 1.0) if falls else 0.0, delta * 1.6)
			f.open = move_toward(f.open, 1.0, delta / 0.75)
			f.bank = lerpf(f.bank, clampf(angle_difference(turn, p.facing) / maxf(delta, 0.001) * 0.22, -0.5, 0.5), 1.0 - exp(-4.0 * delta))
			f.pitch = lerpf(f.pitch, lerpf(1.32, 2.15, f.dive) if falls else 0.10, 1.0 - exp(-(3.5 if falls else 4.5) * delta))
			flight.carry(p, f)
			flight.pose(p, delta, "jump", 0.0, flight.spread.bind(p, f) if falls else flight.hang.bind(p, f))
		"down":
			flight.get_up(p, f, delta)
			if now:
				p.global_position = now.pos
				p.velocity = Vector3.ZERO
			left_at = p.global_position
