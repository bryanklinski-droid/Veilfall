extends Control
## A non-interactive battlefield layer. Combat uses the approved concept art;
## map patrols keep their separate overworld atlas.

const GOBLIN_ART := preload("res://scenes/World/goblin_overworld_sprite.gd")
const CONCEPT_SHEET := preload("res://assets/art/characters/enemies/goblin_concept_sheet.webp")
const CONCEPT_MATTE := preload("res://shaders/goblin_concept_matte.gdshader")
# In rank order: scout, lookout, skirmisher, guard, elite sentry, warlord.
const CONCEPT_FRAMES := [
	Rect2(41, 34, 430, 440), Rect2(500, 40, 464, 430), Rect2(982, 16, 526, 459),
	Rect2(10, 513, 451, 480), Rect2(488, 504, 434, 481), Rect2(967, 502, 555, 490),
]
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
var _concept_foes: Array[TextureRect] = []
var _concept_material := ShaderMaterial.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_concept_material.shader = CONCEPT_MATTE
	resized.connect(refresh)

func configure(enemies: Array[CharacterData], location: String) -> void:
	origin = location
	ranks.clear()
	fallback_portraits.clear()
	for old_foe in _concept_foes:
		if old_foe != null:
			remove_child(old_foe)
			old_foe.queue_free()
	_concept_foes.clear()
	for enemy in enemies:
		var rank := GOBLIN_ART.rank_for_enemy(enemy.resource_path)
		ranks.append(rank)
		fallback_portraits.append(enemy.portrait)
		if rank < 0:
			_concept_foes.append(null)
			continue
		var crop := AtlasTexture.new()
		crop.atlas = CONCEPT_SHEET
		crop.region = enemy_frame(ranks.size() - 1)
		crop.filter_clip = true
		var foe := TextureRect.new()
		foe.texture = crop
		foe.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		foe.material = _concept_material
		foe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		foe.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(foe)
		_concept_foes.append(foe)
	refresh()

func enemy_frame(index: int) -> Rect2:
	if index < 0 or index >= ranks.size() or ranks[index] < 0:
		return Rect2()
	return CONCEPT_FRAMES[ranks[index]]

func _foe_foot(index: int, count: int) -> Vector2:
	return Vector2(size.x * 0.62 * (0.10 + (float(index) + 0.5) * 0.80 / count),
		size.y * (0.81 if count == 1 or index % 2 == 0 else 0.73))

func refresh() -> void:
	var count := _concept_foes.size()
	for index in range(count):
		var foe := _concept_foes[index]
		if foe == null:
			continue
		var foot := _foe_foot(index, count)
		var frame := enemy_frame(index)
		var scale_factor := minf(size.y * 0.71 / frame.size.y, size.x * 0.48 / (count * frame.size.x))
		foe.size = frame.size * scale_factor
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
		var foot := _foe_foot(i, count)
		var cx := foot.x
		var feet := foot.y
		var scale_px := clampf(floorf(minf(h * 0.79, left_width * 0.79 / count) / GOBLIN_ART.FRAME.y), 1.0, 5.0)
		var frame_size := GOBLIN_ART.FRAME * scale_px
		var sprite_box := Rect2(Vector2(roundf(cx - frame_size.x / 2), roundf(feet - frame_size.y * 0.88)), frame_size)
		var defeated := unit.is_defeated()
		var tint := Color(0.65, 0.64, 0.72, 0.28) if defeated else Color.WHITE
		var concept_foe := _concept_foes[i] if i < _concept_foes.size() else null
		var shadow_width := concept_foe.size.x if concept_foe != null else frame_size.x
		_draw_ground_shadow(foot, shadow_width * 0.31, unit == focused_enemy and not defeated)
		if not source_frame.has_area():
			# A non-goblin without authored art gets an emblem, not a reused goblin.
			var portrait := fallback_portraits[i] if i < fallback_portraits.size() else null
			draw_texture_rect(portrait if portrait != null else SEAL, sprite_box.grow(-frame_size.x * 0.14), false, tint)
		var label := manager.get_combat_name(unit)
		var font_size := 17 if w >= 840 else 14
		# The full long boss name remains in the party/enemy information panel.
		if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > left_width * 0.78 / count:
			label = label.get_slice(",", 0)
		var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var text_pos := Vector2(cx - label_width * 0.5, feet + font_size + 9)
		draw_string_outline(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("#17131b"))
		draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#a9a0ac") if defeated else (Color("#ffda99") if unit == focused_enemy else Color("#f4e3cd")))

func _draw_ground_shadow(center: Vector2, radius: float, selected: bool) -> void:
	draw_set_transform(center, 0, Vector2(1, 0.24))
	if selected:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color("#f1c98c"), 3.5, true)
	else:
		draw_circle(Vector2.ZERO, radius, Color(0.06, 0.045, 0.085, 0.62), true, -1, true)
	draw_set_transform(Vector2.ZERO)
