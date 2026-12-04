extends Area2D

const GOBLIN_ART := preload("res://scenes/World/goblin_overworld_sprite.gd")

# A one-time overworld battle marker. All progression is stored in SaveManager's
# existing world_progress dictionary; no new autoload is required.
@export var encounter_id := ""
@export var encounter_name := "Hostile presence"
@export var enemy_paths: Array[String] = []
@export var capture_on_defeat := false
@export var standard_recovery := false
@export var enemy_path := "res://data/characters/goblin.tres"

func _ready() -> void:
	if encounter_id.is_empty():
		push_warning("An encounter marker has no ID.")
		queue_free()
		return
	if GameState.world_progress.completed_events.has("encounter_" + encounter_id):
		queue_free()
		return
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 28.0
	shape.shape = circle
	add_child(shape)

	_add_visual()

func _add_visual() -> void:
	var goblin_rank := GOBLIN_ART.rank_for_enemy(enemy_path)
	if goblin_rank >= 0:
		var sprite := GOBLIN_ART.new()
		sprite.name = "GoblinSprite"
		sprite.rank = goblin_rank
		z_index = int(global_position.y)
		add_child(sprite)
		return
	var marker := Polygon2D.new()
	marker.polygon = PackedVector2Array([Vector2(0, -20), Vector2(17, -4), Vector2(11, 15), Vector2(-11, 15), Vector2(-17, -4)])
	marker.color = Color(0.69, 0.22, 0.37, 0.85)
	add_child(marker)

func interact() -> void:
	if encounter_id.is_empty() or GameState.world_progress.completed_events.has("encounter_" + encounter_id):
		return
	if not enemy_path.begins_with("res://data/characters/") or not enemy_path.ends_with(".tres") or not ResourceLoader.exists(enemy_path):
		push_warning("Encounter %s has an invalid enemy resource." % encounter_id)
		return
	var player := get_parent().get_node_or_null("Player") as Node2D
	if player == null:
		return
	var start := player.global_position
	var origin := get_tree().current_scene.scene_file_path
	if get_tree().change_scene_to_file("res://scenes/battle/Battle.tscn") != OK:
		return
	GameState.world_progress["return_position"] = [start.x, start.y]
	GameState.world_progress["pending_encounter"] = {
		"id": encounter_id,
		"enemy_path": enemy_path,
		"return_scene": origin,
		"standard_recovery": standard_recovery,
		"enemy_paths": enemy_paths,
		"capture_on_defeat": capture_on_defeat,
	}
	SaveManager.save_game()
