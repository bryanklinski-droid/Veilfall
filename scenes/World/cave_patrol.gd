extends "res://scenes/World/battle_encounter.gd"

const SPRITES := preload("res://assets/art/world/cave_goblin_patrol.svg")
var patrol_path := Vector2(23, 0)
var phase := 0.0
var sprite_tier := 0
var _anchor := Vector2.ZERO
var _elapsed := 0.0
var _figures: Array[Sprite2D] = []

func _ready() -> void:
	super._ready()
	_anchor = position
	for i in range(enemy_paths.size()):
		var art := Sprite2D.new()
		art.texture = SPRITES
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.region_enabled = true
		art.region_rect = Rect2(sprite_tier * 40, 0, 40, 44)
		var side := (i * 2 - 1) if enemy_paths.size() > 1 else 0
		art.position = Vector2(side * 17, -18 + side * 4)
		art.scale = Vector2.ONE * (1.12 if sprite_tier == 3 else 1.0)
		add_child(art)
		_figures.append(art)
	_process(0.0)

func _process(delta: float) -> void:
	var player := get_parent().get_node_or_null("Player")
	if player == null or player.world_text_open or player.menu_open:
		return
	_elapsed += delta
	var cycle := _elapsed * (1.15 + sprite_tier * 0.13) + phase
	position = _anchor + patrol_path * sin(cycle)
	z_index = int(global_position.y)
	for i in range(_figures.size()):
		_figures[i].flip_h = patrol_path.x * cos(cycle) < 0
		var side := (i * 2 - 1) if _figures.size() > 1 else 0
		_figures[i].position.y = -18 + side * 4 - absf(sin(_elapsed * 9.0 + i * 1.7)) * 2.0

# Patrols use their own sprites; other overworld encounters keep their marker.
func _add_visual() -> void:
	pass
