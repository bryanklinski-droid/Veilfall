extends Area2D

signal recruited

func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	shape.shape = circle
	add_child(shape)

	# Temporary scout marker until Elara has an overworld sprite.
	var marker := Polygon2D.new()
	marker.polygon = PackedVector2Array([Vector2(0, -17), Vector2(10, 0), Vector2(0, 12), Vector2(-10, 0)])
	marker.color = Color(0.46, 0.85, 0.75)
	add_child(marker)

	var prompt := Label.new()
	prompt.z_index = 2001
	prompt.text = "Elara\nZ: Recruit"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(-75, -64)
	prompt.size = Vector2(150, 44)
	prompt.add_theme_color_override("font_color", Color(0.79, 1.0, 0.93))
	prompt.add_theme_color_override("font_shadow_color", Color(0.03, 0.08, 0.09))
	prompt.add_theme_constant_override("shadow_offset_x", 1)
	prompt.add_theme_constant_override("shadow_offset_y", 1)
	add_child(prompt)

func interact() -> void:
	if GameState.party.has("Elara"):
		return
	GameState.recruit_companion("Elara")
	if GameState.party.has("Elara"):
		recruited.emit()
		queue_free()
