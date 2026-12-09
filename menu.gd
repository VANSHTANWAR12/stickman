extends Control

const Data := preload("res://fight_data.gd")
const Style := preload("res://fight_style.gd")
const LANDSCAPE := preload("res://background.jpg")

var screen: PanelContainer
var page: VBoxContainer
var title: Label
var shade: ColorRect
var landscape: TextureRect
var clouds := Node2D.new()
var stage := 0.0
var page_key := ""
var capture := ""
var capture_button: Button
var preview: AnimatedSprite2D


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for child in get_children():
		child.hide()

	landscape = TextureRect.new()
	landscape.texture = LANDSCAPE
	landscape.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	landscape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	landscape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	landscape.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(landscape)

	landscape.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT,
		Control.PRESET_MODE_KEEP_SIZE,
		0
	)

	landscape.offset_left = -45
	landscape.offset_right = 45
	landscape.offset_top = -32
	landscape.offset_bottom = 32

	shade = ColorRect.new()
	shade.color = Color(.04, .055, .13, .32)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	add_child(clouds)
	clouds.draw.connect(draw_clouds)

	Global.audio.load_tracks(int(Global.setting("arena")))

	home()


func _process(delta: float) -> void:
	stage += delta * (.16 if Global.setting("reduced_motion") else 1.0)

	landscape.position.x = -45.0 + sin(stage * .24) * 11.0

	if is_instance_valid(title) and not Global.setting("reduced_motion"):
		title.modulate = Color.WHITE.lerp(
			Style.GOLD,
			.17 + .12 * sin(stage * 2.0)
		)

	clouds.queue_redraw()


func draw_clouds() -> void:
	for i in range(6):
		var x := fposmod(153.0 * i + stage * (9.0 + i), 1360.0) - 134.0
		var y := 96.0 + fposmod(73.0 * i, 305.0)

		for j in range(3):
			clouds.draw_rect(
				Rect2(x + 34.0 * j, y + 6 * (j % 2), 76, 11),
				Color(.93, .95, 1.0, .15)
			)

	for i in range(26):
		var at := Vector2(
			fposmod(i * 271.0 + stage * 23.0, 1152),
			fposmod(i * 61.0 + stage * 16.0, 648)
		)

		clouds.draw_rect(
			Rect2(at, Vector2(3, 2)),
			Color(1.0, .88, .63, .49)
		)


func _input(event: InputEvent) -> void:
	if capture.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.physical_keycode != KEY_ESCAPE:
		for action in Global.KEYS:
			if action != capture and Global.key_label(action) == OS.get_keycode_string(event.physical_keycode):
				capture_button.text = "Already assigned"
				get_viewport().set_input_as_handled()
				return

		Global.bind_key(capture, event.physical_keycode)
		save()

	capture_button.text = Global.key_label(capture)
	capture = ""

	get_viewport().set_input_as_handled()


func build(heading: String, subtitle: String, wide: bool = false) -> void:
	capture = ""

	if is_instance_valid(screen):
		screen.hide()
		screen.queue_free()

	screen = PanelContainer.new()

	screen.add_theme_stylebox_override(
		"panel",
		Style.box(Style.INK, Style.EDGE, 15, 22)
	)

	screen.position = Vector2(229, 35) if wide else Vector2(48, 35)
	screen.size = Vector2(694, 578) if wide else Vector2(452, 578)

	add_child(screen)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	screen.add_child(layout)

	title = Style.label(
		heading,
		44 if not wide else 34,
		Style.CREAM
	)

	layout.add_child(title)

	if not subtitle.is_empty():
		layout.add_child(
			Style.label(subtitle, 16, Style.SOFT)
		)

	var rule := HSeparator.new()
	layout.add_child(rule)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true

	layout.add_child(scroll)

	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	scroll.add_child(page)

	if not Global.setting("reduced_motion"):
		screen.modulate.a = .45
		create_tween().tween_property(
			screen,
			"modulate:a",
			1.0,
			.20
		)


# ==========================================
# MAIN MENU
# ==========================================

func home() -> void:
	page_key = "home"

	landscape.modulate = Data.ARENA_TINTS[
		int(Global.setting("arena"))
	]

	build("STICKMAN", "ASCENSION")

	add_button(
		"Quick Fight",
		func(): open_character_selection("VS CPU"),
		true
	)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)

	page.add_child(grid)

	for mode in [
		"Local Multiplayer",
		"VS CPU",
		"Arcade",
		"Survival",
		"Boss Rush",
		"Training"
	]:
		var selected: String = mode

		add_tile(
			grid,
			selected,
			func(): open_character_selection(selected)
		)

	add_tile(grid, "More Modes", modes)
	add_tile(grid, "Character Selection", fighters)
	add_tile(grid, "Arena Selection", arenas)
	add_tile(grid, "Customization", customize)
	add_tile(grid, "Statistics", statistics)
	add_tile(grid, "Settings", settings)

	add_button("Exit", quit_game)


# ==========================================
# NEW CHARACTER SELECTION TRANSITION
# ==========================================

func open_character_selection(mode: String) -> void:

	FighterSelection.game_mode = mode

	var result := get_tree().change_scene_to_file(
		"res://character_selection.tscn"
	)

	if result != OK:
		push_error(
			"Could not open character selection: "
			+ error_string(result)
		)


func add_tile(grid: GridContainer, value: String, action: Callable) -> void:

	var item := Style.button(value, action)

	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	grid.add_child(item)


# ==========================================
# ADDITIONAL GAME MODES
# ==========================================

func modes() -> void:

	build("MORE MODES", "Alternate fight rules", true)

	add_button(
		"Tournament  /  Quarterfinal to final",
		func(): open_character_selection("Tournament"),
		true
	)

	add_button(
		"Chaos  /  Random fighter classes",
		func(): open_character_selection("Chaos")
	)

	add_button(
		"Sudden Death  /  Both fighters start at 12 HP",
		func(): open_character_selection("Sudden Death")
	)

	add_button(
		"Sandbox  /  Custom combat rules",
		func(): open_character_selection("Sandbox")
	)

	add_button("Back", home)


# ==========================================
# ROSTER SETUP
# ==========================================

func fighters() -> void:
	open_character_selection("")


func arenas() -> void:

	var index := int(Global.setting("arena"))

	build("ARENAS", Data.ARENAS[index], true)

	var banner := TextureRect.new()

	banner.texture = LANDSCAPE
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.custom_minimum_size.y = 152
	banner.modulate = Data.ARENA_TINTS[index]

	page.add_child(banner)

	var moods := [
		"Meadow wind and butterflies",
		"Cool foliage and mist",
		"Sunlit sandstone tints",
		"Falling snow",
		"Ember-lit landscape",
		"Warm dusk palette",
		"Rain over a slate skyline palette",
		"Violet night glow",
		"Midnight fog",
		"Stone-grey mist",
		"Heavy rain",
		"Ash-lit summit palette"
	]

	page.add_child(
		Style.label(moods[index], 17, Style.SOFT)
	)

	options("Arena", "arena", Data.ARENAS, func():

		landscape.modulate = Data.ARENA_TINTS[
			int(Global.setting("arena"))
		]

		Global.audio.load_tracks(
			int(Global.setting("arena"))
		)

		arenas()
	)

	toggle("Night lighting", "night")
	toggle("Breakable props in casual modes", "props")
	toggle("Telegraphed hazards in Chaos and Sandbox", "hazards")

	add_button("Back", home, true)


# ==========================================
# CUSTOMIZATION
# ==========================================

func customize() -> void:

	build("CUSTOMIZATION", "Profile, training, and Sandbox rules", true)

	name_field("Player 1 display name", "name1")
	name_field("Player 2 display name", "name2")

	color_field("Player 1 accent", "color1")
	color_field("Player 2 accent", "color2")

	add_button("Restore class colors", func():

		change("color1", Color.TRANSPARENT)
		change("color2", Color.TRANSPARENT)

		customize()
	)

	if Global.career.xp >= 330:

		add_button("Apply unlocked Sunburst accents", func():

			change("color1", Color("#ffbb6f"))
			change("color2", Color("#c688ff"))

			customize()
		)

	else:

		page.add_child(
			Style.label(
				"Sunburst accents unlock at 330 XP.",
				16,
				Style.SOFT
			)
		)

	options(
		"Training dummy",
		"dummy",
		["Standing", "Guarding", "CPU"]
	)

	slider("Sandbox damage", "sandbox_damage", .25, 2.0, .25)

	toggle("Sandbox starts with full energy", "sandbox_energy")
	toggle("Sandbox fighters cannot be knocked out", "sandbox_invulnerable")

	add_button("Back", home, true)


# ==========================================
# STATISTICS
# ==========================================

func statistics() -> void:

	build("STATISTICS", "Local career record", true)

	for entry in [
		["Completed matches", Global.career.matches],
		["Player 1 wins", Global.career.wins],
		["Damage dealt", Global.career.damage],
		["Longest combo", Global.career.best_combo],
		["Successful parries", Global.career.parries],
		["Experience", Global.career.xp]
	]:

		var line := row(entry[0])

		line.add_child(
			Style.label(str(entry[1]), 20, Style.GOLD)
		)

	add_button("Back", home, true)


# ==========================================
# SETTINGS
# ==========================================

func settings() -> void:

	build("SETTINGS", "Display, sound, and match options", true)

	for key in ["master", "music", "sfx", "ambience"]:

		slider(
			key.capitalize() + " volume",
			key,
			0.0,
			1.0,
			.05
		)

	toggle("Fullscreen", "fullscreen")

	options(
		"Resolution",
		"resolution",
		[
			"1152 × 648",
			"1280 × 720",
			"1600 × 900",
			"1920 × 1080"
		]
	)

	toggle("VSync", "vsync")

	slider("Frame rate limit", "fps", 30, 144, 6)
	slider("Screen shake", "shake", 0, 1, .05)

	options(
		"Particle quality",
		"particles",
		["Off", "Low", "High"]
	)

	slider("Visual effect intensity", "effects", 0, 1, .05)
	slider("Hit-stop intensity", "hit_stop", 0, 1, .05)

	toggle("Reduced flashing", "reduced_flashing")
	toggle("Reduced motion", "reduced_motion")
	toggle("Finishing slow motion", "slow_motion")

	options(
		"CPU difficulty",
		"difficulty",
		Data.DIFFICULTIES
	)

	slider("Match timer (seconds)", "duration", 30, 150, 1)
	slider("Rounds to win", "rounds", 1, 5, 1)

	add_button("Remap Keys", keys)
	add_button("Back", home, true)


# ==========================================
# KEY BINDINGS
# ==========================================

func keys() -> void:

	build(
		"KEY BINDINGS",
		"Select an action, then press a key. Escape cancels capture.",
		true
	)

	for action in Global.KEYS:

		var key: String = action

		var line := row(
			action.replace("_", " ").capitalize()
		)

		var item := Style.button(
			Global.key_label(action),
			func(): pass
		)

		item.custom_minimum_size.x = 110

		line.add_child(item)

		item.pressed.connect(func():

			if not capture.is_empty() and is_instance_valid(capture_button):

				capture_button.text = Global.key_label(capture)

			capture_button = item
			capture = key

			item.text = "Press a key…"
		)

	add_button("Back", settings, true)


# ==========================================
# UI HELPER FUNCTIONS
# ==========================================

func row(value: String) -> HBoxContainer:

	var line := HBoxContainer.new()

	line.custom_minimum_size.y = 33

	var caption := Style.label(value, 17, Style.SOFT)

	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	line.add_child(caption)
	page.add_child(line)

	return line


func name_field(value: String, key: String) -> void:

	var item := LineEdit.new()

	item.custom_minimum_size.x = 176
	item.max_length = 18
	item.text = Global.setting(key)

	item.text_changed.connect(
		func(next: String): change(key, next)
	)

	row(value).add_child(item)


func color_field(value: String, key: String) -> void:

	var item := ColorPickerButton.new()

	item.custom_minimum_size.x = 100

	var initial: Color = Global.setting(key)

	item.color = initial if initial.a > 0 else Data.fighter_profile(
		int(Global.setting("fighter" + key.right(1)))
	)[5]

	item.edit_alpha = false

	item.color_changed.connect(
		func(next: Color): change(key, next)
	)

	row(value).add_child(item)


func toggle(value: String, key: String) -> void:

	var item := CheckButton.new()

	item.button_pressed = Global.setting(key)

	item.toggled.connect(
		func(next: bool): change(key, next)
	)

	row(value).add_child(item)


func options(
	value: String,
	key: String,
	names: Array,
	next_view: Callable = Callable()
) -> void:

	var item := OptionButton.new()

	item.custom_minimum_size.x = 178

	for option in names:
		item.add_item(option)

	item.select(int(Global.setting(key)))

	item.item_selected.connect(func(next: int):

		change(key, next)

		if next_view.is_valid():
			next_view.call()
	)

	row(value).add_child(item)


func slider(
	value: String,
	key: String,
	minimum: float,
	maximum: float,
	step: float
) -> void:

	var line := row(value)

	var input := HSlider.new()

	input.min_value = minimum
	input.max_value = maximum
	input.step = step
	input.value = Global.setting(key)

	input.custom_minimum_size.x = 165
	input.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	line.add_child(input)

	var readout := Style.label(str(input.value), 16)

	readout.custom_minimum_size.x = 55

	line.add_child(readout)

	input.value_changed.connect(func(next: float):

		readout.text = str(next)

		change(key, next)
	)


func change(key: String, value: Variant) -> void:

	Global.options[key] = value

	if key in [
		"master",
		"music",
		"sfx",
		"ambience",
		"fullscreen",
		"resolution",
		"fps",
		"vsync"
	]:

		Global.apply_settings()

	save()


func save() -> void:

	var result := Global.save_profile()

	if result != OK:

		push_warning(
			"Could not save Ascension settings: "
			+ error_string(result)
		)


func add_button(
	value: String,
	action: Callable,
	primary: bool = false
) -> void:

	var item := Style.button(value, action, primary)

	page.add_child(item)

	if primary:

		item.grab_focus.call_deferred()


func quit_game() -> void:

	for track in Global.audio.tracks:
		track.stop()

	await get_tree().create_timer(.14).timeout

	get_tree().quit()
