extends RefCounted

const RESCUED := "goblin_caves_captives_rescued"
const RESPAWN_MINUTES := 4 * 24 * 60
const KEY := "goblin_cave_patrol_respawn_at"

static func rescued() -> bool:
	return RESCUED in GameState.world_progress.completed_events

static func is_regular_patrol(id: String) -> bool:
	for rank in ["lookout", "skirmisher", "guard"]:
		var prefix := "goblin_caves_%s_" % rank
		if id.begins_with(prefix):
			var n := id.trim_prefix(prefix)
			return n.length() == 2 and n.is_valid_int() and int(n) in range(1, 8)
	return false

static func patrol_deadlines() -> Dictionary:
	var existing: Variant = GameState.world_progress.get(KEY)
	if not existing is Dictionary:
		existing = {}
		GameState.world_progress[KEY] = existing
	return existing

static func record_defeat(id: String) -> void:
	if not rescued() and is_regular_patrol(id):
		patrol_deadlines()[id] = TimeManager.get_game_minute() + RESPAWN_MINUTES
