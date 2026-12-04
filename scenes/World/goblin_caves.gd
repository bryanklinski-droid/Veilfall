extends Node2D

const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const LOOKOUTS := "goblin_caves_lookouts"
const PATROL := "goblin_caves_patrol"
const GUARD := "goblin_caves_guard"
const CLEARED := "encounter_" + GUARD
const LEDGER := "goblin_caves_ledger_recovered"
const CHAPTER_COMPLETE := "greyhaven_chapter_one_complete"
const LEDGER_CHECKPOINT := Vector2(720, 438)
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const ENCOUNTER := preload("res://scenes/World/battle_encounter.gd")
const TUTORIAL := preload("res://scenes/World/dungeon_tutorial.gd")
const LOOKOUT := "res://data/characters/cave_lookout.tres"
const SKIRMISHER := "res://data/characters/cave_skirmisher.tres"
const LEADER := "res://data/characters/cave_guard.tres"

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "goblin_caves" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("goblin_caves")
	var events: Array = GameState.world_progress.completed_events
	# A cleared guard on an older save already satisfied the entire cave.
	var guard_cleared := CLEARED in events
	var patrol_cleared := guard_cleared or "encounter_" + PATROL in events
	var lookouts_cleared := patrol_cleared or "encounter_" + LOOKOUTS in events
	_restore_arrival(lookouts_cleared, patrol_cleared, guard_cleared)
	var pending: Variant = GameState.world_progress.get("pending_encounter")
	if pending is Dictionary and pending.get("id") in [LOOKOUTS, PATROL, GUARD]:
		GameState.world_progress.erase("pending_encounter")

	_set_barrier($Bounds/LookoutGate, $LookoutGateArt, lookouts_cleared)
	_set_barrier($Bounds/PatrolGate, $PatrolGateArt, patrol_cleared)
	_set_barrier($Bounds/GuardGate, $GuardGateArt, guard_cleared)
	var exit := WAYPOINT.new()
	exit.name = "BackToForest"
	exit.position = Vector2(720, 814)
	exit.inspected.connect(_return_to_forest)
	$Gameplay.add_child(exit)

	if not lookouts_cleared:
		_add_group(LOOKOUTS, "Entrance Lookouts", Vector2(752, 695), [LOOKOUT, LOOKOUT, LOOKOUT])
		$HUD/Objective.text = "Press Z near the lookouts to clear the entrance."
	elif not patrol_cleared:
		_add_group(PATROL, "Cave Patrol", Vector2(752, 590), [SKIRMISHER, SKIRMISHER])
		$HUD/Objective.text = "Head deeper and press Z to fight the goblin patrol."
	elif not guard_cleared:
		_add_group(GUARD, "Inner Guard", Vector2(752, 472), [LEADER, SKIRMISHER])
		$HUD/Objective.text = "Press Z near the inner guard to reach the violet stone."
	else:
		var cache := WAYPOINT.new()
		cache.name = "LedgerCache"
		cache.position = Vector2(749, 384)
		cache.inspected.connect(_inspect_cache)
		$Gameplay.add_child(cache)
		_update_ledger_objective()
	TUTORIAL.show_if_unseen(self, $Gameplay/Player)

func _restore_arrival(lookouts_cleared: bool, patrol_cleared: bool, guard_cleared: bool) -> void:
	var saved: Variant = GameState.world_progress.get("return_position", [])
	if not saved is Array or saved.size() != 2:
		return
	if not (saved[0] is float or saved[0] is int) or not (saved[1] is float or saved[1] is int):
		return
	var at := Vector2(float(saved[0]), float(saved[1]))
	if not Rect2(634, 374, 172, 486).has_point(at):
		return
	# Older saves can point at the original guard, behind the new gates.
	var first_safe_y := 685.0 if not lookouts_cleared else (583.0 if not patrol_cleared else (471.0 if not guard_cleared else 374.0))
	if at.y >= first_safe_y:
		$Gameplay/Player.position = at

func _set_barrier(shape: CollisionShape2D, art: CanvasItem, cleared: bool) -> void:
	shape.set_deferred("disabled", cleared)
	art.visible = not cleared

func _add_group(id: String, title: String, at: Vector2, enemy_paths: Array[String]) -> void:
	var group := ENCOUNTER.new()
	group.name = "Encounter_" + id
	group.encounter_id = id
	group.encounter_name = title
	group.enemy_path = enemy_paths[0]
	group.enemy_paths = enemy_paths
	group.capture_on_defeat = true
	group.position = at
	$Gameplay.add_child(group)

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
