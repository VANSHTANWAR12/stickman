extends RefCounted

const REACTION := [0.45, 0.34, 0.25, 0.17, 0.12, 0.085]
const ERROR_RATE := [0.36, 0.26, 0.19, 0.13, 0.09, 0.045]
var think := 0.0
var movement := 0.0
var guard := false

func decide(body: Node, target: Node, difficulty: int, delta: float) -> Dictionary:
	var command := {"move": movement, "block": guard, "jump": false, "low": false, "dash": false, "attack": &""}
	if not is_instance_valid(target):
		return command
	think -= delta
	if think > 0:
		return command
	var level := clampi(difficulty, 0, 5)
	think = REACTION[level] * randf_range(.88, 1.15)
	var dx: float = target.position.x - body.position.x
	var gap := absf(dx)
	var direction := signf(dx)
	var mistake: bool = randf() < ERROR_RATE[level]
	movement = direction if gap > 100.0 else 0.0
	guard = false
	if target.is_attacking and gap < 159 and not mistake and randf() < .44 + level * .07:
		guard = body.stamina > 16.0
		if not guard or (level >= 3 and randf() < .23):
			movement = -direction
			command.dash = true
	elif gap > 150.0 and gap < float(body.move_spec(&"jab")[5]) * .86 and not mistake and level >= 2 and randf() < .44:
		command.attack = &"light"
	elif gap > 260.0:
		command.dash = not mistake and level >= 2 and randf() < .55
		command.jump = not mistake and level >= 3 and randf() < .20
	elif gap < 136.0 and not mistake:
		if body.energy >= 83.0 and level >= 3:
			command.attack = &"ultimate"
		elif body.energy >= 34.0 and (body.boss_phase > 0 or (level >= 2 and randf() < .35)):
			command.attack = &"special"
		elif target.is_blocking and gap < 77.0:
			command.attack = &"throw"
		elif target.velocity.y < -100.0:
			command.attack = &"upper"
		else:
			command.attack = [&"light", &"light", &"kick", &"heavy"][randi_range(0, 3)]
	elif body.current_health < body.max_health * .28:
		movement = -direction
	command.move = movement
	command.block = guard
	return command
