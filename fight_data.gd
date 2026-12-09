extends RefCounted

const FIGHTER_ROOT := "res://assets/fighters/"
const FighterResource := preload("res://fighter_data.gd")
static var costumes: Array[Resource] = []
static var discovered := false

static func refresh_costumes() -> void:
	discovered = true
	costumes.clear()
	var folders := ResourceLoader.list_directory(FIGHTER_ROOT)
	folders.sort()
	var ids := {}
	for folder in folders:
		if not folder.ends_with("/"):
			continue
		var path := FIGHTER_ROOT.path_join(folder).path_join("fighter_data.tres")
		if not ResourceLoader.exists(path, "Resource"):
			continue
		var resource := ResourceLoader.load(path) as FighterResource
		if resource == null or resource.character_id == &"" or resource.display_name.strip_edges().is_empty() or ids.has(resource.character_id):
			continue
		var frames := resource.get_frames()
		if frames == null or not frames.has_animation(&"idle") or frames.get_frame_count(&"idle") == 0:
			continue
		var usable := true
		for i in range(frames.get_frame_count(&"idle")):
			var frame := frames.get_frame_texture(&"idle", i)
			if frame == null or frame.get_size().x <= 0 or frame.get_size().y <= 0:
				usable = false
				break
		if usable:
			ids[resource.character_id] = true
			costumes.append(resource)

static func registered_index(id: StringName) -> int:
	for slot in range(costumes.size()):
		if costumes[slot].character_id == id:
			return CLASSES.size() + slot
	return -1

static func costume(index: int) -> Resource:
	if not discovered:
		refresh_costumes()
	var slot := index - CLASSES.size()
	return costumes[slot] if slot >= 0 and slot < costumes.size() else null

static func fighter_profile(index: int) -> Array:
	var selected := costume(index)
	return selected.profile() if selected != null else CLASSES[clampi(index, 0, CLASSES.size() - 1)]

static func roster_size() -> int:
	if not discovered:
		refresh_costumes()
	return CLASSES.size() + costumes.size()

const CLASSES := [
	["Brawler", 110, 1.0, 1.02, 1.0, Color("#5af4d5"), &"fire", &"barrage"],
	["Assassin", 88, 1.24, 0.95, 0.95, Color("#fb7495"), &"rapid", &"shadow"],
	["Tank", 142, 0.77, 1.10, 1.14, Color("#ffc366"), &"quake", &"meteor"],
	["Martial Artist", 100, 1.03, 1.02, 1.07, Color("#7eddfb"), &"thunder", &"dragon"],
	["Ninja", 90, 1.17, 0.98, 0.95, Color("#ab90ff"), &"blink", &"shadow"],
	["Berserker", 118, 0.91, 1.12, 0.95, Color("#ff765d"), &"rage", &"barrage"],
	["Elementalist", 94, 0.93, 0.98, 1.0, Color("#9cf071"), &"blast", &"storm"]
]
# Name, damage, startup / active / recovery frames, reach, height, horizontal and
# vertical impulse, stun seconds, stamina, energy, properties.
const MOVES := {
	&"jab": ["Jab", 7, 5, 4, 13, 85, 52, 135, 0, .23, 3, 0, ""],
	&"hook": ["Hook", 9, 7, 4, 15, 94, 62, 170, 0, .25, 5, 0, ""],
	&"heavy": ["Heavy Punch", 17, 14, 5, 26, 112, 64, 350, -65, .34, 19, 0, ""],
	&"upper": ["Uppercut", 13, 10, 5, 22, 97, 102, 115, -490, .39, 16, 0, "launch"],
	&"kick": ["Front Kick", 10, 9, 4, 17, 119, 57, 200, 0, .29, 9, 0, "kick"],
	&"roundhouse": ["Roundhouse", 16, 13, 5, 22, 133, 91, 350, -90, .34, 18, 0, "kick"],
	&"tornado": ["Tornado Kick", 18, 16, 6, 26, 147, 92, 390, -170, .38, 22, 0, "kick"],
	&"fly": ["Flying Kick", 14, 7, 9, 21, 130, 76, 290, -100, .34, 13, 0, "kick"],
	&"air": ["Air Jab", 8, 5, 5, 15, 94, 65, 135, -130, .28, 6, 0, ""],
	&"sweep": ["Sweep", 10, 9, 5, 24, 111, 37, 220, -110, .39, 12, 0, "low kick knockdown"],
	&"slam": ["Ground Slam", 17, 10, 11, 27, 120, 140, 280, 160, .43, 19, 0, "low knockdown"],
	&"throw": ["Throw", 14, 11, 3, 28, 72, 80, 370, -185, .50, 20, 0, "throw knockdown"],
	&"dash": ["Rush Strike", 12, 7, 5, 21, 123, 66, 310, -55, .31, 12, 0, ""],
	&"fire": ["Fire Punch", 24, 18, 6, 34, 146, 90, 460, -120, .48, 12, 34, "special"],
	&"rapid": ["Flash Barrage", 22, 11, 13, 33, 112, 78, 270, -90, .43, 10, 31, "special"],
	&"quake": ["Ground Shockwave", 24, 22, 7, 36, 202, 57, 400, -215, .50, 12, 36, "special low knockdown"],
	&"thunder": ["Thunder Kick", 23, 16, 8, 32, 158, 85, 460, -245, .47, 12, 34, "special kick"],
	&"blink": ["Blink Strike", 21, 15, 6, 33, 111, 84, 420, -100, .42, 12, 36, "special teleport"],
	&"rage": ["Rage Breaker", 23, 17, 6, 35, 140, 101, 475, -145, .48, 12, 35, "special rage"],
	&"blast": ["Energy Blast", 21, 20, 6, 35, 244, 80, 390, -90, .43, 9, 33, "special"],
	&"barrage": ["Thousand Fists", 37, 24, 10, 49, 172, 115, 625, -215, .57, 15, 80, "ultimate knockdown"],
	&"shadow": ["Shadow Assault", 35, 22, 10, 47, 151, 108, 570, -250, .55, 15, 80, "ultimate teleport knockdown"],
	&"meteor": ["Meteor Slam", 42, 30, 9, 54, 196, 143, 620, -265, .61, 16, 86, "ultimate knockdown"],
	&"dragon": ["Dragon Kick", 38, 25, 10, 48, 206, 134, 650, -289, .56, 14, 82, "ultimate kick knockdown"],
	&"storm": ["Lightning Storm", 36, 29, 10, 48, 262, 120, 561, -220, .55, 13, 82, "ultimate knockdown"]
}
const NAME := 0
const DAMAGE := 1
const STARTUP := 2
const ACTIVE := 3
const RECOVERY := 4
const REACH := 5
const HEIGHT := 6
const PUSH := 7
const LIFT := 8
const STUN := 9
const STAMINA := 10
const ENERGY := 11
const FLAGS := 12
const HIT_CANCELS := {
	&"jab": [&"hook", &"kick", &"upper", &"heavy", &"special"],
	&"hook": [&"heavy", &"kick", &"upper", &"roundhouse"],
	&"kick": [&"roundhouse", &"heavy", &"upper"],
	&"upper": [&"air", &"fly", &"slam"],
	&"sweep": [&"hook", &"upper"],
	&"air": [&"fly", &"tornado", &"slam"],
	&"dash": [&"hook", &"kick", &"roundhouse"]
}
const COOLDOWNS := {&"throw": .64, &"upper": .39, &"sweep": .42, &"slam": .64}
const MODES := ["Local Multiplayer", "VS CPU", "Arcade", "Survival", "Training", "Boss Rush",
	"Tournament", "Chaos", "Sudden Death", "Sandbox"]
const DIFFICULTIES := ["Beginner", "Easy", "Normal", "Hard", "Expert", "Nightmare"]
const ARENAS := ["Green Valley", "Ancient Forest", "Desert Temple", "Snowy Mountains", "Volcanic Wasteland",
	"Japanese Dojo", "Rainy Rooftop", "Cyberpunk City", "Midnight Graveyard", "Abandoned Castle",
	"Thunderstorm Arena", "Summit of Ash"]
const ARENA_TINTS := [Color.WHITE, Color("#a6cec1"), Color("#ffcd91"), Color("#b8d6ee"), Color("#fc9e7f"),
	Color("#f7b6ae"), Color("#97abc2"), Color("#9c98f8"), Color("#8b93cc"), Color("#bac0bc"),
	Color("#91b7cd"), Color("#ffc3a0")]
const BOSSES := ["Shadow Regent", "Red Ruin", "Storm Herald", "Veil Phantom", "Iron Bastion", "Summit Crown"]
const BOSS_CLASSES := [4, 5, 6, 1, 2, 3]
