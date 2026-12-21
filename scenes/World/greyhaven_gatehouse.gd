extends Node2D

const FreyaStatus := GameState.FreyaTavernStatus
const TAVERN := "res://scenes/World/GreyhavenTavern.tscn"
const TAVERN_ARRIVAL := Vector2(720, 660)
const CAVES_CLEARED := "encounter_goblin_caves_guard"
const LEDGER := "goblin_caves_ledger_recovered"
const CHAPTER_COMPLETE := "greyhaven_chapter_one_complete"
const CRYPT_ORDERS := "shadow_crypt_orders_read"
const WATCH_SUPPLIES := 2
const REPORT_MAX_WIDTH := 620.0
const REPORT_MARGIN := 18.0
const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const FOREST_ARRIVAL := Vector2(720, 575)
const FOREST_TRACE := "dark_forest_trace_found"
const FOREST_REPORTED := "dark_forest_trace_reported"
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
	var saved: Variant = GameState.world_progress.get("return_position", [])
	for point in [SAFE_CHECKPOINT, FOREST_ARRIVAL, TAVERN_ARRIVAL]:
		if saved == [point.x, point.y]:
			player.position = point
			break
	# Frame the approach and saved arrivals below the directions panel.
	var camera := player.get_node("Camera2D") as Camera2D
	camera.position.y = -72.0
	camera.reset_smoothing()
	camera.force_update_scroll()
	_add_waypoint("WatchDoor", "report", Vector2(720, 367))
	_add_waypoint("SouthRoad", "return", Vector2(720, 814))
	_add_waypoint("EastTrail", "forest", Vector2(799, 575))
	_add_waypoint("TavernDoor", "tavern", Vector2(648, 660))
	TimeManager.day_changed.connect(_on_day_changed)
	get_viewport().size_changed.connect(_fit_report)
	_fit_report()
	_update_objective()

func _add_waypoint(node_name: String, id: String, at: Vector2) -> void:
	var point := WAYPOINT.new()
	point.name = node_name
	point.waypoint = id
	point.position = at
	point.inspected.connect(_on_inspected)
	$Gameplay.add_child(point)

func _on_inspected(id: String) -> void:
	if id == "tavern":
		if get_tree().change_scene_to_file(TAVERN) == OK:
			GameState.world_progress.erase("return_position")
	elif id == "report":
		_open_report()
	elif id == "forest":
		if REPORTED not in GameState.world_progress.completed_events:
			_open_note("Watch notice", "Check in with Captain Blake at the watch door before taking the east trail.")
		elif get_tree().change_scene_to_file(FOREST) == OK:
			GameState.world_progress.erase("return_position")
	elif id == "return" and get_tree().change_scene_to_file(APPROACH) == OK:
		GameState.world_progress["return_position"] = [APPROACH_ENTRY.x, APPROACH_ENTRY.y]

func _on_day_changed(_day: int) -> void:
	_update_objective()

func _open_report() -> void:
	var line: String
	var milestone := ""
	var supplies := 0
	if REPORTED not in GameState.world_progress.completed_events:
		line = "My watch saw the same violet marks in the Dark Forest. Take the east trail and see how far they spread."
		milestone = REPORTED
	elif FOREST_TRACE in GameState.world_progress.completed_events and FOREST_REPORTED not in GameState.world_progress.completed_events:
		line = "The same marks on the old trail stone? Then the chapel wasn't where this started. Take the east trail back into the Dark Forest. Head north to the east fork. Its lantern marks the way to Goblin Caves."
		milestone = FOREST_REPORTED
	elif CRYPT_ORDERS in GameState.world_progress.completed_events:
		line = "Vane’s orders point to a stronghold."
	elif CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		line = "Take the east trail into the Dark Forest. Its west lantern leads to the Shadow Crypt."
	elif LEDGER in GameState.world_progress.completed_events:
		line = "These shipments went to the Shadow Crypt. Take two potions. Use the east trail into the Dark Forest, then look for the west lantern."
		milestone = CHAPTER_COMPLETE
		supplies = WATCH_SUPPLIES
	elif CAVES_CLEARED in GameState.world_progress.completed_events:
		line = "Good work clearing the approach. Search the violet stone in the caves before you come back."
	elif FOREST_REPORTED in GameState.world_progress.completed_events:
		line = "I've logged both reports. In the Dark Forest, head north to the east fork for Goblin Caves."
	else:
		line = "I've logged your report. Check the Dark Forest from the east trail."
	if not milestone.is_empty() and not SaveManager.save_world_milestone(milestone, SAFE_CHECKPOINT, "small_potion", supplies):
		var failure := "Ledger not turned in." if milestone == CHAPTER_COMPLETE else "Report not filed."
		_open_note("Save failed", failure + " Close this message, then press Z at the watch door to retry.")
		return
	_update_objective()
	_open_note(BLAKE.display_name, line)

func _open_note(speaker: String, line: String) -> void:
	$HUD/Report/Lines/Speaker.text = speaker
	$HUD/Report/Lines/Body.text = line
	_fit_report()
	_set_field_hud_visible(false)
	report.show()
	player.set_world_text_open(true)

func _fit_report() -> void:
	var half_width := minf(REPORT_MAX_WIDTH, get_viewport_rect().size.x - REPORT_MARGIN * 2.0) * 0.5
	report.offset_left = -half_width
	report.offset_right = half_width
	report.offset_top = -181.0

func _set_field_hud_visible(show_hud: bool) -> void:
	for node_name in ["Backdrop", "AreaName", "Controls", "Objective"]:
		($HUD.get_node(node_name) as Control).visible = show_hud

func _input(event: InputEvent) -> void:
	if report == null or not report.visible or not event is InputEventKey:
		return
	if event.pressed and not event.echo and event.physical_keycode in [KEY_Z, KEY_X, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		report.hide()
		_set_field_hud_visible(true)
		player.set_world_text_open(false)

func _update_objective() -> void:
	if CRYPT_ORDERS in GameState.world_progress.completed_events:
		objective.text = "Stronghold clue found.\nEnd of the current story."
	elif CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		objective.text = "East trail to the Dark Forest (Z).\nThen: west lantern to Shadow Crypt."
	elif LEDGER in GameState.world_progress.completed_events:
		objective.text = "Bring the cave ledger to Captain Blake."
	elif CAVES_CLEARED in GameState.world_progress.completed_events:
		objective.text = "Search the violet stone in Goblin Caves."
	elif FOREST_REPORTED in GameState.world_progress.completed_events:
		objective.text = "East trail to the Dark Forest (Z).\nThen: east fork to Goblin Caves."
	elif FOREST_TRACE in GameState.world_progress.completed_events:
		objective.text = "Tell Captain Blake what you found in the Dark Forest."
	elif REPORTED in GameState.world_progress.completed_events:
		objective.text = "Head east to the Dark Forest.\nPress Z at the trail lantern."
	else:
		objective.text = "Report to Captain Blake.\nPress Z at the watch door."
		if not GameState.party.has("Freya") and not GameState.party.has("Elara") and GameState.freya_tavern_status() == FreyaStatus.AVAILABLE:
			objective.text = "North: report to Captain Blake (Z).\nWest lantern: tavern (Freya, optional)."
