extends Sprite2D

const ATLAS := preload("res://assets/art/world/goblin_overworld.png")
const FRAME := Vector2(56, 56)
enum Rank { SCOUT, LOOKOUT, SKIRMISHER, GUARD, ELITE_SENTRY, WARLORD }
enum Pose { FRONT, SIDE, STEP_A, STEP_B, BACK }

var rank: Rank = Rank.SCOUT

static func rank_for_enemy(enemy_path: String) -> int:
	match enemy_path:
		"res://data/characters/goblin.tres":
			return Rank.SCOUT
		"res://data/characters/cave_lookout.tres":
			return Rank.LOOKOUT
		"res://data/characters/cave_skirmisher.tres":
			return Rank.SKIRMISHER
		"res://data/characters/cave_guard.tres":
			return Rank.GUARD
		"res://data/characters/cave_elite.tres":
			return Rank.ELITE_SENTRY
		"res://data/characters/elite_goblin.tres":
			return Rank.WARLORD
	return -1

func _ready() -> void:
	texture = ATLAS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	region_enabled = true
	region_filter_clip_enabled = true
	offset = Vector2(0, -22) # Keep the feet on the interaction position.
	set_pose(Pose.FRONT)

static func frame_rect(rank_index: int, pose: Pose) -> Rect2:
	return Rect2(Vector2(rank_index, pose) * FRAME, FRAME)

func set_pose(pose: Pose, left: bool = false) -> void:
	region_rect = frame_rect(rank, pose)
	flip_h = left
