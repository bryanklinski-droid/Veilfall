extends Node

const SAVE_PATH := "user://savegame.json"
const BACKUP_PATH := SAVE_PATH + ".bak"
const SAVE_STAGE := SAVE_PATH + ".tmp"
const BACKUP_STAGE := BACKUP_PATH + ".tmp"
const TITLE_SCENE := "res://scenes/title/TitleScreen.tscn"
const BATTLE_SCENE := "res://scenes/battle/Battle.tscn"

# A session begins only after New Game saves or Continue loads successfully.
# The title screen must not overwrite a damaged or unreadable existing save.
var _session_active := false
var _update_depth := 0
var recovered_backup := false

func _ready() -> void:
	get_tree().scene_changed.connect(_on_scene_changed)
	# This autoload is registered before TimeManager; connect once startup finishes.
	call_deferred("_connect_clock")

func _connect_clock() -> void:
	TimeManager.day_changed.connect(func(_day: int) -> void: _on_scene_changed())

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_on_scene_changed()

func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if not _session_active or scene == null:
		return
	# Encounters save on entry and commit explicitly on resolution. Ambient
	# autosaves here (including midnight and window close) would save spent
	# items while their effects still exist only in the live battle.
	if scene.scene_file_path in [TITLE_SCENE, BATTLE_SCENE]:
		return
	save_game()

# Run synchronous game-state changes as a single checkpoint. Signals such
# as bond-level events can request an autosave during the update; the outer
# update saves only after the caller finishes the entire result.
func save_completed_update(update: Callable) -> bool:
	_update_depth += 1
	update.call()
	_update_depth -= 1
	return save_game()

# Checkpoint the escape before changing scenes. If the disk write fails,
# keep the live capture and the last valid Continue checkpoint intact.
func save_dungeon_escape(destination: String, return_position: Variant) -> bool:
	var previous_progress := GameState.world_progress
	var was_captured := GameState.hero_captured
	GameState.world_progress = previous_progress.duplicate()
	GameState.hero_captured = false
	GameState.world_progress.erase("dungeon_capture")
	GameState.world_progress["current_scene"] = destination
	if return_position == null:
		GameState.world_progress.erase("return_position")
	else:
		GameState.world_progress["return_position"] = return_position
	if save_game():
		return true
	GameState.world_progress = previous_progress
	GameState.hero_captured = was_captured
	return false

# Save the milestone, the Continue location, and any reward together.
# A failed write leaves the original interaction and inventory unchanged.
func save_world_milestone(event_id: String, at: Variant = null, reward_id := "", reward_amount := 0) -> bool:
	var previous_progress := GameState.world_progress
	var events: Array = previous_progress.completed_events.duplicate()
	if event_id in events:
		return true
	events.append(event_id)
	GameState.world_progress = previous_progress.duplicate()
	GameState.world_progress["completed_events"] = events
	if at is Vector2:
		GameState.world_progress["return_position"] = [at.x, at.y]
	var previous_items := InventoryManager.items
	if not reward_id.is_empty() and reward_amount > 0:
		InventoryManager.items = previous_items.duplicate()
		InventoryManager.add_item(reward_id, reward_amount)
	if save_game():
		return true
	GameState.world_progress = previous_progress
	InventoryManager.items = previous_items
	return false

func save_game() -> bool:
	if _update_depth > 0:
		return true # The enclosing synchronous update will save once.
	return _write_checkpoint(true)

func save_new_game() -> bool:
	# Do not delete either copy or rotate the previous campaign into the
	# backup until the fresh checkpoint has replaced the primary.
	if not _write_checkpoint(false):
		return false
	recovered_backup = false
	for path in [BACKUP_PATH, BACKUP_STAGE]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			push_warning("Couldn't remove the old backup file after creating the new save.")
	return true

func _write_checkpoint(rotate_backup: bool) -> bool:
	var data := {
		"party": GameState.party,
		"party_gold": GameState.party_gold,
		"party_experience": GameState.party_experience,
		"player_stats": GameState.player_stats,
		"companions": GameState.companions,
		"inventory": InventoryManager.items,
		"corruption_level": GameState.corruption_level,
		"corruption_stage": GameState.corruption_stage,
		"corruption_days_remaining": GameState.corruption_days_remaining,
		"hero_captured": GameState.hero_captured,
		"consecutive_companion_defeats": GameState.consecutive_companion_defeats,
		"companionless_defeats": GameState.companionless_defeats,
		"escape_defeats": GameState.escape_defeats,
		"world_progress": GameState.world_progress,
		"game_minute": TimeManager.get_game_minute(),
		"character_states": _capture_character_states()
	}
	var payload := JSON.stringify(data)
	var file := FileAccess.open(SAVE_STAGE, FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't open the staged save. The previous save was left untouched.")
		return false
	file.store_string(payload)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or FileAccess.get_file_as_string(SAVE_STAGE) != payload or _read_save(SAVE_STAGE).is_empty():
		push_warning("Couldn't finish the staged save. The previous save was left untouched.")
		return false

	# Rotate only a usable primary. If recovery just loaded the backup, do
	# not replace that good backup with the damaged primary.
	if rotate_backup and not _read_save(SAVE_PATH).is_empty():
		if DirAccess.copy_absolute(SAVE_PATH, BACKUP_STAGE) != OK or DirAccess.rename_absolute(BACKUP_STAGE, BACKUP_PATH) != OK:
			push_warning("Couldn't update the backup. The previous save was left untouched.")
			return false
	# All files are siblings. Replace the primary in one operation; never
	# unlink it first or read the staging files during Continue.
	if DirAccess.rename_absolute(SAVE_STAGE, SAVE_PATH) != OK:
		push_warning("Couldn't replace the save. The previous save was left untouched.")
		return false
	_session_active = true
	return true

func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var contents := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(contents) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var party: Variant = data.get("party")
	if not _is_string_array(party) or "Aria" not in party or not (data.has("player_stats") or data.has("world_progress")):
		return {}
	for key in ["player_stats", "companions", "inventory", "world_progress", "character_states"]:
		if data.has(key) and not data[key] is Dictionary:
			return {}
	for key in ["party_gold", "party_experience", "corruption_level", "corruption_stage", "corruption_days_remaining", "consecutive_companion_defeats", "companionless_defeats", "escape_defeats", "game_minute"]:
		if data.has(key) and not _is_number(data[key]):
			return {}
	# Older saves can omit these fields, but present values must be usable by
	# the field menu, inventory, and combat before Continue accepts the file.
	var player_stats: Dictionary = data.get("player_stats", {})
	for key in GameState.STARTING_PLAYER_STATS:
		if player_stats.has(key) and not _is_number(player_stats[key]):
			return {}
	for count in data.get("inventory", {}).values():
		if not _is_number(count) or count < 0 or (count is float and count != floorf(count)):
			return {}
	var progress: Dictionary = data.get("world_progress", {})
	for key in ["visited_areas", "opened_chests", "completed_events"]:
		if progress.has(key) and not _is_string_array(progress[key]):
			return {}
	if progress.has("current_scene") and not progress["current_scene"] is String:
		return {}
	for member in data.get("companions", {}).values():
		if not member is Dictionary:
			return {}
	for character in data.get("character_states", {}).values():
		if not character is Dictionary:
			return {}
		for key in ["hp", "mp", "level", "experience", "skill_points", "max_hp", "max_mp", "attack", "defense", "magic", "speed", "corruption_stage"]:
			if character.has(key) and not _is_number(character[key]):
				return {}
	return data

func _is_number(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value))

func _is_string_array(value: Variant) -> bool:
	if not value is Array:
		return false
	for element in value:
		if not element is String:
			return false
	return true

func load_game() -> bool:
	recovered_backup = false
	var data := _read_save(SAVE_PATH)
	if data.is_empty():
		data = _read_save(BACKUP_PATH)
		if data.is_empty():
			return false
		recovered_backup = true
	GameState.party.assign(data.get("party", ["Aria"]))
	GameState.party_gold = int(data.get("party_gold", 0))
	GameState.party_experience = int(data.get("party_experience", 0))
	GameState.player_stats = data.get("player_stats", GameState.STARTING_PLAYER_STATS.duplicate(true))
	GameState.companions = GameState.COMPANION_DEFAULTS.duplicate(true)
	var saved_companions: Dictionary = data.get("companions", {})
	for member_name in saved_companions:
		var member: Dictionary = GameState.companions.get(member_name, {})
		member.merge(saved_companions[member_name], true)
		GameState.companions[member_name] = member
	for member_name in GameState.party:
		if GameState.companions.has(member_name):
			GameState.companions[member_name]["recruited"] = true
	InventoryManager.items = data.get("inventory", {})
	GameState.corruption_level = int(data.get("corruption_level", 0))
	GameState.corruption_stage = int(data.get("corruption_stage", 0))
	GameState.corruption_days_remaining = int(data.get("corruption_days_remaining", 7))
	GameState.hero_captured = bool(data.get("hero_captured", false))
	GameState.consecutive_companion_defeats = int(data.get("consecutive_companion_defeats", 0))
	GameState.companionless_defeats = int(data.get("companionless_defeats", 0))
	GameState.escape_defeats = int(data.get("escape_defeats", 0))
	GameState.world_progress = {"current_scene": "", "visited_areas": [], "opened_chests": [], "completed_events": []}
	GameState.world_progress.merge(data.get("world_progress", {}), true)
	GameState.reset_party_member_data()
	var states: Dictionary = data.get("character_states", {}).duplicate(true)
	# Earlier saves kept Aria's progression only in player_stats.
	var aria: Dictionary = data.get("player_stats", {}).duplicate()
	aria.merge(states.get("Aria", {}), true)
	states["Aria"] = aria
	_restore_character_states(states)
	TimeManager.restore_game_minute(int(data.get("game_minute", 360)))
	_session_active = true
	return true

func _capture_character_states() -> Dictionary:
	var states := {}
	for character_name in GameState.party:
		var char_data := GameState.get_party_member(character_name)
		if char_data != null:
			states[character_name] = {
				"hp": char_data.hp,
				"mp": char_data.mp,
				"level": char_data.level,
				"experience": char_data.experience,
				"skill_points": char_data.skill_points,
				"max_hp": char_data.max_hp,
				"max_mp": char_data.max_mp,
				"attack": char_data.attack,
				"defense": char_data.defense,
				"magic": char_data.magic,
				"speed": char_data.speed,
				"corruption_stage": char_data.corruption_stage,
				"captured": char_data.captured
			}
	return states

func _restore_character_states(states: Dictionary) -> void:
	for character_name in states:
		var char_data := GameState.get_party_member(character_name)
		if char_data != null:
			var state: Dictionary = states[character_name]
			char_data.hp = state.get("hp", char_data.hp)
			char_data.mp = int(state.get("mp", char_data.mp))
			char_data.level = int(state.get("level", char_data.level))
			char_data.experience = int(state.get("experience", char_data.experience))
			char_data.skill_points = int(state.get("skill_points", char_data.skill_points))
			char_data.max_hp = int(state.get("max_hp", char_data.max_hp))
			char_data.max_mp = int(state.get("max_mp", char_data.max_mp))
			char_data.attack = int(state.get("attack", char_data.attack))
			char_data.defense = int(state.get("defense", char_data.defense))
			char_data.magic = int(state.get("magic", char_data.magic))
			char_data.speed = int(state.get("speed", char_data.speed))
			char_data.corruption_stage = state.get("corruption_stage", 0)
			char_data.captured = state.get("captured", false)

func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)

func delete_save() -> bool:
	_session_active = false
	recovered_backup = false
	for path in [SAVE_STAGE, BACKUP_STAGE, BACKUP_PATH, SAVE_PATH]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			return false
	return true
