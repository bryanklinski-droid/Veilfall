extends Area2D

# Landmarks are discovered visually. They only show text after interaction.
signal inspected(waypoint: String)

var waypoint: String

func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0
	monitoring = false

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 18.0
	shape.shape = circle
	add_child(shape)

func interact() -> void:
	inspected.emit(waypoint)
