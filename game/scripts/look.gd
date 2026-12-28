@tool
extends Node3D
## Sun, sky, fog and the finishing effects.

const LINES := 600  ## About how many pixels high the 3D world is drawn. Lower is chunkier, higher is sharper.
const HORIZON := Color(0.88, 0.80, 0.66)
const DUST := 0.018  ## How thick the drifting dust near you is. This makes it murky: hard to see, but you still can.

## The light over every land (see LANDS in map.gd): sun, its height and strength, the light in the shade, the sky from top to bottom, the haze, and how strong the colours are.
## All of them stay murky: hard to see far, easy to see close.
const LIGHT := {
	"dunes": {"sun": "ffb870", "high": 17.0, "power": 1.9, "shade": "8a93a8", "sky": ["1f5578", "7fa9b0", "e6bd86"], "haze": "d8bb92", "tint": [0.76, 0.80, 0.82], "colour": 0.84},
	"savanna": {"sun": "ffa060", "high": 15.0, "power": 2.0, "shade": "9ca5bd", "sky": ["27467c", "8490b4", "f0a566"], "haze": "d4a07c", "tint": [0.74, 0.76, 0.82], "colour": 0.76},
	"coast": {"sun": "ffe6bd", "high": 34.0, "power": 1.65, "shade": "8c9ba6", "sky": ["2a6488", "7db0bd", "d6d2b4"], "haze": "c6cdbd", "tint": [0.66, 0.70, 0.68], "colour": 0.76},
	"rains": {"sun": "d9dcc0", "high": 38.0, "power": 1.35, "shade": "a3aeac", "sky": ["28353a", "4d5d5c", "87917f"], "haze": "98a596", "tint": [0.58, 0.62, 0.60], "colour": 0.72},
	"highlands": {"sun": "e8c6a0", "high": 14.0, "power": 1.9, "shade": "a0a6ba", "sky": ["1d2f57", "566a92", "a9958f"], "haze": "958f96", "tint": [0.60, 0.60, 0.64], "colour": 0.70}}

var paint: ShaderMaterial
var air: ShaderMaterial
var clock := 0.0  ## Moves the clouds and their shadows. It stops while the game is paused.
var rate: Label  ## Frames per second, when he wants to see them.

func _ready() -> void:
	Settings.fetch()
	for c in get_children():
		c.free()
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-18, -52, 0)  # a low sun, long shadows
	sun.light_color = Color("e0b078")
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.88
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

	var e := Environment.new()
	var sky := Sky.new()
	var above := ShaderMaterial.new()
	above.shader = load("res://shaders/sky.gdshader")
	above.set_shader_parameter("clouds", load("res://textures/clouds.png"))
	above.set_shader_parameter("drift", load("res://textures/drift.png"))
	for c in [["top", "23282a"], ["middle", "4b4a3f"], ["horizon", "7d6a4c"], ["ground", "211d17"]]:
		above.set_shader_parameter(c[0], Color(c[1]))
	above.set_shader_parameter("tint", Vector3(0.55, 0.52, 0.45))
	air = above
	sky.sky_material = above
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	# light from the blue sky above and the brown ground below, plus a soft even fill
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("7c7a68")
	e.ambient_light_sky_contribution = 0.1
	e.ambient_light_energy = 1.6  # you can still see into the shade
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = HORIZON
	e.fog_sun_scatter = 0.0
	e.fog_density = 0.85
	e.fog_depth_begin = 60.0
	e.fog_depth_end = 500.0
	e.fog_depth_curve = 0.9
	e.fog_sky_affect = 0.0
	e.volumetric_fog_density = DUST
	e.volumetric_fog_albedo = Color("b3a487")
	e.volumetric_fog_length = 64.0
	e.volumetric_fog_anisotropy = 0.55  # brighter towards the sun
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.88
	e.tonemap_white = 5.0
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.65
	e.ssao_radius = 1.4  # soft shade in corners and under things
	e.ssao_intensity = 2.6
	e.ssao_power = 1.4
	e.ssao_light_affect = 0.25
	e.ssil_radius = 6.0  # light that comes back from the walls and the ground
	e.ssil_intensity = 1.4
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.12
	e.adjustment_saturation = 0.62
	var world := WorldEnvironment.new()
	world.name = "World"
	world.environment = e
	add_child(world)

	if not Engine.is_editor_hint():
		var layer := CanvasLayer.new()
		layer.layer = 0
		var shade := ColorRect.new()
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.material = ShaderMaterial.new()
		(shade.material as ShaderMaterial).shader = load("res://shaders/crunch.gdshader")
		layer.add_child(shade)
		add_child(layer)
		paint = shade.material
		paint.set_shader_parameter("shades", 28.0)  # colour bands and a bit of film grain
		paint.set_shader_parameter("grain", 0.026)
		var top := CanvasLayer.new()
		top.layer = 10
		rate = Label.new()
		rate.add_theme_color_override("font_outline_color", Color.BLACK)
		rate.add_theme_constant_override("outline_size", 5)
		rate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		rate.grow_horizontal = Control.GROW_DIRECTION_BOTH
		top.add_child(rate)
		add_child(top)
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_to_group("look")
		apply()
		get_viewport().size_changed.connect(crunch)

func land(kind: String) -> void:
	## Puts the light of one land over the map.
	var its: Dictionary = LIGHT[kind]
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees.x = -its.high
	sun.light_color = Color(its.sun)
	sun.light_energy = its.power
	for i in 3:
		air.set_shader_parameter(["top", "middle", "horizon"][i], Color(its.sky[i]))
	air.set_shader_parameter("tint", Vector3(its.tint[0], its.tint[1], its.tint[2]))
	var e := ($World as WorldEnvironment).environment
	e.ambient_light_color = Color(its.shade)
	e.fog_light_color = Color(its.haze)
	e.volumetric_fog_albedo = Color(its.haze).lerp(Color("a3a8ab"), 0.55)
	e.adjustment_saturation = its.colour

func _process(delta: float) -> void:
	if air and not Engine.is_editor_hint() and not get_tree().paused:
		clock += delta
		for m: ShaderMaterial in [air] + ["land", "leaves", "soil"].map(func(k): return Kit.painted.get(k)):
			if m:
				m.set_shader_parameter("clock", clock)
	if rate and rate.visible:
		rate.text = "%d FPS" % Engine.get_frames_per_second()

func apply() -> void:
	## Puts the picture settings to work.
	var v := Settings.v
	crunch()
	var sun: DirectionalLight3D = $Sun
	sun.shadow_enabled = v.shadows > 0
	sun.directional_shadow_max_distance = [40.0, 40.0, 120.0, 170.0][v.shadows]
	RenderingServer.environment_set_volumetric_fog_volume_size(40, 40)  # the drifting dust, coarse: looks the same and draws much faster
	RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048, 4096][v.shadows], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][v.shadows])
	var e := ($World as WorldEnvironment).environment
	e.adjustment_brightness = v.bright
	e.glow_enabled = v.glow
	e.volumetric_fog_enabled = v.effects > 0
	e.ssao_enabled = v.corners
	e.ssil_enabled = v.bounce
	rate.visible = v.fps
	if not Settings.testing_speed:
		if DisplayServer.window_get_vsync_mode() != v.sync:
			DisplayServer.window_set_vsync_mode(v.sync)
		Engine.max_fps = 15 if get_parent().get("is_away") else limit()  # another window is in front
	Input.use_accumulated_input = not v.lag
	var w := get_window()
	if Settings.keep and v.full != (w.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]):
		w.mode = Window.MODE_FULLSCREEN if v.full else Window.MODE_WINDOWED

func limit() -> int:
	## Low delay keeps the game a little under the speed of the screen, so no finished frame waits in line.
	var v := Settings.v
	var most: int = v.limit
	var screen := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	if v.lag and v.sync != 0 and screen > 30.0:
		var under := floori(screen - screen * screen / 3600.0)
		most = mini(most, under) if most else under
	return most

func crunch() -> void:
	## Only the 3D world gets big pixels. Words and icons stay sharp.
	var v := Settings.v
	var view := get_viewport()
	var size := Vector2(get_window().size)
	var fsr2: bool = v.up == "fsr2"
	if v.up == "pixels":
		# every big pixel is exactly 2x2, 3x3... real ones and nothing gets smoothed, so it is never blurry
		var big := maxf(maxf(roundf(size.y / LINES), 2.0) + 1.0 - v.pixels, 1.0)
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
		view.scaling_3d_scale = 1.0 / big
		size = (size / big).floor()
	else:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if fsr2 else Viewport.SCALING_3D_MODE_FSR
		view.scaling_3d_scale = Settings.SIZES[v.size]
		view.fsr_sharpness = (1.0 - v.sharp) * 2.0  # 0 is the sharpest
	view.screen_space_aa = {"fxaa": Viewport.SCREEN_SPACE_AA_FXAA, "smaa": Viewport.SCREEN_SPACE_AA_SMAA}.get("" if fsr2 else v.smooth, Viewport.SCREEN_SPACE_AA_DISABLED)
	view.msaa_3d = {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X}.get("" if fsr2 else v.smooth, Viewport.MSAA_DISABLED)
	view.use_taa = v.smooth == "taa" and not fsr2
	view.anisotropic_filtering_level = v.fine
	paint.set_shader_parameter("low", size)
