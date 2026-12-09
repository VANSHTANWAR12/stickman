extends CharacterBody2D

signal health_changed(player_id: int, current: int, maximum: int)
signal died(player_id: int)
signal combat_event(word: String, at: Vector2, tint: Color, strength: float)
signal sound(cue: StringName)

const Data := preload("res://fight_data.gd")
const CPU := preload("res://fight_cpu.gd")
const PALETTE := preload("res://fighter_palette.gdshader")
const FIST := {
	&"jab": [preload("res://Stickman Animations 3.2/Attack/Fist/Attack's/01_Attack_Fist.png"), Vector2(96, 96)],
	&"hook": [preload("res://Stickman Animations 3.2/Attack/Fist/Attack's/02_Attack_Fist.png"), Vector2(96, 96)],
	&"upper": [preload("res://Stickman Animations 3.2/Attack/Fist/Attack's/03_Attack_Fist.png"), Vector2(96, 96)],
	&"heavy": [preload("res://Stickman Animations 3.2/Attack/Fist/Super Punch/stickman_superpunch.png"), Vector2(64, 80)],
	&"sweep": [preload("res://Stickman Animations 3.2/Attack/Fist/Sweep Kick/stickman_sweepkick.png"), Vector2(64, 80)]
}
const FLOOR_Y := 582.0

@export var player_id := 1
@export var display_name := ""
@export var is_ai := false
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_area: Area2D = $AttackArea
@onready var debug_hitbox: CollisionShape2D = $AttackArea/CollisionShape2D

var opponent: Node
var ai := CPU.new()
var difficulty := 2
var class_index := 0
var boss_phase := 0
var tint := Color.WHITE
var spawn_position := Vector2.ZERO
var max_health := 100
var current_health := 100
var stamina := 100.0
var energy := 0.0
var controls_enabled := false
var is_dead := false
var is_attacking := false
var is_blocking := false
var crouching := false
var facing_direction: int = 1
var move_key: StringName = &""
var attack_frame := 0.0
var hit_connected := false
var hit_targets: Dictionary = {}
var weapon_cel := -1
var active_weapon_cels: Array = []
var previous_weapon := PackedVector2Array()
var weapon_outline := PackedVector2Array()
var weapon_sweep := PackedVector2Array()
var contact_point := Vector2.ZERO
var weapon_extension := 0.0
var queued: StringName = &""
var queued_time := 0.0
var combo_clock := 0.0
var combo := 0
var chain := 0
var juggle := 0
var parry_window := 0.0
var guard_age := 0.0
var counter_window := 0.0
var dash_time := 0.0
var dash_cooldown := 0.0
var dash_dir := 0.0
var dodge := 0.0
var stun := 0.0
var knockdown := 0.0
var freeze := 0.0
var jump_buffer := 0.0
var coyote := 0.0
var flash := 0.0
var clock := 0.0
var ability_cooldown := 0.0
var move_cooldowns: Dictionary = {}
var rage := 0.0
var damage_scale := 1.0
var stamina_scale := 1.0
var invulnerable_dummy := false
var training_behavior := -1
var victory := false
var afterimages: Array[Vector2] = []
var attack_animation: StringName = &"attack"
var color_material := ShaderMaterial.new()
var fighter_data: Resource
var stick_frames: SpriteFrames
var profile: Array
var landing_clock := 0.0
var transition_clock := 0.0
var last_art_state: StringName = &""
var max_stamina := 100.0
var max_energy := 100.0
var footstep := 0.0
var stats := {"damage": 0, "hits": 0, "combo": 0, "blocks": 0, "parries": 0, "dodges": 0, "specials": 0}

func _enter_tree() -> void:
	add_to_group("players")

func _ready() -> void:
	spawn_position = position
	profile = Data.fighter_profile(class_index)
	facing_direction = 1 if player_id == 1 else -1
	attack_area.monitoring = false
	attack_area.monitorable = false
	debug_hitbox.shape = debug_hitbox.shape.duplicate()
	animated_sprite.sprite_frames = animated_sprite.sprite_frames.duplicate()
	for key in FIST:
		var item: Array = FIST[key]
		var cell: Vector2 = item[1]
		animated_sprite.sprite_frames.add_animation(key)
		animated_sprite.sprite_frames.set_animation_loop(key, false)
		for index in range(roundi(item[0].get_width() / cell.x)):
			var frame := AtlasTexture.new()
			frame.atlas = item[0]
			frame.region = Rect2(Vector2(index * cell.x, 0), cell)
			frame.filter_clip = true
			animated_sprite.sprite_frames.add_frame(key, frame)
	color_material.shader = PALETTE
	stick_frames = animated_sprite.sprite_frames
	animated_sprite.material = color_material
	animated_sprite.frame_changed.connect(_sync_art_pivot)
	animated_sprite.play(&"idle")

func configure(new_class: int, cpu: bool, level: int) -> void:
	_cancel_attack()
	class_index = clampi(new_class, 0, Data.roster_size() - 1)
	is_ai = cpu
	difficulty = level
	profile = Data.fighter_profile(class_index)
	fighter_data = Data.costume(class_index)
	max_health = profile[1]
	tint = profile[5]
	if player_id == 2 and is_instance_valid(opponent) and opponent.class_index == class_index:
		tint = Color("#fc8dac")
	display_name = profile[0]
	animated_sprite.sprite_frames = fighter_data.get_frames() if fighter_data != null else stick_frames
	animated_sprite.play(&"idle")
	animated_sprite.material = null if fighter_data != null and fighter_data.full_color else color_material
	animated_sprite.modulate = Color.WHITE
	animated_sprite.self_modulate = Color.WHITE
	animated_sprite.offset = Vector2.ZERO
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var dimensions: Vector2 = fighter_data.body if fighter_data != null else Vector2(48, 126)
	var body: CollisionShape2D = $CollisionShape2D
	var capsule := CapsuleShape2D.new()
	capsule.radius = dimensions.x * .5
	capsule.height = dimensions.y
	body.shape = capsule
	body.position = Vector2(0, -dimensions.y * .5)
	max_stamina = fighter_data.max_stamina if fighter_data != null else 100.0
	max_energy = fighter_data.max_energy if fighter_data != null else 100.0
	last_art_state = &""
	_animate()

func move_spec(id: StringName) -> Array:
	var baseline: Array = Data.MOVES.get(id, [])
	return fighter_data.move_overrides.get(id, baseline) if fighter_data != null else baseline

func reset() -> void:
	position = spawn_position
	velocity = Vector2.ZERO
	facing_direction = 1 if player_id == 1 else -1
	current_health = max_health
	stamina = max_stamina
	energy = 0.0
	stun = 0.0
	knockdown = 0.0
	dash_time = 0.0
	dash_cooldown = 0.0
	dodge = 0.0
	ability_cooldown = 0.0
	freeze = 0.0
	parry_window = 0.0
	guard_age = 0.0
	counter_window = 0.0
	combo = 0
	chain = 0
	juggle = 0
	rage = 0.0
	boss_phase = 0
	combo_clock = 0.0
	jump_buffer = 0.0
	coyote = 0.0
	landing_clock = 0.0
	transition_clock = 0.0
	last_art_state = &""
	flash = 0.0
	is_dead = false
	is_blocking = false
	crouching = false
	victory = false
	queued = &""
	afterimages.clear()
	move_cooldowns.clear()
	hit_targets.clear()
	_cancel_attack()
	_play(&"idle")
	health_changed.emit(player_id, current_health, max_health)

func _physics_process(delta: float) -> void:
	if freeze > 0.0:
		freeze = maxf(0, freeze - delta)
		queue_redraw()
		return
	clock += delta
	_tick_timers(delta)
	var on_floor := is_on_floor()
	coyote = 0.08 if on_floor else maxf(0, coyote - delta)
	if not on_floor:
		velocity.y = minf(1080.0, velocity.y + 1630.0 * delta)
	var command := _command(delta) if controls_enabled and not is_dead else {}
	if command.is_empty():
		velocity.x = move_toward(velocity.x, 0, 2100 * delta)
	elif stun <= 0.0 and knockdown <= 0.0:
		_control(command, delta)
	else:
		velocity.x = move_toward(velocity.x, 0, 530 * delta)
		_buffer(command)
	var before: float = velocity.y
	move_and_slide()
	if is_on_wall() and stun > 0.0 and absf(get_real_velocity().x) > 8.0 and not is_dead:
		velocity.x = -get_real_velocity().x * .35
	position.x = clampf(position.x, 55.0, 1070.0)
	if is_on_floor():
		juggle = 0
		if not on_floor and before > 180.0:
			landing_clock = .16
			sound.emit(&"landing")
			combat_event.emit("", position, Color("#bea981"), clampf(before / 900.0, .17, .60))
	if position.y > 960.0:
		position = Vector2(spawn_position.x, FLOOR_Y - 8.0)
		velocity = Vector2.ZERO
	if is_attacking and controls_enabled:
		_advance_attack(delta)
	_animate()
	queue_redraw()

func _tick_timers(delta: float) -> void:
	stun = maxf(0, stun - delta)
	if is_on_floor():
		knockdown = maxf(0, knockdown - delta)
	dash_time = maxf(0, dash_time - delta)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	dodge = maxf(0, dodge - delta)
	parry_window = maxf(0, parry_window - delta)
	counter_window = maxf(0, counter_window - delta)
	ability_cooldown = maxf(0, ability_cooldown - delta)
	queued_time = maxf(0, queued_time - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	combo_clock = maxf(0, combo_clock - delta)
	rage = maxf(0, rage - delta)
	flash = maxf(0, flash - delta * 7.0)
	footstep = maxf(0, footstep - delta)
	if combo_clock <= 0.0:
		combo = 0
		chain = 0
	for id in move_cooldowns.keys():
		move_cooldowns[id] -= delta
		if move_cooldowns[id] <= 0:
			move_cooldowns.erase(id)
	if not is_attacking and not is_blocking and dash_time <= 0.0:
		stamina = minf(max_stamina, stamina + (18.0 if stun <= 0.0 else 8.0) * delta * stamina_scale)
	landing_clock = maxf(0.0, landing_clock - delta)
	transition_clock = maxf(0.0, transition_clock - delta)

func _command(delta: float) -> Dictionary:
	if training_behavior in [0, 1]:
		return {"move": 0.0, "block": training_behavior == 1, "jump": false, "low": false, "dash": false, "attack": &""}
	if is_ai:
		return ai.decide(self, opponent, difficulty, delta)
	var prefix := "p%d_" % player_id
	var attack: StringName = &""
	for action in [&"attack", &"kick", &"heavy", &"throw", &"special", &"ultimate", &"taunt"]:
		if Input.is_action_just_pressed(prefix + String(action)):
			attack = &"light" if action == &"attack" else action
	return {
		"move": Input.get_axis(prefix + "left", prefix + "right"),
		"block": Input.is_action_pressed(prefix + "block"),
		"jump": Input.is_action_just_pressed(prefix + "jump"),
		"low": Input.is_action_pressed(prefix + "low"),
		"dash": Input.is_action_just_pressed(prefix + "dash"),
		"sprint": Input.is_action_pressed(prefix + "dash"), "attack": attack
	}

func _buffer(command: Dictionary) -> void:
	if command.jump:
		jump_buffer = .14
	if command.attack != &"":
		queued = command.attack
		queued_time = .24

func _control(command: Dictionary, delta: float) -> void:
	_buffer(command)
	var can_chain := false
	if is_attacking:
		var active := move_spec(move_key)
		can_chain = hit_connected and chain < 3 and attack_frame >= active[Data.STARTUP] + active[Data.ACTIVE] + 3
	if not is_attacking and dash_time <= 0.0:
		var intent: float = command.move
		if is_ai and is_instance_valid(opponent) and (command.block or command.attack != &""):
			intent = opponent.position.x - position.x
		if absf(intent) > .1:
			facing_direction = 1 if intent > 0.0 else -1
	var guarding: bool = command.block and is_on_floor() and not is_attacking and dash_time <= 0.0 and stamina > 2
	if guarding and not is_blocking:
		parry_window = .108
		guard_age = 0.0
	elif guarding:
		guard_age += delta
	is_blocking = guarding
	crouching = command.low and is_on_floor() and not is_attacking
	if is_blocking:
		velocity.x = move_toward(velocity.x, 0, delta * 2900.0)
		return
	if not is_attacking and dash_time <= 0.0 and command.dash and dash_cooldown <= 0.0 and stamina >= 16.0:
		dash_dir = signf(command.move) if absf(command.move) > .1 else facing_direction
		dash_time = .16
		dodge = .12
		dash_cooldown = .46
		stamina -= 16.0
		sound.emit(&"dash")
		combat_event.emit("", position, tint, .3)
	if queued_time > 0.0 and (not is_attacking or can_chain):
		_choose_attack(queued, command.low)
	if not is_attacking and jump_buffer > 0.0 and coyote > 0.0 and not crouching:
		velocity.y = -float(fighter_data.jump_strength) if fighter_data != null else -595.0
		coyote = 0.0
		jump_buffer = 0.0
		sound.emit(&"jump")
	var movement: float = command.move
	var factor: float = profile[2]
	var sprint := bool(command.get("sprint", false)) and stamina > 6.0
	if dash_time > 0.0:
		velocity.x = dash_dir * 690.0 * factor
		afterimages.append(position)
	elif not is_attacking:
		var target := movement * 295.0 * factor * (1.27 if sprint else 1.0)
		if crouching:
			target *= .32
		if is_ai:
			target *= .72 + float(difficulty) * .065
		velocity.x = move_toward(velocity.x, target, delta * (2600.0 if is_on_floor() else 1370.0))
	else:
		velocity.x = move_toward(velocity.x, 0, delta * (1350.0 if is_on_floor() else 440.0))
	if absf(velocity.x) > 145.0 and footstep <= 0.0 and is_on_floor() and dash_time <= 0.0:
		footstep = .28 if sprint else .36
		sound.emit(&"step")
	if afterimages.size() > 0 and (afterimages.size() > 6 or dash_time <= 0.0):
		afterimages.pop_front()

func _choose_attack(input: StringName, low: bool) -> void:
	var id := input
	match input:
		&"light":
			id = &"dash" if dash_time > 0.0 else (&"air" if not is_on_floor() else (&"hook" if combo > 0 else &"jab"))
		&"heavy":
			id = &"slam" if not is_on_floor() else (&"upper" if low else &"heavy")
		&"kick":
			id = (&"tornado" if combo >= 2 else &"fly") if not is_on_floor() else (&"sweep" if low else (&"roundhouse" if combo > 0 else &"kick"))
		&"special": id = profile[6]
		&"ultimate": id = profile[7]
		&"taunt":
			if not is_attacking and is_on_floor():
				combat_event.emit("COME ON!", position + Vector2(0, -115), tint, 0.0)
				stun = .20
				transition_clock = .24
			queued_time = 0.0
			return
	start_attack(id)

func start_attack(id: StringName) -> bool:
	var frame_data := move_spec(id)
	if frame_data.is_empty() or stun > 0.0 or knockdown > 0.0 or is_dead:
		return false
	var is_ability: bool = frame_data[Data.ENERGY] > 0
	if is_attacking:
		var routes: Array = Data.HIT_CANCELS.get(move_key, [])
		var target := &"special" if is_ability else id
		if not hit_connected or not routes.has(target):
			return false
	if stamina < float(frame_data[Data.STAMINA]) or energy < float(frame_data[Data.ENERGY]) or move_cooldowns.has(id) or (is_ability and ability_cooldown > 0.0):
		queued_time = 0.0
		return false
	move_key = id
	is_attacking = true
	hit_targets.clear()
	weapon_cel = -1
	previous_weapon.clear()
	weapon_outline.clear()
	weapon_sweep.clear()
	weapon_extension = 0.0
	hit_connected = false
	attack_frame = 0.0
	queued_time = 0.0
	dash_time = 0.0
	dodge = 0.0
	stamina -= frame_data[Data.STAMINA]
	energy -= frame_data[Data.ENERGY]
	chain += 1
	if Data.COOLDOWNS.has(id):
		move_cooldowns[id] = Data.COOLDOWNS[id]
	if is_ability:
		ability_cooldown = 1.5
		stats.specials += 1
		var ultimate: bool = "ultimate" in frame_data[Data.FLAGS]
		combat_event.emit(frame_data[Data.NAME].to_upper(), position + Vector2(0, -125), tint, .83 if ultimate else .28)
		sound.emit(&"ultimate" if ultimate else &"special")
	else:
		sound.emit(fighter_data.cue_overrides.get(id, &"swing") if fighter_data != null else &"swing")
	attack_animation = _attack_clip(id, frame_data[Data.FLAGS])
	active_weapon_cels.clear()
	if fighter_data != null:
		var cels: Dictionary = fighter_data.weapon_frames.get(attack_animation, {})
		active_weapon_cels = cels.keys()
		active_weapon_cels.sort()
	animated_sprite.play(attack_animation)
	animated_sprite.pause()
	return true

func _attack_clip(id: StringName, flags: String) -> StringName:
	if fighter_data != null:
		return fighter_data.attack_clips.get(id, &"idle")
	if "kick" in flags:
		return &"sweep"
	if FIST.has(id):
		return id
	if "ultimate" in flags or id in [&"fire", &"slam", &"quake"]:
		return &"heavy"
	return &"attack" if class_index in [1, 4] else &"hook"

func _advance_attack(delta: float) -> void:
	var spec := move_spec(move_key)
	var start := float(spec[Data.STARTUP])
	var end := start + float(spec[Data.ACTIVE])
	var previous := attack_frame
	attack_frame += delta * 60.0
	if previous < start and attack_frame >= start:
		if "teleport" in spec[Data.FLAGS] and is_instance_valid(opponent):
			position.x = clampf(opponent.position.x - facing_direction * 69.0, 55.0, 1070.0)
		if move_key in [&"fly", &"dash"]:
			velocity.x = facing_direction * 520.0
		if move_key == &"slam":
			velocity.y = 620.0
		if "rage" in spec[Data.FLAGS]:
			rage = 4.0
	if previous < end and attack_frame >= start:
		if active_weapon_cels.is_empty():
			var box := hit_box(spec)
			_try_hit(spec, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]))
		else:
			_advance_weapon(spec, minf(attack_frame, end - .001))
	if attack_frame >= end:
		previous_weapon.clear()
		weapon_sweep.clear()
	if attack_frame >= end + float(spec[Data.RECOVERY]):
		_cancel_attack()

func hit_box(spec: Array) -> Rect2:
	var y := -50.0 if "low" in spec[Data.FLAGS] else -105.0
	if move_key == &"slam":
		y = -35.0
	var reach := float(spec[Data.REACH])
	return Rect2(position + Vector2(12.0 if facing_direction > 0 else -reach, y), Vector2(reach - 12.0, float(spec[Data.HEIGHT])))

func _weapon_slot(spec: Array, frame: float) -> int:
	return clampi(int((frame - float(spec[Data.STARTUP])) / float(spec[Data.ACTIVE]) * active_weapon_cels.size()), 0, active_weapon_cels.size() - 1)

func _weapon_polygon(cel: int, capsule: Array) -> PackedVector2Array:
	var pivot: Vector2 = fighter_data.pivot_for(attack_animation, cel)
	var radius := float(capsule[2]) * float(fighter_data.scale)
	var vertices := PackedVector2Array()
	for endpoint in [capsule[0], capsule[1]]:
		var local: Vector2 = (endpoint - pivot) * float(fighter_data.scale)
		local.x *= facing_direction
		for side in range(8):
			vertices.append(position + local + Vector2.from_angle(TAU * side / 8.0) * radius)
	var polygon := Geometry2D.convex_hull(vertices)
	polygon.remove_at(polygon.size() - 1)
	return polygon

func _advance_weapon(spec: Array, frame: float) -> void:
	var last := _weapon_slot(spec, frame)
	var first := maxi(0, active_weapon_cels.find(weapon_cel))
	var cels: Dictionary = fighter_data.weapon_frames[attack_animation]
	if weapon_cel < 0 and fighter_data.weapon_entry.has(attack_animation):
		# Sweep from the drawn pre-release blade only once the active window opens.
		previous_weapon = _weapon_polygon(int(active_weapon_cels[0]) - 1, fighter_data.weapon_entry[attack_animation])
	for index in range(first, last + 1):
		weapon_cel = active_weapon_cels[index]
		var capsule: Array = cels[weapon_cel]
		weapon_outline = _weapon_polygon(weapon_cel, capsule)
		var tip: Vector2 = capsule[1]
		var pivot: Vector2 = fighter_data.pivot_for(attack_animation, weapon_cel)
		weapon_extension = absf(tip.x - pivot.x) * float(fighter_data.scale)
		weapon_sweep.clear()
		if not previous_weapon.is_empty():
			var points := previous_weapon.duplicate()
			points.append_array(weapon_outline)
			weapon_sweep = Geometry2D.convex_hull(points)
			weapon_sweep.remove_at(weapon_sweep.size() - 1)
		previous_weapon = weapon_outline.duplicate()
		_try_hit(spec, weapon_sweep if not weapon_sweep.is_empty() else weapon_outline)
		if not is_attacking:
			break

func _try_hit(spec: Array, attack: PackedVector2Array) -> void:
	if not is_instance_valid(opponent) or opponent == self or hit_targets.has(opponent.get_instance_id()):
		return
	var box: Rect2 = opponent.hurtbox()
	var target := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	var overlap := Geometry2D.intersect_polygons(attack, target)
	if overlap.is_empty():
		return
	hit_targets[opponent.get_instance_id()] = true
	contact_point = Vector2.ZERO
	for point in overlap[0]:
		contact_point += point
	contact_point /= overlap[0].size()
	_connect_hit(spec)

func hurtbox() -> Rect2:
	var standing: Vector2 = fighter_data.hurtbox if fighter_data != null else Vector2(50, 126)
	var height := standing.y * .64 if crouching else (standing.y * .41 if knockdown > 0 and is_on_floor() else standing.y)
	return Rect2(position + Vector2(-standing.x * .5, -height), Vector2(standing.x, height))

func _connect_hit(spec: Array) -> void:
	var counter: bool = opponent.is_attacking and opponent.attack_frame < float(opponent.move_spec(opponent.move_key)[Data.STARTUP])
	var class_damage: float = profile[3]
	var factor := maxf(.43, pow(.86, combo)) * class_damage * damage_scale
	if counter or counter_window > 0.0:
		factor *= 1.22
	if rage > 0.0 or (class_index == 5 and current_health < max_health * .33):
		factor *= 1.12
	var dealt: int = opponent.receive_hit(roundi(spec[Data.DAMAGE] * factor), spec, self)
	if dealt <= 0:
		return
	hit_connected = true
	combo += 1
	combo_clock = .97
	stats.hits += 1
	stats.damage += dealt
	stats.combo = maxi(stats.combo, combo)
	energy = minf(max_energy, energy + 8.0 + dealt * .64)
	var strength := clampf(float(dealt) / 26.0, .27, 1.0)
	var stop := .031
	if "ultimate" in spec[Data.FLAGS]:
		stop = .12
	elif counter:
		stop = .09
	elif dealt >= 14:
		stop = .06
	var scaled_stop := stop * float(Global.setting("hit_stop"))
	freeze = scaled_stop
	opponent.freeze = scaled_stop
	var title := ""
	if counter or counter_window > 0.0:
		title = "COUNTER!"
	elif combo >= 5:
		title = "%d HIT COMBO" % combo
	elif not opponent.is_on_floor() and combo > 1:
		title = "AIR COMBO"
	elif combo == 3:
		title = "TRIPLE HIT"
	elif combo == 2:
		title = "DOUBLE HIT"
	elif dealt >= 30:
		title = "CRITICAL HIT"
	sound.emit(&"kick" if "kick" in spec[Data.FLAGS] else (&"heavy" if strength > .50 else &"hit"))
	combat_event.emit(title if not title.is_empty() else "−%d" % dealt, contact_point, tint, strength)
	counter_window = 0.0

func receive_hit(amount: int, spec: Array, source: Node) -> int:
	if not controls_enabled or is_dead:
		return 0
	if dodge > 0.0 and not "throw" in spec[Data.FLAGS]:
		stats.dodges += 1
		combat_event.emit("DODGE", position + Vector2(0, -79), tint, .18)
		sound.emit(&"dash")
		return 0
	var front: bool = (source.position.x - position.x) * facing_direction >= 0.0
	var low_guard: bool = not "low" in spec[Data.FLAGS] or crouching
	if is_blocking and front and not "throw" in spec[Data.FLAGS] and low_guard:
		stats.blocks += 1
		energy = minf(max_energy, energy + 11.0)
		var timed := guard_age < .22
		stamina = maxf(0, stamina - float(amount) * (.30 if timed else .67))
		if parry_window > 0.0:
			stats.parries += 1
			parry_window = 0.0
			counter_window = .40
			source._cancel_attack()
			source.stun = .43
			source.velocity.x = -source.facing_direction * 160.0
			source.freeze = .064
			freeze = .064
			combat_event.emit("PARRY!", position + Vector2(0, -81), tint, .62)
			sound.emit(&"parry")
			return 0
		if stamina > 0.0:
			velocity.x = -facing_direction * 105.0
			if timed:
				counter_window = .21
			combat_event.emit("PERFECT BLOCK" if timed else "BLOCK", position + Vector2(0, -81), tint, .23)
			sound.emit(&"block")
			return 0
		combat_event.emit("GUARD BREAK!", position + Vector2(0, -81), tint, .50)
	_cancel_attack()
	is_blocking = false
	var defense: float = profile[4]
	amount = maxi(1, roundi(float(amount) / defense))
	var previous := current_health
	current_health = maxi(1 if invulnerable_dummy else 0, current_health - amount)
	health_changed.emit(player_id, current_health, max_health)
	energy = minf(max_energy, energy + 5.0)
	flash = 1.0
	stun = minf(.65, float(spec[Data.STUN]))
	velocity.x = source.facing_direction * float(spec[Data.PUSH])
	if not is_on_floor():
		juggle += 1
	velocity.y = 300.0 if juggle >= 3 else float(spec[Data.LIFT])
	if "knockdown" in spec[Data.FLAGS] or juggle >= 3:
		knockdown = .34
	if current_health <= 0:
		is_dead = true
		sound.emit(&"ko")
		died.emit(player_id)
	return previous - current_health if not invulnerable_dummy else amount

func _cancel_attack() -> void:
	is_attacking = false
	move_key = &""
	hit_connected = false

func _play(animation: StringName) -> void:
	if animated_sprite.animation != animation or not animated_sprite.is_playing():
		animated_sprite.play(animation)

func _animate() -> void:
	animated_sprite.flip_h = facing_direction < 0
	if fighter_data != null:
		_animate_fighter_art()
		return
	color_material.set_shader_parameter("fighter_tint", tint)
	color_material.set_shader_parameter("impact_light", 0.0 if Global.setting("reduced_flashing") else flash)
	animated_sprite.position = Vector2(0, -109)
	animated_sprite.rotation = 0.0
	animated_sprite.scale = Vector2(3.08, 3.22)
	if is_dead or (knockdown > 0.0 and is_on_floor() and knockdown > .12):
		if animated_sprite.animation != &"death":
			animated_sprite.play(&"death")
		return
	if victory:
		_play(&"idle")
		animated_sprite.position.y -= absf(sin(clock * 5.0)) * 14.0
	elif is_attacking:
		var spec := move_spec(move_key)
		var frames := animated_sprite.sprite_frames.get_frame_count(attack_animation)
		var phase := attack_frame / float(spec[Data.STARTUP] + spec[Data.ACTIVE] + spec[Data.RECOVERY])
		animated_sprite.set_frame_and_progress(clampi(int(phase * frames), 0, frames - 1), 0.0)
		if attack_animation in [&"heavy", &"sweep"]:
			animated_sprite.position.y += 30.0
		if "kick" in spec[Data.FLAGS]:
			animated_sprite.rotation = sin(phase * PI) * .22 * facing_direction
		if move_key == &"upper" or move_key == &"slam":
			animated_sprite.position.y -= sin(phase * PI) * 12.0
	elif is_blocking or crouching or (knockdown > 0.0 and is_on_floor()):
		if animated_sprite.animation != &"block":
			animated_sprite.play(&"block")
		if crouching:
			animated_sprite.scale.y = 2.62
			animated_sprite.position.y += 21.0
	elif stun > 0.0:
		_play(&"fall" if not is_on_floor() else &"idle")
		animated_sprite.rotation = -facing_direction * .17
	elif not is_on_floor():
		_play(&"jump" if velocity.y < 0.0 else &"fall")
	elif absf(velocity.x) > 30.0:
		_play(&"run")
		animated_sprite.speed_scale = clampf(absf(velocity.x) / 270.0, .68, 1.85)
	else:
		_play(&"idle")
		animated_sprite.speed_scale = 1.0
		animated_sprite.scale.y += sin(clock * 2.5) * .025

func _animate_fighter_art() -> void:
	animated_sprite.position = Vector2.ZERO
	animated_sprite.scale = Vector2.ONE * fighter_data.scale
	animated_sprite.rotation = 0.0
	animated_sprite.self_modulate = Color.WHITE
	if not Global.setting("reduced_flashing"):
		animated_sprite.self_modulate = Color.WHITE.lerp(Color(1.38, 1.38, 1.38), flash)
	var state: StringName = &"idle"
	if is_dead:
		state = &"death"
	elif is_attacking:
		state = attack_animation
	elif victory:
		state = &"victory"
	elif knockdown > 0.0 and is_on_floor():
		state = &"knockdown" if knockdown > .15 else &"recover"
	elif stun > 0.0 and transition_clock <= 0.0:
		state = &"hurt"
	elif transition_clock > 0.0:
		state = &"transition"
	elif is_blocking:
		state = &"block"
	elif crouching:
		state = &"crouch"
	elif not is_on_floor():
		state = &"jump" if velocity.y < 0.0 else &"fall"
	elif landing_clock > 0.0:
		state = &"land"
	elif absf(velocity.x) > 30.0:
		state = &"run"
	state = fighter_data.animation_fallbacks.get(state, state)
	if not animated_sprite.sprite_frames.has_animation(state):
		state = &"idle"
	if state != last_art_state:
		animated_sprite.play(state)
		last_art_state = state
	animated_sprite.speed_scale = clampf(absf(velocity.x) / 270.0, .65, 1.65) if state == &"run" else 1.0
	if is_attacking:
		var spec := move_spec(move_key)
		var count := animated_sprite.sprite_frames.get_frame_count(state)
		var first_cel := clampi(int(fighter_data.contact_frames.get(state, count / 2)), 0, count - 1)
		var last_cel := first_cel
		if not active_weapon_cels.is_empty():
			first_cel = active_weapon_cels.front()
			last_cel = active_weapon_cels.back()
		var startup := float(spec[Data.STARTUP])
		var active_end := startup + float(spec[Data.ACTIVE])
		var index := first_cel
		if attack_frame < startup:
			index = int(attack_frame / startup * first_cel)
		elif attack_frame >= active_end:
			var recovery := clampf((attack_frame - active_end) / float(spec[Data.RECOVERY]), 0, .999)
			index = mini(count - 1, last_cel + 1 + int(recovery * (count - last_cel - 1)))
		elif not active_weapon_cels.is_empty():
			index = active_weapon_cels[_weapon_slot(spec, attack_frame)]
		animated_sprite.pause()
		animated_sprite.set_frame_and_progress(index, 0.0)
	_sync_art_pivot()

func _sync_art_pivot() -> void:
	if fighter_data != null:
		animated_sprite.offset = fighter_data.sprite_offset(animated_sprite.animation, animated_sprite.frame, animated_sprite.flip_h)

func _draw() -> void:
	var shadow_height := clampf(FLOOR_Y - position.y, 0.0, 380.0)
	var ellipse := PackedVector2Array()
	for i in range(20):
		var angle := TAU * float(i) / 20.0
		ellipse.append(Vector2(cos(angle) * (32.0 - shadow_height * .04), sin(angle) * 7.0 + shadow_height))
	draw_colored_polygon(ellipse, Color(0.06, .08, .12, .37 - shadow_height * .00058))
	if not Global.setting("reduced_motion"):
		for i in range(afterimages.size()):
			draw_line(afterimages[i] - position - Vector2(0, 109), afterimages[i] - position - Vector2(0, 36), Color(tint, .07 + i * .018), 14.0)
	if is_attacking:
		var spec := move_spec(move_key)
		var startup: float = spec[Data.STARTUP]
		var active: float = spec[Data.ACTIVE]
		if fighter_data != null and attack_animation in fighter_data.projected_clips and attack_frame >= startup and attack_frame < startup + active:
			var cel := int(active_weapon_cels[_weapon_slot(spec, attack_frame)])
			var polygon := _weapon_polygon(cel, fighter_data.weapon_frames[attack_animation][cel])
			for i in range(polygon.size()):
				polygon[i] -= position
			draw_colored_polygon(polygon, Color(tint, .35))
			polygon.append(polygon[0])
			draw_polyline(polygon, Color(tint, .92), 3.0, true)
		if attack_frame >= startup and attack_frame < startup + active + 3 and Global.setting("effects") > 0:
			var arc := 0.30 if facing_direction > 0 else PI
			var kick: bool = "kick" in spec[Data.FLAGS]
			draw_arc(Vector2(facing_direction * 35.0, -61.0), 42.0 if kick else 31.0, arc - 1.1, arc + 1.2, 20, Color(tint, .78), 4.0 if kick else 2.0, true)
		elif spec[Data.ENERGY] > 0 and attack_frame < startup:
			draw_arc(Vector2(0, -63), 73.0, -PI * .5, TAU * attack_frame / startup - PI * .5, 25, Color(tint, .78), 3.0, true)
	if fighter_data != null:
		draw_circle(Vector2(0, -2), 5.0, tint)
	if Global.fighter_debug:
		var shape: CapsuleShape2D = $CollisionShape2D.shape
		draw_rect(Rect2(-shape.radius, -shape.height, shape.radius * 2, shape.height), Color.GREEN, false, 1.5)
		draw_rect(Rect2(hurtbox().position - position, hurtbox().size), Color.YELLOW, false, 1.5)
		var spec := move_spec(move_key)
		var active: bool = is_attacking and attack_frame >= spec[Data.STARTUP] and attack_frame < spec[Data.STARTUP] + spec[Data.ACTIVE]
		if is_attacking and not active_weapon_cels.is_empty():
			var cel := int(active_weapon_cels[_weapon_slot(spec, attack_frame)])
			var outline := _weapon_polygon(cel, fighter_data.weapon_frames[attack_animation][cel])
			_draw_weapon_debug(outline, Color.RED if active else Color.GRAY)
			if active and not weapon_sweep.is_empty():
				_draw_weapon_debug(weapon_sweep, Color("#ffbd78"))
		elif is_attacking:
			var box := hit_box(spec)
			draw_rect(Rect2(box.position - position, box.size), Color.RED if active else Color.GRAY, false, 2.0)
		draw_circle(Vector2.ZERO, 4, Color.WHITE)
		draw_circle(animated_sprite.position + animated_sprite.offset * animated_sprite.scale, 4, Color.CYAN)
		draw_string(ThemeDB.fallback_font, Vector2(-90, -shape.height - 12),
			"%s #%d %s  reach %.0f  dmg %d  hit %d" % [animated_sprite.animation, animated_sprite.frame, "→" if facing_direction > 0 else "←",
				weapon_extension if is_attacking else 0.0, spec[Data.DAMAGE] if is_attacking else 0, hit_targets.size() if is_attacking else 0],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func _draw_weapon_debug(polygon: PackedVector2Array, tint_color: Color) -> void:
	var local := PackedVector2Array()
	for point in polygon:
		local.append(point - position)
	local.append(local[0])
	draw_polyline(local, tint_color, 2.0, true)
