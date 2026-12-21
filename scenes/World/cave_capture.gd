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
var _retry_notice := false
var _save_retry := false
var _controls: Label
var _objective: Label
var _countdown: Label
var _leaving := false

func begin(cave: Node, capture: Dictionary) -> void:
	_cave = cave
	_capture = capture
	_player = cave.get_node("Gameplay/Player")
	_place_player_at_start()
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
	# Reuse the cave HUD, keeping directions and the deadline on distinct lines.
	var hud := _cave.get_node("HUD")
	hud.get_node("Backdrop").offset_bottom = 119
	var title := hud.get_node("AreaName") as Label
	title.add_theme_font_size_override("font_size", 18)
	title.offset_top = 23
	title.offset_right = 200
	_controls = hud.get_node("Controls")
	_controls.offset_top = 48
	_controls.add_theme_font_size_override("font_size", 13)
	_objective = hud.get_node("Objective")
	_objective.offset_top = 70
	_objective.add_theme_font_size_override("font_size", 15)
	_countdown = hud.get_node("Rescue")
	_countdown.offset_left = 204
	_countdown.offset_top = 23
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_countdown.add_theme_font_size_override("font_size", 15)
	_countdown.show()
	_refresh()

func _place_player_at_start() -> void:
	_player.position = START
	# A capture or retry is a teleport, not normal camera tracking.
	var camera := _player.get_node("Camera2D") as Camera2D
	# Leave room above Aria and the hatch for the escape HUD on short windows.
	camera.offset.y = -50
	camera.reset_smoothing()
	camera.force_update_scroll()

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
		_retry_notice = false
		if int(_capture["rope_cuts"]) == CUTS_REQUIRED:
			_player.set_world_text_open(false)
		SaveManager.save_game()
		_refresh()

func _refresh() -> void:
	var knots := int(_capture.get("rope_cuts", 0))
	_ropes.visible = knots < CUTS_REQUIRED
	_displayed_seconds = ceili(float(_capture["escape_remaining"]))
	if knots < CUTS_REQUIRED:
		_controls.text = "Z  Loosen ropes"
		_objective.text = "Knots loosened: %d / %d" % [knots, CUTS_REQUIRED]
		if _retry_notice:
			_objective.text = "The goblins caught you. Try again.\n" + _objective.text
	else:
		_controls.text = "ARROWS  Move"
		_objective.text = "Go right to the floor hatch.\nPress Z beside it to escape."
		if _save_retry:
			_objective.text = "Escape not saved.\nPress Z at the hatch to retry."
	_countdown.text = "Goblins return in %ds" % _displayed_seconds
	var countdown_color := Color(1.0, 0.68, 0.57) if _displayed_seconds <= 5 else Color(1.0, 0.85, 0.62)
	_countdown.add_theme_color_override("font_color", countdown_color)

func _restart() -> void:
	_capture["escape_remaining"] = ESCAPE_SECONDS
	_capture["rope_cuts"] = 0
	_retry_notice = true
	_save_retry = false
	_place_player_at_start()
	_player.set_world_text_open(true)
	_saved_after = 0.0
	SaveManager.save_game()
	_refresh()

func _escape(_key: String) -> void:
	if _leaving or int(_capture.get("rope_cuts", 0)) < CUTS_REQUIRED or float(_capture["escape_remaining"]) <= 0.0:
		return
	if not SaveManager.save_dungeon_escape(_cave.scene_file_path, _capture.get("position", [])):
		_save_retry = true
		_refresh()
		return
	_leaving = true
	get_tree().reload_current_scene()
