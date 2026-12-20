extends Control
## A non-interactive battlefield layer. Combat uses the approved concept art;
## map patrols keep their separate overworld atlas.

const GOBLIN_ART := preload("res://scenes/World/goblin_overworld_sprite.gd")
# Keep this order aligned with GOBLIN_ART.Rank. These PNGs already have alpha.
const GOBLIN_CUTOUTS: Array[Texture2D] = [
	preload("res://assets/art/characters/enemies/goblin_battle/scout.png"),
	preload("res://assets/art/characters/enemies/goblin_battle/lookout.png"),
	preload("res://assets/art/characters/enemies/goblin_battle/skirmisher.png"),
	preload("res://assets/art/characters/enemies/goblin_battle/guard.png"),
	preload("res://assets/art/characters/enemies/goblin_battle/elite_sentry.png"),
	preload("res://assets/art/characters/enemies/goblin_battle/warlord.png"),
]
const PINE := preload("res://assets/art/world/greyhaven_pine.svg")
const STONE := preload("res://assets/art/world/greyhaven_stone.svg")
const SEAL := preload("res://assets/ui/seal_icon.svg")
const APPROACH := "res://scenes/World/GreyhavenApproach.tscn"
const CAVES := "res://scenes/World/GoblinCaves.tscn"

var origin := ""
var fallback_portraits: Array[Texture2D] = []
var manager: BattleManager
var focused_enemy: CombatUnit
var _concept_foes: Array[TextureRect] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(refresh)

func configure(enemies: Array[CharacterData], location: String) -> void:
	origin = location
	fallback_portraits.clear()
	for old_foe in _concept_foes:
		if old_foe != null:
			remove_child(old_foe)
			old_foe.queue_free()
	_concept_foes.clear()
	for enemy in enemies:
		var rank := GOBLIN_ART.rank_for_enemy(enemy.resource_path)
		fallback_portraits.append(enemy.portrait)
		if rank < 0:
			_concept_foes.append(null)
			continue
		var foe := TextureRect.new()
		foe.texture = GOBLIN_CUTOUTS[rank]
		foe.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		foe.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(foe)
		_concept_foes.append(foe)
	refresh()

func _label_font_size() -> int:
	return 17 if size.x >= 840 else 14

func target_name(unit: CombatUnit) -> String:
	var full_name := manager.get_combat_name(unit)
	# Keep the stage and picker names identical even if the window resizes.
	if origin == CAVES and manager.enemy_units.size() > 1:
		return full_name.trim_prefix("Goblin ")
	return full_name

func _foe_foot(index: int, count: int) -> Vector2:
	var font := ThemeDB.fallback_font
	var max_foot_y := size.y - font.get_height(_label_font_size()) - 8.0
	var ideal_y := size.y * (0.81 if count == 1 or index % 2 == 0 else 0.73)
	return Vector2(size.x * 0.62 * (0.10 + (float(index) + 0.5) * 0.80 / count),
		maxf(0.0, minf(ideal_y, max_foot_y)))

func _foe_label(index: int, count: int) -> String:
	var label := target_name(manager.enemy_units[index])
	var width := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _label_font_size()).x
	return label.get_slice(",", 0) if width > size.x * 0.62 * 0.78 / count else label

func _foe_label_rect(index: int, count: int) -> Rect2:
	var font := ThemeDB.fallback_font
	var font_size := _label_font_size()
	var width := font.get_string_size(_foe_label(index, count), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var foot := _foe_foot(index, count)
	return Rect2(foot.x - width * 0.5, foot.y + 3.0, width, font.get_height(font_size))

func refresh() -> void:
	var count := _concept_foes.size()
	for index in range(count):
		var foe := _concept_foes[index]
		if foe == null:
			continue
		var foot := _foe_foot(index, count)
		var frame_size := foe.texture.get_size()
		var scale_factor := minf(minf(size.y * 0.71, foot.y) / frame_size.y, size.x * 0.48 / (count * frame_size.x))
		foe.size = frame_size * scale_factor
		foe.position = Vector2(foot.x - foe.size.x * 0.5, foot.y - foe.size.y * 0.97)
		var defeated := manager != null and index < manager.enemy_units.size() and manager.enemy_units[index].is_defeated()
		foe.modulate = Color(0.65, 0.64, 0.72, 0.28) if defeated else Color.WHITE
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 1 or h < 1:
		return
	var outdoors := origin == APPROACH
	var cave := origin == CAVES
	draw_rect(Rect2(Vector2.ZERO, size), Color("#293b35") if outdoors else (Color("#322d3e") if cave else Color("#302735")))
	# Frame existing map props as silhouettes behind the foreground cutouts.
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
		var foot := _foe_foot(i, count)
		var scale_px := minf(5.0, minf(foot.y, left_width * 0.79 / count) / GOBLIN_ART.FRAME.y)
		var frame_size := GOBLIN_ART.FRAME * scale_px
		var sprite_box := Rect2(Vector2(roundf(foot.x - frame_size.x / 2), roundf(foot.y - frame_size.y * 0.88)), frame_size)
		var defeated := unit.is_defeated()
		var tint := Color(0.65, 0.64, 0.72, 0.28) if defeated else Color.WHITE
		var concept_foe := _concept_foes[i] if i < _concept_foes.size() else null
		var shadow_width := concept_foe.size.x if concept_foe != null else frame_size.x
		_draw_ground_shadow(foot, shadow_width * 0.31, unit == focused_enemy and not defeated)
		if concept_foe == null:
			# A non-goblin without authored art gets an emblem, not a reused goblin.
			var portrait := fallback_portraits[i] if i < fallback_portraits.size() else null
			draw_texture_rect(portrait if portrait != null else SEAL, sprite_box.grow(-frame_size.x * 0.14), false, tint)
		var label := _foe_label(i, count)
		var font_size := _label_font_size()
		var label_rect := _foe_label_rect(i, count)
		var text_pos := label_rect.position + Vector2(0.0, font.get_ascent(font_size))
		draw_string_outline(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("#17131b"))
		draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#a9a0ac") if defeated else (Color("#ffda99") if unit == focused_enemy else Color("#f4e3cd")))

func _draw_ground_shadow(center: Vector2, radius: float, selected: bool) -> void:
	draw_set_transform(center, 0, Vector2(1, 0.18))
	draw_circle(Vector2.ZERO, radius, Color(0.06, 0.045, 0.085, 0.62), true, -1, true)
	if selected:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color("#f1c98c"), 2.5, true)
	draw_set_transform(Vector2.ZERO)
