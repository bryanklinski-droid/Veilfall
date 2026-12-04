extends Area2D

# Shared by the notice board and other readable landmarks in the prologue.
signal inspected(waypoint: String)

var waypoint: String
var title: String
var verb := "Inspect"
var prompt_offset_y := -72.0
var prompt: Label
var player: Node2D

func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	player = get_parent().get_node_or_null("Player") as Node2D

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 18.0
	shape.shape = circle
	add_child(shape)

	prompt = Label.new()
	prompt.z_index = 2001
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(-130, prompt_offset_y)
	prompt.custom_minimum_size.x = 260
	prompt.text = "%s\nZ: %s" % [title, verb]
	prompt.add_theme_color_override("font_color", Color(1.0, 0.91, 0.69))
	prompt.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.06))
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.hide()
	add_child(prompt)

func _process(_delta: float) -> void:
	prompt.visible = (is_instance_valid(player) and not bool(player.get("world_text_open"))
		and player.global_position.distance_squared_to(global_position) < 64.0 * 64.0)

func interact() -> void:
	inspected.emit(waypoint)
