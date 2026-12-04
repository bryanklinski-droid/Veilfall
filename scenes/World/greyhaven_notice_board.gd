extends Area2D

signal reward_claimed

const CLAIMED_EVENT := "greyhaven_patrol_bounty_claimed"
const BOUNTY_GOLD := 50

var patrol_count: int
var patrols_cleared: int
var prompt: Label

func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 21.0
	shape.shape = circle
	add_child(shape)

	prompt = Label.new()
	prompt.z_index = 2001
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(-150, -88)
	prompt.size.x = 300
	prompt.add_theme_color_override("font_color", Color(1.0, 0.91, 0.69))
	prompt.add_theme_color_override("font_shadow_color", Color(0.08, 0.06, 0.03))
	prompt.add_theme_constant_override("shadow_offset_y", 2)
	add_child(prompt)
	_refresh_prompt()

func interact() -> void:
	if GameState.world_progress.completed_events.has(CLAIMED_EVENT) or patrol_count <= 0 or patrols_cleared < patrol_count:
		return
	# Save the reward and claim flag together so Continue cannot pay twice.
	GameState.party_gold += BOUNTY_GOLD
	GameState.record_completed_event(CLAIMED_EVENT)
	_refresh_prompt()
	reward_claimed.emit()

func _refresh_prompt() -> void:
	if GameState.world_progress.completed_events.has(CLAIMED_EVENT):
		prompt.text = "Greyhaven Notice Board\nBounty collected"
	elif patrols_cleared >= patrol_count and patrol_count > 0:
		prompt.text = "Greyhaven Notice Board\nZ: Claim %d gold" % BOUNTY_GOLD
	else:
		prompt.text = "Greyhaven Notice Board\nClear the patrols (%d/%d)" % [patrols_cleared, patrol_count]
