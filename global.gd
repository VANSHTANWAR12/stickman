extends Node

const Audio := preload("res://fight_audio.gd")
const DEFAULTS := {
	"fighter1_id": "", "fighter2_id": "",
	"master": .82, "music": .42, "sfx": .84, "ambience": .39, "fullscreen": false,
	"resolution": 0, "fps": 60, "vsync": true, "shake": .64, "particles": 2,
	"effects": .9, "hit_stop": 1.0, "reduced_flashing": false, "reduced_motion": false, "slow_motion": true,
	"difficulty": 2, "duration": 99, "rounds": 2, "arena": 0, "fighter1": 7, "fighter2": 7,
	"night": false, "props": true, "hazards": false, "name1": "", "name2": "",
	"color1": Color.TRANSPARENT, "color2": Color.TRANSPARENT,
	"dummy": 0, "sandbox_damage": 1.0, "sandbox_energy": false, "sandbox_invulnerable": false
}
const KEYS := {
	"p1_left": KEY_A, "p1_right": KEY_D, "p1_jump": KEY_W, "p1_low": KEY_S,
	"p1_attack": KEY_F, "p1_block": KEY_R, "p1_kick": KEY_H, "p1_heavy": KEY_G,
	"p1_dash": KEY_T, "p1_throw": KEY_J, "p1_special": KEY_E, "p1_ultimate": KEY_Q, "p1_taunt": KEY_Z,
	"p2_left": KEY_LEFT, "p2_right": KEY_RIGHT, "p2_jump": KEY_UP, "p2_low": KEY_DOWN,
	"p2_attack": KEY_COMMA, "p2_block": KEY_I, "p2_kick": KEY_SLASH, "p2_heavy": KEY_PERIOD,
	"p2_dash": KEY_N, "p2_throw": KEY_M, "p2_special": KEY_K, "p2_ultimate": KEY_L, "p2_taunt": KEY_SEMICOLON,
	"fight_pause": KEY_ESCAPE
}
const PAD := {"jump": JOY_BUTTON_A, "low": JOY_BUTTON_DPAD_DOWN, "attack": JOY_BUTTON_X, "kick": JOY_BUTTON_B,
	"heavy": JOY_BUTTON_Y, "block": JOY_BUTTON_LEFT_SHOULDER, "dash": JOY_BUTTON_RIGHT_SHOULDER,
	"throw": JOY_BUTTON_RIGHT_STICK, "special": JOY_BUTTON_LEFT_STICK, "ultimate": JOY_BUTTON_BACK, "taunt": JOY_BUTTON_DPAD_UP}
const SIZES := [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

var options: Dictionary = DEFAULTS.duplicate()
var career := {"matches": 0, "wins": 0, "damage": 0, "best_combo": 0, "parries": 0, "xp": 0}
var remaps: Dictionary = {}
var path := "user://ascension.cfg"
var mode := "Local Multiplayer"
var vs_ai := false
var series := 0
var survival_hp := -1
var audio := Audio.new()
var fighter_debug := false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		fighter_debug = not fighter_debug
		get_viewport().set_input_as_handled()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_install_actions()
	load_profile()
	add_child(audio)
	apply_settings()

func _install_actions() -> void:
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, .25)
		var duplicate := false
		for existing in InputMap.action_get_events(action):
			if existing is InputEventKey and existing.physical_keycode == KEYS[action]:
				duplicate = true
		if not duplicate:
			var event := InputEventKey.new()
			event.physical_keycode = KEYS[action]
			InputMap.action_add_event(action, event)
	for id in [1, 2]:
		for action in PAD:
			var pad := InputEventJoypadButton.new()
			pad.button_index = PAD[action]
			pad.device = id - 1
			InputMap.action_add_event("p%d_%s" % [id, action], pad)
		for side in ["left", "right"]:
			var axis := InputEventJoypadMotion.new()
			axis.axis = JOY_AXIS_LEFT_X
			axis.axis_value = -1.0 if side == "left" else 1.0
			axis.device = id - 1
			InputMap.action_add_event("p%d_%s" % [id, side], axis)
	var pause_pad := InputEventJoypadButton.new()
	pause_pad.button_index = JOY_BUTTON_START
	pause_pad.device = -1
	InputMap.action_add_event(&"fight_pause", pause_pad)

func setting(key: String) -> Variant:
	return options[key]

func key_label(action: String) -> String:
	for input in InputMap.action_get_events(action):
		if input is InputEventKey:
			return OS.get_keycode_string(input.physical_keycode)
	return "—"

func bind_key(action: String, key: int) -> void:
	for input in InputMap.action_get_events(action):
		if input is InputEventKey:
			InputMap.action_erase_event(action, input)
	var event := InputEventKey.new()
	event.physical_keycode = key as Key
	InputMap.action_add_event(action, event)
	remaps[action] = key

func save_profile() -> Error:
	var file := ConfigFile.new()
	for key in options:
		file.set_value("settings", key, options[key])
	for key in career:
		file.set_value("career", key, career[key])
	for action in remaps:
		file.set_value("keys", action, remaps[action])
	return file.save(path)

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key in DEFAULTS:
		options[key] = file.get_value("settings", key, DEFAULTS[key])
	for key in career:
		career[key] = file.get_value("career", key, career[key])
	for action in KEYS:
		var key := int(file.get_value("keys", action, 0))
		if key != 0:
			bind_key(action, key)

func apply_settings() -> void:
	Engine.max_fps = int(options.fps)
	for label in ["Master", "Music", "SFX", "Ambience"]:
		var index := AudioServer.get_bus_index(label)
		if index < 0:
			continue
		var amount := float(options[label.to_lower()])
		AudioServer.set_bus_mute(index, amount <= 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, .001)))
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if options.vsync else DisplayServer.VSYNC_DISABLED)
	var window := get_window()
	window.mode = Window.MODE_FULLSCREEN if options.fullscreen else Window.MODE_WINDOWED
	if not options.fullscreen:
		window.size = SIZES[clampi(int(options.resolution), 0, SIZES.size() - 1)]

func play(cue: StringName) -> void:
	audio.play(cue)

func begin(selected: String, restart_series: bool = true) -> void:
	mode = selected
	vs_ai = mode != "Local Multiplayer"
	if restart_series:
		series = 0
		survival_hp = -1
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main.tscn")
