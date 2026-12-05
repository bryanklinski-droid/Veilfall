extends CanvasLayer

const SEEN := "dungeon_tutorial_seen"

var player: Node
var panel: PanelContainer
var _dismissed := false

static func show_if_unseen(world: Node, explorer: Node) -> void:
	if SEEN in GameState.world_progress.completed_events:
		return
	var tutorial := new()
	tutorial.name = "DungeonTutorial"
	tutorial.player = explorer
	world.add_child(tutorial)

func _ready() -> void:
	layer = 15
	player.set_world_text_open(true)

	var background := ColorRect.new()
	background.color = Color(0.02, 0.015, 0.03, 0.55)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP

	panel = PanelContainer.new()
	panel.name = "Panel"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -132.0
	panel.offset_bottom = 132.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.045, 0.07, 1.0)
	style.border_color = Color(0.66, 0.51, 0.30, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 23.0
	style.content_margin_right = 23.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)

	var title := Label.new()
	title.text = "DUNGEON TUTORIAL"
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color(0.96, 0.81, 0.57))
	content.add_child(title)

	var body := Label.new()
	body.name = "Body"
	body.text = "Dungeons are dangerous. If you're defeated in one, you'll be captured.\n\nPress X outside combat to check party HP, MP, and potions."
	body.add_theme_font_size_override("font_size", 20)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(body)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	content.add_child(actions)
	var hint := Label.new()
	hint.text = "X / Esc  Close"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.88, 0.82, 0.74))
	actions.add_child(hint)

	var advance := Button.new()
	advance.name = "ContinueButton"
	advance.text = "Continue (Z)"
	advance.custom_minimum_size = Vector2(180, 42)
	advance.add_theme_font_size_override("font_size", 19)
	actions.add_child(advance)
	advance.pressed.connect(_dismiss)
	advance.grab_focus()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo or event.physical_keycode not in [KEY_Z, KEY_X, KEY_ESCAPE]:
		return
	_dismiss()

func _dismiss() -> void:
	if _dismissed:
		return
	_dismissed = true
	GameState.record_completed_event(SEEN)
	player.set_world_text_open(false)
	queue_free()
