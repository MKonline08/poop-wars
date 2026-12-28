class_name Powers
extends Node3D
## All powers and everything they leave behind: puffs, clouds, trash piles, rain, the camel, fake copies and so on.
## The bigger things have their own file: camel.gd, mirage.gd, herd.gd, whirl.gd, beard.gd, mound.gd.
## rest: seconds before it works again. lasts: how long it goes on. kind: what it is for, bots use that.

const ALL := {
	"trash_thrower": {"kind": "attack", "rest": 10.0, "lasts": 12.0, "text": "Throw a trash bag where you look. It knocks people back and leaves a pile to hide behind."},
	"sand_burrower": {"kind": "move", "rest": 14.0, "lasts": 6.0, "text": "Dive under the sand, fast and unseen. Press again to burst out and launch people."},
	"water_flyer": {"kind": "move", "rest": 7.0, "lasts": 3.0, "text": "Hold to fly. The jets soak people below you. Fills up on the ground, glides when empty."},
	"stink_breath": {"kind": "attack", "rest": 12.0, "lasts": 6.0, "text": "Breathe out a stink cloud. People in it cough, lose health and can't aim."},
	"camel_caller": {"kind": "move", "rest": 30.0, "lasts": 25.0, "text": "Ride a camel. Shoot from its back and run people over. Press again to get off."},
	"mirage_maker": {"kind": "trick", "rest": 16.0, "lasts": 9.0, "text": "Send out a fake you that runs and shoots. Press again to trade places with it."},
	"sand_kicker": {"kind": "trick", "rest": 10.0, "lasts": 4.0, "text": "Kick sand in their eyes. People in front of you can't see for a while."},
	"cloud_maker": {"kind": "help", "rest": 30.0, "lasts": 12.0, "text": "A rain cloud follows you. It heals you, fills guns and thirst, and enemies get stuck in the mud."},
	"goat_herder": {"kind": "attack", "rest": 18.0, "lasts": 3.4, "text": "Whistle for your goats. The whole herd storms ahead and butts everyone out of the way."},
	"beard_swinger": {"kind": "move", "rest": 8.0, "lasts": 2.6, "text": "Throw your long beard. It pulls you to walls and roofs, and pulls people to you."},
	"dust_spinner": {"kind": "attack", "rest": 17.0, "lasts": 6.0, "text": "Send out a whirlwind. It chases people, spins them in the air and throws them away."},
	"scrap_magnet": {"kind": "help", "rest": 22.0, "lasts": 5.0, "text": "Pull loot to your feet and the gun out of someone's hands. Trash armor comes along too."},
	"loud_shouter": {"kind": "attack", "rest": 9.0, "lasts": 1.6, "text": "Shout people off their feet. It also turns water around and blows clouds away."},
	"thorn_grower": {"kind": "help", "rest": 18.0, "lasts": 6.0, "text": "Grow thorns. Water shots burst on them, and whoever comes close gets stung."},
	"termite_builder": {"kind": "help", "rest": 12.0, "lasts": 20.0, "text": "Raise a termite wall where you look, or look down for a tower under your feet."},
	"mango_trapper": {"kind": "trick", "rest": 13.0, "lasts": 18.0, "text": "Throw three rotten mangoes. Whoever steps in the goo sticks to the ground."},
}
const MOST := 700
var most := MOST  ## Less on slower computers.
const HIGHEST := 13.0  ## How far above the ground the flyer gets.
const SADDLE := 1.65
const SAND := Color("d2a568")
const WET := Color("8fd2f5")
## The pictures in puffs.png.
enum {DUST, DUST2, STINK, RING, STREAK, DROPS, LITTER, GLITTER}

signal dropped(kind: String, at: Vector3, n: float, tier: String)  ## Something is torn out of someone's hands.

var map: ArenaMap
var water: Water
var lying := []  ## The same list as in main.gd: things on the floor.
var puffs := []  ## {pos, vel, life, full, size, color, pull, long, look, turn}
var stinks := []  ## {pos, vel, life, who}
var bags := []  ## Everything thrown: {kind, pos, vel, life, who, model}
var piles := []  ## {body, hit, life}
var rains := []  ## {pos, life, model, who}
var fakes := []
var goo := []  ## Sticky puddles: {pos, life, who, model, on}
var mounds := []
var bumps := []  ## The trail of a burrower: {pos, turn, life, size}
var leaving := []  ## Camels on their way home: {node, way, life}
var falling := []  ## Loot the magnet let go of.
var last := {}  ## When someone was hit by something, so it does not count sixty times a second.
var clock := 0.0
var puff_mesh := MultiMeshInstance3D.new()
var bump_mesh := MultiMeshInstance3D.new()
var paint := Kit.paint()
static var ring_paint := {}

func _ready() -> void:
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = card
	m.instance_count = MOST
	m.visible_instance_count = 0
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/puffs.gdshader")
	look.set_shader_parameter("pictures", load("res://textures/puffs.png"))
	puff_mesh.multimesh = m
	puff_mesh.material_override = look
	var kit := Kit.new()
	kit.ico(Transform3D(Basis.from_scale(Vector3(1.0, 0.55, 1.0)), Vector3.ZERO), "sand", false)
	var one := kit.mesh_node(paint)
	m = MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = one.mesh
	m.instance_count = 90
	m.visible_instance_count = 0
	one.free()
	bump_mesh.multimesh = m
	bump_mesh.material_override = paint
	for node: MultiMeshInstance3D in [puff_mesh, bump_mesh]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
		add_child(node)

static func deal(count: int) -> Array:
	## Powers for a whole match, everyone a different one.
	var all := ALL.keys()
	all.shuffle()
	while all.size() < count:
		all.append_array(ALL.keys())
	return all.slice(0, count)

# --------------------------------------------------------------- using a power
func use(p: Player) -> String:
	## Starts the power, or ends one that is going on. Returns why not, if it does not work now.
	if Net.on and not Net.replay:  # net
		return Net.game.use(p)
	if p.flight:
		return "Not in the air"
	if p.under > 0.0:
		surface(p)
		return ""
	if p.camel:
		get_off(p)
		return ""
	if p.beard:
		p.beard.let_go()
		return ""
	if p.power == "water_flyer":
		return "Empty. Stand on the ground to fill it" if p.spent else ""
	if p.power == "mirage_maker" and swap(p):
		return ""
	if p.cool > 0.0:
		return "Ready in %d s" % ceili(p.cool)
	if p.busy > 0.0:
		return "Your hands are full"
	if p.act_left > 0.0 or p.leg > 0.0:
		return ""
	p.eating = 0.0
	var way := ahead(p)
	match p.power:
		"trash_thrower":
			var bag := bag_model()
			bags.append({"kind": "bag", "pos": hand(p), "vel": Vector3.ZERO, "life": 4.0, "who": p, "model": bag, "held": 0.26})
			p.act_out("throw", 0.55, 1.6)
		"mango_trapper":
			for i in 3:
				bags.append({"kind": "mango", "pos": hand(p), "vel": Vector3.ZERO, "life": 4.0, "who": p, "model": mango_model(), "held": 0.22 + i * 0.05, "nr": i - 1})
			p.act_out("throw", 0.55, 1.7)
		"sand_burrower":
			if not sandy(p):
				return "You need sand under your feet"
			dive(p)
			return ""
		"stink_breath":
			p.act_out("p/spell", 0.75, 1.2)
			p.bow = 0.75
			for i in 3:
				after(p, 0.12 + i * 0.16, func(): breathe(p))
		"camel_caller":
			if blocked_above(p, 4.0) or not wide_enough(p, 0.75):
				return "Not enough room for a camel"
			get_on(p)
			return ""
		"mirage_maker":
			p.act_out("cast", 0.4, 1.4)
			fake(p, way)
		"sand_kicker":
			p.leg = Player.KICK
			p.facing = p.pivot.rotation.y + PI
			after(p, 0.14, func(): kick_sand(p, ahead(p)))
		"cloud_maker":
			if blocked_above(p, 6.5):
				return "You need open sky"
			p.act_out("p/spell", 0.6, 1.2)
			rain(p.global_position, p)
		"goat_herder":
			p.act_out("n/hook", 0.45, 1.0)
			p.pull = 1.2
			var herd := Herd.new()
			herd.powers = self
			herd.who = p
			herd.way = way
			add_child(herd)
		"beard_swinger":
			var b := Beard.new()
			var why := b.throw(self, p)
			if why:
				for part: Node in [b.hair, b.knob, b]:
					part.free()
				return why
			return ""
		"dust_spinner":
			p.act_out("cast", 0.45, 1.4)
			after(p, 0.12, func():
				var w := Whirl.new()
				w.powers = self
				w.who = p
				w.way = ahead(p)
				add_child(w))
		"scrap_magnet":
			p.act_out("p/spell", 0.5, 1.2)
			attract(p)
		"loud_shouter":
			p.act_out("p/push", 0.6, 1.4)
			p.bow = 0.45
			after(p, 0.12, func(): shout(p))
		"thorn_grower":
			p.act_out("p/spell", 0.35, 1.4)
			grow(p)
		"termite_builder":
			var why := build(p)
			if why:
				return why
	p.rest(ALL[p.power].rest)
	return ""

func stop(p: Player) -> void:
	## Ends whatever is going on, for example when the power changes.
	if p.under > 0.0:
		surface(p)
	if p.camel:
		get_off(p)
	if p.beard:
		p.beard.let_go(true)
	if p.thorns > 0.0:
		p.thorns = 0.0
		bare(p)
	p.magnet = 0.0
	for f in fakes:
		if is_instance_valid(f) and f.maker == p:
			f.pop()
	p.cool = 0.0

static func going(p: Player) -> float:
	## How much is left of a power that is going on, 0 when none is. For the screen.
	if p.under > 0.0:
		return p.under / ALL.sand_burrower.lasts
	if p.camel:
		return p.ride_left / ALL.camel_caller.lasts
	if p.thorns > 0.0:
		return p.thorns / ALL.thorn_grower.lasts
	if p.magnet > 0.0:
		return p.magnet / ALL.scrap_magnet.lasts
	return 0.0

func wish(p: Player, foe: Node3D, far: float) -> bool:
	## Would he want his power now? foe is the nearest enemy (or null) and far how many metres away he is.
	## For bots: call use(p) when this is true. The flyer needs p.lift = true for as long as this says so.
	var near := foe != null and is_instance_valid(foe)
	var high := foe.global_position.y - p.global_position.y if near else 0.0
	var hurting := p.health < 45.0
	if p.power == "water_flyer":
		if p.flying:
			return p.fuel > 0.05 and near
		return near and p.fuel > 0.8 and (hurting or high > 2.5 or far < 5.0)
	if p.under > 0.0:  # out right below them
		return near and far < 2.6
	if p.camel:
		return false
	if p.power == "mirage_maker" and p.cool > 0.0:  # trade places when it goes wrong
		return hurting and near and far < 9.0 and mine(p) != null
	if p.cool > 0.0 or p.busy > 0.0 or p.act_left > 0.0 or p.beard:
		return false
	match p.power:
		"trash_thrower": return near and far > 3.0 and far < 20.0
		"sand_burrower": return near and far < 22.0 and (hurting or far > 6.0) and sandy(p)
		"stink_breath": return near and far < 9.0
		"camel_caller": return (not near and p.velocity.length() > 3.0) or (near and (hurting or (far > 8.0 and far < 35.0)))
		"mirage_maker": return near and far < 28.0
		"sand_kicker": return near and far < 6.5 and absf(high) < 2.0
		"cloud_maker": return hurting or p.thirst < 35.0 or (p.gun() != "" and p.bag[p.slot].n < 3.0)
		"goat_herder": return near and far > 2.0 and far < 22.0 and absf(high) < 2.5
		"beard_swinger": return near and far > 6.0 and far < 25.0 and open_way(p.head_spot(), foe, [p])
		"dust_spinner": return near and far > 2.0 and far < 22.0 and absf(high) < 3.0
		"scrap_magnet": return (near and far < 11.0) or lying.any(func(g): return g.pos.distance_to(p.global_position) < 11.0 and g.pos.distance_to(p.global_position) > 2.0 and p.bag.has({}))
		"loud_shouter": return near and far < 8.0
		"thorn_grower": return near and (far < 5.0 or p.health < 70.0)
		"termite_builder": return near and far > 5.0 and p.health < 75.0
		"mango_trapper": return near and far > 2.5 and far < 16.0
	return false

# --------------------------------------------------------------- small helpers
func after(p: Player, time: float, what: Callable) -> void:
	## A little later, if he is still there. It waits while the game is paused.
	get_tree().create_timer(time, false, true).timeout.connect(func():
		if is_instance_valid(p) and p.is_inside_tree() and not p.knocked_out:
			what.call())

func alive(who) -> Node:
	return who if is_instance_valid(who) else null

func mates(a: Node, b: Node) -> bool:
	## Friends: powers leave them alone.
	return a != null and b != null and Fight.friends(a, b)

func people(but: Node) -> Array:
	## Everyone a power can reach, except the one using it, his fakes and his friends.
	return get_tree().get_nodes_in_group("people").filter(func(t):
		return t != but and (but == null or (t.get("maker") != but and not mates(but, t))) and not t.get("under") and (not t is Dummy or t.down <= 0.0) and not t.is_queued_for_deletion())

func hurt(t: Node, amount: float, who) -> void:
	## who used the power (he may be gone by now): he gets the knockout.
	if t.has_method("soak"):
		water.last_gun = "power"
		var by := alive(who)
		Fight.hit(t, amount, by, "power_" + by.power if by is Player else "")
		water.hit.emit(t, amount)

func again(who: Node, t: Node, time: float) -> bool:
	## True when he was not hit by this for a while, and remembers it.
	var key := [who.get_instance_id() if who else 0, t.get_instance_id()]
	if clock - last.get(key, -99.0) < time:
		return false
	last[key] = clock
	return true

func ahead(p: Player) -> Vector3:
	return Vector3(-sin(p.pivot.rotation.y), 0, -cos(p.pivot.rotation.y))

func hand(p: Player) -> Vector3:
	return p.skeleton.global_transform * p.skeleton.get_bone_global_pose(p.bone("middle_01_r")).origin

func ray(from: Vector3, to: Vector3, but: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = but.filter(func(n): return is_instance_valid(n)).map(func(n): return n.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(q)

func open_way(from: Vector3, t: Node3D, but: Array = []) -> bool:
	var r := ray(from, t.global_position + Vector3.UP * 1.1, but)
	return not r or r.collider == t

func blocked_above(p: Player, high: float) -> bool:
	return not ray(p.global_position + Vector3.UP, p.global_position + Vector3.UP * high, [p]).is_empty()

func wide_enough(p: Player, wide: float) -> bool:
	for i in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8) * wide
		for up in [0.9, 2.4]:
			if ray(p.global_position + Vector3.UP * up, p.global_position + Vector3.UP * up + way, [p]):
				return false
	return true

func ground_at(at: Vector3, but: Array = []) -> Dictionary:
	return ray(at + Vector3.UP * 0.4, at + Vector3.DOWN * 40.0, but)

func room(at: Vector3, far: float) -> Array:
	## How much space there is around a spot, in eight directions. Big effects stay on this side of a wall.
	var all := get_tree().get_nodes_in_group("people")
	return range(8).map(func(i):
		var way := Vector3(cos(TAU * i / 8), 0, sin(TAU * i / 8))
		var r := ray(at, at + way * far, all)
		return at.distance_to(r.position) if r else far)

func burst(at: Vector3, color: Color, count: int, force: float, size: float, up := 0.5, life := 0.9, pull := 5.0, look := -1) -> void:
	var far := force * life * 0.55 + size * 0.4
	var free_way := room(at + Vector3.UP * 0.3, far) if count >= 7 else []
	for i in ceili(count * most / float(MOST)):
		var a := randf() * TAU
		var v := Vector3(cos(a), randf_range(0.0, 1.0) * up * 2.0, sin(a)) * force * randf_range(0.35, 1.0)
		if free_way:
			var some: float = clampf((free_way[roundi(a / TAU * 8) % 8] - size * 0.4) / far * 1.2, 0.0, 1.0)
			v *= Vector3(some, 1.0, some)
		puff(at + v * 0.04, v, life * randf_range(0.6, 1.2), size * randf_range(0.6, 1.3), color, pull, 1.0, look)

func puff(at: Vector3, vel: Vector3, life: float, size: float, color: Color, pull := 0.0, long := 1.0, look := -1) -> void:
	if puffs.size() < most:
		var fast := vel.length()
		var goes := (fast * life if long > 1.0 else fast * (1.0 - exp(-2.0 * life)) / 2.0) + size * 0.45  # how far it gets
		if goes > 0.45 and fast > 0.4:  # it ends at a wall, it does not come out on the other side
			var q := PhysicsRayQueryParameters3D.create(at, at + vel / fast * goes, 1)
			var r := get_world_3d().direct_space_state.intersect_ray(q)
			if r and (r.collider is StaticBody3D or r.collider is Mound):
				var some := maxf(at.distance_to(r.position) - size * 0.45, 0.0) / goes
				if some < 0.08:
					vel *= 0.05
					size *= 0.6
				else:
					life = maxf(life * some, 0.05)
		puffs.append({"pos": at, "vel": vel, "life": life, "full": life, "size": size, "color": color.lightened(randf() * 0.12), "pull": pull, "long": long,
			"look": look if look >= 0 else STREAK if long > 1.0 else randi() % 2, "turn": randf_range(-0.6, 0.6) if look in [-1, STINK, RING] else randf() * TAU})

func ring(at: Vector3, out: Vector3, size: float, color: Color, life: float) -> void:
	## A ring lying on the ground: this is where it comes down.
	var kind := color.to_html()
	if not ring_paint.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = color
		m.albedo_texture = ImageTexture.create_from_image((load("res://textures/puffs.png") as Texture2D).get_image().get_region(Rect2i(192, 0, 64, 64)))
		ring_paint[kind] = m
	var node := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.orientation = PlaneMesh.FACE_Y
	node.mesh = card
	node.material_override = ring_paint[kind]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, out)), at + out * 0.08)
	node.scale = Vector3.ONE * size * 0.35
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector3.ONE * size, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(node.queue_free)

func shock(at: Vector3, size: float, color: Color) -> void:
	## A ring that rolls out over the ground.
	var r := ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * 5.0, get_tree().get_nodes_in_group("people"))
	if r:
		var space: float = room(r.position + Vector3.UP * 0.6, size * 0.5).min()
		ring(r.position, r.normal, maxf(space * 2.0, 1.8), color, 0.5)

func wet_spot(at: Vector3, out: Vector3, size: float, lasts: float) -> void:
	if water and water.damage:
		water.damage.mark(at, out, size, lasts)

func boom(at: Vector3) -> void:
	## A rocket landed: junk and termite walls close by do not survive it.
	if Net.client:  # net
		return
	for h in piles:
		if h.life > 0.0 and h.body.global_position.distance_to(at) < 3.0:
			h.life = 0.01
	for m in mounds:
		if is_instance_valid(m) and m.global_position.distance_to(at) < 4.5:
			m.soak(200.0)

# --------------------------------------------------------------- things he throws
func lob(b: Dictionary) -> void:
	## It leaves his hand, in an arc to the crosshair. A ring shows where it comes down.
	var p: Player = b.who
	var from := hand(p)
	var chest := p.global_position + Vector3.UP * (1.6 + p.body.position.y)
	if ray(chest, from + (from - chest) * 0.3, [p]):
		from = chest
	var goal := p.aim_point()
	if b.kind == "mango":  # the three land next to each other
		var off := (goal - from) * Vector3(1, 0, 1)
		goal += off.cross(Vector3.UP).normalized() * float(b.nr) * clampf(off.length() * 0.22, 1.4, 3.2) - off.normalized() * absf(b.nr) * 0.8
	goal = from + (goal - from).limit_length(26.0)
	var time := clampf(from.distance_to(goal) / 18.0, 0.28, 1.35)
	b.pos = from
	b.vel = (goal - from) / time + Vector3.UP * 7.0 * time
	b.life = 4.0
	b.trail = 0.0
	b.erase("held")
	var at := from
	var vel: Vector3 = b.vel
	for i in 60:
		vel.y -= 14.0 * 0.05
		var r := ray(at, at + vel * 0.05, [p])
		if r and r.collider.is_in_group("people"):  # the ring lies at his feet
			var under := ray(r.position, r.position + Vector3.DOWN * 9.0, [p, r.collider])
			r = under if under else r
		if r:
			ring(r.position, r.normal, 4.6 if b.kind == "bag" else 2.4, Color("f3e3c0", 0.75) if b.kind == "bag" else Color("ffb24a", 0.8), maxf(i * 0.05, 0.15))
			break
		at += vel * 0.05

func fly_on(b: Dictionary, delta: float) -> bool:
	## Moves something that was thrown. False when it is gone.
	var p := alive(b.who) as Player
	if b.has("held"):
		b.held -= delta
		if p == null or p.under > 0.0 or p.knocked_out:
			b.model.queue_free()
			return false
		b.pos = hand(p)
		b.model.global_position = b.pos + Vector3.DOWN * (0.28 if b.kind == "bag" else 0.05)
		if b.held <= 0.0:
			lob(b)
		return true
	b.life -= delta
	b.vel.y -= 14.0 * delta
	var to: Vector3 = b.pos + b.vel * delta
	var r := ray(b.pos, to, [p])
	if r or b.life <= 0.0:
		b.model.queue_free()
		if Net.client:  # net: the host says where it lands
			return false
		Net.tell(["lands", Net.id(p), b.kind, r.get("position", b.pos), r.get("normal", Vector3.UP), Net.id(r.get("collider") as Node), not r.is_empty()])  # net
		if b.kind == "bag":
			bag_lands(b, r)
		else:
			splat(b, r)
		return false
	b.pos = to
	b.model.position = to
	b.model.rotate_x(delta * 9.0)
	b.trail += delta
	if b.trail > 0.035:
		b.trail = 0.0
		if b.kind == "bag":
			puff(to, b.vel * 0.12, 0.55, 0.16, [Color("e8dcc0"), Color("b0673a"), Color("8aa9b0")].pick_random(), 5.0, 1.0, LITTER)
			puff(to, Vector3.ZERO, 0.4, 0.42, Color("8f8478", 0.55))
		else:
			puff(to, b.vel * 0.1, 0.45, 0.20, Color("f39a2c"), 6.0, 1.0, DROPS)
	return true

# --------------------------------------------------------------- trash thrower
func bag_model() -> Node3D:
	var kit := Kit.new()
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.34, 0.32, 0.34)), Vector3.ZERO), "bag#5a5268", false)
	kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), 0.05, 0.13, 0.14, 5, "bag#5a5268")
	kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.24, 0)), 0.07, 0.07, 0.05, 5, "#a56fd6")
	var m := kit.mesh_node(paint)
	add_child(m)
	return m

func bag_lands(b: Dictionary, r: Dictionary) -> void:
	var out: Vector3 = r.get("normal", Vector3.UP)
	var at: Vector3 = r.get("position", b.pos) + out * 0.3
	for color in ["#e8dcc0", "#8d8f94", "#b0673a", "#5f8f8c", "#d9c36a"]:
		burst(at, Color(color), 7, 8.0, 0.30, 0.7, 1.0, 13.0, LITTER)
	burst(at, Color("8f8478", 0.9), 16, 6.5, 1.1, 0.35, 0.8, 1.0)
	shock(at, 9.0, Color("f3e3c0", 0.7))
	var p := alive(b.who)
	for t: Node3D in people(p):
		var far := t.global_position.distance_to(at)
		if far < 4.5 and open_way(at, t):
			var way := (t.global_position - at) * Vector3(1, 0, 1)
			t.feel("push", way.normalized() * (12.0 - far * 1.2) + Vector3.UP * 5.0)
			hurt(t, 35.0 * clampf(1.3 - far / 4.5, 0.0, 1.0), p)
	var ground := ray(at, at + Vector3.DOWN * 30.0)
	if ground:
		pile(ground.position)

func pile(at: Vector3) -> void:
	## A heap of junk, big enough to crouch behind.
	if Net.client and Net.doing != "pile":  # net
		return
	var kit := Kit.new()
	var turn := Basis(Vector3.UP, randf() * TAU)
	var o := Transform3D(turn, Vector3.DOWN * 0.1)
	kit.tube(o, 1.25, 0.55, 1.15, 7, "#6e5b49")
	for i in 7:
		var a := TAU * i / 7 + 0.3
		var here := Vector3(cos(a) * 0.85, 0.25 + 0.35 * (i % 3), sin(a) * 0.85)
		match i % 4:
			0: kit.ico(o * Transform3D(Basis.from_scale(Vector3(0.42, 0.36, 0.42)), here), "bag#4a4552", false)
			1: kit.box(o * Transform3D(Basis(Vector3(1, 1, 0).normalized(), a), here), Vector3(0.6, 0.45, 0.5), "crate", true)
			2: kit.tube(o * Transform3D(Basis(Vector3.RIGHT, 1.1) * Basis(Vector3.UP, a), here), 0.40, 0.40, 0.2, 8, "#3b3a3d")
			3: kit.box(o * Transform3D(Basis(Vector3.BACK, 0.5 + a), here), Vector3(0.75, 0.05, 0.55), "#7f9aa3", true)
	kit.ico(o * Transform3D(Basis.from_scale(Vector3(0.5, 0.42, 0.5)), Vector3(0.1, 1.35, 0)), "bag#565060", false)
	var body := StaticBody3D.new()
	body.position = at
	var look := kit.mesh_node(paint)
	body.add_child(look)
	var hit := CollisionShape3D.new()
	hit.shape = CylinderShape3D.new()
	(hit.shape as CylinderShape3D).radius = 1.15
	(hit.shape as CylinderShape3D).height = 1.7
	hit.position.y = 0.85
	hit.disabled = true  # solid once nobody stands in it
	body.add_child(hit)
	add_child(body)
	look.scale = Vector3.ONE * 0.3
	look.create_tween().tween_property(look, "scale", Vector3.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	piles.append({"body": body, "hit": hit, "life": ALL.trash_thrower.lasts})
	if Net.host:  # net
		Net.game.piled(piles[-1], at)

# --------------------------------------------------------------- mango trapper
func mango_model() -> Node3D:
	var kit := Kit.new()
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.13, 0.17, 0.12)), Vector3.ZERO), "fur#f0901e", false)
	kit.tube(Transform3D(Basis.IDENTITY, Vector3(0, 0.14, 0)), 0.02, 0.015, 0.07, 4, "#5a4326")
	var m := kit.mesh_node(paint)
	add_child(m)
	return m

func splat(b: Dictionary, r: Dictionary) -> void:
	var p := alive(b.who)
	var at: Vector3 = r.get("position", b.pos)
	burst(at + Vector3.UP * 0.1, Color("f39a2c"), 14, 4.5, 0.38, 0.8, 0.6, 12.0, DROPS)
	var t: Node = r.get("collider")
	if t and t.is_in_group("people") and t in people(p):
		t.feel("stuck", 1.6)
		hurt(t, 12.0, p)
	if r and absf(r.normal.y) < 0.5 and not (t and t.is_in_group("people")):  # it drips down in front of a wall
		at += r.normal * 1.3
	var ground := ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 30.0, [t] if t is CollisionObject3D and t.is_in_group("people") else [])
	if not ground or ground.normal.y < 0.55:
		return
	var size := clampf(room(ground.position + Vector3.UP * 0.3, 1.9).min() / 1.9, 0.4, 1.0)  # not through a wall
	for i in 4:  # half of it would hang in the air here, so a smaller one
		var side: Vector3 = ground.position + Vector3(cos(TAU * i / 4), 0, sin(TAU * i / 4)) * 1.2
		var below := ray(side + Vector3.UP * 1.0, side + Vector3.DOWN * 1.2)
		if not below or absf((below.position - ground.position).dot(ground.normal)) > 0.3:
			size = minf(size, 0.5)
	var kit := Kit.new()
	kit.blocks = false
	for layer in [[1.75, 0.0, "#c9701a", 9], [1.45, 0.03, "#ef9a2a", 9], [0.55, 0.055, "#ffc05a", 6]]:
		var edge := []
		for i in layer[3]:
			var a: float = TAU * i / layer[3]
			var far: float = layer[0] * randf_range(0.78, 1.08)
			edge.append(Vector3(cos(a) * far, layer[1], sin(a) * far))
		kit.face(edge, layer[2], Vector3(0, -1, 0))
	for i in 4:
		var a := randf() * TAU
		kit.ico(Transform3D(Basis.from_scale(Vector3(0.16, 0.09, 0.13)), Vector3(cos(a) * 0.8, 0.05, sin(a) * 0.8)), "fur#e07a18")
	var m := kit.mesh_node(paint)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, ground.normal)), ground.position + ground.normal * 0.035)
	m.scale = Vector3.ONE * 0.15
	m.create_tween().tween_property(m, "scale", Vector3.ONE * size, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	goo.append({"pos": ground.position, "size": size, "life": ALL.mango_trapper.lasts, "who": b.who, "model": m, "on": {}})

func stick(g: Dictionary, delta: float) -> void:
	g.life -= delta
	for t: Node3D in people(alive(g.who)):
		var to: Vector3 = t.global_position - g.pos
		if absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < 1.75 * g.size:
			t.feel("stuck", 0.7)
			if not g.on.has(t.get_instance_id()):
				g.on[t.get_instance_id()] = true
				hurt(t, 8.0, g.who)
				burst(t.global_position + Vector3.UP * 0.2, Color("f39a2c"), 10, 2.5, 0.3, 0.9, 0.5, 10.0, DROPS)
	if g.life <= 0.0:
		var out: Tween = g.model.create_tween()
		out.tween_property(g.model, "scale", Vector3.ONE * 0.05, 0.5)
		out.tween_callback(g.model.queue_free)

# --------------------------------------------------------------- sand burrower
func sandy(p: Player) -> bool:
	## Real ground under him: not a floor, a roof or the pond.
	var at := Vector2(p.global_position.x, p.global_position.z)
	if absf(p.global_position.y - map.height(at.x, at.y)) > 0.45 or at.distance_to(map.oasis_at) < map.pond:
		return false
	return map.open_ground(at)

func dive(p: Player) -> void:
	p.under = ALL.sand_burrower.lasts
	p.eating = 0.0
	p.pull = 0.8
	p.collision_layer = 0  # shots go over him
	burst(p.global_position + Vector3.UP * 0.2, SAND, 26, 4.5, 0.75, 0.9, 0.8, 7.0)
	burst(p.global_position + Vector3.UP * 0.1, SAND, 12, 5.5, 1.0, 0.1, 0.6, 0.0)
	var kit := Kit.new()
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.80, 0.40, 1.0)), Vector3.ZERO), "sand", false)
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.52, 0.30, 0.55)), Vector3(0.12, 0.05, 0.55)), "sand_dark", false)
	kit.ico(Transform3D(Basis.from_scale(Vector3(0.30, 0.20, 0.35)), Vector3(-0.42, 0.05, 0.35)), "sand_dark", false)
	# the tip of his shovel sticks out
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.30, -0.10)), Vector3(0.17, 0.24, 0.03), "#9aa0a4", true)
	p.mound = kit.mesh_node(paint)
	add_child(p.mound)
	p.mound.global_position = p.global_position
	p.mound.scale = Vector3.ONE * 0.3
	p.mound.create_tween().tween_property(p.mound, "scale", Vector3.ONE, 0.25)

func surface(p: Player) -> void:
	if Net.client and not Net.replay:  # net
		p.under = 0.05
		return
	Net.tell(["surface", Net.id(p)])  # net
	p.under = 0.0
	p.seat = 0.0
	p.body.visible = true
	p.collision_layer = 1
	if p.mound:
		p.mound.queue_free()
		p.mound = null
	p.velocity.y = 9.5
	p.air = 1.0
	p.pull = 1.8
	p.rest(ALL.sand_burrower.rest)
	var at := p.global_position + Vector3.UP * 0.2
	for i in 26 * most / MOST:  # a pillar of sand
		puff(at, Vector3(randf_range(-1.6, 1.6), randf_range(5.0, 13.0), randf_range(-1.6, 1.6)), randf_range(0.6, 1.1), randf_range(0.5, 1.1), SAND, 15.0)
	burst(at, SAND, 22, 8.0, 1.0, 0.15, 0.8, 0.0)
	shock(at, 9.0, Color("f0d9ae", 0.8))
	for t: Node3D in people(p):
		var far := t.global_position.distance_to(p.global_position)
		if far < 4.0 and open_way(p.global_position + Vector3.UP, t, [p]):
			t.feel("push", ((t.global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * 6.5 + Vector3.UP * 9.0)
			hurt(t, 30.0, p)

# --------------------------------------------------------------- stink breath
func breathe(p: Player, told := Vector3.ZERO) -> void:  # net: told
	if Net.client and not Net.replay:  # net
		return
	var way := (p.aim_point() - p.head_spot()).normalized()
	way = (way + Vector3(randf_range(-0.16, 0.16), 0.0, randf_range(-0.16, 0.16))).normalized()
	if told:  # net
		way = told
	Net.tell(["stink", Net.id(p), way])  # net
	var from := p.head_spot() + way * 0.45
	stinks.append({"pos": from, "vel": way * 11.0, "life": float(ALL.stink_breath.lasts), "who": p})
	for i in 14 * most / MOST:
		puff(from, (way + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.22) * randf_range(3.0, 11.0), randf_range(0.4, 0.9), randf_range(0.35, 0.8), Color("a9c93a", 0.9), 0.0, 1.0, STINK)

func reek(s: Dictionary, delta: float) -> void:
	## One cloud of stink: it rolls on, grows and hangs around.
	s.life -= delta
	s.vel = s.vel.move_toward(Vector3.ZERO, 11.0 * delta)
	var to: Vector3 = s.pos + s.vel * delta
	if s.vel.length() > 0.1 and ray(s.pos, to + s.vel.normalized() * 0.4, [alive(s.who)]):
		s.vel = Vector3.ZERO  # it stays in front of walls
	else:
		s.pos = to
	if randf() < delta * 17.0 * most / MOST:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * width(s)
		var wall := ray(s.pos, s.pos + off * 1.15, get_tree().get_nodes_in_group("people"))
		if wall:
			off *= clampf((s.pos.distance_to(wall.position) - 0.5) / off.length(), 0.0, 1.0)
		puff(s.pos + off * 0.75, off * 0.12 + Vector3.UP * 0.25, 1.9, randf_range(1.2, 2.3), [Color("a9c93a", 0.6), Color("8fae33", 0.6), Color("c3d35a", 0.6)].pick_random(), 0.0, 1.0, STINK)
	if randf() < delta * 5.0:  # flies love it
		var fly_: Vector3 = s.pos + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1))
		if not ray(s.pos, fly_, get_tree().get_nodes_in_group("people")):
			puff(fly_, Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2)), 0.9, 0.09, Color("1c1a16"), 0.0, 1.0, LITTER)

func width(s: Dictionary) -> float:
	return lerpf(2.6, 0.7, clampf((s.life - ALL.stink_breath.lasts + 1.2) / 1.2, 0.0, 1.0))

# --------------------------------------------------------------- camel caller
func get_on(p: Player) -> void:
	p.camel = Camel.new()
	p.camel.material = paint
	p.camel.rising = 1.0
	p.add_child(p.camel)
	p.camel.rotation.y = p.facing
	p.ride_left = ALL.camel_caller.lasts
	p.pull = 1.0
	p.fit(0.55, 3.4)
	burst(p.global_position + Vector3.UP * 0.2, SAND, 30, 6.0, 1.1, 0.35, 0.9, 1.0)

func get_off(p: Player) -> void:
	if Net.client and not Net.replay:  # net
		p.ride_left = 0.05
		return
	Net.tell(["dismount", Net.id(p)])  # net
	var c := p.camel
	p.camel = null
	p.fit(0.36, 2.2)
	if not ray(p.global_position + Vector3.UP * 2.0, p.global_position + Vector3.UP * 3.4, [p]):
		p.global_position.y += SADDLE  # he jumps down from where he sat
		p.pivot.position.y -= SADDLE
		p.velocity.y = 3.0
	p.seat = 0.0
	p.rest(ALL.camel_caller.rest)
	# and the camel walks off
	c.reparent(self)
	leaving.append({"node": c, "way": Vector3(sin(p.facing), 0, cos(p.facing)), "life": 1.7})

func walk_off(c: Dictionary, delta: float) -> void:
	c.life -= delta
	var n: Camel = c.node
	var to: Vector3 = n.global_position + c.way * 9.0 * delta
	if ray(n.global_position + Vector3.UP * 1.6, n.global_position + Vector3.UP * 1.6 + c.way * 1.8):
		c.life = 0.0
	else:
		var r := ray(to + Vector3.UP * 1.5, to + Vector3.DOWN * 6.0)
		to.y = move_toward(n.global_position.y, r.position.y if r else to.y, 9.0 * delta)
		n.global_position = to
		n.step(9.0, false, delta)
	if c.life <= 0.0:
		burst(n.global_position + Vector3.UP * 1.2, SAND, 34, 4.0, 1.3, 0.6, 0.9, 0.5)
		n.queue_free()

# --------------------------------------------------------------- mirage maker
func mine(p: Player) -> Mirage:
	## His fake, if there is one he can still trade places with.
	for f in fakes:
		if is_instance_valid(f) and not f.is_queued_for_deletion() and f.maker == p and not f.swapped:
			return f
	return null

func swap(p: Player) -> bool:
	var f := mine(p)
	if f == null:
		return false
	f.swapped = true
	for who: Player in [p, f]:
		shimmer(who.global_position)
	var at := f.global_position
	var vel := f.velocity
	f.global_position = p.global_position
	f.velocity = Vector3.ZERO
	p.global_position = at + Vector3.UP * 0.05
	p.velocity = vel
	p.pull = 1.5
	for i in 12:  # a thread of glitter between the two
		puff(at.lerp(f.global_position, i / 11.0) + Vector3.UP * 1.2, Vector3.UP * 0.4, 0.8, 0.35, Color("ff9ad2"), 0.0, 1.0, GLITTER)
	return true

func shimmer(at: Vector3) -> void:
	burst(at + Vector3.UP * 1.1, Color("ff9ad2"), 16, 3.2, 0.45, 0.8, 0.9, -1.0, GLITTER)
	burst(at + Vector3.UP * 1.1, Color("f7cfe6", 0.8), 12, 2.2, 0.9, 0.8, 0.7, 0.0)

func fake(p: Player, way: Vector3) -> void:
	var f := Mirage.new()
	f.maker = p
	f.powers = self
	f.power = p.power
	f.outfit = p.outfit.duplicate()
	f.looks = p.looks.duplicate()
	add_child(f)
	f.global_position = p.global_position
	f.add_collision_exception_with(p)
	p.add_collision_exception_with(f)
	f.auto = Vector2(way.x, way.z) * 2.0
	f.pivot.rotation.y = p.pivot.rotation.y
	f.facing = p.pivot.rotation.y + PI
	f.left = ALL.mirage_maker.lasts
	f.bag[0] = p.bag[p.slot].duplicate()
	f.equip()
	f.gone.connect(shimmer)
	fakes.append(f)
	shimmer(p.global_position)

func pretend_shot(f: Mirage, goal: Vector3) -> void:
	## Water that only looks real.
	Net.tell(["pretend", Net.id(f), goal])  # net
	if not f.model or not f.gun():
		return
	var from := f.model.global_transform * Guns.muzzle(f.gun())
	var way := (goal - from).normalized() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03
	puff(from, way * 40.0, minf(from.distance_to(goal) / 40.0, 0.8), 0.11, WET, 3.0, 7.0)
	burst(from, WET, 2, 1.5, 0.18, 0.5, 0.25, 4.0, DROPS)

# --------------------------------------------------------------- sand kicker
func kick_sand(p: Player, way: Vector3) -> void:
	var from := p.global_position + Vector3.UP * 0.4
	p.pull = 0.6
	for i in 60 * most / MOST:  # a wide fan, thin and quick at the edge
		var side := randf_range(-0.62, 0.62)
		var v := way.rotated(Vector3.UP, side) * randf_range(6.0, 17.0) + Vector3.UP * randf_range(0.5, 4.5)
		puff(from + v * 0.05, v, randf_range(0.5, 0.95), randf_range(0.45, 1.25), Color(SAND, 0.95), 5.0)
	for i in 30 * most / MOST:  # grains
		var v := way.rotated(Vector3.UP, randf_range(-0.6, 0.6)) * randf_range(8.0, 19.0) + Vector3.UP * randf_range(1.0, 6.0)
		puff(from, v, randf_range(0.5, 0.8), randf_range(0.18, 0.4), Color("b98f55"), 12.0, 1.0, DROPS)
	for t: Node3D in people(p):
		var to := (t.global_position - p.global_position) * Vector3(1, 0, 1)
		if to.length() < 8.0 and absf(t.global_position.y - p.global_position.y) < 3.0 and (to.length() < 1.2 or to.normalized().dot(way) > 0.80) and open_way(from + Vector3.UP * 0.9, t, [p]):
			t.feel("blind", ALL.sand_kicker.lasts)
			t.feel("push", way * 6.5 + Vector3.UP * 2.0)
			hurt(t, 10.0, p)
			burst(t.global_position + Vector3.UP * 1.7, SAND, 8, 2.0, 0.6, 0.5, 0.7, 2.0)

# --------------------------------------------------------------- cloud maker
func rain(at: Vector3, who: Node = null) -> void:
	var kit := Kit.new()
	kit.soft = true
	kit.low = 0.70
	for c in [[0, 0.25, 0, 1.9], [1.7, 0, 0.4, 1.4], [-1.7, 0.05, -0.3, 1.5], [0.5, 0.0, 1.5, 1.3], [-0.6, 0.0, -1.5, 1.4], [2.8, -0.15, -0.3, 0.85], [-2.8, -0.1, 0.5, 0.85], [0.6, 0.85, -0.2, 1.1]]:
		kit.ico(Transform3D(Basis.from_scale(Vector3(c[3], c[3] * 0.62, c[3])), Vector3(c[0], c[1], c[2])), "fur#e9f0f4" if c[3] > 1.2 else "fur#ccd8e0", false)
	var m := kit.mesh_node(paint)
	add_child(m)
	var up := at + Vector3.UP * 5.4
	m.position = up
	m.scale = Vector3.ONE * 0.1
	m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	burst(up, Color("eef4f8", 0.9), 14, 3.5, 1.6, 0.2, 0.7, 0.0)
	rains.append({"pos": up, "life": float(ALL.cloud_maker.lasts), "model": m, "who": who})

func pour(c: Dictionary, delta: float) -> void:
	c.life -= delta
	var who := alive(c.who) as Player
	if who and not who.knocked_out:  # it drifts after him
		var all := get_tree().get_nodes_in_group("people")
		var lid := ray(who.global_position + Vector3.UP * 1.5, who.global_position + Vector3.UP * 6.6, all)
		var goal: Vector3 = who.global_position + Vector3.UP * (5.4 if not lid else lid.position.y - who.global_position.y - 0.35)
		# indoors it is a small one, right under the ceiling
		c.big = move_toward(c.get("big", 1.0), 0.24 if lid else clampf(room(c.pos, 3.0).min() / 3.0, 0.24, 1.0), delta * 2.0)
		if c.life < Powers.ALL.cloud_maker.lasts - 0.7 and c.life > 0.0:
			c.model.scale = Vector3.ONE * c.big
		var way: Vector3 = goal - c.pos
		c.pos += way.limit_length(minf(way.length() * 1.2, 3.4)) * delta
		c.model.position = c.pos + Vector3.UP * sin(clock * 1.7) * 0.08
	for i in ceili(4.0 * most / MOST):
		var a := randf() * TAU
		var d: float = sqrt(randf()) * 3.9 * c.get("big", 1.0)
		if ray(c.pos + Vector3.DOWN * 0.7, c.pos + Vector3(cos(a) * d, -0.7, sin(a) * d)):
			continue
		puff(c.pos + Vector3(cos(a) * d, -0.7, sin(a) * d), Vector3.DOWN * 12.0, 0.40, 0.045, Color(WET, 0.9), 0.0, 13.0)
	if randf() < delta * 30.0:
		var a := randf() * TAU
		var d: float = sqrt(randf()) * 3.9 * c.get("big", 1.0)
		var from: Vector3 = c.pos + Vector3.DOWN * 0.7
		var at := from + Vector3(cos(a) * d, 0, sin(a) * d)
		var r := {} if ray(from, at) else ray(at, at + Vector3.DOWN * 12.0)  # not behind a wall
		if r:
			puff(r.position + Vector3.UP * 0.08, Vector3.UP * 0.5, 0.28, 0.4, WET, 0.0, 1.0, DROPS)
			if randf() < 0.13:
				wet_spot(r.position, r.normal, randf_range(0.8, 1.6), 14.0)
	var others := people(who) if who else []
	for t: Node3D in people(null):
		if t is Player and not t is Mirage and under_rain(c, t):
			if t in others:
				t.feel("slow", 0.3)
			else:
				t.at_the_water(delta * 0.45)
				t.health = minf(t.health + 3.5 * delta, 100.0)
	if c.life <= 0.0:
		var t: Tween = c.model.create_tween()
		t.tween_property(c.model, "scale", Vector3.ONE * 0.05, 0.6)
		t.tween_callback(c.model.queue_free)

func under_rain(c: Dictionary, t: Node3D) -> bool:
	var to: Vector3 = t.global_position + Vector3.UP * 1.5
	return Vector2(to.x - c.pos.x, to.z - c.pos.z).length() < 4.5 and to.y < c.pos.y and not ray(to, Vector3(to.x, c.pos.y - 0.5, to.z), [t])

# --------------------------------------------------------------- scrap magnet
func attract(p: Player) -> void:
	p.magnet = ALL.scrap_magnet.lasts
	p.pull = 0.8
	# the gun flies out of the hands of whoever he looks at
	var best: Node3D
	var most_like := 0.72
	for t: Node3D in people(p):
		var to := t.global_position + Vector3.UP - p.head_spot()
		if to.length() < 13.0 and open_way(p.head_spot(), t, [p]):
			var like := to.normalized().dot((p.aim_point() - p.head_spot()).normalized())
			if like > most_like:
				most_like = like
				best = t
	if best:
		var way := (p.global_position - best.global_position).normalized()
		best.feel("push", way * 6.0 + Vector3.UP * 2.5)
		hurt(best, 5.0, p)
		for i in 9:
			puff(best.global_position.lerp(p.global_position, i / 9.0) + Vector3.UP * 1.3, way * 6.0, 0.5, 0.3, Color("b8b4ff"), 0.0, 1.0, GLITTER)
		if best is Player and not best is Mirage and best.gun() and not Net.client:  # net
			var out: Dictionary = best.let_go()
			dropped.emit(out.kind, best.global_position + Vector3.UP * 1.1, out.n, Items.tier(out))

func tug(p: Player, delta: float) -> void:
	## Everything loose slides to his feet.
	var mid := p.global_position + Vector3.UP * 0.7
	if randf() < delta * 14.0:
		var a := randf() * TAU
		var far := randf_range(3.0, 6.0)
		var at := mid + Vector3(cos(a) * far, randf_range(-0.4, 1.0), sin(a) * far)
		if not ray(mid, at, get_tree().get_nodes_in_group("people")):
			puff(at, (mid - at) * 2.4, 0.55, 0.28, Color("b8b4ff"), 0.0, 1.0, GLITTER)
	if fmod(p.magnet, 0.55) < delta:
		shock(mid, 11.0, Color("a7a2ff", 0.6))
	for g in lying if not Net.client else []:  # net
		var to: Vector3 = mid - g.pos
		if to.length() > 15.0 or not is_instance_valid(g.model):
			continue
		if g.kind == "vase" and is_instance_valid(Fight.game) and not Fight.game.his_team(g, p):
			continue
		if to.length() > 1.25:
			if ray(g.pos + Vector3.UP * 0.45, mid + Vector3.UP * 0.4, get_tree().get_nodes_in_group("people")):
				continue  # a wall or a floor is between them
			var next: Vector3 = g.pos + to.normalized() * minf(11.0 * delta, to.length() - 1.2)
			if ray(g.pos + Vector3.UP * 0.25, next + Vector3.UP * 0.25, [p]):  # over the doorstep
				next = g.pos + Vector3.UP * 5.0 * delta
			g.pos = next
			g.model.global_position = next
			if not falling.has(g):
				falling.append(g)
	for t: Node3D in people(p):
		if t is Player and "trash" in t.outfit.values():
			var to := p.global_position - t.global_position
			if to.length() < 13.0 and to.length() > 2.2:
				t.feel("pull", to.normalized() * 6.5)

func fall_down(g: Dictionary, delta: float) -> bool:
	## Loot the magnet carried comes down again. False when it lies on the ground.
	if not g in lying or not is_instance_valid(g.model):
		return false
	for p in get_tree().get_nodes_in_group("people"):
		if p is Player and p.magnet > 0.0 and p.global_position.distance_to(g.pos) < 15.0 and p.global_position.distance_to(g.pos) > 1.9:
			return true
	var r := ray(g.pos + Vector3.UP * 0.1, g.pos + Vector3.DOWN * 7.0 * delta - Vector3.UP * 0.06, get_tree().get_nodes_in_group("people"))
	g.pos = r.position + Vector3.UP * 0.06 if r else g.pos + Vector3.DOWN * 7.0 * delta
	g.model.global_position = g.pos
	return r.is_empty() and g.pos.y > -30.0

# --------------------------------------------------------------- loud shouter
func shout(p: Player) -> void:
	var from := p.head_spot()
	var way := (p.aim_point() - from).normalized()
	p.pull = 1.0
	var stop := ray(from, from + way * 4.0, get_tree().get_nodes_in_group("people"))
	var clear: float = from.distance_to(stop.position) - 0.3 if stop else 4.0
	for i in 5:  # rings that roll out
		var fast := 7.0 + i * 5.0
		if 0.6 + i * 0.5 > clear:
			break
		puff(from + way * (0.6 + i * 0.5), way * fast * 1.5, 0.55, 1.6 + i * 1.1, Color("ffb3a6", 0.8), 0.0, 1.0, RING)
	for i in 26 * most / MOST:
		var v := (way + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * 0.45).normalized() * randf_range(8.0, 20.0)
		puff(Vector3(from.x, from.y - 1.2, from.z) + v * 0.08, v * Vector3(1, 0.3, 1), randf_range(0.4, 0.8), randf_range(0.5, 1.1), Color(SAND, 0.8), 1.0)
	for t: Node3D in people(p):
		var to := t.global_position + Vector3.UP * 1.2 - from
		if to.length() < 11.0 and (to.length() < 1.5 or to.normalized().dot(way) > 0.72) and open_way(from, t, [p]):
			var hard := 1.0 - to.length() / 22.0
			t.feel("push", (to * Vector3(1, 0, 1)).normalized() * 17.0 * hard + Vector3.UP * 6.0)
			t.feel("slow", ALL.loud_shouter.lasts)
			hurt(t, 16.0 * hard, p)
	for s in water.shots:  # water flies back to where it came from
		var to: Vector3 = s.pos - from
		if to.length() < 13.0 and to.normalized().dot(way) > 0.6:
			s.vel = way * s.vel.length() * 0.8
			s.from = p
	for s in stinks:
		if s.pos.distance_to(from) < 13.0 and (s.pos - from).normalized().dot(way) > 0.4:
			s.vel = way * 14.0
			s.who = p
	if water.damage:  # pots cannot stand it
		var hit := []
		for id in map.breaks.size():
			var b: Dictionary = map.breaks[id]
			if not b.gone and b.kind in ["pot", "basket"]:
				var to: Vector3 = b.box.get_center() - from
				if to.length() < 8.0 and to.normalized().dot(way) > 0.75:
					hit.append(id)
		if hit:
			water.damage.smash(hit, from)
		if water.damage.animals:
			water.damage.animals.scare(from, 24.0)

# --------------------------------------------------------------- thorn grower
const SPIKES := {"spine_03": [0.17, 0.02, 10], "spine_01": [0.15, 0.0, 9], "Head": [0.10, 0.13, 7], "upperarm_l": [0.05, 0.14, 6], "upperarm_r": [0.05, 0.14, 6],
	"lowerarm_l": [0.04, 0.12, 5], "lowerarm_r": [0.04, 0.12, 5], "thigh_l": [0.08, 0.2, 7], "thigh_r": [0.08, 0.2, 7], "calf_l": [0.06, 0.2, 6], "calf_r": [0.06, 0.2, 6]}

func grow(p: Player) -> void:
	bare(p)
	p.thorns = ALL.thorn_grower.lasts
	p.pull = 0.5
	for label in SPIKES:
		var s: Array = SPIKES[label]
		var kit := Kit.new()
		for row in 2:
			for i in s[2]:
				var a: float = TAU * (i + row * 0.5) / s[2]
				var out := Vector3(cos(a), 0.18 - row * 0.3, sin(a)).normalized()
				var turn := Basis(Quaternion(Vector3.UP, out))
				kit.tube(Transform3D(turn, Vector3(0, s[1] + row * 0.14 - 0.07, 0) + out * s[0]), 0.030, 0.0, 0.24 + 0.08 * (i % 2), 3, "fur#4f9a3c" if i % 2 else "fur#d9d3a0")
		var at := BoneAttachment3D.new()
		at.bone_name = label
		var m := kit.mesh_node(paint)
		at.add_child(m)
		at.add_to_group("thorns")
		p.skeleton.add_child(at)
		m.scale = Vector3.ONE * 0.2
		m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	burst(p.global_position + Vector3.UP * 1.1, Color("6fae4a"), 16, 3.5, 0.35, 0.8, 0.7, 6.0, LITTER)

func bare(p: Player) -> void:
	for at in p.skeleton.get_children():
		if at.is_in_group("thorns"):
			at.queue_free()
	if p.is_inside_tree() and p.thorns <= 0.0:
		burst(p.global_position + Vector3.UP * 1.1, Color("6fae4a"), 10, 2.5, 0.3, 0.6, 0.7, 7.0, LITTER)

func sting(p: Player, delta: float) -> void:
	var mid := p.global_position + Vector3.UP * (1.1 + p.body.position.y)
	for s in water.shots:  # water bursts before it gets to him
		var from := alive(s.from)
		if from == p or (from and mates(p, from)):
			continue
		var to: Vector3 = s.pos + s.vel * delta * 1.5
		if Geometry3D.get_closest_point_to_segment(mid, s.pos, to).distance_to(mid) < 1.25 and s.life > 0.0:
			s.life = 0.0
			burst(s.pos, WET, 4, 3.0, 0.25, 0.6, 0.4, 8.0, DROPS)
	for t: Node3D in people(p):
		var to := t.global_position - p.global_position
		if to.length() < 1.6 and open_way(p.global_position + Vector3.UP * 1.1, t, [p]) and again(p, t, 0.7):
			t.feel("push", (to * Vector3(1, 0, 1)).normalized() * 9.0 + Vector3.UP * 3.0)
			hurt(t, 20.0, p)
			burst(t.global_position + Vector3.UP * 1.2, Color("6fae4a"), 6, 3.0, 0.25, 0.6, 0.5, 6.0, LITTER)

# --------------------------------------------------------------- termite builder
func build(p: Player) -> String:
	var tower := p.pivot.rotation.x < -0.72
	if tower:
		if blocked_above(p, 6.4) or room(p.global_position + Vector3.UP, 1.3).min() < 1.0:
			return "No room for a tower here"
		var here := ground_at(p.global_position, [p])
		if not here or p.global_position.y - here.position.y > 1.5:
			return "Stand on the ground first"
		var m := Mound.new()
		m.powers = self
		m.who = p
		add_child(m)
		m.raise([here.position], 3.2, 1.05)
		mounds.append(m)
		p.velocity = Vector3(0, 11.4, 0)
		p.air = 1.0
		p.pull = 2.0
		return ""
	var eye := p.global_position + Vector3.UP * 1.4
	var to := p.aim_point() - eye
	var way := ahead(p)
	var far := clampf(Vector2(to.x, to.z).length(), 2.6, 10.0)
	var wall := ray(eye, eye + way * (far + 0.9), [p])
	if wall:
		far = minf(far, Vector2(wall.position.x - eye.x, wall.position.z - eye.z).length() - 1.0)
	if far < 1.8:
		return "Too close to a wall"
	var spots := []
	for i in [0, -1, 1, -2, 2]:
		var at: Vector3 = eye + way * (far + absf(i) * -0.22) + way.cross(Vector3.UP) * i * 1.15
		if ray(eye, at, [p]):
			continue
		var r := ray(at + Vector3.UP * 0.8, at + Vector3.DOWN * 9.0, get_tree().get_nodes_in_group("people"))
		if r and room(r.position + Vector3.UP * 1.2, 0.8).min() < 0.5:
			continue  # it would grow into a wall
		if r and absf(r.position.y - p.global_position.y) < 5.0:
			spots.append(r.position)
	if spots.is_empty():
		return "Nothing to build on there"
	p.act_out("p/pickup", 0.45, 1.6)
	var m := Mound.new()
	m.powers = self
	m.who = p
	add_child(m)
	m.raise(spots, 2.7, 0.78)
	mounds.append(m)
	return ""

# --------------------------------------------------------------- every moment
func _physics_process(delta: float) -> void:
	clock += delta
	var all := get_tree().get_nodes_in_group("people")
	for p in all:
		if p is Player:
			going_on(p, delta)
		suffer(p, delta)
	bags = bags.filter(func(b): return fly_on(b, delta))
	for h in piles:
		h.life -= delta
		if h.hit.disabled and people(null).all(func(t): return t.global_position.distance_to(h.body.global_position) > 1.6 or t is Dummy):
			h.hit.disabled = false
		if h.life <= 0.0:
			h.hit.disabled = true
			burst(h.body.global_position + Vector3.UP * 0.5, Color("8f8478", 0.8), 10, 2.5, 1.0, 0.4, 0.8, 0.0)
			var t: Tween = h.body.create_tween()
			t.tween_property(h.body, "position:y", h.body.position.y - 2.4, 0.8)
			t.tween_callback(h.body.queue_free)
	piles = piles.filter(func(h): return h.life > 0.0)
	var choked := {}
	for s in stinks:
		reek(s, delta)
		for t: Node3D in people(alive(s.who)):
			if not choked.has(t) and (t.global_position + Vector3.UP * 1.3).distance_to(s.pos) < width(s) + 0.4 and open_way(s.pos, t, [alive(s.who)]):
				choked[t] = true  # two clouds are not twice as bad
				t.feel("cough", 1.2)
				hurt(t, 11.0 * delta, s.who)
	stinks = stinks.filter(func(s): return s.life > 0.0)
	for c in rains:
		pour(c, delta)
	rains = rains.filter(func(c): return c.life > 0.0)
	for g in goo:
		stick(g, delta)
	goo = goo.filter(func(g): return g.life > 0.0)
	for c in leaving:
		walk_off(c, delta)
	leaving = leaving.filter(func(c): return c.life > 0.0)
	falling = falling.filter(func(g): return fall_down(g, delta))
	mounds = mounds.filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion())
	fakes = fakes.filter(func(f): return is_instance_valid(f) and not f.is_queued_for_deletion())
	for b in bumps:
		b.life -= delta
	while bumps and bumps[0].life <= 0.0:
		bumps.pop_front()
	var n := 0
	for f in puffs:
		f.life -= delta
		if f.life <= 0.0:
			continue
		f.vel.y -= f.pull * delta
		if f.long == 1.0:
			f.vel *= 1.0 - minf(2.0 * delta, 1.0)
		f.pos += f.vel * delta
		puffs[n] = f
		n += 1
	puffs.resize(n)

func suffer(t: Node3D, delta: float) -> void:
	## Everyone can see what is wrong with someone.
	if t.get("under"):
		return
	var bad: float = t.cough if "cough" in t else 0.0
	var head: Vector3 = t.global_position + Vector3.UP * (1.85 + (t.body.position.y if t is Player else 0.0))
	if bad > 0.0 and randf() < delta * 7.0:
		puff(head, Vector3(randf_range(-0.6, 0.6), 0.8, randf_range(-0.6, 0.6)), 0.8, randf_range(0.25, 0.5), Color("a9c93a", 0.9), 0.0, 1.0, STINK)
	if t.blind > 0.0 and randf() < delta * 12.0:
		puff(head + Vector3(randf_range(-0.15, 0.15), 0.05, randf_range(-0.15, 0.15)), Vector3(randf_range(-0.5, 0.5), 0.6, randf_range(-0.5, 0.5)), 0.6, randf_range(0.18, 0.35), Color("b98f55"), 6.0, 1.0, DROPS)
	if t is Player and t.stuck > 0.0 and randf() < delta * 8.0:
		puff(t.global_position + Vector3(randf_range(-0.3, 0.3), 0.15, randf_range(-0.3, 0.3)), Vector3.UP * 0.8, 0.5, 0.25, Color("f39a2c"), 4.0, 1.0, DROPS)

func going_on(p: Player, delta: float) -> void:
	## Powers that last: digging, riding, flying, thorns and the magnet.
	if p.under > 0.0:
		p.under -= delta
		if p.under <= 0.0 or not sandy(p):
			surface(p)
		else:
			crawl(p, delta)
	if p.camel:
		p.ride_left -= delta
		if p.ride_left <= 0.0:
			get_off(p)
		else:
			trample(p, delta)
	if p.flying:
		spray(p, delta)
	elif p.gliding and randf() < delta * 14.0:
		puff(p.body.global_transform * Vector3([-0.13, 0.13].pick_random(), 1.2, -0.32), Vector3.DOWN * 2.0, 0.6, 0.16, WET, 9.0, 1.0, DROPS)
	if p.thorns > 0.0:
		p.thorns -= delta
		if p.thorns <= 0.0:
			bare(p)
		else:
			sting(p, delta)
	if p.magnet > 0.0:
		p.magnet = maxf(p.magnet - delta, 0.0)
		tug(p, delta)

func crawl(p: Player, delta: float) -> void:
	var here := p.global_position
	var fast := Vector2(p.velocity.x, p.velocity.z).length()
	var up := map.slope(here.x / ArenaMap.CELL, here.z / ArenaMap.CELL)
	p.mound.global_position = Vector3(here.x, map.height(here.x, here.z) + 0.02 + (0.05 * sin(clock * 22.0) if fast > 1.0 else 0.0), here.z)
	p.mound.basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, p.facing) * Basis.from_scale(p.mound.scale)
	if fast < 1.0:
		return
	if randf() < delta * 34.0:
		var side := Vector3(cos(p.facing), 0, -sin(p.facing)) * randf_range(-0.6, 0.6)
		puff(here + side + Vector3.UP * 0.25, side * 2.0 + Vector3.UP * 1.8 + p.velocity * 0.25, 0.65, randf_range(0.4, 0.8), Color(SAND, 0.95), 4.0)
	if bumps.is_empty() or bumps.back().pos.distance_to(here) > 0.55:
		bumps.append({"pos": Vector3(here.x, map.height(here.x, here.z) - 0.03, here.z), "turn": Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, randf() * TAU), "life": 4.5, "size": randf_range(0.38, 0.58)})
		if bumps.size() > 90:
			bumps.pop_front()

func trample(p: Player, delta: float) -> void:
	var fast := Vector2(p.velocity.x, p.velocity.z).length()
	if fast < 5.5 or p.shoved > 0.0:
		return
	var way := Vector3(sin(p.facing), 0, cos(p.facing))
	if p.is_on_floor() and randf() < delta * fast * 1.4:
		puff(p.global_position + Vector3(randf_range(-0.4, 0.4), 0.15, randf_range(-0.4, 0.4)) - way * 0.6, Vector3.UP * 0.9, 0.7, randf_range(0.5, 1.0), Color(SAND, 0.85), 0.5)
	for t: Node3D in people(p):
		var to := t.global_position - p.global_position
		if absf(to.y) < 2.0 and Vector2(to.x, to.z).length() < 2.1 and to.dot(way) > 0.3 and open_way(p.global_position + Vector3.UP * 1.2, t, [p]) and again(p, t, 1.0):
			var side := way.cross(Vector3.UP) * (1.0 if to.dot(way.cross(Vector3.UP)) > 0.0 else -1.0)
			t.feel("push", way * fast * 0.9 + side * 5.0 + Vector3.UP * 6.0)
			hurt(t, 8.0 + fast * 1.6, p)
			burst(t.global_position + Vector3.UP * 0.8, SAND, 12, 4.0, 0.8, 0.5, 0.7, 2.0)

func spray(p: Player, delta: float) -> void:
	## Two jets of water, and a splash where they hit the ground.
	for x in [-0.115, 0.115]:
		var at := p.body.global_transform * Vector3(x, 1.18, -0.30)
		puff(at, Vector3(randf_range(-0.5, 0.5), -13.0, randf_range(-0.5, 0.5)) + p.velocity * 0.7, 0.42, randf_range(0.10, 0.15), Color(WET, 0.95), 6.0, 6.5)
		if randf() < 0.35:
			puff(at + Vector3.DOWN * 0.3, Vector3(randf_range(-1.2, 1.2), -5.0, randf_range(-1.2, 1.2)) + p.velocity * 0.6, 0.45, randf_range(0.25, 0.5), Color("d6effb", 0.85), 6.0, 1.0, DROPS)
	var r := ray(p.global_position + Vector3.UP, p.global_position + Vector3.DOWN * 9.0, [p])
	if r:
		if randf() < 0.55:
			var a := randf() * TAU
			puff(r.position + Vector3.UP * 0.1, Vector3(cos(a), 0.5, sin(a)) * randf_range(2.0, 4.5), 0.45, randf_range(0.4, 0.9), Color("d6effb", 0.8), 5.0, 1.0, [DROPS, DUST].pick_random())
		if randf() < delta * 6.0 and r.collider is StaticBody3D:
			wet_spot(r.position, r.normal, randf_range(0.9, 1.6), 18.0)
	for t: Node3D in people(p):
		var to := t.global_position - p.global_position
		if to.y < 0.3 and to.y > -9.5 and Vector2(to.x, to.z).length() < 1.7 and open_way(p.global_position + Vector3.UP, t, [p]):
			t.feel("slow", 0.4)
			hurt(t, 16.0 * delta, p)

func _process(_delta: float) -> void:
	var m := puff_mesh.multimesh
	for i in puffs.size():
		var f: Dictionary = puffs[i]
		var old: float = 1.0 - f.life / f.full
		var size: float = f.size
		if f.look == RING:
			size *= 0.2 + 0.8 * sqrt(old)
		elif f.long == 1.0:
			size *= 0.65 + 0.7 * sqrt(old)
		var turn := Basis.from_scale(Vector3(size, size, size))
		if f.long > 1.0:
			turn.y = f.vel.normalized() * -size * f.long
		m.set_instance_transform(i, Transform3D(turn, f.pos))
		m.set_instance_color(i, f.color)
		# it holds for a while, then the thin parts go first
		m.set_instance_custom_data(i, Color(f.look, f.turn + old * 0.35 * signf(f.turn), 1.0 if f.long > 1.0 else 1.0 - smoothstep(0.45, 1.0, old) * 0.95, float(f.long > 1.0)))
	m.visible_instance_count = puffs.size()
	m = bump_mesh.multimesh
	for i in bumps.size():
		var b: Dictionary = bumps[i]
		var size: float = b.size * clampf(b.life * 0.6, 0.05, 1.0)
		m.set_instance_transform(i, Transform3D(b.turn * Basis.from_scale(Vector3(b.size, size, b.size)), b.pos - Vector3.UP * (b.size - size) * 0.3))
	m.visible_instance_count = bumps.size()
