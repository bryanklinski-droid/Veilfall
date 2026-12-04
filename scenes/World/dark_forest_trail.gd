extends Node2D

const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const GATEHOUSE_ARRIVAL := Vector2(720, 575)
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const TRACE := "dark_forest_trace_found"
const TRACE_REPORTED := "dark_forest_trace_reported"
const CHECKPOINT := Vector2(720, 427)

@onready var objective: Label = $HUD/Objective

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "dark_forest" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("dark_forest")
	if GameState.world_progress.get("return_position", []) == [CHECKPOINT.x, CHECKPOINT.y]:
		$Gameplay/Player.position = CHECKPOINT
	_add_waypoint("OldTrailStone", "trace", Vector2(743, 377))
	_add_waypoint("BackToGatehouse", "return", Vector2(720, 814))
	_update_objective()

func _add_waypoint(node_name: String, key: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.waypoint = key
	point.position = at
	point.inspected.connect(_on_inspected)
	$Gameplay.add_child(point)

func _on_inspected(key: String) -> void:
	if key == "trace" and TRACE not in GameState.world_progress.completed_events:
		GameState.world_progress["return_position"] = [CHECKPOINT.x, CHECKPOINT.y]
		GameState.record_completed_event(TRACE)
		_update_objective()
	elif key == "return" and get_tree().change_scene_to_file(GATEHOUSE) == OK:
		GameState.world_progress["return_position"] = [GATEHOUSE_ARRIVAL.x, GATEHOUSE_ARRIVAL.y]

func _update_objective() -> void:
	if TRACE_REPORTED in GameState.world_progress.completed_events:
		objective.text = "Trail surveyed. Press Z at the south end to return to Greyhaven."
	elif TRACE in GameState.world_progress.completed_events:
		objective.text = "The violet veins match the chapel. Return south and report to Blake."
	else:
		objective.text = "Follow the trail north. Press Z at the violet trail stone."
