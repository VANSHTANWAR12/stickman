extends Control

const Data := preload("res://fight_data.gd")
const Style := preload("res://fight_style.gd")
const ATMOSPHERE := preload("res://selection_atmosphere.gdshader")
const METAL := preload("res://selection_metal.gdshader")
const BASE := Vector2(1152, 648)
const NAVY := Color("#0c1427")
const GOLD := Color("#d4a462")
const IVORY := Color("#fff1d3")
const muted := Color("#aab5c9")
const ACCENTS := [Color("#76adff"), Color("#fa858b")]
const COLUMNS := 8

@export var menu_scene: PackedScene

@onready var layout: Control = $Layout
var selected_fighters: Array[int] = [0, 0]
var step := 0
var active_player: int:
	get: return mini(step, 1)
var panels: Array[Dictionary] = []
var cards: Array[Dictionary] = []
var roster_indices: Array[int] = []
var plates: Dictionary = {}
var bounds_cache: Dictionary = {}
var source_images: Dictionary = {}
var heading: Label
var prompt: Label
var confirm: Button
var fight: Button
var back: Button
var selection_scroll: ScrollContainer
var title_font := SystemFont.new()
var ui_font := SystemFont.new()
var analog := Vector2i.ZERO
var changing_focus := false
var starting := false

func _ready() -> void:
	Data.refresh_costumes()
	for index in range(Data.CLASSES.size(), Data.roster_size()):
		roster_indices.append(index)
	title_font.font_names = PackedStringArray(["Georgia", "Noto Serif"])
	title_font.font_weight = 700
	ui_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans"])
	$Atmosphere.material = effect(ATMOSPHERE)
	build()
	resized.connect(fit_layout)
	fit_layout()
	if roster_indices.is_empty():
		refresh()
		back.grab_focus()
		return
	for slot in range(2):
		var index := Data.registered_index(StringName(Global.options.get("fighter%d_id" % (slot + 1), "")))
		if index < 0:
			index = int(Global.options.get("fighter%d" % (slot + 1), -1))
		selected_fighters[slot] = index if index in roster_indices else roster_indices[0]
		update_preview(slot, false)
	refresh()
	focus_card.call_deferred(selected_fighters[0])
	source_images.clear()

func fit_layout() -> void:
	var aspect := minf(size.x / BASE.x, size.y / BASE.y)
	layout.scale = Vector2.ONE * aspect
	layout.position = (size - BASE * aspect) * .5

func effect(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("animate_scene", not Global.setting("reduced_motion"))
	return material

func build() -> void:
	line(layout, Rect2(237, 52, 93, 1), Color(GOLD, .60))
	line(layout, Rect2(822, 52, 93, 1), Color(GOLD, .60))
	heading = text_at(layout, "CHOOSE YOUR FIGHTER", Rect2(340, 20, 472, 50), 33, IVORY, true)
	var mode: String = FighterSelection.game_mode
	text_at(layout, "ROSTER SETUP" if mode.is_empty() else mode.to_upper(), Rect2(385, 73, 382, 20), 14, GOLD)
	for slot in range(2):
		panels.append(build_panel(slot))
	var medallion := Panel.new()
	place(layout, medallion, Rect2(510, 169, 132, 132))
	medallion.add_theme_stylebox_override("panel", Style.box(Color(NAVY, .76), Color(GOLD, .62), 66, 0))
	var inner := Panel.new()
	place(medallion, inner, Rect2(8, 8, 116, 116))
	inner.add_theme_stylebox_override("panel", Style.box(Color.TRANSPARENT, Color(GOLD, .27), 58, 0))
	var shadow := text_at(layout, "VS", Rect2(490, 176, 172, 113), 73, Color("#311d19"), true)
	shadow.position.y += 4
	var vs := text_at(layout, "VS", Rect2(490, 176, 172, 113), 73, Color.WHITE, true)
	vs.material = effect(METAL)
	line(layout, Rect2(546, 314, 60, 1), Color(GOLD, .6))
	text_at(layout, "FIGHTER ROSTER", Rect2(58, 432, 230, 22), 15, IVORY, false, HORIZONTAL_ALIGNMENT_LEFT)
	selection_scroll = ScrollContainer.new()
	selection_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	selection_scroll.follow_focus = true
	place(layout, selection_scroll, Rect2(58, 458, 1036, 94), Control.MOUSE_FILTER_STOP)
	var roster := GridContainer.new()
	roster.columns = COLUMNS
	roster.add_theme_constant_override("h_separation", 8)
	roster.add_theme_constant_override("v_separation", 7)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_scroll.add_child(center)
	center.add_child(roster)
	for index in roster_indices:
		cards.append(build_card(roster, index))
	line(layout, Rect2(58, 567, 1036, 1), Color(GOLD, .45))
	back = action("BACK", Rect2(58, 584, 123, 45), go_back)
	prompt = text_at(layout, "", Rect2(195, 582, 551, 25), 15, IVORY, false, HORIZONTAL_ALIGNMENT_LEFT)
	text_at(layout, "ARROWS / D-PAD   MOVE     ENTER / A   CONFIRM     ESC / B   BACK",
		Rect2(195, 611, 551, 18), 12, muted, false, HORIZONTAL_ALIGNMENT_LEFT)
	confirm = action("CONFIRM", Rect2(756, 584, 148, 45), confirm_selection)
	fight = action("FIGHT", Rect2(919, 584, 175, 45), start_match, true)
	wire_navigation()

func build_panel(slot: int) -> Dictionary:
	var accent: Color = ACCENTS[slot]
	var x := 58.0 if slot == 0 else 670.0
	var shell := Panel.new()
	place(layout, shell, Rect2(x, 106, 424, 310))
	line(shell, Rect2(1, 1, 422, 3), accent)
	line(shell, Rect2(14, 42, 396, 1), Color(accent, .33))
	var player := "PLAYER 1" if slot == 0 else ("PLAYER 2" if FighterSelection.game_mode in ["", "Local Multiplayer"] else "PLAYER 2 / CPU")
	text_at(shell, player, Rect2(17, 10, 226, 27), 18, accent, false, HORIZONTAL_ALIGNMENT_LEFT)
	var status := text_at(shell, "", Rect2(247, 12, 160, 24), 13, IVORY, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var viewport := Control.new()
	viewport.clip_contents = true
	place(shell, viewport, Rect2(13, 48, 398, 174))
	var glass := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(NAVY, .68), Color(accent, .16), Color(NAVY, .80)])
	gradient.offsets = PackedFloat32Array([0, .55, 1])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 160
	texture.fill_to = Vector2(.5, 1)
	glass.texture = texture
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(viewport, glass, Rect2(Vector2.ZERO, viewport.size))
	line(viewport, Rect2(58, 160, 282, 1), Color(accent, .43))
	line(viewport, Rect2(92, 164, 214, 1), Color(accent, .18))
	var sprite := AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.flip_h = slot == 1
	viewport.add_child(sprite)
	sprite.frame_changed.connect(sync_pivot.bind(slot))
	var name := text_at(shell, "", Rect2(16, 229, 392, 31), 25, IVORY, true)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line(shell, Rect2(14, 262, 396, 1), Color(GOLD, .31))
	var values: Array[Label] = []
	for i in range(4):
		var stat_x := 14 + 99 * i
		text_at(shell, ["HEALTH", "ATTACK", "DEFENCE", "SPEED"][i], Rect2(stat_x, 269, 99, 14), 11, muted)
		values.append(text_at(shell, "", Rect2(stat_x, 283, 99, 21), 16, IVORY))
		if i > 0:
			line(shell, Rect2(stat_x, 272, 1, 26), Color(GOLD, .21))
	return {"root": shell, "status": status, "name": name, "sprite": sprite, "values": values, "accent": accent}

func build_card(roster: GridContainer, index: int) -> Dictionary:
	var profile: Array = Data.fighter_profile(index)
	var button := Button.new()
	button.tooltip_text = str(profile[0])
	button.custom_minimum_size = Vector2(120, 89)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	roster.add_child(button)
	var image := TextureRect.new()
	image.texture = portrait(index)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(button, image, Rect2(13, 4, 94, 58))
	line(button, Rect2(9, 64, 102, 1), Color(GOLD, .27))
	var caption := text_at(button, str(profile[0]).to_upper(), Rect2(4, 67, 112, 17), 12, IVORY)
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var badge := text_at(button, "", Rect2(4, 5, 112, 16), 11, IVORY)
	badge.add_theme_color_override("font_outline_color", NAVY)
	badge.add_theme_constant_override("outline_size", 6)
	button.pressed.connect(func():
		Global.play(&"select")
		select_fighter(index))
	button.gui_input.connect(func(event: InputEvent):
		if step < 2 and event.is_action_pressed(&"ui_accept"):
			button.accept_event()
			Global.play(&"select")
			select_fighter(index)
			confirm_selection())
	button.focus_entered.connect(func():
		if not changing_focus:
			Global.play(&"nav")
			select_fighter(index))
	button.mouse_entered.connect(func(): portrait_motion(image, 1.09))
	button.mouse_exited.connect(func(): portrait_motion(image, 1.0))
	return {"button": button, "badge": badge}

func portrait_motion(image: TextureRect, amount: float) -> void:
	if Global.setting("reduced_motion"):
		return
	var previous: Tween = image.get_meta(&"motion", null) if image.has_meta(&"motion") else null
	if previous != null and previous.is_valid():
		previous.kill()
	image.pivot_offset = image.size * .5
	var tween := image.create_tween()
	image.set_meta(&"motion", tween)
	tween.tween_property(image, "scale", Vector2.ONE * amount, .17).set_trans(Tween.TRANS_QUAD)

func portrait(index: int) -> Texture2D:
	var costume: Resource = Data.costume(index)
	if costume != null and costume.portrait != null:
		if not costume.portrait_region.has_area():
			return costume.portrait
		var crop := AtlasTexture.new()
		crop.atlas = costume.portrait
		crop.region = costume.portrait_region
		crop.filter_clip = true
		return crop
	var frames := idle_frames(index)
	if frames == null:
		return null
	var frame := frames.get_frame_texture(&"idle", 0)
	var pixels := texel_bounds(frame)
	if not pixels.has_area():
		return frame
	var crop := AtlasTexture.new()
	var overall := Vector2.ZERO
	crop.atlas = frame
	if frame is AtlasTexture:
		crop.atlas = frame.atlas
		overall = frame.region.position
	var height := maxf(12, pixels.size.y * .52)
	var width := minf(maxf(18, height * 1.45), frame.get_width())
	var x := clampf(pixels.get_center().x - width * .5, 0.0, frame.get_width() - width)
	crop.region = Rect2(overall + Vector2(x, maxf(0, pixels.position.y - 2.0)), Vector2(width, height))
	crop.filter_clip = true
	return crop

func idle_frames(index: int) -> SpriteFrames:
	var costume: Resource = Data.costume(index)
	var frames: SpriteFrames = costume.get_frames()
	if frames == null or not frames.has_animation(&"idle") or frames.get_frame_count(&"idle") == 0:
		return null
	return frames

func texel_bounds(frame: Texture2D) -> Rect2:
	if frame == null:
		return Rect2()
	var key := frame.get_instance_id()
	if bounds_cache.has(key):
		return bounds_cache[key]
	var source: Texture2D = frame.atlas if frame is AtlasTexture else frame
	var atlas_key := source.get_instance_id()
	if not source_images.has(atlas_key):
		var pixels := source.get_image()
		if pixels != null and pixels.is_compressed():
			pixels.decompress()
		source_images[atlas_key] = pixels
	var image: Image = source_images[atlas_key]
	var box := Rect2()
	if image != null and not image.is_empty():
		var cel := image.get_region(Rect2i(frame.region)) if frame is AtlasTexture else image
		box = Rect2(cel.get_used_rect())
	bounds_cache[key] = box
	return box

func frame_offset(index: int, frame: int, flipped: bool) -> Vector2:
	var costume: Resource = Data.costume(index)
	return costume.sprite_offset(&"idle", frame, flipped)


func framed_bounds(index: int, frames: SpriteFrames, flipped: bool) -> Rect2:
	var union := Rect2()
	for i in range(frames.get_frame_count(&"idle")):
		var frame := frames.get_frame_texture(&"idle", i)
		var box := texel_bounds(frame)
		if not box.has_area():
			continue
		if flipped:
			box.position.x = frame.get_width() - box.end.x
		box.position += frame_offset(index, i, flipped) - frame.get_size() * .5
		union = union.merge(box) if union.has_area() else box
	return union

func update_preview(slot: int, animate_preview: bool = true) -> void:
	var index := selected_fighters[slot]
	var profile: Array = Data.fighter_profile(index)
	var panel := panels[slot]
	var sprite: AnimatedSprite2D = panel.sprite
	var frames := idle_frames(index)
	panel.name.text = str(profile[0]).to_upper()
	panel.values[0].text = str(profile[1])
	panel.values[1].text = "%.2f×" % profile[3]
	panel.values[2].text = "%.2f×" % profile[4]
	panel.values[3].text = "%.2f×" % profile[2]
	sprite.visible = frames != null
	if frames == null:
		return
	sprite.sprite_frames = frames
	sprite.play(&"idle")
	sprite.modulate = Color.WHITE
	var bounds := framed_bounds(index, frames, sprite.flip_h)
	var max_x := maxf(absf(bounds.position.x), absf(bounds.end.x))
	var factor := minf(179.0 / maxf(1.0, max_x), 149.0 / maxf(1.0, -bounds.position.y))
	factor = minf(factor, 14.0 / bounds.end.y) if bounds.end.y > 0.0 else factor
	sprite.position = Vector2(199, 160)
	sprite.scale = Vector2.ONE * factor
	sync_pivot(slot)
	if animate_preview and not Global.setting("reduced_motion"):
		var tween: Tween = panel.get("fade")
		if tween != null and tween.is_valid():
			tween.kill()
		sprite.modulate.a = .48
		tween = sprite.create_tween()
		tween.tween_property(sprite, "modulate:a", 1.0, .19)
		panel.fade = tween

func sync_pivot(slot: int) -> void:
	var sprite: AnimatedSprite2D = panels[slot].sprite
	sprite.offset = frame_offset(selected_fighters[slot], sprite.frame, sprite.flip_h)

func select_fighter(index: int) -> void:
	if step >= 2 or index == selected_fighters[active_player]:
		return
	selected_fighters[active_player] = index
	update_preview(active_player)
	refresh()

func refresh() -> void:
	for slot in range(2):
		var panel := panels[slot]
		var active := step == slot
		var locked := step > slot
		var accent: Color = panel.accent
		panel.status.text = "CONFIRMED" if locked else ("SELECTING" if active else "WAITING")
		panel.status.modulate = accent if active or locked else muted
		var box := Style.box(Color(NAVY, .95 if active else .91), Color(accent, .95 if active else .40), 9, 0)
		box.set_border_width_all(2 if active else 1)
		box.shadow_color = Color(accent if active else Color.BLACK, .30)
		box.shadow_size = 13 if active else 5
		panel.root.add_theme_stylebox_override("panel", box)
	for i in range(cards.size()):
		var card := cards[i]
		var index := roster_indices[i]
		var sides := PackedStringArray()
		for slot in range(2):
			if selected_fighters[slot] == index:
				sides.append("P%d%s" % [slot + 1, " ✓" if step > slot else ""])
		card.badge.text = "  /  ".join(sides)
		var border := GOLD if not sides.is_empty() else Color("#4f5770")
		var active_card := step < 2 and selected_fighters[active_player] == index
		if active_card:
			border = ACCENTS[active_player]
		paint_button(card.button, border, false, active_card)
	confirm.disabled = step >= 2 or cards.is_empty()
	fight.disabled = step < 2
	fight.text = "SAVE ROSTER" if FighterSelection.game_mode.is_empty() else "FIGHT"
	prompt.text = "Both fighters confirmed" if step >= 2 else "Choose a fighter for %s" % ("Player 1" if step == 0 else ("Player 2" if FighterSelection.game_mode in ["", "Local Multiplayer"] else "the CPU"))
	if cards.is_empty():
		prompt.text = "No valid fighters found"

func confirm_selection() -> void:
	if step >= 2 or cards.is_empty():
		return
	step += 1
	refresh()
	if step == 2:
		fight.grab_focus()
	else:
		focus_card(selected_fighters[1])

func start_match() -> void:
	if step != 2 or starting:
		return
	starting = true
	Global.options.fighter1 = selected_fighters[0]
	Global.options.fighter2 = selected_fighters[1]
	Global.options.fighter1_id = String(Data.costume(selected_fighters[0]).character_id)
	Global.options.fighter2_id = String(Data.costume(selected_fighters[1]).character_id)
	Global.save_profile()
	if FighterSelection.game_mode.is_empty():
		return_to_menu()
	else:
		Global.begin(FighterSelection.game_mode)

func go_back() -> void:
	if step <= 0:
		return_to_menu()
		return
	step -= 1
	refresh()
	focus_card(selected_fighters[active_player])

func return_to_menu() -> void:
	if menu_scene != null:
		get_tree().change_scene_to_packed(menu_scene)
	else:
		get_tree().change_scene_to_file("res://menu.tscn")

func focus_card(index: int) -> void:
	var slot := roster_indices.find(index)
	if slot < 0:
		return
	changing_focus = true
	cards[slot].button.grab_focus()
	changing_focus = false

func wire_navigation() -> void:
	if cards.is_empty():
		return
	for i in range(cards.size()):
		var button: Button = cards[i].button
		var previous: Button = cards[maxi(0, i - 1)].button
		var following: Button = cards[mini(i + 1, cards.size() - 1)].button
		var up: Button = cards[i - COLUMNS].button if i >= COLUMNS else button
		var down: Button = cards[i + COLUMNS].button if i + COLUMNS < cards.size() else confirm
		button.focus_neighbor_left = button.get_path_to(previous)
		button.focus_neighbor_right = button.get_path_to(following)
		button.focus_neighbor_top = button.get_path_to(up)
		button.focus_neighbor_bottom = button.get_path_to(down)
	var first: Button = cards[0].button
	back.focus_neighbor_right = back.get_path_to(confirm)
	confirm.focus_neighbor_left = confirm.get_path_to(back)
	fight.focus_neighbor_left = fight.get_path_to(back)
	for item in [back, confirm, fight]:
		item.focus_neighbor_top = item.get_path_to(first)

func _input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton:
		return
	if event.button_index not in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]:
		return
	get_viewport().set_input_as_handled()
	match event.button_index:
		JOY_BUTTON_A:
			if event.pressed:
				var focused := get_viewport().gui_get_focus_owner()
				if focused == back or focused == confirm or focused == fight:
					if not (focused as Button).disabled:
						(focused as Button).pressed.emit()
				elif step < 2:
					Global.play(&"select")
					confirm_selection()
		JOY_BUTTON_B:
			if event.pressed:
				Global.play(&"select")
				go_back()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN:
			if event.pressed:
				var side: Side = {
					JOY_BUTTON_DPAD_LEFT: SIDE_LEFT, JOY_BUTTON_DPAD_UP: SIDE_TOP,
					JOY_BUTTON_DPAD_RIGHT: SIDE_RIGHT, JOY_BUTTON_DPAD_DOWN: SIDE_BOTTOM,
				}[event.button_index]
				move_focus(side)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Global.play(&"select")
		go_back()
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var value := int(signf(event.axis_value)) if absf(event.axis_value) > .62 else 0
		var previous := analog.x if event.axis == JOY_AXIS_LEFT_X else analog.y
		if event.axis == JOY_AXIS_LEFT_X:
			analog.x = value
		else:
			analog.y = value
		if value != 0 and previous != value:
			var side := (SIDE_LEFT if value < 0 else SIDE_RIGHT) if event.axis == JOY_AXIS_LEFT_X else (SIDE_TOP if value < 0 else SIDE_BOTTOM)
			move_focus(side)
			get_viewport().set_input_as_handled()

func move_focus(side: Side) -> void:
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null:
		focus_card(selected_fighters[active_player])
		return
	var next := owner.find_valid_focus_neighbor(side)
	if next != null:
		next.grab_focus()

func action(value: String, rect: Rect2, handler: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", ui_font)
	button.add_theme_font_size_override("font_size", 17)
	place(layout, button, rect, Control.MOUSE_FILTER_STOP)
	button.pressed.connect(func():
		Global.play(&"select")
		handler.call())
	paint_button(button, GOLD, primary)
	return button

func paint_button(button: Button, border: Color, primary: bool, selected: bool = false) -> void:
	var normal := Color("#72502d") if primary else (Color("#263550") if selected else Color("#121d32"))
	var hover := Color("#8e6335") if primary else Color("#263852")
	button.add_theme_stylebox_override("normal", Style.box(normal, border, 7, 3))
	button.add_theme_stylebox_override("hover", Style.box(hover, IVORY, 7, 3))
	button.add_theme_stylebox_override("pressed", Style.box(hover.darkened(.25), border, 7, 3))
	button.add_theme_stylebox_override("disabled", Style.box(Color("#121929"), Color("#42465c"), 7, 3))
	var focus := Style.box(Color.TRANSPARENT, IVORY, 7, 0)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", IVORY)
	button.add_theme_color_override("font_focus_color", IVORY)
	button.add_theme_color_override("font_disabled_color", muted)

func text_at(parent: Control, value: String, rect: Rect2, point: int, tint: Color, serif: bool = false,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Style.label(value, point, tint)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", title_font if serif else ui_font)
	place(parent, label, rect)
	return label

func line(parent: Control, rect: Rect2, color: Color) -> void:
	var stripe := ColorRect.new()
	stripe.color = color
	place(parent, stripe, rect)

func place(parent: Control, item: Control, rect: Rect2, mouse: Control.MouseFilter = Control.MOUSE_FILTER_IGNORE) -> void:
	parent.add_child(item)
	item.mouse_filter = mouse
	item.position = rect.position
	item.size = rect.size
