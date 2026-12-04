extends Node2D

const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const GUARD := "goblin_caves_guard"
const CLEARED := "encounter_" + GUARD
const LEDGER := "goblin_caves_ledger_recovered"
const CHAPTER_COMPLETE := "greyhaven_chapter_one_complete"
const LEDGER_CHECKPOINT := Vector2(720, 438)
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const ENCOUNTER := preload("res://scenes/World/battle_encounter.gd")

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "goblin_caves" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("goblin_caves")
	var saved: Variant = GameState.world_progress.get("return_position", [])
	if saved is Array and saved.size() == 2 and (saved[0] is float or saved[0] is int) and (saved[1] is float or saved[1] is int):
		var at := Vector2(float(saved[0]), float(saved[1]))
		if Rect2(634, 374, 172, 486).has_point(at):
			$Gameplay/Player.position = at
	var pending: Variant = GameState.world_progress.get("pending_encounter")
	if pending is Dictionary and pending.get("id") == GUARD:
		GameState.world_progress.erase("pending_encounter")
	var exit := WAYPOINT.new()
	exit.name = "BackToForest"
	exit.position = Vector2(720, 814)
	exit.inspected.connect(_return_to_forest)
	$Gameplay.add_child(exit)
	if CLEARED not in GameState.world_progress.completed_events:
		var guard := ENCOUNTER.new()
		guard.name = "Encounter_" + GUARD
		guard.encounter_id = GUARD
		guard.enemy_path = "res://data/characters/cave_guard.tres"
		guard.position = Vector2(752, 472)
		$Gameplay.add_child(guard)
		$HUD/Objective.text = "Head north and press Z near the cave guard."
	else:
		var cache := WAYPOINT.new()
		cache.name = "LedgerCache"
		cache.position = Vector2(749, 384)
		cache.inspected.connect(_inspect_cache)
		$Gameplay.add_child(cache)
		_update_ledger_objective()

func _inspect_cache(_key: String) -> void:
	if CLEARED not in GameState.world_progress.completed_events or LEDGER in GameState.world_progress.completed_events:
		return
	GameState.world_progress["return_position"] = [LEDGER_CHECKPOINT.x, LEDGER_CHECKPOINT.y]
	GameState.record_completed_event(LEDGER)
	_update_ledger_objective()

func _update_ledger_objective() -> void:
	if CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		$HUD/Objective.text = "Blake has the ledger. Press Z at the south end to leave."
	elif LEDGER in GameState.world_progress.completed_events:
		$HUD/Objective.text = "Ledger recovered. Return south and report to Captain Blake."
	else:
		$HUD/Objective.text = "Guard defeated. Search the violet stone for evidence (Z)."

func _return_to_forest(_key: String) -> void:
	if get_tree().change_scene_to_file(FOREST) == OK:
		GameState.world_progress["return_position"] = [720.0, 529.0]
