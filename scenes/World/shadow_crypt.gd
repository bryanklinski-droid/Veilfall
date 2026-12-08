extends Node2D

const CAPTAIN := "shadow_crypt_captain"
const CAPTAIN_CLEARED := "encounter_" + CAPTAIN
const ORDERS := "shadow_crypt_orders_read"
const ORDERS_CHECKPOINT := Vector2(720, 357)
const ENCOUNTER := preload("res://scenes/World/battle_encounter.gd")
const TUTORIAL := preload("res://scenes/World/dungeon_tutorial.gd")
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const WEST := "shadow_crypt_west_ward"
const EAST := "shadow_crypt_east_ward"
const OPEN := "shadow_crypt_gate_open"
const WEST_CHECKPOINT := Vector2(478, 588)
const EAST_CHECKPOINT := Vector2(962, 588)
const GATE_CHECKPOINT := Vector2(720, 486)

@onready var objective: Label = $HUD/Objective
@onready var progress: Label = $HUD/WardProgress

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "shadow_crypt" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("shadow_crypt")
	var pending: Variant = GameState.world_progress.get("pending_encounter")
	if pending is Dictionary and pending.get("id") == CAPTAIN:
		GameState.world_progress.erase("pending_encounter")
	var saved: Variant = GameState.world_progress.get("return_position", [])
	var player := $Gameplay/Player as CharacterBody2D
	var entrance := player.position
	for point in [WEST_CHECKPOINT, EAST_CHECKPOINT, GATE_CHECKPOINT]:
		if saved == [point.x, point.y]:
			player.position = point
			break
	if OPEN in GameState.world_progress.completed_events and saved is Array and saved.size() == 2:
		if (saved[0] is int or saved[0] is float) and (saved[1] is int or saved[1] is float):
			var at := Vector2(float(saved[0]), float(saved[1]))
			if Rect2(635, 247, 170, 187).has_point(at):
				player.position = at
	if player.position != entrance:
		# A restored checkpoint should be in frame before normal tracking resumes.
		var camera := player.get_node("Camera2D") as Camera2D
		camera.reset_smoothing()
		camera.force_update_scroll()
	_add_point("WestWard", WEST, Vector2(478, 531))
	_add_point("EastWard", EAST, Vector2(962, 531))
	if OPEN not in GameState.world_progress.completed_events:
		_add_point("NorthSeal", OPEN, Vector2(720, 422))
	_add_point("BackToForest", "return", Vector2(720, 867))
	TUTORIAL.show_if_unseen(self, $Gameplay/Player)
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
			elif OPEN not in events:
				# A quiet ward is read-only. Refresh the directions so a retry hint
				# from a different spot is not mistaken for an instruction here.
				_show_ward_objective(events)
		OPEN:
			if OPEN not in events:
				if WEST in events and EAST in events:
					_mark(OPEN, GATE_CHECKPOINT)
				else:
					_show_ward_objective(events, true)
		ORDERS:
			if CAPTAIN_CLEARED in events and ORDERS not in events:
				_mark(ORDERS, ORDERS_CHECKPOINT)
		"return":
			if get_tree().change_scene_to_file(FOREST) == OK:
				GameState.world_progress["return_position"] = [720.0, 462.0]

func _mark(key: String, at: Vector2) -> void:
	if not SaveManager.save_world_milestone(key, at):
		objective.text = "Checkpoint not saved.\nPress Z here to retry."
		return
	_refresh()

func _refresh() -> void:
	var events: Array = GameState.world_progress.completed_events
	$WestGlow.visible = WEST not in events
	$EastGlow.visible = EAST not in events
	$Gate.visible = OPEN not in events
	progress.visible = OPEN not in events
	progress.text = "Wards quiet: %d / 2" % (int(WEST in events) + int(EAST in events))
	$HUD/Backdrop.offset_bottom = 194 if progress.visible else 174
	$Bounds/Seal.set_deferred("disabled", OPEN in events)
	if OPEN in events:
		var seal := $Gameplay.get_node_or_null("NorthSeal")
		if seal != null:
			seal.remove_from_group("interactable")
			seal.queue_free()
	if ORDERS in events:
		objective.text = "Stronghold clue found. Exit south.\nEnd of the current story."
	elif CAPTAIN_CLEARED in events:
		if not $Gameplay.has_node("CaptainOrders"):
			_add_point("CaptainOrders", ORDERS, Vector2(720, 305))
		objective.text = "Go north to the banner.\nPress Z to read Vane’s orders."
	elif OPEN in events:
		if not $Gameplay.has_node("Encounter_" + CAPTAIN):
			var captain := ENCOUNTER.new()
			captain.name = "Encounter_" + CAPTAIN
			captain.encounter_id = CAPTAIN
			captain.enemy_path = "res://data/characters/crypt_captain.tres"
			captain.capture_on_defeat = true
			captain.position = Vector2(772, 328)
			$Gameplay.add_child(captain)
		objective.text = "Seal lifted. Press Z to challenge\nAldric Vane, the Crimson Captain."
	else:
		_show_ward_objective(events)

func _show_ward_objective(events: Array, at_seal := false) -> void:
	var locked := "Seal still locked.\n" if at_seal else ""
	if WEST in events and EAST in events:
		objective.text = "Both wards are quiet.\nPress Z at the north seal."
	elif WEST in events:
		objective.text = (locked if at_seal else "West ward quiet.\n") + "Press Z at the east ward."
	elif EAST in events:
		objective.text = (locked if at_seal else "East ward quiet.\n") + "Press Z at the west ward."
	else:
		objective.text = locked + "Press Z at both side wards." if at_seal else "Press Z at both side wards.\nThen return to the north seal."
