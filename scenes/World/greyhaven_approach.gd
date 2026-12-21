extends Node2D

const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const OUTSKIRTS := "res://scenes/World/WorldMap.tscn"
const OUTSKIRTS_ARRIVAL := Vector2(1000, 175)
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const ENCOUNTER := preload("res://scenes/World/battle_encounter.gd")
const SCOUT := "greyhaven_approach_scout"
const SCOUT_CLEARED := "encounter_" + SCOUT
const ROAD_CHECKED := "greyhaven_north_checkpoint_checked"
const CHECKPOINT_ARRIVAL := Vector2(720, 355)

@onready var objective: Label = $HUD/Objective

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "GreyhavenApproach" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("GreyhavenApproach")
	_restore_arrival()
	# Keep the checkpoint lanterns and the nearby Scout clear of the HUD.
	var camera := $Gameplay/Player/Camera2D as Camera2D
	camera.position.y = -72.0
	camera.reset_smoothing()
	camera.force_update_scroll()
	var pending: Variant = GameState.world_progress.get("pending_encounter")
	# Continue resumes before a fight that was quit partway through.
	if pending is Dictionary and pending.get("id") == SCOUT:
		GameState.world_progress.erase("pending_encounter")
	_add_waypoint("NorthCheckpoint", "checkpoint", Vector2(720, 290))
	_add_waypoint("BackToOutskirts", "south_road", Vector2(720, 814))
	_spawn_scout_if_needed()
	_update_objective()

func _restore_arrival() -> void:
	var position_data: Variant = GameState.world_progress.get("return_position", [])
	if position_data is Array and position_data.size() == 2:
		var x: Variant = position_data[0]
		var y: Variant = position_data[1]
		if (x is int or x is float) and (y is int or y is float):
			var at := Vector2(float(x), float(y))
			# Valid checkpoints are inside the road, clear of the side walls.
			if Rect2(634, 271, 172, 589).has_point(at):
				$Gameplay/Player.position = at

func _spawn_scout_if_needed() -> void:
	if $Gameplay.has_node("Encounter_" + SCOUT):
		return
	if ROAD_CHECKED not in GameState.world_progress.completed_events or SCOUT_CLEARED in GameState.world_progress.completed_events:
		return
	var scout := ENCOUNTER.new()
	scout.name = "Encounter_" + SCOUT
	scout.encounter_id = SCOUT
	scout.position = Vector2(753, 510)
	$Gameplay.add_child(scout)

func _add_waypoint(node_name: String, id: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.waypoint = id
	point.position = at
	point.inspected.connect(_on_inspected)
	$Gameplay.add_child(point)

func _on_inspected(id: String) -> void:
	if id == "checkpoint":
		if SCOUT_CLEARED in GameState.world_progress.completed_events:
			if get_tree().change_scene_to_file(GATEHOUSE) == OK:
				GameState.world_progress.erase("return_position")
			return
		GameState.world_progress["return_position"] = [CHECKPOINT_ARRIVAL.x, CHECKPOINT_ARRIVAL.y]
		if ROAD_CHECKED in GameState.world_progress.completed_events:
			SaveManager.save_game()
		else:
			GameState.record_completed_event(ROAD_CHECKED)
		_spawn_scout_if_needed()
		_update_objective()
	elif id == "south_road" and get_tree().change_scene_to_file(OUTSKIRTS) == OK:
		GameState.world_progress["return_position"] = [OUTSKIRTS_ARRIVAL.x, OUTSKIRTS_ARRIVAL.y]

func _update_objective() -> void:
	if SCOUT_CLEARED in GameState.world_progress.completed_events:
		objective.text = "Scout defeated. Return to the north barricade and press Z to enter Greyhaven."
	elif ROAD_CHECKED in GameState.world_progress.completed_events:
		objective.text = "Road blocked. Follow the violet tracks south and press Z."
	else:
		objective.text = "Head north. Press Z between the lanterns."
