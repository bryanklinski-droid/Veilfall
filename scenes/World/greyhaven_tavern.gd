extends Node2D

const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const FREYA := preload("res://scenes/World/greyhaven_freya.gd")
const FreyaStatus := GameState.FreyaTavernStatus
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const CHECKPOINT := Vector2(720, 431)
const REPORT_MAX_WIDTH := 700.0
const REPORT_MARGIN := 16.0
const ANSWERS := [
	"It's a job. I'll pay you later.",
	"I saw violet veins in the chapel. Help me find out what's spreading.",
	"Forget the road for tonight. Stay for another round.",
]

@onready var player: CharacterBody2D = $Gameplay/Player
@onready var panel: PanelContainer = $HUD/Report
@onready var body: Label = $HUD/Report/Lines/Body
@onready var hint: Label = $HUD/Report/Lines/CloseHint
@onready var choices: VBoxContainer = $HUD/Report/Lines/Choices
@onready var choice_style := $HUD/Report/Lines/Choices/First.get_theme_stylebox("panel") as StyleBoxFlat
@onready var selected_choice_style := choice_style.duplicate() as StyleBoxFlat
var freya: Area2D
var choosing := false
var option := 0

func _ready() -> void:
	($Gameplay/Player/Camera2D as Camera2D).offset.y = -62.0
	get_viewport().size_changed.connect(_fit_report)
	_fit_report()
	selected_choice_style.bg_color = Color(0.29, 0.18, 0.081)
	selected_choice_style.border_color = Color(0.91, 0.68, 0.34)
	GameState.world_progress.current_scene = scene_file_path
	if GameState.world_progress.get("return_position", []) == [CHECKPOINT.x, CHECKPOINT.y]:
		player.position = CHECKPOINT
	TimeManager.day_changed.connect(_on_day_changed)
	_sync_recruit()
	var door := WAYPOINT.new()
	door.name = "ReturnDoor"
	door.position = Vector2(720, 814)
	door.waypoint = "return"
	door.inspected.connect(_leave)
	$Gameplay.add_child(door)
	_update_objective()

func _can_find_freya() -> bool:
	return not GameState.party.has("Freya") and GameState.freya_tavern_status() != FreyaStatus.LEFT

func _on_day_changed(_day: int) -> void:
	if not _can_find_freya() and panel.visible:
		_close()
	_sync_recruit()

func _sync_recruit() -> void:
	if not _can_find_freya():
		if is_instance_valid(freya):
			freya.remove_from_group("interactable")
			freya.hide()
			freya.queue_free()
			freya = null
		_update_objective()
		return
	if not is_instance_valid(freya):
		var recruit := FREYA.new()
		recruit.name = "FreyaRecruit"
		recruit.position = Vector2(759, 377)
		recruit.approached.connect(_offer)
		freya = recruit
		$Gameplay.add_child(recruit)
	_update_objective()

func _offer() -> void:
	if not _can_find_freya():
		return
	$HUD/Report/Lines/Speaker.text = "Freya"
	option = 0
	choosing = GameState.freya_tavern_status() == FreyaStatus.AVAILABLE
	if choosing:
		body.text = "Before I leave a warm fire for that road, tell me what you found."
		choices.show()
		_draw_choice()
	else:
		body.text = "No more road talk tonight. I've had more than enough."
		choices.hide()
		hint.text = "Z / X  Close"
	_set_field_hud_visible(false)
	panel.show()
	_fit_report()
	player.set_world_text_open(true)

func _fit_report() -> void:
	var half_width := minf(REPORT_MAX_WIDTH, get_viewport_rect().size.x - REPORT_MARGIN * 2.0) * 0.5
	panel.offset_left = -half_width
	panel.offset_right = half_width
	# Grow upward from the bottom margin using the wrapped content height.
	panel.offset_top = panel.offset_bottom

func _set_field_hud_visible(show_hud: bool) -> void:
	for node_name in ["Backdrop", "AreaName", "Controls", "Objective"]:
		($HUD.get_node(node_name) as Control).visible = show_hud

func _draw_choice() -> void:
	for i in range(ANSWERS.size()):
		var row := choices.get_child(i) as PanelContainer
		var label := row.get_node("Text") as Label
		var selected := i == option
		row.add_theme_stylebox_override("panel", selected_choice_style if selected else choice_style)
		label.text = ("%s %s" % ["›" if selected else " ", ANSWERS[i]])
	hint.text = "↑ ↓: Choose    Z: Answer    X: Leave"

func _input(event: InputEvent) -> void:
	if panel == null or not panel.visible or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	if event.physical_keycode in [KEY_X, KEY_ESCAPE]:
		_close()
	elif choosing and event.physical_keycode in [KEY_UP, KEY_DOWN]:
		option = posmod(option + (1 if event.physical_keycode == KEY_DOWN else -1), ANSWERS.size())
		_draw_choice()
	elif event.physical_keycode == KEY_Z:
		if not choosing:
			_close()
		else:
			choosing = false
			choices.hide()
			hint.text = "Z / X  Close"
			match option:
				0:
					body.text = "A job and a promise? That's not enough to get me out on that road."
				1:
					body.text = "Violet veins? That changes things. All right, I'll go with you."
					GameState.world_progress["return_position"] = [CHECKPOINT.x, CHECKPOINT.y]
					GameState.recruit_companion("Freya")
					_sync_recruit()
				2:
					body.text = "Freya stays for several more rounds. By the last one, she's clearly drunk."
					GameState.world_progress[GameState.FREYA_DRINK_DAY] = TimeManager.current_day
					GameState.world_progress["return_position"] = [CHECKPOINT.x, CHECKPOINT.y]
					SaveManager.save_game()
					_update_objective()

			_fit_report()

func _close() -> void:
	choosing = false
	choices.hide()
	panel.hide()
	_set_field_hud_visible(true)
	player.set_world_text_open(false)

func _leave(_key: String) -> void:
	if get_tree().change_scene_to_file(GATEHOUSE) == OK:
		GameState.world_progress["return_position"] = [720.0, 660.0]

func _update_objective() -> void:
	if GameState.party.has("Freya"):
		$HUD/Objective.text = "Freya joined the party."
	elif GameState.freya_tavern_status() == FreyaStatus.LEFT:
		$HUD/Objective.text = "Freya is no longer at the tavern."
	elif GameState.freya_tavern_status() == FreyaStatus.DONE_FOR_TONIGHT:
		$HUD/Objective.text = "Freya is done talking for tonight."
	else:
		$HUD/Objective.text = "Talk to Freya at the bar."
