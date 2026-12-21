extends Node2D

const GREYHAVEN_LANDMARK := preload("res://scenes/World/greyhaven_landmark.gd")
const GREYHAVEN_REFERENCE_OVERHAUL := preload("res://scenes/World/greyhaven_reference_overhaul.gd")
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const NORTH_APPROACH := "res://scenes/World/GreyhavenApproach.tscn"
const NORTH_ROAD := Vector2(1000, 85)
const CHAPEL_SURVEY := "greyhaven_chapel_surveyed"
const CROSSROADS := Vector2(1090, 697)
const CROSSROADS_ROADS := [
	["North", "Greyhaven"],
	["East", "Ruined Chapel"],
	["South", "Woodlands"],
	["West", "Roadside Cottage"]
]
const RETIRED_PATROLS := ["road_goblin", "forest_wolf", "ruin_bandit"]

var objective_label: Label
var observation_panel: PanelContainer
var observation_label: Label
var observation_timer: Timer
var crossroads_panel: PanelContainer
var _north_road_hud := false

func _ready() -> void:
	GameState.world_progress.current_scene = "res://scenes/World/WorldMap.tscn"
	_clear_retired_encounter()
	mark_area_visited("WorldMap")
	_prepare_reference_composition()
	_add_landmark_layer()
	_add_reference_overhaul()
	_add_cottage_world_collision()
	_restore_player_position()
	_add_prologue_waypoints()
	for chest in [$Gameplay/RoadsideChest, $Gameplay/RuinChest]:
		chest.looted.connect(_on_chest_looted.bind(chest))
	_update_objective()
	var camera := $Gameplay/Player/Camera2D as Camera2D
	camera.position.y = -62.0
	camera.reset_smoothing()
	camera.force_update_scroll()
	_north_road_hud = _at_north_road()
	_fit_field_hud()
	get_viewport().size_changed.connect(_fit_field_hud)
	SaveManager.save_game()

func _prepare_reference_composition() -> void:
	# Retire the prototype dressing and the oversized legacy east-side ruin/corruption.
	# The base terrain and road remain as the gameplay floor while the focused art layers
	# below rebuild Greyhaven around the cottage -> road -> crossroads -> corrupted ruin flow.
	for path in [
		"Environment/Corruption",
		"Environment/Structures"
	]:
		var node := get_node_or_null(path)
		if node != null:
			node.visible = false

	# The old broad forest-mass polygons read as giant geometric wedges underneath the
	# new composition. Keep the actual ground shader but remove these prototype overlays.
	for path in [
		"Environment/Terrain/NorthForestMass",
		"Environment/Terrain/SouthForestMass",
		"Environment/Terrain/EastForestMass"
	]:
		var node := get_node_or_null(path)
		if node != null:
			node.visible = false

	# Clear legacy trees from the cottage and the new eastern landmark corridor. Trees
	# outside these zones remain as distant/foreground framing.
	var vegetation := get_node_or_null("Environment/Vegetation")
	if vegetation != null:
		var cottage_clear := Rect2(Vector2(210, 190), Vector2(690, 520))
		var east_clear := Rect2(Vector2(1260, 150), Vector2(720, 850))
		var road_clear := Rect2(Vector2(820, 250), Vector2(360, 980))
		for child in vegetation.get_children():
			if child is Node2D:
				var item := child as Node2D
				if cottage_clear.has_point(item.position) or east_clear.has_point(item.position) or road_clear.has_point(item.position):
					item.visible = false

func _add_landmark_layer() -> void:
	if has_node("GreyhavenLandmark"):
		return
	var landmark := Node2D.new()
	landmark.name = "GreyhavenLandmark"
	landmark.set_script(GREYHAVEN_LANDMARK)
	add_child(landmark)
	move_child(landmark, 2)

func _add_reference_overhaul() -> void:
	if has_node("GreyhavenReferenceOverhaul"):
		return
	var overhaul := Node2D.new()
	overhaul.name = "GreyhavenReferenceOverhaul"
	overhaul.set_script(GREYHAVEN_REFERENCE_OVERHAUL)
	add_child(overhaul)
	move_child(overhaul, 3)

func _add_cottage_world_collision() -> void:
	var collision_root := get_node_or_null("Collision")
	if collision_root == null or collision_root.has_node("CottageBody"):
		return

	var body := StaticBody2D.new()
	body.name = "CottageBody"
	body.collision_layer = 1
	body.collision_mask = 1
	collision_root.add_child(body)

	_add_cottage_shape(body, Vector2(555, 455), Vector2(300, 160))
	_add_cottage_shape(body, Vector2(452, 535), Vector2(92, 26))
	_add_cottage_shape(body, Vector2(658, 535), Vector2(92, 26))

func _add_cottage_shape(body: StaticBody2D, world_pos: Vector2, size: Vector2) -> void:
	var shape_node := CollisionShape2D.new()
	shape_node.position = world_pos
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	body.add_child(shape_node)

func mark_area_visited(area_name: String) -> void:
	if not GameState.world_progress.visited_areas.has(area_name):
		GameState.world_progress.visited_areas.append(area_name)
		SaveManager.save_game()

func record_chest_open(chest_id: String) -> void:
	if chest_id == "":
		return

	if not GameState.world_progress.opened_chests.has(chest_id):
		GameState.world_progress.opened_chests.append(chest_id)
		SaveManager.save_game()

func _restore_player_position() -> void:
	var position_data: Variant = GameState.world_progress.get("return_position", [])
	if position_data is Array and position_data.size() == 2:
		var player := get_node_or_null("Gameplay/Player") as Node2D
		if player != null:
			player.global_position = Vector2(float(position_data[0]), float(position_data[1]))

func _clear_retired_encounter() -> void:
	# Old saves can have been written just before entering a retired patrol.
	# Keep earned rewards and history, but never leave an active patrol behind.
	var pending: Variant = GameState.world_progress.get("pending_encounter")
	if pending is Dictionary and pending.get("id") in RETIRED_PATROLS:
		GameState.world_progress.erase("pending_encounter")

func _add_prologue_waypoints() -> void:
	_add_waypoint("CrossroadsSign", "crossroads", CROSSROADS)
	_add_waypoint("WaysideWell", "well", Vector2(1136, 884))
	_add_waypoint("TravellersRest", "rest", Vector2(1404, 932))
	_add_waypoint("ChapelThreshold", "chapel", Vector2(1715, 582))
	_add_waypoint("NorthRoadToGreyhaven", "north_road", NORTH_ROAD)

func _add_waypoint(node_name: String, id: String, at: Vector2) -> void:
	var waypoint := WAYPOINT.new()
	waypoint.name = node_name
	waypoint.waypoint = id
	waypoint.position = at
	waypoint.inspected.connect(_on_waypoint_inspected)
	$Gameplay.add_child(waypoint)

func _on_waypoint_inspected(waypoint: String) -> void:
	match waypoint:
		"crossroads":
			_show_crossroads_directions()
		"well":
			_show_observation("The well rope is still damp. Someone drew water not long ago.")
		"rest":
			_show_observation("A rolled blanket and dry kindling wait beneath the shelter.")
		"chapel":
			if not SaveManager.save_world_milestone(CHAPEL_SURVEY):
				_show_observation("Chapel survey not saved. Press Z at the chapel to retry.")
				return
			_update_objective()
			_show_observation("Violet threads run through the mortar, but the ruined chapel is quiet.")
		"north_road":
			if not GameState.world_progress.completed_events.has(CHAPEL_SURVEY):
				_show_observation("Survey the ruined chapel before heading to Greyhaven.")
			elif get_tree().change_scene_to_file(NORTH_APPROACH) == OK:
				# The prior map's coordinates must not carry into the next scene.
				GameState.world_progress.erase("return_position")

func _input(event: InputEvent) -> void:
	if crossroads_panel == null or not crossroads_panel.visible:
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.physical_keycode in [KEY_Z, KEY_X, KEY_ESCAPE]:
			_close_crossroads_directions()

func _show_crossroads_directions() -> void:
	if crossroads_panel == null:
		_build_crossroads_panel()
	if observation_panel != null:
		observation_panel.hide()
	_set_field_hud_visible(false)
	crossroads_panel.show()
	$Gameplay/Player.set_world_text_open(true)

func _close_crossroads_directions() -> void:
	crossroads_panel.hide()
	_set_field_hud_visible(true)
	$Gameplay/Player.set_world_text_open(false)

func _set_field_hud_visible(shown: bool) -> void:
	for control: Control in [$HUD/Backdrop, $HUD/Accent, $HUD/Controls, objective_label]:
		control.visible = shown
	$HUD/AreaName.visible = shown and not _north_road_hud
	$HUD/Subtitle.visible = shown and not _north_road_hud

func _build_crossroads_panel() -> void:
	crossroads_panel = PanelContainer.new()
	crossroads_panel.name = "CrossroadsDirections"
	$HUD.add_child(crossroads_panel)
	crossroads_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	crossroads_panel.offset_left = -180
	crossroads_panel.offset_right = 180
	crossroads_panel.offset_top = -245
	crossroads_panel.offset_bottom = -18
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.054, 0.046, 0.041, 0.97)
	style.border_color = Color(0.62, 0.48, 0.29)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.shadow_color = Color(0.01, 0.01, 0.01, 0.60)
	style.shadow_size = 7
	style.content_margin_left = 23
	style.content_margin_right = 23
	style.content_margin_top = 15
	style.content_margin_bottom = 15
	crossroads_panel.add_theme_stylebox_override("panel", style)

	var rows := VBoxContainer.new()
	rows.name = "Roads"
	rows.add_theme_constant_override("separation", 8)
	crossroads_panel.add_child(rows)
	var title := Label.new()
	title.text = "GREYHAVEN CROSSROADS"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.61))
	rows.add_child(title)
	rows.add_child(HSeparator.new())
	for road in CROSSROADS_ROADS:
		var destination := Label.new()
		destination.name = road[0]
		destination.text = "%s - %s" % [road[0], road[1]]
		destination.add_theme_color_override("font_color", Color(0.96, 0.91, 0.81))
		rows.add_child(destination)
	var close_hint := Label.new()
	close_hint.text = "Z: Close"
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close_hint.add_theme_color_override("font_color", Color(0.75, 0.67, 0.54))
	rows.add_child(close_hint)

func _on_chest_looted(chest: Area2D) -> void:
	var item_id := str(chest.get("item_id"))
	var item := load("res://data/items/%s.tres" % item_id) as ItemData
	var reward_name := item.item_name if item != null and not item.item_name.is_empty() else item_id.capitalize()
	_show_observation("Found: %s x%d" % [reward_name, int(chest.get("amount"))])

func _show_observation(message: String) -> void:
	if observation_panel == null:
		observation_panel = PanelContainer.new()
		observation_panel.name = "LandmarkObservation"
		$HUD.add_child(observation_panel)
		observation_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_fit_observation_panel()
		observation_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.055, 0.049, 0.044, 0.94)
		style.border_color = Color(0.53, 0.43, 0.29)
		style.set_border_width_all(1)
		style.set_corner_radius_all(7)
		style.content_margin_left = 22
		style.content_margin_right = 22
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		observation_panel.add_theme_stylebox_override("panel", style)
		observation_label = Label.new()
		observation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		observation_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		observation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		observation_label.add_theme_font_size_override("font_size", 14)
		observation_label.add_theme_color_override("font_color", Color(0.97, 0.89, 0.74))
		observation_panel.add_child(observation_label)
		observation_timer = Timer.new()
		observation_timer.one_shot = true
		observation_timer.timeout.connect(observation_panel.hide)
		add_child(observation_timer)
	observation_label.text = message
	observation_panel.show()
	observation_timer.start(6.0)

func _at_north_road() -> bool:
	var at: Vector2 = $Gameplay/Player.global_position
	var south_edge := 232.0 if _north_road_hud else 218.0
	return at.y <= south_edge and absf(at.x - NORTH_ROAD.x) <= 200.0

func _process(_delta: float) -> void:
	var near_north := _at_north_road()
	if near_north != _north_road_hud:
		_north_road_hud = near_north
		_fit_field_hud()

func _fit_field_hud() -> void:
	# The camera can't follow Aria past the north map edge. Keep controls and
	# directions off the road there instead of letting the top banner hide her.
	var right := minf(198.0 if _north_road_hud else 555.0, get_viewport_rect().size.x - 18.0)
	var bottom := 146.0 if _north_road_hud else 115.0
	$HUD/Backdrop.offset_right = right
	$HUD/Backdrop.offset_bottom = bottom
	$HUD/Accent.offset_bottom = bottom
	var controls := $HUD/Controls as Label
	controls.text = "ARROWS Move   Z Interact\nX Menu" if _north_road_hud else "ARROWS Move     Z Interact     X Menu"
	controls.offset_left = 30.0 if _north_road_hud else 39.0
	controls.offset_top = 26.0 if _north_road_hud else 72.0
	controls.offset_bottom = 66.0 if _north_road_hud else 91.0
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if _north_road_hud else TextServer.AUTOWRAP_OFF
	objective_label.offset_left = 30.0 if _north_road_hud else 39.0
	objective_label.offset_top = 70.0 if _north_road_hud else 91.0
	objective_label.offset_bottom = 138.0 if _north_road_hud else 111.0
	for label: Label in [$HUD/AreaName, $HUD/Subtitle, controls, objective_label]:
		label.offset_right = right - 10.0 if _north_road_hud else right - 16.0
	_set_field_hud_visible(crossroads_panel == null or not crossroads_panel.visible)
	_fit_observation_panel()

func _fit_observation_panel() -> void:
	if observation_panel == null:
		return
	var half_width := minf(300.0, get_viewport_rect().size.x * 0.5 - 16.0)
	observation_panel.offset_left = -half_width
	observation_panel.offset_right = half_width
	var compact := get_viewport_rect().size.y <= 360.0
	observation_panel.offset_top = -76.0 if compact else -106.0
	observation_panel.offset_bottom = -16.0 if compact else -32.0

func _update_objective() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	if objective_label == null:
		objective_label = Label.new()
		objective_label.position = Vector2(39, 91)
		objective_label.add_theme_font_size_override("font_size", 14)
		objective_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
		hud.add_child(objective_label)
	if not GameState.world_progress.completed_events.has(CHAPEL_SURVEY):
		objective_label.text = "Follow the lanterns east and survey the ruined chapel."
	else:
		objective_label.text = "Follow the north road to Greyhaven. Press Z at the end."
