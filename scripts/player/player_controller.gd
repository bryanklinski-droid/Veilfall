extends CharacterBody2D

@export var move_speed: float = 180.0
@onready var interaction_area: Area2D = $InteractionArea
@onready var sprite: AnimatedSprite2D = $Sprite2D

const SPRITE_BASE_POSITION := Vector2(0.0, -35.0)
const SPRITE_BASE_SCALE := Vector2(0.15, 0.15)
const MENU_POTIONS: Dictionary[String, ItemData] = {
	"small_potion": preload("res://data/items/small_potion.tres"),
	"large_potion": preload("res://data/items/large_potion.tres"),
	"mana_potion": preload("res://data/items/mana_potion.tres"),
}

var menu_open := false
var world_text_open := false
var menu_layer: CanvasLayer
var menu_panel: Panel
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
	if menu_open:
		var backdrop := get_tree().current_scene.get_node_or_null("HUD/Backdrop") as Control
		menu_panel.position.y = maxf(174.0, backdrop.get_rect().end.y + 18.0) if backdrop else 174.0
		_update_menu()

func _create_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)

	menu_panel = Panel.new()
	menu_panel.position = Vector2(40, 174)
	menu_panel.size = Vector2(720, 320)
	menu_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.04, 0.06)
	menu_panel.add_theme_stylebox_override("panel", style)
	menu_layer.add_child(menu_panel)

	var title := Label.new()
	title.position = Vector2(20, 15)
	title.text = "VEILFALL — MENU"
	title.add_theme_font_size_override("font_size", 24)
	menu_panel.add_child(title)

	var instructions := Label.new()
	instructions.name = "Instructions"
	instructions.position = Vector2(20, 60)
	instructions.size = Vector2(193, 240)
	instructions.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	menu_panel.add_child(instructions)

	var vitals := Label.new()
	vitals.name = "PartyVitals"
	vitals.position = Vector2(218, 60)
	vitals.size = Vector2(287, 240)
	vitals.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	menu_panel.add_child(vitals)

	var progression := Label.new()
	progression.name = "PartyProgression"
	progression.position = Vector2(523, 60)
	progression.size = Vector2(177, 240)
	progression.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	menu_panel.add_child(progression)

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
		"Arrow Keys — Move",
		"Z Interact  ·  X Close",
	])
	instructions.text = "\n".join(lines)
	_update_party_rows()

func _update_party_rows() -> void:
	var vitals := PackedStringArray(["Party HP / MP", ""])
	var progression := PackedStringArray(["Level / XP", ""])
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
