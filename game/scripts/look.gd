@tool
extends Node3D
## Sun, sky, fog and the finishing effects.

const LINES := 600  ## About how many pixels high the 3D world is drawn. Lower is chunkier, higher is sharper.
const HORIZON := Color(0.88, 0.80, 0.66)
const DUST := 0.018  ## How thick the drifting dust near you is. This makes it murky: hard to see, but you still can.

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
	e.ambient_light_sky_contribution = 0.15
	e.ambient_light_energy = 0.85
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
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.88
	e.tonemap_white = 5.0
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.65
	e.ssao_enabled = false  # the shading is painted on, like on a PS1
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
		paint.set_shader_parameter("shades", 18.0)  # colour bands and a bit of film grain
		paint.set_shader_parameter("grain", 0.05)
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
	rate.visible = v.fps
	if not Settings.testing_speed:
		if DisplayServer.window_get_vsync_mode() != v.sync:
			DisplayServer.window_set_vsync_mode(v.sync)
		Engine.max_fps = limit()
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
