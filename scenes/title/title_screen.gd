extends Control

const WORLD_SCENE := "res://scenes/World/WorldMap.tscn"
const MENU_CONTROLS := "UP / DOWN  Select    Z  Confirm"
const REPLACEMENT_CONTROLS := MENU_CONTROLS + "    X  Cancel"

var root_box: VBoxContainer
var seal: TextureRect
var spacer: Control
var replacement_warning: Label
var title_label: Label
var subtitle_label: Label
var menu_panel: PanelContainer
var buttons_container: VBoxContainer
var replacement_options: VBoxContainer
var keep_save_button: Button
var replace_save_button: Button
var new_game_button: Button
var continue_button: Button
var quit_button: Button
var status_label: Label
var controls_label: Label
var transition_overlay: ColorRect
var busy := false

func _ready() -> void:
	_setup_ui()
	get_viewport().size_changed.connect(_layout_title)
	_layout_title()
	_refresh_save_state()
	_play_intro_animation()
	_focus_start_action()

func _focus_start_action() -> void:
	if continue_button.disabled:
		new_game_button.grab_focus()
	else:
		continue_button.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if replacement_options.visible and event.physical_keycode in [KEY_X, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		_cancel_save_replacement()
		return
	# Z is the game's universal confirm/interact key. Godot's UI buttons normally
	# activate with ui_accept (Enter/Space), so explicitly route Z to the focused
	# menu button without changing the project's global UI mappings.
	if event.physical_keycode == KEY_Z:
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and not focused.disabled:
			get_viewport().set_input_as_handled()
			focused.pressed.emit()

func _setup_ui() -> void:
	# Full-screen background.
	var background := TextureRect.new()
	background.texture = load("res://assets/ui/title_background.svg")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	# Dark vignette so the menu remains readable at every resolution.
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.012, 0.035, 0.48)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	# Centered vertical composition.
	root_box = VBoxContainer.new()
	root_box.anchor_left = 0.5
	root_box.anchor_top = 0.5
	root_box.anchor_right = 0.5
	root_box.anchor_bottom = 0.5
	root_box.offset_left = -310.0
	root_box.offset_top = -330.0
	root_box.offset_right = 310.0
	root_box.offset_bottom = 330.0
	root_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root_box.add_theme_constant_override("separation", 10)
	add_child(root_box)

	seal = TextureRect.new()
	seal.texture = load("res://assets/ui/seal_icon.svg")
	seal.custom_minimum_size = Vector2(112, 112)
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_child(seal)

	title_label = Label.new()
	title_label.text = "VEILFALL"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 66)
	title_label.add_theme_color_override("font_color", Color(0.88, 0.78, 1.0))
	title_label.add_theme_color_override("font_shadow_color", Color(0.2, 0.02, 0.32, 0.9))
	title_label.add_theme_constant_override("shadow_offset_x", 3)
	title_label.add_theme_constant_override("shadow_offset_y", 3)
	root_box.add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.text = "CORRUPTION OF THE KINGDOM"
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_font_size_override("font_size", 20)
	subtitle_label.add_theme_color_override("font_color", Color(0.66, 0.56, 0.78))
	root_box.add_child(subtitle_label)

	spacer = Control.new()
	spacer.custom_minimum_size.y = 24
	root_box.add_child(spacer)

	menu_panel = PanelContainer.new()
	menu_panel.custom_minimum_size = Vector2(410, 250)
	menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.025, 0.065, 0.9)
	panel_style.border_color = Color(0.36, 0.18, 0.52, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 32
	panel_style.content_margin_right = 32
	panel_style.content_margin_top = 26
	panel_style.content_margin_bottom = 26
	menu_panel.add_theme_stylebox_override("panel", panel_style)
	root_box.add_child(menu_panel)

	buttons_container = VBoxContainer.new()
	buttons_container.add_theme_constant_override("separation", 14)
	menu_panel.add_child(buttons_container)

	new_game_button = _make_menu_button("NEW GAME")
	new_game_button.pressed.connect(_on_new_game_button_pressed)
	buttons_container.add_child(new_game_button)

	continue_button = _make_menu_button("CONTINUE")
	continue_button.pressed.connect(_on_continue_button_pressed)
	buttons_container.add_child(continue_button)

	quit_button = _make_menu_button("QUIT")
	quit_button.pressed.connect(_on_quit_button_pressed)
	buttons_container.add_child(quit_button)
	_build_replacement_options()

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.62, 0.56, 0.7))
	root_box.add_child(status_label)

	controls_label = Label.new()
	controls_label.text = MENU_CONTROLS
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_label.add_theme_font_size_override("font_size", 18)
	controls_label.add_theme_color_override("font_color", Color(0.82, 0.76, 0.91))
	root_box.add_child(controls_label)

	# Fade overlay used while changing scenes.
	transition_overlay = ColorRect.new()
	transition_overlay.color = Color.BLACK
	transition_overlay.modulate.a = 0.0
	transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(transition_overlay)

# Keep the complete menu and save warning within the actual viewport.
# Only presentation changes: focus, button signals and save paths stay intact.
func _layout_title() -> void:
	var extent := get_viewport_rect().size
	var compact := extent.y < 680 or extent.x < 660
	var short := extent.y < 330
	var width := minf(620.0, maxf(1.0, extent.x - 32.0))
	var height := minf(660.0, maxf(1.0, extent.y - 16.0))
	root_box.add_theme_constant_override("separation", 3 if short else (5 if compact else 10))
	seal.visible = not short
	var seal_size := 42.0 if compact else 112.0
	seal.custom_minimum_size = Vector2(seal_size, seal_size)
	spacer.visible = not short
	spacer.custom_minimum_size.y = 4 if compact else 24
	title_label.add_theme_font_size_override("font_size", 30 if short else (34 if compact else 66))
	subtitle_label.add_theme_font_size_override("font_size", 14 if compact else 20)
	status_label.add_theme_font_size_override("font_size", 13 if compact else 14)
	controls_label.add_theme_font_size_override("font_size", 14 if compact else 18)
	replacement_warning.add_theme_font_size_override("font_size", 14 if compact else 16)
	for label: Label in [subtitle_label, status_label, controls_label, replacement_warning]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_panel.custom_minimum_size = Vector2(minf(410.0, width), 0 if compact else 250)
	var panel_style := menu_panel.get_theme_stylebox("panel") as StyleBoxFlat
	panel_style.content_margin_left = 12 if compact else 32
	panel_style.content_margin_right = 12 if compact else 32
	panel_style.content_margin_top = 8 if compact else 26
	panel_style.content_margin_bottom = 8 if compact else 26
	buttons_container.add_theme_constant_override("separation", 5 if compact else 14)
	replacement_options.add_theme_constant_override("separation", 5 if compact else 12)
	for button: Button in [new_game_button, continue_button, quit_button, keep_save_button, replace_save_button]:
		button.custom_minimum_size = Vector2(minf(340.0, maxf(1.0, width - 28.0)), 30 if compact else 52)
		button.add_theme_font_size_override("font_size", 17 if compact else 21)
	root_box.offset_left = -width / 2.0
	root_box.offset_right = width / 2.0
	root_box.offset_top = -height / 2.0
	root_box.offset_bottom = height / 2.0

func _build_replacement_options() -> void:
	replacement_options = VBoxContainer.new()
	replacement_options.add_theme_constant_override("separation", 12)
	replacement_options.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_panel.add_child(replacement_options)

	replacement_warning = Label.new()
	replacement_warning.text = "Starting a new game replaces your\ncurrent save and its backup."
	replacement_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	replacement_options.add_child(replacement_warning)

	keep_save_button = _make_menu_button("KEEP SAVE")
	keep_save_button.pressed.connect(_cancel_save_replacement)
	replacement_options.add_child(keep_save_button)

	replace_save_button = _make_menu_button("REPLACE SAVE")
	replace_save_button.pressed.connect(_confirm_save_replacement)
	replacement_options.add_child(replace_save_button)
	keep_save_button.focus_neighbor_bottom = keep_save_button.get_path_to(replace_save_button)
	replace_save_button.focus_neighbor_top = replace_save_button.get_path_to(keep_save_button)
	replacement_options.hide()

func _make_menu_button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(340, 52)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", Color(0.88, 0.82, 0.96))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(0.78, 0.64, 0.92))
	button.add_theme_color_override("font_disabled_color", Color(0.34, 0.31, 0.38))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.055, 0.14, 0.92)
	normal.border_color = Color(0.38, 0.2, 0.52, 0.9)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.085, 0.27, 0.96)
	hover.border_color = Color(0.65, 0.38, 0.85, 1.0)
	hover.set_border_width_all(2)
	button.add_theme_stylebox_override("hover", hover)
	var focus := hover.duplicate()
	focus.border_color = Color(0.88, 0.72, 1.0)
	focus.set_border_width_all(3)
	button.add_theme_stylebox_override("focus", focus)

	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.26, 0.11, 0.35, 1.0)
	pressed.border_color = Color(0.78, 0.52, 0.94, 1.0)
	pressed.set_border_width_all(2)
	button.add_theme_stylebox_override("pressed", pressed)

	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.04, 0.035, 0.055, 0.75)
	disabled.border_color = Color(0.18, 0.16, 0.22, 0.7)
	button.add_theme_stylebox_override("disabled", disabled)
	return button

func _refresh_save_state() -> void:
	var has_save := SaveManager.has_save_file()
	continue_button.disabled = not has_save
	if has_save:
		status_label.text = "A save file was found."
	else:
		status_label.text = "No save file found. Begin a new journey."

func _play_intro_animation() -> void:
	title_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0
	menu_panel.modulate.a = 0.0
	status_label.modulate.a = 0.0

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(title_label, "modulate:a", 1.0, 0.45)
	tween.parallel().tween_property(subtitle_label, "modulate:a", 1.0, 0.65)
	tween.tween_property(menu_panel, "modulate:a", 1.0, 0.35)
	tween.parallel().tween_property(status_label, "modulate:a", 1.0, 0.35)

func _set_menu_enabled(enabled: bool) -> void:
	new_game_button.disabled = not enabled
	quit_button.disabled = not enabled
	continue_button.disabled = (not enabled) or (not SaveManager.has_save_file())

func _on_new_game_button_pressed() -> void:
	if busy or replacement_options.visible:
		return
	if SaveManager.has_save_file():
		_set_replacement_visible(true)
		keep_save_button.grab_focus()
		return
	_start_new_game()

func _set_replacement_visible(show_replacement: bool) -> void:
	replacement_options.visible = show_replacement
	buttons_container.visible = not show_replacement
	controls_label.text = REPLACEMENT_CONTROLS if show_replacement else MENU_CONTROLS

func _cancel_save_replacement() -> void:
	_set_replacement_visible(false)
	_refresh_save_state()
	_focus_start_action()

func _confirm_save_replacement() -> void:
	if busy or not replacement_options.visible:
		return
	_set_replacement_visible(false)
	_start_new_game()

func _start_new_game() -> void:
	busy = true
	_set_menu_enabled(false)
	status_label.text = "Beginning a new journey..."

	# Start from a genuinely clean state. Potions are inventory items found in the world,
	# so a new game does not create a legacy potion counter or hand out free potions.
	var had_save := SaveManager.has_save_file()
	GameState.reset_new_game()
	InventoryManager.items.clear()
	if not SaveManager.save_new_game():
		var message := "Couldn't create the new save."
		if had_save:
			message += " Your previous save is unchanged."
		_show_save_error(message)
		return
	await _transition_to_world()

func _on_continue_button_pressed() -> void:
	if busy or replacement_options.visible:
		return
	if not SaveManager.has_save_file():
		_refresh_save_state()
		return

	busy = true
	_set_menu_enabled(false)
	status_label.text = "Loading your journey..."
	if not SaveManager.load_game():
		_show_save_error("The save and its backup could not be loaded.")
		return
	if SaveManager.recovered_backup:
		status_label.text = "Recovered the previous save."
	await _transition_to_world(_get_continue_scene())

func _show_save_error(message: String) -> void:
	busy = false
	_set_menu_enabled(true)
	status_label.text = message
	_focus_start_action()

func _get_continue_scene() -> String:
	# Only restore saved world scenes; older saves fall back to Greyhaven.
	var saved_scene: Variant = GameState.world_progress.get("current_scene", "")
	# Older Goblin Cave captures used the separate dungeon cell.
	var capture: Variant = GameState.world_progress.get("dungeon_capture")
	if GameState.hero_captured and capture is Dictionary and saved_scene == "res://scenes/World/DungeonHoldingCell.tscn" and capture.get("origin") == "res://scenes/World/GoblinCaves.tscn":
		return "res://scenes/World/GoblinCaves.tscn"
	if saved_scene is String and saved_scene.begins_with("res://scenes/World/") and saved_scene.ends_with(".tscn") and not saved_scene.contains("..") and ResourceLoader.exists(saved_scene, "PackedScene"):
		return saved_scene
	return WORLD_SCENE

func _on_quit_button_pressed() -> void:
	if not busy:
		get_tree().quit()

func _transition_to_world(scene_path: String = WORLD_SCENE) -> void:
	if not ResourceLoader.exists(scene_path, "PackedScene"):
		busy = false
		_set_menu_enabled(true)
		status_label.text = "World scene is missing: %s" % scene_path
		push_error("World scene not found: %s" % scene_path)
		return

	transition_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(transition_overlay, "modulate:a", 1.0, 0.35)
	await tween.finished
	get_tree().change_scene_to_file(scene_path)
