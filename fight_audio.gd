extends Node

const RATE := 22050
const CUES := {
	&"hit": [112.0, 77.0, .104, 0.46], &"heavy": [148.0, 52.0, .19, .62],
	&"kick": [395.0, 113.0, .16, .52], &"swing": [540.0, 92.0, .086, .20],
	&"block": [680.0, 427.0, .13, .40], &"parry": [1240.0, 1567.0, .27, .40],
	&"dash": [328.0, 800.0, .132, .24], &"jump": [149.0, 510.0, .13, .19],
	&"landing": [91.0, 52.0, .16, .37], &"step": [105.0, 72.0, .067, .12],
	&"special": [262.0, 832.0, .31, .39], &"ultimate": [440.0, 1480.0, .68, .49],
	&"ko": [198.0, 65.0, .57, .46], &"fight": [466.0, 760.0, .43, .38],
	&"victory": [523.0, 1046.5, .83, .4], &"defeat": [440.0, 164.8, .77, .33],
	&"nav": [690.0, 722.0, .049, .19], &"select": [440.0, 880.0, .14, .22],
	&"break": [169.0, 62.0, .19, .4], &"thunder": [121.0, 38.0, .58, .32]
}

var players: Dictionary[StringName, AudioStreamPlayer] = {}
var tracks: Array[AudioStreamPlayer] = []
var arena := 0

func _ready() -> void:
	for cue in CUES:
		var data: Array = CUES[cue]
		var frames := PackedFloat32Array()
		frames.resize(roundi(data[2] * RATE))
		mix_voice(frames, 0, data[2], data[0], data[1], data[3], .46 if cue in [&"hit", &"heavy", &"thunder", &"break"] else .09)
		players[cue] = add_player(make_stream(frames), &"SFX", 5)
	if AudioServer.get_driver_name() != "Dummy":
		load_tracks(0)

func play(cue: StringName) -> void:
	if players.has(cue):
		var player := players[cue]
		player.pitch_scale = randf_range(.93, 1.07)
		player.volume_db = randf_range(-2.5, -0.1)
		player.play()

func intensity(amount: float, delta: float) -> void:
	if tracks.size() > 2:
		tracks[1].volume_db = move_toward(tracks[1].volume_db, lerpf(-44.0, -12.0, amount), delta * 30.0)

func load_tracks(next: int) -> void:
	if AudioServer.get_driver_name() == "Dummy" or (next == arena and not tracks.is_empty()):
		return
	for old in tracks:
		old.stop()
		old.queue_free()
	tracks.clear()
	arena = next
	var music := buffer(4.0)
	var drums := buffer(4.0)
	var air := buffer(4.0)
	var root_hz := 91.0 * pow(2.0, float(arena % 7) / 12.0)
	for i in range(16):
		var at := i * .25
		var note: float = root_hz * [1.0, 1.5, 1.78, 1.33][int(i / 4.0)]
		mix_voice(music, at, .24, note, note, .20, .02)
		if i % 2 == 0:
			mix_voice(drums, at, .16, 143.0, 51.0, .30, .12)
		else:
			mix_voice(drums, at, .10, note * 4.0, note * 3.96, .15, .13)
		mix_voice(air, at, .25, 63.0 + arena * 17.0, 76.0 + arena * 19.0, .038, .71 if arena in [6, 10] else .30)
		if arena <= 1 and i in [4, 11]:
			mix_voice(air, at, .14, 2400.0, 1880.0, .10, .03)
	for spec in [[music, &"Music", -12.0], [drums, &"Music", -44.0], [air, &"Ambience", -7.0]]:
		var stream := make_stream(spec[0])
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = spec[0].size()
		var player := add_player(stream, spec[1], 1)
		player.volume_db = spec[2]
		tracks.append(player)
		player.play()

func buffer(seconds: float) -> PackedFloat32Array:
	var frames := PackedFloat32Array()
	frames.resize(roundi(RATE * seconds))
	return frames

func mix_voice(frames: PackedFloat32Array, at: float, duration: float, start: float, end: float, gain: float, grit: float) -> void:
	var offset := roundi(at * RATE)
	var count := mini(roundi(duration * RATE), frames.size() - offset)
	var phase := 0.0
	var state := 157
	for i in range(count):
		var t := float(i) / count
		var envelope := minf(1.0, i / 94.0) * (1.0 - t) * (1.0 - t)
		phase += TAU * lerpf(start, end, t) / RATE
		state = (state * 3877 + 29573) % 139968
		var noise := float(state) / 69984.0 - 1.0
		frames[offset + i] += gain * envelope * (sin(phase) + .21 * sin(phase * 2.0) + noise * grit)

func add_player(stream: AudioStream, bus: StringName, voices: int) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.stream = stream
	player.max_polyphony = voices
	add_child(player)
	return player

func make_stream(frames: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(frames.size() * 2)
	for i in range(frames.size()):
		bytes.encode_s16(i * 2, roundi(clampf(frames[i], -1, 1) * 32767.0))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	sample.data = bytes
	return sample
