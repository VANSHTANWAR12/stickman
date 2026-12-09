extends Resource

@export var character_id: StringName
@export var display_name: String
@export var portrait: Texture2D
@export var portrait_region := Rect2()
@export var style: String
@export var full_color := true
@export var scale := 1.04
@export var pivot := Vector2(214, 376)
@export var body := Vector2(61, 156)
@export var hurtbox := Vector2(63, 151)
@export var max_health := 114
@export var speed := 0.96
@export var jump_strength := 595.0
@export var max_stamina := 100.0
@export var max_energy := 100.0
@export var damage := 1.02
@export var defense := 1.03
@export var accent := Color("#f7b85a")
@export var special: StringName = &"fire"
@export var ultimate: StringName = &"barrage"
@export var art_directory := ""
@export var frame_size := Vector2i(640, 448)
@export var sheets: Dictionary
@export var frame_pivots: Dictionary
@export var attack_clips: Dictionary
@export var contact_frames: Dictionary
# Active cels use capsule endpoints and radius in the cropped sheet cell's pixels.
@export var weapon_frames: Dictionary
@export var weapon_entry: Dictionary
@export var projected_clips: Array[StringName]
@export var move_overrides: Dictionary
@export var cue_overrides: Dictionary
@export var animation_fallbacks: Dictionary
@export var frames: SpriteFrames
var cached_frames: SpriteFrames

func get_frames() -> SpriteFrames:
	if frames != null:
		return frames
	if cached_frames != null:
		return cached_frames
	var result := SpriteFrames.new()
	result.remove_animation(&"default")
	for clip in sheets:
		var entry: Array = sheets[clip]
		var texture := load(art_directory.path_join(entry[0] + ".png")) as Texture2D
		if texture == null or texture.get_width() != frame_size.x * int(entry[1]) or texture.get_height() != frame_size.y:
			push_error("Invalid fighter sheet for %s: %s" % [character_id, entry[0]])
			continue
		result.add_animation(clip)
		result.set_animation_speed(clip, entry[3])
		result.set_animation_loop(clip, entry[4])
		for index in entry[2]:
			var cel := AtlasTexture.new()
			cel.atlas = texture
			cel.region = Rect2(Vector2(index * frame_size.x, 0), Vector2(frame_size))
			cel.filter_clip = true
			result.add_frame(clip, cel)
	cached_frames = result
	return result

func pivot_for(clip: StringName, index: int) -> Vector2:
	var positions: Array = frame_pivots.get(clip, [])
	return positions[clampi(index, 0, positions.size() - 1)] if not positions.is_empty() else pivot

func sprite_offset(clip: StringName, index: int, flipped: bool) -> Vector2:
	var offset := Vector2(frame_size) * 0.5 - pivot_for(clip, index)
	offset.x *= -1.0 if flipped else 1.0
	return offset

func profile() -> Array:
	return [display_name, max_health, speed, damage, defense, accent, special, ultimate]
