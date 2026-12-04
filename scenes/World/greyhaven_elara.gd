extends Area2D

signal recruited

const ELARA_FRONT := preload("res://assets/art/characters/elara_front.png")
const PROMPT_RANGE := 65.0

var player: Node2D
var prompt: Label

func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	shape.shape = circle
	add_child(shape)

	player = get_parent().get_node_or_null("Player") as Node2D

	var shadow := Polygon2D.new()
	shadow.name = "FootShadow"
	var shadow_points := PackedVector2Array()
	for index in range(18):
		var angle := TAU * float(index) / 18.0
		shadow_points.append(Vector2(cos(angle) * 19.0, sin(angle) * 5.0))
	shadow.polygon = shadow_points
	shadow.color = Color(0.02, 0.025, 0.016, 0.48)
	shadow.z_index = 2
	add_child(shadow)

	var sprite := Sprite2D.new()
	sprite.name = "ElaraSprite"
	sprite.texture = ELARA_FRONT
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset.y = -float(ELARA_FRONT.get_height()) * 0.5
	sprite.z_index = clampi(int(global_position.y), 0, 2000)
	add_child(sprite)

	prompt = Label.new()
	prompt.name = "RecruitPrompt"
	prompt.z_index = 2001
	prompt.text = "Elara\nZ: Recruit"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(-75, -124)
	prompt.custom_minimum_size.x = 150
	prompt.add_theme_color_override("font_color", Color(0.83, 0.95, 0.90))
	prompt.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.07))
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.hide()
	add_child(prompt)

func _process(_delta: float) -> void:
	prompt.visible = (is_instance_valid(player)
		and not bool(player.get("world_text_open"))
		and not bool(player.get("menu_open"))
		and player.global_position.distance_squared_to(global_position) < PROMPT_RANGE * PROMPT_RANGE)

func interact() -> void:
	if GameState.party.has("Elara"):
		return
	GameState.recruit_companion("Elara")
	if GameState.party.has("Elara"):
		recruited.emit()
		queue_free()
