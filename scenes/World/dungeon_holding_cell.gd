extends Node2D

const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const CAVES := "res://scenes/World/GoblinCaves.tscn"
const CRYPT := "res://scenes/World/ShadowCrypt.tscn"
const FOREST := "res://scenes/World/DarkForestTrail.tscn"
var capture: Dictionary

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	var saved: Variant = GameState.world_progress.get("dungeon_capture", {})
	capture = saved if saved is Dictionary else {}
	_add_point("LooseLatch", "latch", Vector2(720, 380))
	_add_point("EscapeDoor", "door", Vector2(720, 814))
	_refresh()

func _add_point(node_name: String, key: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.position = at
	point.waypoint = key
	point.inspected.connect(_inspect)
	$Gameplay.add_child(point)

func _inspect(key: String) -> void:
	if key == "latch" and not bool(capture.get("latch_open", false)):
		capture["latch_open"] = true
		GameState.world_progress["dungeon_capture"] = capture
		SaveManager.save_game()
		_refresh()
	elif key == "door" and bool(capture.get("latch_open", false)):
		var origin: String = str(capture.get("origin", FOREST))
		var destination := origin if origin in [CAVES, CRYPT] else FOREST
		if get_tree().change_scene_to_file(destination) != OK:
			return
		GameState.hero_captured = false
		GameState.world_progress.erase("dungeon_capture")
		if destination in [CAVES, CRYPT]:
			GameState.world_progress["return_position"] = capture.get("position", [])
		else:
			GameState.world_progress.erase("return_position")

func _refresh() -> void:
	$HUD/Objective.text = "Latch released. Head south and press Z at the door." if bool(capture.get("latch_open", false)) else "Captured. Search the loose latch at the north end (Z)."
