extends Node2D

const Data := preload("res://fight_data.gd")
const CHIPS := [Color("#e1a363"), Color("#b96839"), Color("#efc97c")]
const FLOOR := 582.0
const VIGNETTE := preload("res://fight_vignette.gdshader")
@export_range(.75, 1.0) var minimum_zoom := .87
@export_range(1.0, 1.25) var maximum_zoom := 1.04

var camera := Camera2D.new()
var weather := Node2D.new()
var fighters: Array = []
var motes: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var words: Array[Label] = []
var props: Array[Vector2] = []
var phase := 0.0
var hit_shake := Vector2.ZERO
var hit_flash := 0.0
var hit_tint := Color.WHITE
var focus := 0.0
var flash_clock := 0.0
var hazard_clock := 9.0
var hazard_x := 0.0
var hazard_mark := 0.0
var foliage: Array[Sprite2D] = []
var bases: Array[float] = []

func _ready() -> void:
	fighters = [$player1, $player2]
	camera.position = Vector2(576, 324)
	camera.enabled = true
	camera.zoom = Vector2.ONE
	camera.limit_left = -110
	camera.limit_right = 1262
	camera.limit_top = -185
	camera.limit_bottom = 750
	add_child(camera)
	add_child(weather)
	weather.z_index = -7
	weather.draw.connect(draw_weather)
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	var vignette := ColorRect.new()
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var post := ShaderMaterial.new()
	post.shader = VIGNETTE
	vignette.material = post
	overlay.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$background.modulate = Data.ARENA_TINTS[int(Global.setting("arena"))]
	$background.scale = Vector2(2.40, 2.35)
	if Global.setting("night"):
		$background.modulate *= Color("#a2add3")
	for child in get_children():
		if child is StaticBody2D and child.has_node("Sprite2D"):
			var sprite: Sprite2D = child.get_node("Sprite2D")
			sprite.z_index = mini(sprite.z_index, -4)
			foliage.append(sprite)
			bases.append(sprite.rotation)
	for fighter in fighters:
		fighter.combat_event.connect(impact)
		fighter.sound.connect(Global.play)
	reset_props()
	Global.audio.load_tracks(int(Global.setting("arena")))

func reset_props() -> void:
	props.clear()
	hazard_clock = 9.0
	hazard_mark = 0.0
	hazard_x = 0.0
	if Global.setting("props") and Global.mode in ["Chaos", "Sandbox", "Training"]:
		props.assign([Vector2(223, FLOOR - 5), Vector2(571, FLOOR - 5), Vector2(900, FLOOR - 5)])

func _process(delta: float) -> void:
	var reduced: bool = Global.setting("reduced_motion")
	phase += delta * (.24 if reduced else 1.0)
	focus = maxf(0, focus - delta)
	hit_shake = hit_shake.move_toward(Vector2.ZERO, 120.0 * delta)
	hit_flash = move_toward(hit_flash, 0, delta * 1.6)
	update_camera(delta, reduced)
	update_particles(delta)
	for i in range(foliage.size()):
		foliage[i].rotation = bases[i] + sin(phase * 1.25 + i * .66) * .021
	$background.position.x = 581 + (camera.position.x - 576.0) * .23
	$background.position.y = 301 + (camera.position.y - 324.0) * .26
	if Global.mode in ["Chaos", "Sandbox"] and Global.setting("hazards") and $HUD.round_active:
		update_hazard(delta)
	var heat := clampf((100.0 - minf(fighters[0].current_health, fighters[1].current_health)) / 100.0, 0, 1)
	Global.audio.intensity(heat, delta)
	weather.queue_redraw()
	queue_redraw()

func update_camera(delta: float, reduced: bool) -> void:
	var middle: Vector2 = (fighters[0].position + fighters[1].position) * .5
	var width: float = absf(fighters[0].position.x - fighters[1].position.x)
	var altitude := maxf(0.0, FLOOR - middle.y)
	var zoom_target := clampf(1.08 - width / 4400.0 - altitude / 3800.0, minimum_zoom, maximum_zoom)
	if focus > 0.0:
		zoom_target = minf(1.12, zoom_target + focus * .08)
	var target := Vector2(clampf(middle.x, 465, 687), 332.0 - minf(altitude * .51, 134.0))
	if reduced:
		zoom_target = .92
		target = Vector2(576, 317)
	var response := 1.0 - exp(-delta * 6.5)
	camera.position = camera.position.lerp(target, response)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom_target, response)
	camera.offset = Vector2.ZERO if reduced else hit_shake * sin(phase * 103.0) * float(Global.setting("shake"))

func update_particles(delta: float) -> void:
	for i in range(motes.size() - 1, -1, -1):
		motes[i].age += delta
		motes[i].pos += motes[i].velocity * delta
		motes[i].velocity.y += 460.0 * delta
		if motes[i].age >= motes[i].life:
			motes.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		rings[i].age += delta
		if rings[i].age > .4:
			rings.remove_at(i)

func impact(word: String, at: Vector2, color: Color, strength: float) -> void:
	var effect := float(Global.setting("effects"))
	if strength > .10 and effect > 0.0:
		if rings.size() >= 24:
			rings.pop_front()
		rings.append({"pos": at, "age": 0.0, "color": color, "size": 14.0 + strength * 96.0})
		for i in range(mini(220 - motes.size(), roundi((5.0 + strength * 20.0) * effect * Global.setting("particles") / 2.0))):
			var direction := Vector2.from_angle(randf() * TAU)
			motes.append({"pos": at, "velocity": direction * randf_range(48, 350 * strength + 90),
				"age": 0.0, "life": randf_range(.15, .43), "color": color, "size": randf_range(1.5, 3.8)})
		if strength >= .53:
			var side := 1.0 if at.x >= camera.position.x else -1.0
			hit_shake = Vector2(side * (7.0 + strength * 11.0), 3.0)
		if strength >= .82 and not Global.setting("reduced_flashing"):
			hit_flash = .075
			hit_tint = color
		if strength >= .54:
			for i in range(props.size() - 1, -1, -1):
				if absf(props[i].x - at.x) < 99.0:
					var location := props[i]
					props.remove_at(i)
					Global.play(&"break")
					impact("SHATTER", location + Vector2(0, -25), CHIPS[i % CHIPS.size()], .36)
	if not word.is_empty():
		callout(word, at, color)

func callout(word: String, at: Vector2, color: Color) -> void:
	if words.size() >= 6:
		words.pop_front().queue_free()
	var label := Label.new()
	label.text = word
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", color.lerp(Color.WHITE, .44))
	label.add_theme_color_override("font_outline_color", Color("#171326"))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 12
	add_child(label)
	words.append(label)
	var anchor := at + Vector2(-label.get_minimum_size().x / 2, -96)
	label.position = anchor.clamp(Vector2(60, 100), Vector2(1040 - label.get_minimum_size().x, 510))
	label.pivot_offset = label.get_minimum_size() / 2
	var tween := label.create_tween()
	if not Global.setting("reduced_motion"):
		label.scale = Vector2.ONE * .72
		tween.tween_property(label, "scale", Vector2.ONE, .18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(label, "position:y", label.position.y - 22.0, .54)
	else:
		tween.tween_interval(.48)
	tween.tween_property(label, "modulate:a", 0.0, .22)
	tween.tween_callback(func():
		words.erase(label)
		label.queue_free())

func update_hazard(delta: float) -> void:
	if hazard_mark > 0.0:
		hazard_mark -= delta
		if hazard_mark <= 0.0:
			impact("STORM STRIKE", Vector2(hazard_x, FLOOR - 25), Color("#f9db81"), .74)
			Global.play(&"thunder")
			for i in range(2):
				if absf(fighters[i].position.x - hazard_x) < 48.0:
					fighters[i].receive_hit(9, Data.MOVES[&"quake"], fighters[1 - i])
	else:
		hazard_clock -= delta
		if hazard_clock <= 0.0:
			hazard_clock = 9.0
			hazard_x = randf_range(160, 980)
			hazard_mark = 1.17

func draw_weather() -> void:
	var index := int(Global.setting("arena"))
	for i in range(5):
		var x := fposmod(i * 277.0 + phase * (8.0 + i), 1440.0) - 145.0
		var y := 82.0 + fposmod(i * 41.0, 170.0)
		for j in range(3):
			weather.draw_rect(Rect2(x + j * 28.0, y + (j % 2) * 8.0, 68, 11), Color(.92, .96, 1.0, .075))
	if index in [6, 10]:
		for i in range(int(Global.setting("particles")) * 28):
			var rain := Vector2(fposmod(i * 143.0 - phase * 159.0, 1190), fposmod(i * 89.0 + phase * 320.0, 680))
			weather.draw_line(rain, rain + Vector2(-6, 19), Color("#9ac1dd") * Color(1, 1, 1, .35), 1.0)
	else:
		for i in range(int(Global.setting("particles")) * 16):
			var leaf := Vector2(fposmod(i * 129.0 + phase * 18, 1152), fposmod(i * 53.0 + phase * 11, 560))
			var palette := Color("#faf7e5") if index == 3 else (Color("#ffa864") if index in [2, 4, 11] else Color("#d6ef93"))
			weather.draw_rect(Rect2(leaf, Vector2(3, 2) if index != 3 else Vector2(2, 2)), Color(palette, .58))
		if index <= 1:
			for i in range(4):
				var wing := .35 + .35 * sin(phase * 16 + i)
				var point := Vector2(153 + i * 252, 248 + 20 * cos(phase * .9 + i)) + Vector2(sin(phase * .6 + i) * 65.0, 0)
				weather.draw_circle(point + Vector2(-3, 0), 2.0 + wing, Color("#f4dd94"))
				weather.draw_circle(point + Vector2(3, 0), 2.0 + wing, Color("#f4dd94"))
	if Global.setting("night") or index in [6, 8, 10]:
		weather.draw_rect(Rect2(-100, -130, 1360, 900), Color(0.19, .23, .43, .24))
	if index in [0, 2, 11]:
		var ray := PackedVector2Array([Vector2(129, -10), Vector2(180, -10), Vector2(667, 520), Vector2(508, 540)])
		weather.draw_colored_polygon(ray, Color(1.0, .88, .60, .055))
	if index in [1, 3, 8, 9]:
		weather.draw_rect(Rect2(-40, 492, 1220, 140), Color(.78, .77, .83, .095))

func _draw() -> void:
	for ring in rings:
		var part: float = ring.age / .4
		draw_arc(ring.pos, 6.0 + ring.size * part, 0, TAU, 23, Color(ring.color, (1.0 - part) * .6), 2.0, true)
	for spark in motes:
		var fade: float = 1.0 - spark.age / spark.life
		draw_line(spark.pos, spark.pos - spark.velocity * .021, Color(spark.color, fade), spark.size * fade, true)
	for box in props:
		var rect := Rect2(box + Vector2(-15, -29), Vector2(30, 29))
		draw_rect(rect, Color("#644435"))
		draw_rect(rect.grow(-3), Color("#a77750"), false, 2.0)
		draw_line(rect.position + Vector2(3, 3), rect.end - Vector2(3, 3), Color("#b1845c"), 3.0)
	if hazard_mark > 0.0:
		draw_rect(Rect2(hazard_x - 38, 170, 76, FLOOR - 170), Color(1, .59, .17, .055))
		draw_line(Vector2(hazard_x - 38, FLOOR - 5.0), Vector2(hazard_x + 38, FLOOR - 5.0), Color("#ffbc5e"), 4.0)
	if hit_flash > 0.0:
		draw_rect(Rect2(-140, -160, 1430, 1000), Color(hit_tint, hit_flash))
