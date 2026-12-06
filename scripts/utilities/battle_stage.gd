extends Control
## A non-interactive battlefield layer. The goblins use the exact front
## frames of the overworld atlas; nothing in this layer drives combat.

const GOBLIN_ART := preload("res://scenes/World/goblin_overworld_sprite.gd")
const PINE := preload("res://assets/art/world/greyhaven_pine.svg")
const STONE := preload("res://assets/art/world/greyhaven_stone.svg")
const SEAL := preload("res://assets/ui/seal_icon.svg")
const APPROACH := "res://scenes/World/GreyhavenApproach.tscn"
const CAVES := "res://scenes/World/GoblinCaves.tscn"

var origin := ""
var ranks: Array[int] = []
var fallback_portraits: Array[Texture2D] = []
var manager: BattleManager
var focused_enemy: CombatUnit

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)

func configure(enemies: Array[CharacterData], location: String) -> void:
	origin = location
	ranks.clear()
	fallback_portraits.clear()
	for enemy in enemies:
		ranks.append(GOBLIN_ART.rank_for_enemy(enemy.resource_path))
		fallback_portraits.append(enemy.portrait)
	queue_redraw()

func enemy_frame(index: int) -> Rect2:
	if index < 0 or index >= ranks.size() or ranks[index] < 0:
		return Rect2()
	return GOBLIN_ART.frame_rect(ranks[index], GOBLIN_ART.Pose.FRONT)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 1 or h < 1:
		return
	var outdoors := origin == APPROACH
	var cave := origin == CAVES
	draw_rect(Rect2(Vector2.ZERO, size), Color("#293b35") if outdoors else (Color("#322d3e") if cave else Color("#302735")))
	# Frame existing map props as silhouettes behind the foreground sprite atlas.
	var props := 13 if outdoors else 10
	for i in range(props):
		var depth := fmod(float(i) * 0.618034, 1.0)
		var x := (float(i) / float(props - 1)) * w
		var prop := PINE if outdoors else STONE
		var prop_h := h * lerpf(0.48, 1.08, depth)
		var prop_w := prop_h * (0.74 if outdoors else lerpf(1.25, 1.90, depth))
		draw_texture_rect(prop, Rect2(x - prop_w * 0.5, h * (0.69 + depth * 0.08) - prop_h, prop_w, prop_h), false, Color(0.49, 0.53, 0.65, lerpf(0.23, 0.58, depth)))
	draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.63), Vector2(w, h * 0.62), size, Vector2(0, h)]), Color("#27342d") if outdoors else Color("#282335"))
	for i in range(19):
		var mark := fmod(float(i) * 0.381966, 1.0)
		var y := h * (0.66 + fmod(float(i) * 0.071, 0.32))
		var x := mark * w
		draw_line(Vector2(x, y), Vector2(x + w * (0.016 + mark * 0.042), y - 2), Color(0.64, 0.53, 0.59, 0.14), 1.0, true)
	draw_line(Vector2(0, h - 1), Vector2(w, h - 1), Color("#82715c"), 2.0)
	if manager == null:
		return
	var font := ThemeDB.fallback_font
	var count := manager.enemy_units.size()
	var left_width := w * 0.62
	for i in range(count):
		var unit := manager.enemy_units[i]
		var source_frame := enemy_frame(i)
		var cx := left_width * (0.10 + (float(i) + 0.5) * 0.80 / float(count))
		var feet := h * (0.81 if count == 1 or i % 2 == 0 else 0.73)
		var scale_px := clampf(floorf(minf(h * 0.79, left_width * 0.79 / count) / GOBLIN_ART.FRAME.y), 1.0, 5.0)
		var frame_size := GOBLIN_ART.FRAME * scale_px
		var sprite_box := Rect2(Vector2(roundf(cx - frame_size.x / 2), roundf(feet - frame_size.y * 0.88)), frame_size)
		var defeated := unit.is_defeated()
		var tint := Color(0.65, 0.64, 0.72, 0.28) if defeated else Color.WHITE
		_draw_ground_shadow(Vector2(cx, feet), frame_size.x * 0.30, unit == focused_enemy and not defeated)
		if source_frame.has_area():
			draw_texture_rect_region(GOBLIN_ART.ATLAS, sprite_box, source_frame, tint)
		else:
			# A non-goblin without authored art gets an emblem, not a reused goblin.
			var portrait := fallback_portraits[i] if i < fallback_portraits.size() else null
			draw_texture_rect(portrait if portrait != null else SEAL, sprite_box.grow(-frame_size.x * 0.14), false, tint)
		var label := manager.get_combat_name(unit)
		var font_size := 17 if w >= 840 else 14
		# The full long boss name remains in the party/enemy information panel.
		if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > left_width * 0.78 / count:
			label = label.get_slice(",", 0)
		var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var text_pos := Vector2(cx - label_width * 0.5, feet + font_size + 4)
		draw_string_outline(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("#17131b"))
		draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#a9a0ac") if defeated else (Color("#ffda99") if unit == focused_enemy else Color("#f4e3cd")))

func _draw_ground_shadow(center: Vector2, radius: float, selected: bool) -> void:
	draw_set_transform(center, 0, Vector2(1, 0.24))
	if selected:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color("#f1c98c"), 3.5, true)
	else:
		draw_circle(Vector2.ZERO, radius, Color(0.06, 0.045, 0.085, 0.62), true, -1, true)
	draw_set_transform(Vector2.ZERO)
