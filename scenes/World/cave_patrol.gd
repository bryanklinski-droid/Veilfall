extends "res://scenes/World/battle_encounter.gd"

const WALK := [GOBLIN_ART.Pose.STEP_A, GOBLIN_ART.Pose.SIDE, GOBLIN_ART.Pose.STEP_B, GOBLIN_ART.Pose.SIDE]
var patrol_path := Vector2(23, 0)
var phase := 0.0
var sprite_tier := 0
var _anchor := Vector2.ZERO
var _elapsed := 0.0
var _distance := 0.0
var _figures: Array[GOBLIN_ART] = []

func _ready() -> void:
	super._ready()
	_anchor = position
	for i in range(enemy_paths.size()):
		var art := GOBLIN_ART.new()
		art.name = "Goblin%d" % (i + 1)
		art.rank = GOBLIN_ART.rank_for_enemy(enemy_paths[i])
		var side := (i * 2 - 1) if enemy_paths.size() > 1 else 0
		art.position = Vector2(side * 29, side * 5)
		add_child(art)
		_figures.append(art)
	_process(0.0)

func _process(delta: float) -> void:
	var player := get_parent().get_node_or_null("Player")
	if player == null or player.world_text_open or player.menu_open:
		return
	_elapsed += delta
	var cycle := _elapsed * (1.15 + sprite_tier * 0.13) + phase
	var next := _anchor + patrol_path * sin(cycle)
	_distance += position.distance_to(next)
	position = next
	z_index = int(global_position.y)
	var heading := patrol_path.x * cos(cycle)
	for i in range(_figures.size()):
		var step := floori((_distance + i * 8.0) / 5.0) % WALK.size()
		var pose: GOBLIN_ART.Pose = GOBLIN_ART.Pose.SIDE if absf(heading) < 4.0 else WALK[step]
		_figures[i].set_pose(pose, heading < 0.0)

# Spawn one sprite per member above rather than adding a generic marker.
func _add_visual() -> void:
	pass
