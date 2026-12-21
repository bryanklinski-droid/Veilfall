extends CharacterBody2D

@export var move_speed: float = 180.0
@onready var interaction_area: Area2D = $InteractionArea
@onready var sprite: AnimatedSprite2D = $Sprite2D

const SPRITE_BASE_POSITION := Vector2(0.0, -35.0)
const SPRITE_BASE_SCALE := Vector2(0.15, 0.15)
const MENU_SIZE := Vector2(1080, 580)
const MENU_SECTIONS := ["Status", "Items", "Skills", "Return"]
const MENU_PORTRAIT := preload("res://assets/art/characters/portraits/aria.webp")
const MENU_POTIONS: Dictionary[String, ItemData] = {
	"small_potion": preload("res://data/items/small_potion.tres"),
	"large_potion": preload("res://data/items/large_potion.tres"),
	"mana_potion": preload("res://data/items/mana_potion.tres"),
}

var menu_open := false
var world_text_open := false
var menu_layer: CanvasLayer
var menu_panel: Panel
var menu_shade: ColorRect
var menu_commands: Array[Label] = []
var menu_selection := 0
var menu_page := 0
var facing := Vector2.DOWN

func _ready() -> void:
	_create_menu()
	TimeManager.time_changed.connect(_on_time_changed)
	_update_animation(Vector2.ZERO)
	_update_depth()

func _physics_process(_delta: float) -> void:
	_update_depth()
	if menu_open or world_text_open:
		velocity = Vector2.ZERO
		_update_animation(Vector2.ZERO)
		return

	var direction := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_physical_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN):
		direction.y += 1.0

	velocity = direction.normalized() * move_speed
	move_and_slide()
	_update_depth()
	_update_animation(direction)

func set_world_text_open(open: bool) -> void:
	world_text_open = open
	if open:
		velocity = Vector2.ZERO
		_update_animation(Vector2.ZERO)

func _update_depth() -> void:
	# Sort the character by her feet position so she appears behind objects to the south
	# and in front of objects to the north instead of being trapped on one fixed layer.
	z_index = clampi(int(global_position.y), 0, 2000)

func _update_animation(direction: Vector2) -> void:
	if direction != Vector2.ZERO:
		if abs(direction.x) > abs(direction.y):
			facing = Vector2.RIGHT if direction.x > 0.0 else Vector2.LEFT
		else:
			facing = Vector2.DOWN if direction.y > 0.0 else Vector2.UP

	sprite.flip_h = false
	if facing == Vector2.LEFT:
		sprite.play("walk_left" if direction != Vector2.ZERO else "idle_left")
	elif facing == Vector2.RIGHT:
		sprite.play("walk_right" if direction != Vector2.ZERO else "idle_right")
	elif facing == Vector2.UP:
		sprite.play("walk_up" if direction != Vector2.ZERO else "idle_up")
	else:
		sprite.play("walk_down" if direction != Vector2.ZERO else "idle_down")

	# Preserve the concept-sheet sprite exactly; no procedural bounce or deformation.
	sprite.position = SPRITE_BASE_POSITION
	sprite.rotation = 0.0
	sprite.scale = SPRITE_BASE_SCALE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if menu_open:
			if event.physical_keycode in [KEY_UP, KEY_DOWN, KEY_Z, KEY_X, KEY_ESCAPE]:
				get_viewport().set_input_as_handled()
				_menu_input(event.physical_keycode)
			return
		if event.physical_keycode == KEY_Z:
			# Interaction may remove this scene immediately.
			get_viewport().set_input_as_handled()
			interact_with_nearest()
		elif event.physical_keycode == KEY_X:
			toggle_menu()
			get_viewport().set_input_as_handled()

func interact_with_nearest() -> void:
	if menu_open or world_text_open:
		return
	var nearest: Node = null
	var nearest_distance := INF
	for area in interaction_area.get_overlapping_areas():
		if not area.is_in_group("interactable"):
			continue
		var distance := global_position.distance_squared_to(area.global_position)
		if distance < nearest_distance:
			nearest = area
			nearest_distance = distance

	if nearest != null and nearest.has_method("interact"):
		nearest.interact()

func toggle_menu() -> void:
	menu_open = not menu_open
	menu_panel.visible = menu_open
	menu_shade.visible = menu_open
	if menu_open:
		menu_page = 0
		_select_menu_page(0)
		_show_menu_page()
		_layout_menu()
		_update_menu()

func _create_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)

	menu_shade = ColorRect.new()
	menu_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_shade.hide()
	menu_layer.add_child(menu_shade)

	menu_panel = Panel.new()
	menu_panel.size = MENU_SIZE
	menu_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.hide()
	var frame := _menu_style(Color("#0d1018"), Color("#8390a9"))
	frame.shadow_color = Color(0.0, 0.0, 0.0, 0.7)
	frame.shadow_size = 12
	menu_panel.add_theme_stylebox_override("panel", frame)
	menu_layer.add_child(menu_panel)

	_menu_card(Rect2(7, 7, 1066, 566), Color("#11141d"), Color("#40495e"))
	_menu_card(Rect2(14, 14, 153, 552), Color("#10131b"), Color("#64708a"))
	_menu_card(Rect2(175, 14, 511, 552), Color("#141821"), Color("#64708a"))
	_menu_card(Rect2(694, 14, 372, 552), Color("#10131b"), Color("#64708a"))
	var metal := Color("#aeacc2")
	var paper := Color("#f4f0f8")
	var muted := Color("#c7c9db")
	_menu_label("Corner", "◇", Rect2(21, 21, 30, 29), 21, metal)

	var portrait := Sprite2D.new()
	portrait.texture = MENU_PORTRAIT
	portrait.position = Vector2(880, 270)
	portrait.scale = Vector2.ONE * (501.0 / MENU_PORTRAIT.get_height())
	menu_panel.add_child(portrait)
	_menu_card(Rect2(705, 521, 350, 35), Color("#1d2130"), Color("#454e67"))
	var portrait_caption := _menu_label("PortraitCaption", "A R I A", Rect2(705, 525, 350, 28), 20, paper)
	portrait_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_menu_label("Title", "VEILFALL", Rect2(32, 54, 132, 29), 23, paper)
	_menu_label("Subtitle", "FIELD MENU", Rect2(32, 87, 132, 23), 15, metal)
	_menu_card(Rect2(26, 122, 127, 1), metal, Color.TRANSPARENT)
	for i in MENU_SECTIONS.size():
		var choice := _menu_label("Command%d" % i, "", Rect2(31, 143 + i * 49, 126, 33), 20, paper)
		menu_commands.append(choice)
	_menu_label("SelectHint", "↑ ↓  SELECT\nZ    OPEN\nX    CLOSE", Rect2(31, 449, 124, 94), 16, muted)

	_menu_card(Rect2(190, 40, 480, 137), Color("#1a1f2b"), Color("#56617a"))
	_menu_label("AriaHeader", "", Rect2(207, 51, 270, 32), 25, paper)
	var gold := _menu_label("Gold", "", Rect2(465, 52, 188, 28), 19, Color("#e8cb82"))
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_menu_label("HPValue", "", Rect2(207, 93, 209, 24), 17, paper)
	_menu_label("MPValue", "", Rect2(438, 93, 209, 24), 17, paper)
	_menu_card(Rect2(207, 120, 209, 7), Color("#302735"), Color.TRANSPARENT)
	_menu_card(Rect2(438, 120, 209, 7), Color("#27273f"), Color.TRANSPARENT)
	_menu_meter("HPBar", Rect2(207, 120, 209, 7), Color("#d4776c"))
	_menu_meter("MPBar", Rect2(438, 120, 209, 7), Color("#9584da"))
	_menu_label("Clock", "", Rect2(207, 141, 209, 24), 17, muted)
	var condition := _menu_label("Condition", "", Rect2(438, 141, 209, 24), 17, muted)
	condition.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_menu_card(Rect2(190, 187, 480, 357), Color("#10141e"), Color("#4b566e"))
	_menu_label("PageHeading", "PARTY STATUS", Rect2(207, 200, 445, 28), 19, metal)
	_menu_card(Rect2(207, 235, 445, 1), Color("#4b566e"), Color.TRANSPARENT)
	_menu_label("PartyVitals", "", Rect2(207, 246, 270, 205), 17, paper)
	_menu_label("PartyProgression", "", Rect2(497, 246, 155, 205), 17, muted)
	_menu_card(Rect2(207, 467, 445, 1), Color("#4b566e"), Color.TRANSPARENT)
	_menu_label("StatusFooter", "", Rect2(207, 486, 445, 35), 19, paper)
	_menu_label("Instructions", "", Rect2(207, 246, 420, 248), 19, paper)
	_menu_label("SkillList", "", Rect2(207, 246, 420, 248), 19, paper)
	get_viewport().size_changed.connect(_layout_menu)
	_select_menu_page(0)

func _menu_meter(node_name: String, rect: Rect2, color: Color) -> void:
	var meter := ColorRect.new()
	meter.name = node_name
	meter.position = rect.position
	meter.size = rect.size
	meter.color = color
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_child(meter)

func _menu_input(key: Key) -> void:
	match key:
		KEY_UP, KEY_DOWN:
			_select_menu_page(posmod(menu_selection + (-1 if key == KEY_UP else 1), MENU_SECTIONS.size()))
		KEY_Z:
			if menu_selection == MENU_SECTIONS.size() - 1:
				toggle_menu()
			else:
				menu_page = menu_selection
				_show_menu_page()
		KEY_X, KEY_ESCAPE:
			toggle_menu()

func _select_menu_page(index: int) -> void:
	menu_selection = index
	for i in menu_commands.size():
		menu_commands[i].text = ("%s  %s" % ["▸" if i == index else " ", MENU_SECTIONS[i]])
		menu_commands[i].add_theme_color_override("font_color", Color("#f6dba1") if i == index else Color("#d9daea"))

func _show_menu_page() -> void:
	(menu_panel.get_node("PageHeading") as Label).text = ["PARTY STATUS", "BATTLE SUPPLIES", "ARIA'S SKILLS"][menu_page]
	for label_name in ["PartyVitals", "PartyProgression", "StatusFooter"]:
		(menu_panel.get_node(label_name) as Label).visible = menu_page == 0
	(menu_panel.get_node("Instructions") as Label).visible = menu_page == 1
	(menu_panel.get_node("SkillList") as Label).visible = menu_page == 2

func _layout_menu() -> void:
	if not menu_open:
		return
	var viewport_size := get_viewport_rect().size
	var backdrop := get_tree().current_scene.get_node_or_null("HUD/Backdrop") as Control
	var window_size := get_window().size
	var compact := viewport_size.y < 470.0 or viewport_size.x < 880.0
	if DisplayServer.get_name() != "headless":
		compact = compact or window_size.y < 470 or window_size.x < 880
	var top := 12.0
	if not compact and backdrop != null and backdrop.is_visible_in_tree():
		top = backdrop.get_global_rect().end.y + 16.0
	var room := Vector2(viewport_size.x - 24.0, viewport_size.y - top - 12.0)
	var factor := clampf(minf(room.x / MENU_SIZE.x, room.y / MENU_SIZE.y), 0.035, 1.10)
	var extent := MENU_SIZE * factor
	menu_shade.color = Color(0.02, 0.012, 0.022, 0.97 if compact else 0.80)
	menu_panel.scale = Vector2.ONE * factor
	menu_panel.position = Vector2(
		maxf(0.0, floorf((viewport_size.x - extent.x) * 0.5)),
		maxf(0.0, floorf(top + (room.y - extent.y) * 0.5))
	)

func _menu_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	if border.a > 0.0:
		style.set_border_width_all(1)
	return style

func _menu_card(rect: Rect2, fill: Color, border: Color) -> void:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _menu_style(fill, border))
	menu_panel.add_child(panel)

func _menu_label(node_name: String, content: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.position = rect.position
	label.size = rect.size
	label.text = content
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_child(label)
	return label

func _on_time_changed(_hour: int, _minute: int) -> void:
	if menu_open:
		_update_menu()

func _update_menu() -> void:
	var instructions: Label = menu_panel.get_node("Instructions")
	var companions := GameState.party.size() - 1
	var lines := PackedStringArray(["Party: %d companion%s" % [companions, "" if companions == 1 else "s"]])
	lines.append("Battle supplies (up to)")
	for item_id in MENU_POTIONS:
		var potion := MENU_POTIONS[item_id]
		var recovery := BattleManager.format_recovery(Vector2i(potion.hp_restore, potion.mp_restore)).trim_prefix("+")
		lines.append("%s x%d · %s" % [potion.item_name, InventoryManager.get_item_count(item_id), recovery])
	lines.append_array([
		"Corruption Stage: %d" % GameState.corruption_stage,
		"Day %d, %s" % [TimeManager.current_day, TimeManager.get_time_string()],
	])
	instructions.text = "\n".join(lines)
	_update_party_rows()
	_update_aria_status(companions)

func _update_aria_status(companions: int) -> void:
	var aria := GameState.get_party_member("Aria")
	if aria == null:
		return
	var hp := maxi(1, int(GameState.player_stats.get("hp", aria.hp)))
	var mp := maxi(0, int(GameState.player_stats.get("mp", aria.mp)))
	var max_hp := aria.max_hp + BondManager.get_bond_stat_bonus(aria.display_name, "max_hp")
	(menu_panel.get_node("AriaHeader") as Label).text = "Aria   ·   Lv. %d" % aria.level
	(menu_panel.get_node("Gold") as Label).text = "%d G" % GameState.party_gold
	(menu_panel.get_node("HPValue") as Label).text = "HP   %d / %d" % [hp, max_hp]
	(menu_panel.get_node("MPValue") as Label).text = "MP   %d / %d" % [mp, aria.max_mp]
	(menu_panel.get_node("HPBar") as ColorRect).size.x = 209.0 * clampf(float(hp) / maxf(1, max_hp), 0, 1)
	(menu_panel.get_node("MPBar") as ColorRect).size.x = 209.0 * clampf(float(mp) / maxf(1, aria.max_mp), 0, 1)
	(menu_panel.get_node("Clock") as Label).text = "Day %d   ·   %s" % [TimeManager.current_day, TimeManager.get_time_string()]
	(menu_panel.get_node("Condition") as Label).text = "Corruption   ·   %d" % GameState.corruption_stage
	(menu_panel.get_node("StatusFooter") as Label).text = "◆   %s" % ("Traveling solo" if companions == 0 else "%d companion%s" % [companions, "" if companions == 1 else "s"])
	var skills := PackedStringArray()
	for skill in aria.get_available_skills():
		skills.append("%s   ·   %d MP" % [skill.skill_name, skill.mp_cost])
	(menu_panel.get_node("SkillList") as Label).text = "No skills available." if skills.is_empty() else "\n".join(skills)

func _update_party_rows() -> void:
	var vitals := PackedStringArray(["Party HP / MP"])
	var progression := PackedStringArray(["Level / XP"])
	for member_id in GameState.party:
		var member := GameState.get_party_member(member_id)
		if member == null:
			continue
		var hp := member.hp
		var mp := member.mp
		if member_id == "Aria":
			hp = int(GameState.player_stats.get("hp", hp))
			mp = int(GameState.player_stats.get("mp", mp))
		# Use the same ceiling as battles, including the companion's bond bonus.
		var max_hp := member.max_hp + BondManager.get_bond_stat_bonus(member.display_name, "max_hp")
		vitals.append("%s  %d/%d HP  %d/%d MP" % [member.display_name, maxi(1, hp), max_hp, maxi(0, mp), member.max_mp])
		progression.append("Lv. %d  |  %d/%d XP" % [member.level, member.experience, member.get_exp_for_next_level()])
	(menu_panel.get_node("PartyVitals") as Label).text = "\n".join(vitals)
	(menu_panel.get_node("PartyProgression") as Label).text = "\n".join(progression)
