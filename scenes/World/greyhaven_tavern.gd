extends Node2D

const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const FREYA := preload("res://scenes/World/greyhaven_freya.gd")
const DRINK_DAY := "freya_tavern_drink_day"
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const CHECKPOINT := Vector2(720, 431)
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

func _drink_day() -> int:
	var value: Variant = GameState.world_progress.get(DRINK_DAY, -2)
	return int(value) if value is int or value is float else -2

func _can_find_freya() -> bool:
	return not GameState.party.has("Freya") and TimeManager.current_day != _drink_day() + 1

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
	choosing = TimeManager.current_day != _drink_day()
	if choosing:
		body.text = "Before I leave a warm fire for that road, tell me what you found."
		choices.show()
		_draw_choice()
	else:
		body.text = "No more road talk tonight. I've had more than enough."
		choices.hide()
		hint.text = "Z / X  Close"
	panel.show()
	player.set_world_text_open(true)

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
					GameState.world_progress[DRINK_DAY] = TimeManager.current_day
					GameState.world_progress["return_position"] = [CHECKPOINT.x, CHECKPOINT.y]
					SaveManager.save_game()
					_update_objective()

func _close() -> void:
	choosing = false
	choices.hide()
	panel.hide()
	player.set_world_text_open(false)

func _leave(_key: String) -> void:
	if get_tree().change_scene_to_file(GATEHOUSE) == OK:
		GameState.world_progress["return_position"] = [720.0, 660.0]

func _update_objective() -> void:
	if GameState.party.has("Freya"):
		$HUD/Objective.text = "Freya joined. Return to Captain Blake."
	elif TimeManager.current_day == _drink_day() + 1:
		$HUD/Objective.text = "Freya isn't at the tavern today."
	elif TimeManager.current_day == _drink_day():
		$HUD/Objective.text = "Freya is done talking for tonight."
	else:
		$HUD/Objective.text = "Talk to Freya at the bar."
