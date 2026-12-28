@tool
class_name Settings
extends RefCounted
## What the player chose: keys, mouse and picture. Kept in a small file on his own computer.

const FILE := "user://settings.cfg"
const FIRST := {"mouse": 1.0, "aim": 0.8, "music": 0.5, "flip": false, "fov": 68.0, "bright": 1.0, "pixels": 1, "shadows": 2, "full": false, "limit": 0, "fps": false,
	"up": "pixels", "size": 2, "sharp": 0.8, "smooth": "off", "sync": 1, "lag": true, "fine": 2, "corners": true, "bounce": false, "glow": true, "far": 1, "effects": 2, "mode": "solo", "loud": 0.6}
## Every setting you choose from a list: [[value, word], ...]
const LISTS := {
	"full": [[false, "Window"], [true, "Full screen"]],
	"up": [["pixels", "PS1 pixels"], ["fsr1", "AMD FSR 1"], ["fsr2", "AMD FSR 2.2"]],
	"size": [[0, "Performance 50%"], [1, "Balanced 59%"], [2, "Quality 67%"], [3, "Native 100%"]],
	"pixels": [[0, "Chunky"], [1, "Normal"], [2, "Sharp"]],
	"smooth": [["off", "Off"], ["fxaa", "FXAA"], ["smaa", "SMAA"], ["taa", "TAA"], ["msaa2", "MSAA 2x"], ["msaa4", "MSAA 4x"]],
	"sync": [[0, "Off"], [1, "On"], [2, "Adaptive"], [3, "Fast"]],
	"limit": [[30, "30"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [240, "240"], [0, "None"]],
	"lag": [[false, "Off"], [true, "On"]],
	"shadows": [[0, "Off"], [1, "Low"], [2, "High"], [3, "Ultra"]],
	"fine": [[0, "Off"], [1, "2x"], [2, "4x"], [3, "8x"], [4, "16x"]],
	"corners": [[false, "Off"], [true, "On"]],
	"bounce": [[false, "Off"], [true, "On"]],
	"glow": [[false, "Off"], [true, "On"]],
	"far": [[0, "Near"], [1, "Normal"], [2, "Far"]],
	"effects": [[0, "Few"], [1, "Some"], [2, "All"]],
	"flip": [[false, "Normal"], [true, "Flipped"]],
	"fps": [[false, "Off"], [true, "On"]],
	"mode": [["solo", "Solo"], ["duo", "Duo"], ["trio", "Trio"], ["practice", "Practice"]]}
const SIZES := [0.5, 0.59, 0.67, 1.0]
## One choice that sets many. What is not in here stays as it is.
const QUALITY := {
	"Low": {"pixels": 0, "size": 0, "smooth": "off", "shadows": 1, "fine": 0, "corners": false, "bounce": false, "glow": false, "far": 0, "effects": 0},
	"Medium": {"pixels": 1, "size": 1, "smooth": "off", "shadows": 1, "fine": 1, "corners": false, "bounce": false, "glow": true, "far": 1, "effects": 1},
	"High": {"pixels": 1, "size": 2, "smooth": "off", "shadows": 2, "fine": 2, "corners": true, "bounce": false, "glow": true, "far": 1, "effects": 2},
	"Ultra": {"pixels": 2, "size": 3, "smooth": "smaa", "shadows": 3, "fine": 4, "corners": true, "bounce": true, "glow": true, "far": 2, "effects": 2}}
const KEYS := {"ahead": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "run": KEY_SHIFT, "jump": KEY_SPACE, "use": KEY_E, "drop": KEY_Q, "power": KEY_F, "backpack": KEY_TAB, "slide": KEY_C, "reload": KEY_R, "map": KEY_M}
const WORDS := {"ahead": "Forward", "back": "Back", "left": "Left", "right": "Right", "run": "Run", "jump": "Jump", "use": "Take, search", "drop": "Drop", "power": "Power", "backpack": "Backpack", "slide": "Slide", "reload": "Reload", "map": "Map"}
const TAKEN := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_P]  ## These always do the same.

static var v := FIRST.duplicate()
static var keys := KEYS.duplicate()
static var loaded := false
static var looks := Looks.FIRST.duplicate()  ## His character, made in the lobby.
static var testing_speed := false  ## The speed test turns the limits off itself.
static var keep := true  ## Off in the tests: they never touch the real file.

static func fetch() -> void:
	## Reads the file once. Anything strange in it is skipped.
	if loaded:
		return
	loaded = true
	keep = not Engine.is_editor_hint() and not Array(OS.get_cmdline_user_args()).any(func(a): return not a.begins_with("world="))
	if keep:
		read(FILE)
		if not FileAccess.file_exists(FILE):  # the settings from before the game had its name
			read(OS.get_data_dir() + "/Godot/app_userdata/Biyo Wars/settings.cfg")
		if not FileAccess.file_exists(FILE) and v == FIRST:
			read(OS.get_data_dir() + "/Godot/app_userdata/Survival Game/settings.cfg")

static func read(path: String) -> void:
	var f := ConfigFile.new()
	if f.load(path) != OK:
		return
	for k in FIRST:
		var got = f.get_value("game", k, FIRST[k])
		if typeof(got) == typeof(FIRST[k]):
			v[k] = got
	if not f.has_section_key("game", "since") and QUALITY.High.keys().all(func(k): return k == "corners" or v[k] == QUALITY.High[k]):
		v.corners = true  # High got soft corner shade in v0.3
	v.mouse = clampf(v.mouse, 0.2, 3.0)
	v.aim = clampf(v.aim, 0.2, 2.0)
	v.music = clampf(v.music, 0.0, 1.0)
	v.fov = clampf(v.fov, 55.0, 95.0)
	v.bright = clampf(v.bright, 0.7, 1.3)
	v.sharp = clampf(v.sharp, 0.0, 1.0)
	v.loud = clampf(v.loud, 0.0, 1.0)
	for k in LISTS:
		if not LISTS[k].any(func(c): return c[0] == v[k]):
			v[k] = FIRST[k]
	for k in KEYS:
		var got = f.get_value("keys", k, KEYS[k])
		if got is int and got > 0 and not got in TAKEN and got != KEY_ESCAPE:
			keys[k] = got
	var him: Variant = f.get_value("game", "looks", {})
	looks = Looks.clean(him if him is Dictionary else {})
	for fresh in [["reload", [KEY_R, KEY_V, KEY_G, KEY_T]], ["map", [KEY_M, KEY_N, KEY_B, KEY_H]]]:  # newer than his file: a key nobody uses yet
		if not f.has_section_key("keys", fresh[0]):
			for code in fresh[1]:
				if not KEYS.keys().any(func(k): return k != fresh[0] and keys[k] == code):
					keys[fresh[0]] = code
					break

static func save(path := "") -> void:
	if not path and not keep:
		return
	var f := ConfigFile.new()
	for k in v:
		f.set_value("game", k, v[k])
	for k in keys:
		f.set_value("keys", k, int(keys[k]))
	f.set_value("game", "looks", looks)
	f.set_value("game", "since", 3)
	f.save(path if path else FILE)

static func quality() -> String:
	for q in QUALITY:
		if QUALITY[q].keys().all(func(k): return v[k] == QUALITY[q][k]):
			return q
	return "Custom"

static func down(what: String) -> bool:
	return Input.is_physical_key_pressed(keys[what])

static func label(what: String) -> String:
	## The name of the key as it is printed on his own keyboard.
	return name_of(keys[what])

static func name_of(code: int) -> String:
	var here := DisplayServer.keyboard_get_keycode_from_physical(code) if DisplayServer.get_name() != "headless" else 0
	return OS.get_keycode_string(here if here else code)

static func bind(what: String, code: int) -> String:
	## Gives a key another job. If it had one already, the two trade places. Returns what is wrong, or nothing.
	if code in TAKEN:
		return "%s is already used by the game" % name_of(code)
	for other in keys:
		if keys[other] == code:
			keys[other] = keys[what]
	keys[what] = code
	return ""
