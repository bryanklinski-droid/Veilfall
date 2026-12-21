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
	# Keep Aria and both interaction points clear of the HUD in short windows.
	var camera := $Gameplay/Player/Camera2D as Camera2D
	camera.offset.y = -50
	camera.reset_smoothing()
	camera.force_update_scroll()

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
	elif key == "door":
		if not bool(capture.get("latch_open", false)):
			$HUD/Objective.text = "Exit locked. Go north and press Z at the latch."
			return
		var origin: String = str(capture.get("origin", FOREST))
		var destination := origin if origin in [CAVES, CRYPT] else FOREST
		var return_position: Variant = capture.get("position", []) if destination in [CAVES, CRYPT] else null
		if not SaveManager.save_dungeon_escape(destination, return_position):
			$HUD/Objective.text = "Escape not saved.\nPress Z at the door to retry."
			return
		get_tree().change_scene_to_file(destination)

func _refresh() -> void:
	$HUD/Objective.text = "Latch released. Go south to the lantern.\nPress Z at the lit exit." if bool(capture.get("latch_open", false)) else "Captured. Search the loose latch at the north end (Z)."
