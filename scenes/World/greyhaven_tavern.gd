extends Node2D

const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const ELARA := preload("res://scenes/World/greyhaven_elara.gd")
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const CHECKPOINT := Vector2(720, 431)

@onready var player: CharacterBody2D = $Gameplay/Player
@onready var panel: PanelContainer = $HUD/Report
@onready var body: Label = $HUD/Report/Lines/Body
@onready var hint: Label = $HUD/Report/Lines/CloseHint
var elara: Area2D
var choosing := false
var option := 0

func _ready() -> void:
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
	_draw_choice()
	panel.show()
	player.set_world_text_open(true)

func _draw_choice() -> void:
	var first := "›" if option == 0 else "  "
	var second := "›" if option == 1 else "  "
	body.text = "I don't sign on without knowing what I'm walking into. Why me?\n%s It's a job. I'll pay you later.\n%s I saw violet veins in the chapel. Help me find out what's spreading." % [first, second]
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
			hint.text = "Z: Close"
			if option == 0:
				body.text = "I've heard that promise before. If there's something more to it, I'm still listening."
			else:
				body.text = "Violet veins? I've seen what they do to a road. You were right to tell me. I'll go with you."
				GameState.world_progress["return_position"] = [CHECKPOINT.x, CHECKPOINT.y]
				GameState.recruit_companion("Elara")
				elara.queue_free()
				_update_objective()
	elif event.physical_keycode == KEY_Z:
		_close()

func _close() -> void:
	choosing = false
	panel.hide()
	player.set_world_text_open(false)

func _leave(_key: String) -> void:
	if get_tree().change_scene_to_file(GATEHOUSE) == OK:
		GameState.world_progress["return_position"] = [720.0, 660.0]

func _update_objective() -> void:
	$HUD/Objective.text = "Elara joined. Return south to Captain Blake." if GameState.party.has("Elara") else "Talk to Elara at the bar."
