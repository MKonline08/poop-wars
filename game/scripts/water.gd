class_name Water
extends Node3D
## All flying water: shots, balloons and splashes. Drawn in a few draw calls, however much there is.

const MOST := 500
const PULL := 9.0

var damage: Damage  ## Marks and breaking. Without it nothing breaks.
signal hit(target: Node, soaked: float)

var shots := []  ## {pos, vel, gun, life, from}
var bits := []  ## {pos, vel, life, size}
var shot_mesh := MultiMeshInstance3D.new()
var bit_mesh := MultiMeshInstance3D.new()
var last_gun := ""  ## What the latest hit came from.
var last_tier := "grey"
var head := false  ## The hit that is told about now was on the head.

func _ready() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("6cc3ee")
	paint.roughness = 1.0
	paint.emission_enabled = true
	paint.emission = Color("2f7fae")
	paint.emission_energy_multiplier = 0.5
	for m: MultiMeshInstance3D in [shot_mesh, bit_mesh]:
		var drop := SphereMesh.new()  # few sides, so it stays low-poly
		drop.radial_segments = 5
		drop.rings = 2
		drop.radius = 0.5
		drop.height = 1.0
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.mesh = drop
		m.multimesh.instance_count = MOST
		m.multimesh.visible_instance_count = 0
		m.material_override = paint
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3.ONE * -200, Vector3.ONE * 400)
		add_child(m)

func shoot(gun: String, from: Vector3, way: Vector3, who: CollisionObject3D, tier := "grey", spread := -1.0) -> void:
	## spread is in degrees, without it the gun's own is used. Some guns shoot many streams at once.
	var g := Guns.stats(gun, tier)
	if Net.on:  # net
		Net.game.shot(gun, from, way, who, tier, spread)
	for i in g.get("pellets", 1):
		stream(g, gun, from, way, who, tier, g.spread if spread < 0.0 else spread)
	Sounds.shot(gun, from)
	if damage and damage.animals and randf() < 0.35:
		damage.animals.scare(from, 11.0)

func stream(g: Dictionary, gun: String, from: Vector3, way: Vector3, who: CollisionObject3D, tier: String, spread: float) -> void:
	var side := way.cross(Vector3.UP).normalized()
	var a := randf() * TAU
	var off := deg_to_rad(spread) * sqrt(randf())
	var vel: Vector3 = (way + (side * cos(a) + side.cross(way) * sin(a)) * tan(off)).normalized() * g.speed * (randf_range(0.92, 1.08) if g.has("pellets") else 1.0)
	var shot := {"pos": from, "start": from, "vel": vel, "gun": gun, "tier": tier, "soak": g.soak, "fall": g.get("fall", 1.0), "drop": g.get("drop", 0.11), "life": 3.0 if gun == "rocket" else 1.5, "from": who}
	if gun == "rocket":
		var b := MeshInstance3D.new()
		b.mesh = Guns.mesh("balloon")
		add_child(b)
		shot.model = b
	shots.append(shot)

func splash(at: Vector3, out: Vector3, count: int, force: float, size := 0.07) -> void:
	for i in mini(count * [2, 3, 4][Settings.v.effects] / 4, MOST - bits.size()):
		var v := (out + Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1))).normalized()
		bits.append({"pos": at + v * 0.05, "vel": v * force * randf_range(0.4, 1.0) + Vector3.UP * force * 0.25, "life": randf_range(0.3, 0.65), "size": size * randf_range(0.6, 1.4)})

func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var keep := []
	var bodies := Hitbox.people(get_tree()) if shots else ([] as Array[RID])
	for s in shots:
		s.life -= delta
		s.vel.y -= PULL * delta * s.fall
		var to: Vector3 = s.pos + s.vel * delta
		var q := PhysicsRayQueryParameters3D.create(s.pos, to)
		q.exclude = bodies + ([s.from.get_rid()] as Array[RID] if is_instance_valid(s.from) else [] as Array[RID])
		var r := space.intersect_ray(q)
		var man := Hitbox.trace(get_tree(), s.pos, r.position if r else to, s.from if is_instance_valid(s.from) else null, s.drop * 0.35)
		if man:
			r = {"position": man.position, "normal": man.normal, "collider": man.who, "part": man.part}
		if damage and damage.animals and s.gun != "rocket" and damage.animals.wet(s.pos, r.position if r else to):
			splash(to, Vector3.UP, 6, 2.6)
			continue
		if r or s.life <= 0.0:
			land(s, r)
			if s.has("model"):
				s.model.queue_free()
			continue
		s.pos = to
		keep.append(s)
	shots = keep
	for b in bits:
		b.life -= delta
		b.vel.y -= 14.0 * delta
		b.pos += b.vel * delta
	bits = bits.filter(func(b): return b.life > 0.0)

func land(s: Dictionary, r: Dictionary) -> void:
	var at: Vector3 = r.position if r else s.pos
	var out: Vector3 = r.normal if r else Vector3.UP
	var part: String = r.get("part", "")
	var soak: float = s.soak * Hitbox.MORE.get(part, 1.0) if s.gun != "rocket" else s.soak
	if Net.on and s.gun == "rocket" and not Net.replay:  # net
		if Net.client:
			return
		Net.tell(["boom", Net.id(s.from if is_instance_valid(s.from) else null), at, out, s.tier])
	last_gun = s.gun
	last_tier = s.tier
	if s.gun != "rocket":
		splash(at, out, 5 if soak > 10.0 else 3, 2.6)
		if soak > 30.0:  # one strong shot, one big splash
			splash(at, out, 14, 4.5, 0.10)
		Sounds.at("wet" if r and r.collider.has_method("soak") else "splash", at)
		if r and r.collider.has_method("soak"):
			Fight.hit(r.collider, soak, s.from if is_instance_valid(s.from) else null, Items.key({"kind": s.gun, "tier": s.tier}))
			head = part == "head"
			hit.emit(r.collider, soak)
			head = false
		elif r and damage:
			damage.shot(r, soak)
		return
	splash(at, out, 90, 8.0, 0.16)
	Sounds.at("boom", at)
	if damage:
		damage.boom(at, out)
	# everyone close gets wet, less when further away, and walls keep you dry
	for t: Node3D in get_tree().get_nodes_in_group("soakable"):
		var mid := t.global_position + Vector3.UP * 1.1
		var far := mid.distance_to(at)
		if far > Guns.BLAST:
			continue
		var q := PhysicsRayQueryParameters3D.create(at + out * 0.15, mid)
		var block := get_world_3d().direct_space_state.intersect_ray(q)
		if block and block.collider != t:
			continue
		var wet := soak * clampf(1.25 - far / Guns.BLAST, 0.0, 1.0)
		Fight.hit(t, wet, s.from if is_instance_valid(s.from) else null, Items.key({"kind": s.gun, "tier": s.tier}))
		hit.emit(t, wet)

func _process(_delta: float) -> void:
	var n := 0
	for s in shots:
		var way: Vector3 = s.vel.normalized()
		var turn := Basis(Quaternion(Vector3.BACK, way)) if way.z > -0.999 else Basis(Vector3.UP, PI)
		if s.has("model"):
			s.model.global_transform = Transform3D(turn, s.pos)
		else:
			for k in 4:  # a squirt: one big drop with a thinning tail
				var tail := k * 0.75
				if n >= MOST or tail > s.start.distance_to(s.pos):
					break
				var thick: float = s.drop * (1.0 - k * 0.18)
				shot_mesh.multimesh.set_instance_transform(n, Transform3D(turn * Basis.from_scale(Vector3(thick, thick, 0.85 - k * 0.1)), s.pos - way * tail))
				n += 1
	shot_mesh.multimesh.visible_instance_count = n
	for i in bits.size():
		bit_mesh.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * bits[i].size * minf(bits[i].life * 5.0, 1.0)), bits[i].pos))
	bit_mesh.multimesh.visible_instance_count = bits.size()
