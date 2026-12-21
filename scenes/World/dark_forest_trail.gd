extends Node2D

const CRYPT := "res://scenes/World/ShadowCrypt.tscn"
const CRYPT_FORK := Vector2(720, 462)
const CAVES := "res://scenes/World/GoblinCaves.tscn"
const CAVES_CLEARED := "encounter_goblin_caves_guard"
const LEDGER := "goblin_caves_ledger_recovered"
const CRYPT_OPEN := "shadow_crypt_gate_open"
const CRYPT_CAPTAIN_DEFEATED := "encounter_shadow_crypt_captain"
const CRYPT_ORDERS := "shadow_crypt_orders_read"
const CHAPTER_COMPLETE := "greyhaven_chapter_one_complete"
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
	var saved: Variant = GameState.world_progress.get("return_position", [])
	var player := $Gameplay/Player as CharacterBody2D
	for point in [CHECKPOINT, Vector2(720, 529), CRYPT_FORK]:
		if saved == [point.x, point.y]:
			player.position = point
			break
	# Keep trail landmarks and Aria below the compact directions panel.
	var camera := player.get_node("Camera2D") as Camera2D
	camera.position.y = -68.0
	camera.reset_smoothing()
	camera.force_update_scroll()
	if TRACE not in GameState.world_progress.completed_events:
		_add_waypoint("OldTrailStone", "trace", Vector2(743, 377))
	_add_waypoint("BackToGatehouse", "return", Vector2(720, 814))
	if TRACE_REPORTED in GameState.world_progress.completed_events:
		_add_waypoint("CaveEntrance", "caves", Vector2(795, 529))
		$CaveLantern.show()
	if CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		_add_waypoint("CryptEntrance", "crypt", Vector2(650, 462))
		$CryptLantern.show()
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
		if not SaveManager.save_world_milestone(TRACE, CHECKPOINT):
			objective.text = "Trail finding not saved.\nPress Z at the stone to retry."
			return
		# Keep the landmark art, but stop the completed interaction from
		# intercepting Z near the west lantern.
		var stone := $Gameplay/OldTrailStone
		stone.remove_from_group("interactable")
		stone.queue_free()
		_update_objective()
	elif key == "caves" and TRACE_REPORTED in GameState.world_progress.completed_events:
		if get_tree().change_scene_to_file(CAVES) == OK:
			GameState.world_progress.erase("return_position")
	elif key == "crypt" and CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		if get_tree().change_scene_to_file(CRYPT) == OK:
			GameState.world_progress.erase("return_position")
	elif key == "return" and get_tree().change_scene_to_file(GATEHOUSE) == OK:
		GameState.world_progress["return_position"] = [GATEHOUSE_ARRIVAL.x, GATEHOUSE_ARRIVAL.y]

func _update_objective() -> void:
	var events: Array = GameState.world_progress.completed_events
	if CRYPT_ORDERS in events:
		objective.text = "Stronghold clue found.\nEnd of the current story."
	elif CRYPT_CAPTAIN_DEFEATED in events:
		objective.text = "Orders unread at the crypt banner.\nPress Z at the west lantern to return."
	elif CRYPT_OPEN in events:
		objective.text = "The Shadow Crypt seal is open.\nPress Z at the west lantern to return."
	elif CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		objective.text = "Shadow Crypt: press Z at the lantern on the west edge."
	elif LEDGER in GameState.world_progress.completed_events:
		objective.text = "Return south and bring the ledger to Captain Blake."
	elif CAVES_CLEARED in GameState.world_progress.completed_events:
		objective.text = "Vault open. Search the violet stone in the caves."
	elif TRACE_REPORTED in GameState.world_progress.completed_events:
		objective.text = "Head north to the east fork.\nZ at the lantern for Goblin Caves."
	elif TRACE in GameState.world_progress.completed_events:
		objective.text = "The violet veins match the chapel. Return south and report to Blake."
	else:
		objective.text = "Follow the trail north. Press Z at the violet trail stone."
