extends "res://scenes/World/battle_encounter.gd"

# A stride covers two footfalls. The lighter entrance enemies take quicker
# steps; trained guards and armored sentries keep their feet down longer.
const STRIDE_PX: Array[float] = [13.0, 17.0, 20.0, 23.0]
const CONTACT_FRACTION: Array[float] = [0.22, 0.28, 0.34, 0.38]
const TURN_SPEED_PX := 5.5
const PATROL_CENTER_CLEARANCE := 64.0
const FIGURE_CLEARANCE := 44.0
var patrol_path := Vector2(23, 0)
var phase := 0.0
var sprite_tier := 0
var _anchor := Vector2.ZERO
var _elapsed := 0.0
var _distance := 0.0
var _figures: Array[GOBLIN_ART] = []

static func _figure_offset(index: int, count: int) -> Vector2:
	var side := (index * 2 - 1) if count > 1 else 0
	return Vector2(side * 29, side * 5)

static func has_room_to_respawn(player_position: Vector2, origin: Vector2, path: Vector2, count: int) -> bool:
	if player_position.distance_to(origin) < PATROL_CENTER_CLEARANCE:
		return false
	# A pair can reach farther than its encounter marker. Leave room for
	# each figure along its own route, regardless of the first step's pose.
	for index in range(count):
		var center := origin + _figure_offset(index, count)
		var nearest := Geometry2D.get_closest_point_to_segment(player_position, center - path, center + path)
		if player_position.distance_to(nearest) < FIGURE_CLEARANCE:
			return false
	return true

func _ready() -> void:
	super._ready()
	_anchor = position
	for i in range(enemy_paths.size()):
		var art := GOBLIN_ART.new()
		art.name = "Goblin%d" % (i + 1)
		art.rank = GOBLIN_ART.rank_for_enemy(enemy_paths[i])
		art.position = _figure_offset(i, enemy_paths.size())
		add_child(art)
		_figures.append(art)
	_process(0.0)

func _process(delta: float) -> void:
	var player := get_parent().get_node_or_null("Player")
	if player == null or player.world_text_open or player.menu_open:
		return
	_elapsed += delta
	var rate := 1.15 + sprite_tier * 0.13
	var cycle := _elapsed * rate + phase
	var across := sin(cycle)
	var next := _anchor + patrol_path * across
	_distance += position.distance_to(next)
	position = next
	z_index = int(global_position.y)
	var horizontal_speed := patrol_path.x * rate * cos(cycle)
	for i in range(_figures.size()):
		var pose := pose_at(sprite_tier, _distance, i, horizontal_speed, across)
		var side_on := pose != GOBLIN_ART.Pose.FRONT and pose != GOBLIN_ART.Pose.BACK
		_figures[i].set_pose(pose, side_on and horizontal_speed < 0.0)

static func pose_at(tier: int, distance_px: float, member: int, horizontal_speed: float, across: float) -> GOBLIN_ART.Pose:
	# As the path eases to a stop at its ends, turn through a full-body view
	# rather than mirroring the profile in place.
	if absf(horizontal_speed) < TURN_SPEED_PX:
		return GOBLIN_ART.Pose.FRONT if across >= 0.0 else GOBLIN_ART.Pose.BACK
	# Distance-driven cycles stay planted if the patrol stops and don't depend
	# on frame rate. Partners start almost half a stride out of sync.
	var progress := fposmod(distance_px / STRIDE_PX[tier] + float(member) * 0.43, 1.0)
	var contact := CONTACT_FRACTION[tier]
	if progress < contact:
		return GOBLIN_ART.Pose.STEP_A
	if progress >= 0.5 and progress < 0.5 + contact:
		return GOBLIN_ART.Pose.STEP_B
	return GOBLIN_ART.Pose.SIDE

# Spawn one sprite per member above rather than adding a generic marker.
func _add_visual() -> void:
	pass
