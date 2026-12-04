extends Node2D

const APPROACH := "res://scenes/World/GreyhavenApproach.tscn"
const APPROACH_ENTRY := Vector2(720, 355)
const SAFE_CHECKPOINT := Vector2(720, 431)
const REPORTED := "greyhaven_watch_report_filed"
const BLAKE := preload("res://data/npcs/guard_captain_blake.tres")
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")

@onready var objective: Label = $HUD/Objective
@onready var report: PanelContainer = $HUD/Report
@onready var player: CharacterBody2D = $Gameplay/Player

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "GreyhavenGatehouse" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("GreyhavenGatehouse")
	if GameState.world_progress.get("return_position", []) == [SAFE_CHECKPOINT.x, SAFE_CHECKPOINT.y]:
		player.position = SAFE_CHECKPOINT
	_add_waypoint("WatchDoor", "report", Vector2(720, 367))
	_add_waypoint("SouthRoad", "return", Vector2(720, 814))
	_update_objective()

func _add_waypoint(node_name: String, id: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.waypoint = id
	point.position = at
	point.inspected.connect(_on_inspected)
	$Gameplay.add_child(point)

func _on_inspected(id: String) -> void:
	if id == "report":
		_open_report()
	elif id == "return" and get_tree().change_scene_to_file(APPROACH) == OK:
		GameState.world_progress["return_position"] = [APPROACH_ENTRY.x, APPROACH_ENTRY.y]

func _open_report() -> void:
	$HUD/Report/Lines/Speaker.text = BLAKE.display_name
	var body: Label = $HUD/Report/Lines/Body
	if REPORTED not in GameState.world_progress.completed_events:
		body.text = "Aria, Elara. Thank you for clearing the north road. Violet threads in the chapel mortar, you say? My watch saw the same marks on the Dark Forest trail. I'll send word to the patrol."
		GameState.world_progress["return_position"] = [SAFE_CHECKPOINT.x, SAFE_CHECKPOINT.y]
		GameState.record_completed_event(REPORTED)
	else:
		body.text = "I've logged your report. The watch will keep the north road open."
	_update_objective()
	report.show()
	player.set_world_text_open(true)

func _input(event: InputEvent) -> void:
	if report == null or not report.visible or not event is InputEventKey:
		return
	if event.pressed and not event.echo and event.physical_keycode in [KEY_Z, KEY_X, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		report.hide()
		player.set_world_text_open(false)

func _update_objective() -> void:
	if REPORTED in GameState.world_progress.completed_events:
		objective.text = "Report filed. Press Z at the south end to return to the Approach."
	else:
		objective.text = "Report the chapel findings to Captain Blake. Press Z at the watch door."
