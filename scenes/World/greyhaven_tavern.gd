extends Node2D

const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const ELARA := preload("res://scenes/World/greyhaven_elara.gd")
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const CHECKPOINT := Vector2(720, 431)
const ANSWERS := [
	"It's a job. I'll pay you later.",
	"I saw violet veins in the chapel. Help me find out what's spreading.",
]

@onready var player: CharacterBody2D = $Gameplay/Player
@onready var panel: PanelContainer = $HUD/Report
@onready var body: Label = $HUD/Report/Lines/Body
@onready var hint: Label = $HUD/Report/Lines/CloseHint
@onready var choices: VBoxContainer = $HUD/Report/Lines/Choices
@onready var choice_style := $HUD/Report/Lines/Choices/First.get_theme_stylebox("panel") as StyleBoxFlat
@onready var selected_choice_style := choice_style.duplicate() as StyleBoxFlat
var elara: Area2D
var choosing := false
var option := 0

func _ready() -> void:
	selected_choice_style.bg_color = Color(0.29, 0.18, 0.081)
	selected_choice_style.border_color = Color(0.91, 0.68, 0.34)
	GameState.world_progress.current_scene = scene_file_path
	if GameState.world_progress.get("return_position", []) == [CHECKPOINT.x, CHECKPOINT.y]:
		player.position = CHECKPOINT
	if not GameState.party.has("Elara"):
		var recruit := ELARA.new()
		recruit.name = "ElaraRecruit"
		recruit.position = Vector2(759, 377)
		recruit.approached.connect(_offer)
		elara = recruit
		$Gameplay.add_child(recruit)
	var door := WAYPOINT.new()
	door.name = "ReturnDoor"
	door.position = Vector2(720, 814)
	door.waypoint = "return"
	door.inspected.connect(_leave)
	$Gameplay.add_child(door)
	_update_objective()

func _offer() -> void:
	if GameState.party.has("Elara"):
		return
	choosing = true
	option = 0
	$HUD/Report/Lines/Speaker.text = "Elara"
	body.text = "I don't sign on without knowing what I'm walking into. Why me?"
	choices.show()
	_draw_choice()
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
		option = 1 - option
		_draw_choice()
	elif event.physical_keycode == KEY_Z:
		if not choosing:
			_close()
		else:
			choosing = false
			choices.hide()
			hint.text = "Z: Close"
			if option == 0:
				body.text = "I've heard that promise before. If there's something more to it, I'm still listening."
			else:
				body.text = "Violet veins? I've seen what they do to a road. You were right to tell me. I'll go with you."
				GameState.world_progress["return_position"] = [CHECKPOINT.x, CHECKPOINT.y]
				GameState.recruit_companion("Elara")
				elara.queue_free()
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
	$HUD/Objective.text = "Elara joined. Return south to Captain Blake." if GameState.party.has("Elara") else "Talk to Elara at the bar."
