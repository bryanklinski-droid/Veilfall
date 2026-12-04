extends Node2D

const OUTSKIRTS := "res://scenes/World/WorldMap.tscn"
const OUTSKIRTS_ARRIVAL := Vector2(1000, 175)
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const ROAD_CHECKED := "greyhaven_north_checkpoint_checked"
const CHECKPOINT_ARRIVAL := Vector2(720, 355)

@onready var objective: Label = $HUD/Objective

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "GreyhavenApproach" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("GreyhavenApproach")
	var checked: bool = ROAD_CHECKED in GameState.world_progress.completed_events
	var saved_position: Variant = GameState.world_progress.get("return_position", [])
	if checked and saved_position == [CHECKPOINT_ARRIVAL.x, CHECKPOINT_ARRIVAL.y]:
		$Gameplay/Player.position = CHECKPOINT_ARRIVAL
	_add_waypoint("NorthCheckpoint", "checkpoint", Vector2(720, 290))
	_add_waypoint("BackToOutskirts", "south_road", Vector2(720, 814))
	_update_objective()

func _add_waypoint(node_name: String, id: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.waypoint = id
	point.position = at
	point.inspected.connect(_on_inspected)
	$Gameplay.add_child(point)

func _on_inspected(id: String) -> void:
	if id == "checkpoint":
		GameState.world_progress["return_position"] = [CHECKPOINT_ARRIVAL.x, CHECKPOINT_ARRIVAL.y]
		if ROAD_CHECKED in GameState.world_progress.completed_events:
			SaveManager.save_game()
		else:
			GameState.record_completed_event(ROAD_CHECKED)
		_update_objective()
	elif id == "south_road" and get_tree().change_scene_to_file(OUTSKIRTS) == OK:
		GameState.world_progress["return_position"] = [OUTSKIRTS_ARRIVAL.x, OUTSKIRTS_ARRIVAL.y]

func _update_objective() -> void:
	if ROAD_CHECKED in GameState.world_progress.completed_events:
		objective.text = "The road is barricaded. Press Z at the south end to return to the Outskirts."
	else:
		objective.text = "Head north. Press Z between the lanterns to check the barricade."
