extends Node2D

const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const WEST := "shadow_crypt_west_ward"
const EAST := "shadow_crypt_east_ward"
const OPEN := "shadow_crypt_gate_open"
const WEST_CHECKPOINT := Vector2(478, 588)
const EAST_CHECKPOINT := Vector2(962, 588)
const GATE_CHECKPOINT := Vector2(720, 486)

@onready var objective: Label = $HUD/Objective

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "shadow_crypt" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("shadow_crypt")
	var saved: Variant = GameState.world_progress.get("return_position", [])
	for point in [WEST_CHECKPOINT, EAST_CHECKPOINT, GATE_CHECKPOINT]:
		if saved == [point.x, point.y]:
			$Gameplay/Player.position = point
			break
	_add_point("WestWard", WEST, Vector2(478, 531))
	_add_point("EastWard", EAST, Vector2(962, 531))
	_add_point("NorthSeal", OPEN, Vector2(720, 422))
	_add_point("BackToForest", "return", Vector2(720, 867))
	_refresh()

func _add_point(node_name: String, key: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.waypoint = key
	point.position = at
	point.inspected.connect(_inspect)
	$Gameplay.add_child(point)

func _inspect(key: String) -> void:
	var events: Array = GameState.world_progress.completed_events
	match key:
		WEST, EAST:
			if key not in events:
				_mark(key, WEST_CHECKPOINT if key == WEST else EAST_CHECKPOINT)
		OPEN:
			if WEST in events and EAST in events and OPEN not in events:
				_mark(OPEN, GATE_CHECKPOINT)
		"return":
			if get_tree().change_scene_to_file(FOREST) == OK:
				GameState.world_progress["return_position"] = [720.0, 462.0]

func _mark(key: String, at: Vector2) -> void:
	GameState.world_progress["return_position"] = [at.x, at.y]
	GameState.record_completed_event(key)
	_refresh()

func _refresh() -> void:
	var events: Array = GameState.world_progress.completed_events
	$WestGlow.visible = WEST not in events
	$EastGlow.visible = EAST not in events
	$Gate.visible = OPEN not in events
	$Bounds/Seal.set_deferred("disabled", OPEN in events)
	if OPEN in events:
		objective.text = "Seal lifted. The Crimson Captain's banner marks the chamber."
	elif WEST in events and EAST in events:
		objective.text = "Both wards are quiet. Press Z at the north seal."
	elif WEST in events:
		objective.text = "West ward quiet. Press Z at the east ward."
	elif EAST in events:
		objective.text = "East ward quiet. Press Z at the west ward."
	else:
		objective.text = "Press Z at the east and west wards to unseal the north chamber."
