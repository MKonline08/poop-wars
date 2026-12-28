class_name Doll
extends SubViewport
## You, standing in the backpack screen: the same body, armor, power and gun, in a little world of its own with nice light.
## It only draws while the screen is open.

var him := Player.new()
var camera := Camera3D.new()
var shown := ""  ## What he wore last, so he only changes clothes when something changed.
var on := false

func _init() -> void:
	size = Vector2i(480, 800)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED

func _ready() -> void:
	him.real = false
	him.still = true
	add_child(him)
	him.camera.current = false
	for group in ["people", "soakable"]:  # nobody can hit a picture
		him.remove_from_group(group)
	add_child(camera)
	camera.fov = 26.0
	camera.look_at_from_position(Vector3(0, 1.30, 5.6), Vector3(0, 1.06, 0))
	camera.make_current()
	var plain := Environment.new()
	plain.background_mode = Environment.BG_CLEAR_COLOR
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color("a89a8c")
	plain.ambient_light_energy = 0.75
	plain.tonemap_mode = Environment.TONE_MAPPER_ACES
	plain.tonemap_white = 5.0
	camera.environment = plain
	for l in [[Vector3(-32, 34, 0), Color("ffdcae"), 2.1], [Vector3(-18, -140, 0), Color("7fb4e0"), 1.7], [Vector3(-10, 150, 0), Color("ffb46a"), 1.0]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = l[0]
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		lamp.shadow_enabled = l[2] > 2.0
		add_child(lamp)
	him.facing = 0.25
	him.process_mode = Node.PROCESS_MODE_DISABLED

func open(yes: bool) -> void:
	if on == yes:
		return
	on = yes
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	him.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_DISABLED

func turn(by: float) -> void:
	him.facing = wrapf(him.facing + by, -PI, PI)

func copy(p: Player) -> void:
	## Puts on him what the real one wears and holds.
	var hand: Dictionary = p.bag[p.slot]
	var key := str(p.outfit, p.looks, p.power, hand.get("kind", ""), Items.tier(hand))
	if key == shown:
		if hand and him.bag[0]:
			him.bag[0].n = hand.n
		return
	shown = key
	him.outfit = p.outfit.duplicate()
	him.power = p.power
	him.looks = p.looks.duplicate()
	him.dress()
	him.bag[0] = {} if hand.get("kind", "") == "vase" else hand.duplicate()
	him.equip()
