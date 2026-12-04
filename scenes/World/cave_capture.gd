extends Node

const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const START := Vector2(943, 261)
const HATCH := Vector2(1066, 266)
const ESCAPE_SECONDS := 20.0
const CUTS_REQUIRED := 3

var _cave: Node
var _player: Node2D
var _capture: Dictionary
var _ropes: Line2D
var _saved_after := 0.0
var _displayed_seconds := -1
var _notice := ""
var _leaving := false

func begin(cave: Node, capture: Dictionary) -> void:
	_cave = cave
	_capture = capture
	_player = cave.get_node("Gameplay/Player")
	_player.position = START
	_ropes = Line2D.new()
	_ropes.width = 2
	_ropes.default_color = Color(0.67, 0.53, 0.36)
	_ropes.z_index = 1
	_ropes.points = PackedVector2Array([Vector2(-13, -30), Vector2(10, -28), Vector2(12, -24), Vector2(-11, -23)])
	_player.add_child(_ropes)
	_player.set_world_text_open(int(_capture.get("rope_cuts", 0)) < CUTS_REQUIRED)
	if not _capture.has("escape_remaining"):
		_capture["escape_remaining"] = ESCAPE_SECONDS
	var point := WAYPOINT.new()
	point.name = "EscapeHatch"
	point.position = HATCH
	point.inspected.connect(_escape)
	_cave.get_node("Gameplay").add_child(point)
	_cave.get_node("HoldingRoom/HatchArt").show()
	_cave.get_node("HUD/Backdrop").offset_bottom = 242
	_cave.get_node("HUD/Rescue").visible = true
	_refresh()

func _process(delta: float) -> void:
	if _cave == null or _leaving or get_tree().current_scene != _cave:
		return
	_capture["escape_remaining"] = float(_capture["escape_remaining"]) - delta
	if float(_capture["escape_remaining"]) <= 0:
		_restart()
	elif ceili(float(_capture["escape_remaining"])) != _displayed_seconds:
		_refresh()
	_saved_after += delta
	if _saved_after >= 5.0:
		_saved_after = 0.0
		SaveManager.save_game()

func _input(event: InputEvent) -> void:
	if _cave == null or _leaving or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_X:
		get_viewport().set_input_as_handled()
	if event.physical_keycode == KEY_Z and int(_capture.get("rope_cuts", 0)) < CUTS_REQUIRED:
		get_viewport().set_input_as_handled()
		_capture["rope_cuts"] = int(_capture.get("rope_cuts", 0)) + 1
		_notice = ""
		if int(_capture["rope_cuts"]) == CUTS_REQUIRED:
			_player.set_world_text_open(false)
		SaveManager.save_game()
		_refresh()

func _refresh() -> void:
	var knots := int(_capture.get("rope_cuts", 0))
	_ropes.visible = knots < CUTS_REQUIRED
	_displayed_seconds = ceili(float(_capture["escape_remaining"]))
	var action := "Press Z to loosen the ropes (%d/3)." % knots
	if knots >= CUTS_REQUIRED:
		action = "You're free. Move east and press Z at the way out."
	_cave.get_node("HUD/Controls").text = "ARROWS Move     Z Interact"
	_cave.get_node("HUD/Objective").text = action
	_cave.get_node("HUD/Rescue").text = "%sGoblins return in %ds." % [_notice, _displayed_seconds]

func _restart() -> void:
	_capture["escape_remaining"] = ESCAPE_SECONDS
	_capture["rope_cuts"] = 0
	_notice = "The guards caught you. Try again. "
	_player.position = START
	_player.set_world_text_open(true)
	_saved_after = 0.0
	SaveManager.save_game()
	_refresh()

func _escape(_key: String) -> void:
	if _leaving or int(_capture.get("rope_cuts", 0)) < CUTS_REQUIRED or float(_capture["escape_remaining"]) <= 0.0:
		return
	var world := get_tree()
	if world.reload_current_scene() != OK:
		return
	_leaving = true
	GameState.hero_captured = false
	GameState.world_progress.erase("dungeon_capture")
	GameState.world_progress["return_position"] = _capture.get("position", [])
