extends CanvasLayer

const Style := preload("res://fight_style.gd")
const Data := preload("res://fight_data.gd")

var fighters: Array = []
var strips: Array[Dictionary] = []
var wins := [0, 0]
var target_rounds := 2
var round_number := 0
var time_left := 99.0
var elapsed := 0.0
var round_active := false
var finished := false
var timer_label: Label
var banner: Label
var subtitle: Label
var score_label: Label
var modal: ColorRect
var center: VBoxContainer
var was_paused := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fighters = [get_parent().get_node("player1"), get_parent().get_node("player2")]
	fighters[0].opponent = fighters[1]
	fighters[1].opponent = fighters[0]
	for f in fighters:
		f.died.connect(_on_death)
	setup_fighters()
	build_hud()
	start_round.call_deferred()

func setup_fighters() -> void:
	var mode := Global.mode
	var level := int(Global.setting("difficulty"))
	var challenge := mini(5, level + Global.series / 2)
	var class1 := int(Global.setting("fighter1"))
	var class2 := int(Global.setting("fighter2"))
	match mode:
		"Arcade", "Survival", "Tournament":
			class2 = (class2 + Global.series) % Data.roster_size()
		"Boss Rush":
			class2 = Data.BOSS_CLASSES[Global.series % Data.BOSS_CLASSES.size()]
			challenge = mini(5, maxi(level, 2) + Global.series / 2)
		"Chaos":
			class1 = randi_range(0, Data.roster_size() - 1)
			class2 = randi_range(0, Data.roster_size() - 1)
	fighters[0].configure(class1, false, level)
	fighters[1].configure(class2, Global.vs_ai, int(challenge))
	if mode == "Boss Rush":
		fighters[1].display_name = Data.BOSSES[Global.series % Data.BOSSES.size()]
		fighters[1].max_health += 35 + Global.series * 9
	elif mode == "Training":
		fighters[1].training_behavior = int(Global.setting("dummy"))
		fighters[1].invulnerable_dummy = true
	elif mode == "Sandbox":
		for fighter in fighters:
			fighter.damage_scale = Global.setting("sandbox_damage")
			fighter.invulnerable_dummy = Global.setting("sandbox_invulnerable")
	elif mode == "Sudden Death":
		for fighter in fighters:
			fighter.max_health = 12
	if mode not in ["Arcade", "Boss Rush", "Survival", "Tournament", "Sudden Death"]:
		target_rounds = int(Global.setting("rounds"))
	else:
		target_rounds = 1
	for i in range(2):
		var custom := String(Global.setting("name%d" % (i + 1)))
		if not custom.is_empty() and (mode != "Boss Rush" or i == 0):
			fighters[i].display_name = custom
		var accent: Color = Global.setting("color%d" % (i + 1))
		if accent.a > .0:
			fighters[i].tint = accent

func build_hud() -> void:
	layer = 8
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.position = Vector2(35, 26)
	row.size = Vector2(1082, 99)
	row.add_theme_constant_override("separation", 17)
	frame.add_child(row)
	row.add_child(make_side(0))
	center = VBoxContainer.new()
	center.custom_minimum_size.x = 139
	center.add_theme_constant_override("separation", 0)
	row.add_child(center)
	timer_label = Style.label("99", 44, Style.CREAM)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_color_override("font_outline_color", Style.INK)
	timer_label.add_theme_constant_override("outline_size", 9)
	center.add_child(timer_label)
	score_label = Style.label("", 14, Style.SOFT)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_color_override("font_outline_color", Style.INK)
	score_label.add_theme_constant_override("outline_size", 6)
	center.add_child(score_label)
	row.add_child(make_side(1))
	var footer := Style.label(Global.mode.to_upper(), 17, Style.CREAM)
	footer.position = Vector2(34, 612)
	footer.add_theme_color_override("font_outline_color", Style.INK)
	footer.add_theme_constant_override("outline_size", 8)
	frame.add_child(footer)
	var pause_button := Style.button("Ⅱ  Pause", toggle_pause)
	pause_button.position = Vector2(1016, 604)
	pause_button.focus_mode = Control.FOCUS_NONE
	frame.add_child(pause_button)
	banner = Style.label("", 67, Style.CREAM)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(65, 220)
	banner.size.x = 1022
	banner.add_theme_color_override("font_outline_color", Style.INK)
	banner.add_theme_constant_override("outline_size", 15)
	frame.add_child(banner)
	subtitle = Style.label("", 24, Style.LIGHT)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.position = Vector2(65, 310)
	subtitle.size.x = 1022
	subtitle.add_theme_color_override("font_outline_color", Style.INK)
	subtitle.add_theme_constant_override("outline_size", 10)
	frame.add_child(subtitle)

func make_side(index: int) -> VBoxContainer:
	var f = fighters[index]
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	var name := Style.label(("%02d   " % (index + 1)) + f.display_name.to_upper(), 20, f.tint.lerp(Style.LIGHT, .53))
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if index == 1 else HORIZONTAL_ALIGNMENT_LEFT
	name.add_theme_color_override("font_outline_color", Style.INK)
	name.add_theme_constant_override("outline_size", 8)
	var name_row := HBoxContainer.new()
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(24, 23)
	var mark := Node2D.new()
	badge.add_child(mark)
	mark.draw.connect(func():
		mark.draw_circle(Vector2(11, 8), 7.0, Style.INK)
		mark.draw_circle(Vector2(11, 8), 4.8, f.tint)
		mark.draw_line(Vector2(4, 20), Vector2(11, 14), Style.INK, 6.0)
		mark.draw_line(Vector2(11, 14), Vector2(18, 20), Style.INK, 6.0)
		mark.draw_line(Vector2(4, 20), Vector2(11, 14), f.tint, 2.5)
		mark.draw_line(Vector2(11, 14), Vector2(18, 20), f.tint, 2.5))
	if index == 0:
		name_row.add_child(badge)
		name_row.add_child(name)
	else:
		name_row.add_child(name)
		name_row.add_child(badge)
	column.add_child(name_row)
	var holder := Control.new()
	holder.custom_minimum_size.y = 20
	column.add_child(holder)
	var hp_trail := meter(Color("#f28662"), 20, index)
	var health := meter(f.tint, 20, index, true)
	holder.add_child(hp_trail)
	holder.add_child(health)
	hp_trail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stamina := meter(Color("#ffcd69"), 6, index)
	var energy := meter(Color("#ac9bfe"), 6, index)
	column.add_child(stamina)
	column.add_child(energy)
	var detail := Style.label("", 15, Style.LIGHT)
	detail.horizontal_alignment = name.horizontal_alignment
	detail.add_theme_color_override("font_outline_color", Style.INK)
	detail.add_theme_constant_override("outline_size", 7)
	column.add_child(detail)
	strips.append({"hp": health, "trail": hp_trail, "stamina": stamina, "energy": energy, "detail": detail})
	return column

func meter(tint: Color, height: float, index: int, overlay: bool = false) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.max_value = 100
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if index == 1 else ProgressBar.FILL_BEGIN_TO_END
	bar.add_theme_stylebox_override("background", Style.box(Color.TRANSPARENT if overlay else Style.INK,
		Color.TRANSPARENT if overlay else Style.EDGE, 2, 0))
	bar.add_theme_stylebox_override("fill", Style.box(tint, Color.TRANSPARENT, 2, 0))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar

func _process(delta: float) -> void:
	if fighters.is_empty() or strips.is_empty() or get_tree().paused:
		return
	if round_active:
		elapsed += delta
		if Global.mode != "Training":
			time_left = maxf(time_left - delta, 0)
			if time_left <= 0.0:
				var h1: float = float(fighters[0].current_health) / fighters[0].max_health
				var h2: float = float(fighters[1].current_health) / fighters[1].max_health
				finish_round(-1 if is_equal_approx(h1, h2) else (0 if h1 > h2 else 1), "TIME UP")
		if Global.mode == "Boss Rush":
			boss_phases()
	update_hud(delta)

func update_hud(delta: float) -> void:
	timer_label.text = "∞" if Global.mode == "Training" else "%02d" % ceili(time_left)
	timer_label.modulate = Color("#ff8864") if time_left <= 10 else Color.WHITE
	score_label.text = ("◆".repeat(wins[0]) + "◇".repeat(target_rounds - wins[0])) + "   /   " + ("◆".repeat(wins[1]) + "◇".repeat(target_rounds - wins[1]))
	for i in range(2):
		var f = fighters[i]
		var strip := strips[i]
		var percent: float = 100.0 * f.current_health / f.max_health
		strip.hp.value = move_toward(strip.hp.value, percent, 283.0 * delta)
		strip.trail.value = move_toward(strip.trail.value, percent, 34.0 * delta)
		strip.stamina.max_value = f.max_stamina
		strip.energy.max_value = f.max_energy
		strip.stamina.value = f.stamina
		strip.energy.value = f.energy
		var state := "%d HIT   •   " % f.combo if f.combo > 1 else ""
		if f.ability_cooldown > 0:
			state += "ABILITY %.1fs" % f.ability_cooldown
		elif f.energy >= 82:
			state += "ULTIMATE READY"
		elif f.energy >= 36:
			state += "SPECIAL READY"
		else:
			state += "%d DMG" % f.stats.damage
		strip.detail.text = state

func start_round() -> void:
	round_active = false
	round_number += 1
	time_left = float(Global.setting("duration"))
	get_parent().reset_props()
	for i in range(2):
		var f = fighters[i]
		f.controls_enabled = false
		f.reset()
		if Global.mode == "Survival" and i == 0 and Global.survival_hp >= 0:
			f.current_health = mini(f.max_health, Global.survival_hp)
		if Global.mode == "Sandbox" and Global.setting("sandbox_energy"):
			f.energy = 100.0
		var percent: float = 100.0 * f.current_health / f.max_health
		strips[i].hp.value = percent
		strips[i].trail.value = percent
	var intro := "ROUND %d" % round_number
	if wins[0] == target_rounds - 1 and wins[1] == target_rounds - 1 and round_number > 1:
		intro = "FINAL ROUND"
	elif maxi(wins[0], wins[1]) == target_rounds - 1 and round_number > 1:
		intro = "MATCH POINT"
	var desc: String = "%s  vs  %s" % [fighters[0].display_name.to_upper(), fighters[1].display_name.to_upper()]
	if Global.mode == "Tournament":
		desc = ["QUARTERFINAL", "SEMIFINAL", "FINAL"][Global.series] + "   /   " + desc
	elif Global.mode in ["Arcade", "Boss Rush", "Survival"]:
		desc = "STAGE %02d   /   " % (Global.series + 1) + desc
	await show_banner(intro, desc, .96)
	await show_banner("READY", "", .40)
	Global.play(&"fight")
	await show_banner("FIGHT!", "", .47)
	for f in fighters:
		f.controls_enabled = true
	round_active = true

func boss_phases() -> void:
	var boss = fighters[1]
	var fraction: float = float(boss.current_health) / boss.max_health
	var next := 2 if fraction < .32 else (1 if fraction < .64 else 0)
	if next > boss.boss_phase:
		boss.boss_phase = next
		boss.damage_scale = 1.0 + next * .09
		boss.energy = minf(100, boss.energy + 23)
		get_parent().impact("PHASE %d" % (next + 1), boss.position + Vector2(0, -75), boss.tint, .69)
		Global.play(&"special")

func _on_death(id: int) -> void:
	finish_round(1 if id == 1 else 0, "KNOCKOUT!")

func finish_round(winner: int, title: String) -> void:
	if not round_active or finished:
		return
	round_active = false
	for f in fighters:
		f.controls_enabled = false
	if winner >= 0:
		wins[winner] += 1
		fighters[winner].victory = true
		if fighters[winner].current_health == fighters[winner].max_health:
			title = "PERFECT VICTORY"
		get_parent().focus = .6
	var cinematic: bool = winner >= 0 and title in ["KNOCKOUT!", "PERFECT VICTORY"] and Global.setting("slow_motion") and not Global.setting("reduced_motion")
	if cinematic:
		Engine.time_scale = .35
		await get_tree().create_timer(.26, false, false, true).timeout
		Engine.time_scale = 1.0
	await show_banner(title, fighters[winner].display_name.to_upper() if winner >= 0 else "DRAW", 1.13)
	if winner >= 0 and wins[winner] >= target_rounds:
		finished = true
		Global.play(&"defeat" if winner == 1 and Global.vs_ai else &"victory")
		var stat: Dictionary = fighters[0].stats
		Global.career.matches += 1
		Global.career.wins += int(winner == 0)
		Global.career.damage += stat.damage
		Global.career.best_combo = maxi(Global.career.best_combo, stat.combo)
		Global.career.parries += stat.parries
		Global.career.xp += 110 if winner == 0 else 45
		Global.save_profile()
		results(winner)
	else:
		start_round()

func show_banner(title: String, text: String, seconds: float) -> void:
	banner.text = title
	subtitle.text = text
	banner.pivot_offset = banner.size * .5
	if not Global.setting("reduced_motion"):
		banner.scale = Vector2.ONE * 1.16
		create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP).tween_property(banner, "scale", Vector2.ONE, .20).set_trans(Tween.TRANS_BACK)
	await get_tree().create_timer(seconds, false).timeout
	banner.text = ""
	subtitle.text = ""

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fight_pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	if finished:
		return
	if get_tree().paused:
		get_tree().paused = false
		if is_instance_valid(modal):
			modal.queue_free()
		return
	get_tree().paused = true
	var panel := open_modal("PAUSED", "Match controls")
	add_menu_button(panel, "Resume", toggle_pause, true)
	add_menu_button(panel, "Restart Match", func(): Global.begin(Global.mode))
	add_menu_button(panel, "Main Menu", leave)

func results(winner: int) -> void:
	var heading := "DEFEAT" if winner == 1 and Global.vs_ai else "VICTORY"
	var panel := open_modal(heading, "%s  /  %02d–%02d" % [fighters[winner].display_name, wins[0], wins[1]])
	var a: Dictionary = fighters[0].stats
	var b: Dictionary = fighters[1].stats
	var summary := [
		["Damage dealt", a.damage, b.damage], ["Damage received", b.damage, a.damage],
		["Hits landed", a.hits, b.hits], ["Longest combo", a.combo, b.combo],
		["Blocks", a.blocks, b.blocks], ["Parries", a.parries, b.parries],
		["Dodges", a.dodges, b.dodges], ["Abilities used", a.specials, b.specials]
	]
	for entry in summary:
		panel.add_child(Style.label("%s    %s  /  %s" % entry, 17, Style.SOFT))
	panel.add_child(Style.label("Match time   %02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60], 17, Style.SOFT))
	var series_limit: int = {"Arcade": 6, "Survival": 8, "Boss Rush": 6, "Tournament": 3}.get(Global.mode, 0)
	if winner == 0 and Global.series + 1 < series_limit:
		add_menu_button(panel, "Next Opponent", func():
			Global.series += 1
			if Global.mode == "Survival":
				Global.survival_hp = fighters[0].current_health + 14
			Global.begin(Global.mode, false), true)
	add_menu_button(panel, "Rematch", func(): Global.begin(Global.mode), series_limit == 0 or winner != 0)
	add_menu_button(panel, "Main Menu", leave)

func leave() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu.tscn")

func open_modal(heading: String, caption: String) -> VBoxContainer:
	modal = ColorRect.new()
	modal.color = Color(.04, .041, .088, .79)
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Style.box(Style.INK, Style.EDGE, 12, 20))
	plate.position = Vector2(332, 50)
	plate.size = Vector2(488, 546)
	modal.add_child(plate)
	var layout := VBoxContainer.new()
	plate.add_child(layout)
	layout.add_child(Style.label(heading, 42, Style.CREAM))
	layout.add_child(Style.label(caption, 18, Style.SOFT))
	var line := HSeparator.new()
	layout.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	return body

func add_menu_button(panel: VBoxContainer, value: String, action: Callable, primary: bool = false) -> void:
	var item := Style.button(value, action, primary)
	panel.add_child(item)
	if primary:
		item.grab_focus.call_deferred()
