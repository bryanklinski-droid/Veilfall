extends Node

enum FreyaTavernStatus { AVAILABLE, DONE_FOR_TONIGHT, LEFT }
const FREYA_DRINK_DAY := "freya_tavern_drink_day"

var party: Array[String] = ["Aria"]
var party_gold: int = 0
var party_experience: int = 0
const STARTING_PLAYER_STATS := {
	"hp": 120,
	"max_hp": 120,
	"mp": 40,
	"max_mp": 40,
	"level": 1,
	"experience": 0,
	"attack": 12,
	"defense": 10,
	"magic": 15,
	"speed": 11
}

var player_stats: Dictionary = STARTING_PLAYER_STATS.duplicate(true)

var corruption_level: int = 0
var corruption_stage: int = 0
var corruption_days_remaining: int = 7
var hero_captured: bool = false
var consecutive_companion_defeats: int = 0
var companionless_defeats: int = 0
var escape_defeats: int = 0

var world_progress := {
	"current_scene": "",
	"visited_areas": [],
	"opened_chests": [],
	"completed_events": []
}

const COMPANION_DEFAULTS := {
	"Elara": {"recruited": false, "bond": 0, "captured": false, "corruption_stage": 0},
	"Lyra": {"recruited": false, "bond": 0, "captured": false, "corruption_stage": 0},
	"Selene": {"recruited": false, "bond": 0, "captured": false, "corruption_stage": 0},
	"Vivienne": {"recruited": false, "bond": 0, "captured": false, "corruption_stage": 0},
	"Freya": {"recruited": false, "bond": 0, "captured": false, "corruption_stage": 0}
}

var companions: Dictionary = COMPANION_DEFAULTS.duplicate(true)
# Keep mutable character data alive independently of scenes and the resource cache.
var _party_member_data: Dictionary[String, CharacterData] = {}

func reset_new_game() -> void:
	TimeManager.restore_game_minute(360)
	party = ["Aria"]
	party_gold = 0
	party_experience = 0
	# A new game must not inherit level, HP, MP or other stats from a loaded save.
	player_stats = STARTING_PLAYER_STATS.duplicate(true)
	corruption_level = 0
	corruption_stage = 0
	corruption_days_remaining = 7
	hero_captured = false
	consecutive_companion_defeats = 0
	companionless_defeats = 0
	escape_defeats = 0
	world_progress = {
		"current_scene": "",
		"visited_areas": [],
		"opened_chests": [],
		"completed_events": []
	}
	companions = COMPANION_DEFAULTS.duplicate(true)
	reset_party_member_data()

func reset_party_member_data() -> void:
	# Restore authored baselines before starting or applying a different save.
	for character_id in ["Aria", "Elara", "Lyra", "Selene", "Vivienne", "Freya"]:
		var path := "res://data/characters/%s.tres" % character_id.to_lower()
		if not ResourceLoader.exists(path):
			continue
		var clean := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CharacterData
		var cached := get_party_member(character_id)
		if clean == null or cached == null:
			continue
		for property_name in ["level", "experience", "skill_points", "max_hp", "hp", "max_mp", "mp", "attack", "defense", "magic", "speed", "corruption_stage", "captured"]:
			cached.set(property_name, clean.get(property_name))
		cached.learned_skills.clear()

func freya_tavern_status() -> FreyaTavernStatus:
	var value: Variant = world_progress.get(FREYA_DRINK_DAY)
	if (value is int or value is float) and value >= 1 and value == floorf(float(value)):
		if value == TimeManager.current_day:
			return FreyaTavernStatus.DONE_FOR_TONIGHT
		if value < TimeManager.current_day:
			return FreyaTavernStatus.LEFT
	return FreyaTavernStatus.AVAILABLE

func recruit_companion(companion_name: String) -> void:
	if not companions.has(companion_name):
		return
	companions[companion_name]["recruited"] = true
	if not party.has(companion_name):
		party.append(companion_name)
	if SaveManager.is_node_ready():
		SaveManager.save_game()

func get_party_member(character_id: String) -> CharacterData:
	var key := character_id.to_lower()
	if not _party_member_data.has(key):
		var character_path := "res://data/characters/" + key + ".tres"
		if not ResourceLoader.exists(character_path):
			return null
		var member := load(character_path) as CharacterData
		if member == null:
			return null
		_party_member_data[key] = member
	return _party_member_data[key]

func get_party_members() -> Array[CharacterData]:
	var members: Array[CharacterData] = []
	for character_id in party:
		var character := get_party_member(character_id)
		if character != null:
			members.append(character)
	return members

func mark_area_visited(area_name: String) -> void:
	if not world_progress.visited_areas.has(area_name):
		world_progress.visited_areas.append(area_name)
		SaveManager.save_game()

func record_chest_open(chest_id: String) -> void:
	if chest_id.is_empty():
		return
	if not world_progress.opened_chests.has(chest_id):
		world_progress.opened_chests.append(chest_id)
		SaveManager.save_game()

func is_chest_open(chest_id: String) -> bool:
	return not chest_id.is_empty() and world_progress.opened_chests.has(chest_id)

func record_completed_event(event_id: String) -> void:
	if event_id.is_empty():
		return
	if not world_progress.completed_events.has(event_id):
		world_progress.completed_events.append(event_id)
		SaveManager.save_game()
