class_name BattleUI
extends CanvasLayer

signal action_selected(action: String, target: CombatUnit)
signal result_confirmed(retry_save: bool)

const BATTLE_STAGE := preload("res://scripts/utilities/battle_stage.gd")
const RECENT_LIMIT := 3
const COMPACT_HEIGHT := 600.0
const STATUS_GROUP_GAP := 24
const PARTY_COLUMN_GAP := 18

var battle_manager: BattleManager
var selected_skill: SkillData = null
var selected_item_id := ""
var waiting_for_input := false
var enemy_status_label: Label
var _status_groups: BoxContainer
var _party_status: Label
var _party_status_extra: Label
var _party_lines: Array[String] = []
var _party_compact_lines: Array[String] = []
var _party_heading: Label
var _lane: BoxContainer
var _compact := false
var message_label: Label
var keyboard_hint: Label
var active_portrait: TextureRect
var _foreground_battle_sprite := false
var _go_back := Callable()
var _choice_focus: StyleBoxFlat
var choices: VBoxContainer
var _recent_combat: Array[String] = []
var _recent_panel: PanelContainer
var _short_screen := false
var scout_warning: Label
var _recent_title: Label
var _sidebar: VBoxContainer
var _recent_rows: Array[Label] = []
var _screen_margin: MarginContainer
var _column: VBoxContainer
var _details: VBoxContainer
var _stage := BATTLE_STAGE.new()
var _action_scroll: ScrollContainer
var _showing_rescue_action := false
var _showing_skill_list := false
var _showing_result := false
var _showing_save_retry := false
var _battle_heading: Label

func _ready() -> void:
	if battle_manager == null:
		battle_manager = get_parent().get_node_or_null("BattleManager")
	_build_ui()
	if battle_manager != null:
		battle_manager.turn_changed.connect(_on_turn_changed)
		battle_manager.unit_acted.connect(_on_unit_acted)
		battle_manager.unit_defeated.connect(_on_unit_defeated)
		battle_manager.combat_message.connect(_record_combat_message)
		battle_manager.battle_started.connect(_reset_combat_history)
	update_battle_display()

func configure_battlefield(enemies: Array[CharacterData], origin: String) -> void:
	_stage.configure(enemies, origin)
	match origin:
		"res://scenes/World/GreyhavenApproach.tscn":
			_battle_heading.text = "GREYHAVEN APPROACH"
		"res://scenes/World/GoblinCaves.tscn":
			_battle_heading.text = "GOBLIN CAVES"
		"res://scenes/World/ShadowCrypt.tscn":
			_battle_heading.text = "SHADOW CRYPT"

func _build_ui() -> void:
	_choice_focus = StyleBoxFlat.new()
	_choice_focus.draw_center = false
	_choice_focus.border_color = Color(0.86, 0.67, 1.0)
	_choice_focus.set_border_width_all(2)
	_choice_focus.set_corner_radius_all(3)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.045, 0.035, 0.075)
	root.add_child(backdrop)

	_screen_margin = MarginContainer.new()
	_screen_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_screen_margin)

	_column = VBoxContainer.new()
	_screen_margin.add_child(_column)

	var header := HBoxContainer.new()
	_column.add_child(header)
	_battle_heading = Label.new()
	_battle_heading.text = "VEILFALL  |  BATTLE"
	_battle_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_battle_heading.add_theme_font_size_override("font_size", 22)
	_battle_heading.add_theme_color_override("font_color", Color("#e9d0ae"))
	header.add_child(_battle_heading)

	keyboard_hint = Label.new()
	keyboard_hint.text = "UP / DOWN Select    Z Confirm    X Back"
	keyboard_hint.add_theme_font_size_override("font_size", 15)
	keyboard_hint.add_theme_color_override("font_color", Color(0.81, 0.78, 0.89))
	header.add_child(keyboard_hint)

	_stage.name = "Battlefield"
	_stage.manager = battle_manager
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(_stage)
	active_portrait = TextureRect.new()
	active_portrait.name = "ActivePartyPortrait"
	active_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	active_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	active_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	active_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(active_portrait)
	_stage.resized.connect(_layout_active_party_art)
	_layout_active_party_art()

	var menu_frame := PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#172132")
	frame_style.border_color = Color("#9d805b")
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(5)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		frame_style.set_content_margin(side, 8.0)
	menu_frame.add_theme_stylebox_override("panel", frame_style)
	_column.add_child(menu_frame)

	_lane = BoxContainer.new()
	_lane.add_theme_constant_override("separation", 18)
	menu_frame.add_child(_lane)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lane.add_child(_details)

	_sidebar = VBoxContainer.new()
	_sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sidebar.size_flags_stretch_ratio = 1.4
	_sidebar.add_theme_constant_override("separation", 6)
	_lane.add_child(_sidebar)
	_status_groups = BoxContainer.new()
	_sidebar.add_child(_status_groups)

	var party_group := _add_status_group("PARTY")
	_party_heading = party_group.get_child(0) as Label
	var party_columns := HBoxContainer.new()
	party_columns.add_theme_constant_override("separation", PARTY_COLUMN_GAP)
	party_group.add_child(party_columns)
	_party_status = _add_status_label(party_columns)
	_party_status_extra = _add_status_label(party_columns)
	enemy_status_label = _add_status_label(_add_status_group("ENEMIES"))

	scout_warning = Label.new()
	scout_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scout_warning.add_theme_font_size_override("font_size", 16)
	scout_warning.add_theme_color_override("font_color", Color("#ffd398"))
	scout_warning.hide()
	_sidebar.add_child(scout_warning)
	_sidebar.move_child(scout_warning, 0)

	message_label = Label.new()
	message_label.text = "Choose an action."
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.custom_minimum_size.y = 52
	message_label.add_theme_font_size_override("font_size", 20)
	message_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.72))
	_details.add_child(message_label)

	var scroll := ScrollContainer.new()
	_action_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 44.0
	_details.add_child(scroll)

	choices = VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 8)
	scroll.add_child(choices)

	# Keep combat outcomes separate from transient controls and turn prompts.
	# The log lives under the status panel and never takes focus from the choices.
	_recent_panel = PanelContainer.new()
	_recent_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.083, 0.060, 0.123)
	panel_style.border_color = Color(0.26, 0.19, 0.35)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(5)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel_style.set_content_margin(side, 9.0 if side in [SIDE_LEFT, SIDE_RIGHT] else 6.0)
	_recent_panel.add_theme_stylebox_override("panel", panel_style)
	_sidebar.add_child(_recent_panel)

	var history := VBoxContainer.new()
	history.name = "RecentCombat"
	history.mouse_filter = Control.MOUSE_FILTER_IGNORE
	history.add_theme_constant_override("separation", 2)
	_recent_panel.add_child(history)
	_recent_title = Label.new()
	_recent_title.text = "RECENT COMBAT"
	_recent_title.add_theme_color_override("font_color", Color(0.86, 0.67, 1.0))
	history.add_child(_recent_title)
	for index in range(RECENT_LIMIT):
		var row := Label.new()
		row.name = "Entry%d" % index
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.max_lines_visible = 2
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_theme_color_override("font_color", Color(0.98, 0.92, 0.88) if index == 0 else Color(0.89, 0.84, 0.93))
		history.add_child(row)
		_recent_rows.append(row)
	get_viewport().size_changed.connect(_layout_screen)
	_layout_screen()

func _add_status_group(title: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color(0.86, 0.67, 1.0))
	group.add_child(heading)
	_status_groups.add_child(group)
	return group

func _add_status_label(parent: Container) -> Label:
	var label := Label.new()
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.add_theme_color_override("font_color", Color(0.9, 0.89, 0.95))
	parent.add_child(label)
	return label

func _screen_extent() -> Vector2:
	return get_viewport().get_visible_rect().size.min(Vector2(get_window().size))

func _layout_screen() -> void:
	var extent := _screen_extent()
	_short_screen = get_viewport().get_visible_rect().size.y < 320.0
	_compact = extent.y < COMPACT_HEIGHT or extent.x < 840.0
	for side in ["left", "right", "top", "bottom"]:
		_screen_margin.add_theme_constant_override("margin_" + side, 8 if _compact else 14)
	_column.add_theme_constant_override("separation", 5 if _compact else 9)
	_details.add_theme_constant_override("separation", 4 if _compact else 7)
	_battle_heading.add_theme_font_size_override("font_size", 18 if _compact else 22)
	keyboard_hint.add_theme_font_size_override("font_size", 12 if _short_screen else (14 if _compact else 15))
	scout_warning.add_theme_font_size_override("font_size", 14 if _short_screen else 16)
	for label in [_party_status, _party_status_extra, enemy_status_label]:
		label.add_theme_font_size_override("font_size", 14 if _short_screen else (16 if _compact else 17))
		label.add_theme_constant_override("line_spacing", 0)
	message_label.custom_minimum_size.y = 22.0 if _compact else 29.0
	_fit_primary_actions()
	_layout_result_sidebar()
	_recent_title.add_theme_font_size_override("font_size", 13)
	for row in _recent_rows:
		row.add_theme_font_size_override("font_size", 17)
	_layout_status()
	_refresh_turn_prompt()
	_refresh_combat_history()

func _layout_result_sidebar() -> void:
	# On compact results, vitals matter more than the defeated enemy and action log.
	var compact_result := _showing_result and _compact
	# A six-member result needs the full width for reward and level-up text.
	# The combat stage is no longer interactive, so reclaim its height only
	# for the shortest full-party result. Keep vitals above the Continue row.
	var stacked_result := _stacked_result()
	_lane.vertical = stacked_result
	_lane.add_theme_constant_override("separation", 6 if stacked_result else 18)
	_lane.move_child(_sidebar, 0 if stacked_result else 1)
	# At the shortest size, save warnings and retry choices also take
	# priority over the inactive battlefield and location heading.
	var short_full_result := compact_result and _short_screen and _dense_party_status()
	_stage.visible = not short_full_result
	_battle_heading.get_parent().visible = not short_full_result
	_sidebar.visible = not (_showing_save_retry and _compact)
	_sidebar.size_flags_stretch_ratio = 0.75 if compact_result else 1.4
	(enemy_status_label.get_parent() as Control).visible = not compact_result

func _stacked_result() -> bool:
	return _showing_result and _compact and _short_screen and _dense_party_status() and not _showing_save_retry

func _dense_party_status() -> bool:
	return _party_lines.size() > 3 and get_viewport().get_visible_rect().size.y < 400.0

func _layout_status() -> void:
	# The information panel is next to the commands, never over the sprites.
	var available := (get_viewport().get_visible_rect().size.x - (46 if _compact else 62)) * (1.4 / 2.4)
	var dense := _dense_party_status()
	_sidebar.add_theme_constant_override("separation", 3 if dense and _short_screen and scout_warning.visible else 6)
	var lines := _party_compact_lines if dense else _party_lines
	_party_heading.text = "PARTY  |  HP · MP" if dense else "PARTY"
	var columns := _party_status.get_parent() as HBoxContainer
	columns.add_theme_constant_override("separation", 8 if dense else PARTY_COLUMN_GAP)
	for label in [_party_status, _party_status_extra, enemy_status_label]:
		label.add_theme_font_size_override("font_size", 12 if dense else (14 if _short_screen else (16 if _compact else 17)))
	for heading in [_party_heading, enemy_status_label.get_parent().get_child(0) as Label]:
		heading.add_theme_font_size_override("font_size", 12 if dense else 17)
	var split := lines.size() > 3
	var cut := ceili(lines.size() / 2.0) if split else lines.size()
	_party_status.text = "\n".join(lines.slice(0, cut))
	_party_status_extra.text = "\n".join(lines.slice(cut))
	var enemy_width := enemy_status_label.get_minimum_size().x
	var party_width := _party_status.get_minimum_size().x
	var extra_width := _party_status_extra.get_minimum_size().x + (8 if dense else PARTY_COLUMN_GAP)
	if split and not dense and party_width + extra_width > available:
		split = false
		_party_status.text = "\n".join(_party_lines)
		party_width = _party_status.get_minimum_size().x
	_party_status_extra.visible = split
	_status_groups.vertical = party_width + (extra_width if split else 0.0) + STATUS_GROUP_GAP + enemy_width > available
	_status_groups.add_theme_constant_override("separation", 3 if _status_groups.vertical else STATUS_GROUP_GAP)

func _input(event: InputEvent) -> void:
	if not waiting_for_input or not event is InputEventKey or not event.pressed:
		return
	match event.physical_keycode:
		KEY_UP, KEY_DOWN:
			get_viewport().set_input_as_handled()
			_move_choice_focus(1 if event.physical_keycode == KEY_DOWN else -1)
		KEY_Z:
			get_viewport().set_input_as_handled()
			if event.echo:
				return
			var button := get_viewport().gui_get_focus_owner() as Button
			if button != null and button.get_parent() == choices and not button.disabled:
				button.pressed.emit()
		KEY_X, KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if not event.echo and _go_back.is_valid():
				_go_back.call()

func _move_choice_focus(direction: int) -> void:
	var buttons: Array[Button] = []
	for child in choices.get_children():
		if child is Button and child.visible and not child.disabled:
			buttons.append(child)
	if buttons.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var selected := buttons.find(focused)
	var next := 0 if selected < 0 else clampi(selected + direction, 0, buttons.size() - 1)
	buttons[next].grab_focus()

func update_battle_display() -> void:
	if battle_manager == null or enemy_status_label == null:
		return
	var threatened := battle_manager.scout_grab_target
	scout_warning.visible = threatened != null and not threatened.is_defeated() and not battle_manager.battle_over
	scout_warning.text = "Scout targets %s. Grab is unblockable." % battle_manager.get_combat_name(threatened) if scout_warning.visible else ""
	_party_lines.clear()
	_party_compact_lines.clear()
	for unit in battle_manager.party_units:
		var tag := "  [GRABBED]" if unit.is_restrained else ""
		if not battle_manager.battle_over:
			if unit.is_defeated():
				tag = "  [KNOCKED OUT]"
			elif unit.is_defending:
				tag += "  [DEFENDING]"
		_party_lines.append("%s    HP %d/%d   MP %d/%d%s" % [battle_manager.get_combat_name(unit), unit.current_hp, unit.character_data.max_hp, unit.current_mp, unit.character_data.max_mp, tag])
		var short_tag := ("  [GRABBED]" if unit.is_restrained and not unit.is_defeated() else tag).replace("  [KNOCKED OUT]", " [KO]").replace("  [DEFENDING]", " [Def]").replace("  [GRABBED]", " [Grab]")
		_party_compact_lines.append("%s %d/%d · %d/%d%s" % [battle_manager.get_combat_name(unit), unit.current_hp, unit.character_data.max_hp, unit.current_mp, unit.character_data.max_mp, short_tag])
	var enemy_lines := PackedStringArray()
	for unit in battle_manager.enemy_units:
		var tag := " [DEFEATED]" if unit.is_defeated() else ""
		enemy_lines.append("%s    HP %d/%d%s" % [battle_manager.get_combat_name(unit), maxi(0, unit.current_hp), unit.character_data.max_hp, tag])
	enemy_status_label.text = "\n".join(enemy_lines)
	_layout_status()
	_stage.refresh()

func _turn_prompt(unit: CombatUnit) -> String:
	return ("%s's turn." if _short_screen or _dense_party_status() else "%s's turn — choose an action.") % battle_manager.get_combat_name(unit)

func _refresh_turn_prompt() -> void:
	# Resizing during an action menu must not keep the longer, wider turn prompt.
	# Leave targeting, item descriptions and other messages unchanged.
	if battle_manager == null or battle_manager.current_unit == null:
		return
	var name := battle_manager.get_combat_name(battle_manager.current_unit)
	if message_label.text in ["%s's turn." % name, "%s's turn — choose an action." % name]:
		show_message(_turn_prompt(battle_manager.current_unit))

func show_action_menu(unit: CombatUnit, focus_action := "") -> void:
	if unit == null or battle_manager == null or battle_manager.battle_over:
		return
	waiting_for_input = true
	selected_skill = null
	selected_item_id = ""
	_clear_choices()
	if unit.is_restrained:
		show_message("%s is grabbed. Waiting uses a turn." % battle_manager.get_combat_name(unit))
		_add_choice("Struggle (escape by the second try)", Callable(self, "_choose_action").bind("struggle"))
		_add_choice("Wait and see", Callable(self, "_choose_action").bind("wait"))
		_add_choice("Give up", Callable(self, "_choose_action").bind("give_up"))
		return
	show_message(_turn_prompt(unit))
	_add_choice("Attack", Callable(self, "_choose_action").bind("attack"))
	var skill := _add_choice("Skill", Callable(self, "_choose_action").bind("skill"))
	var item := _add_choice("Item", Callable(self, "_choose_action").bind("item"))
	if focus_action == "skill":
		skill.grab_focus()
	elif focus_action == "item":
		item.grab_focus()
	_add_choice("Defend", Callable(self, "_choose_action").bind("defend"))
	for ally in battle_manager.party_units:
		if ally.is_restrained and not ally.is_defeated():
			var rescue := _add_choice("Rescue ally", Callable(self, "_choose_action").bind("rescue"))
			_showing_rescue_action = true
			_fit_primary_actions()
			if focus_action == "rescue":
				rescue.grab_focus()
			break

func _choose_action(action: String) -> void:
	if not waiting_for_input or battle_manager.current_unit == null:
		return
	match action:
		"attack":
			_choose_target("attack", battle_manager.get_valid_targets(battle_manager.current_unit))
		"rescue":
			var captives: Array[CombatUnit] = []
			for ally in battle_manager.party_units:
				if ally.is_restrained and not ally.is_defeated():
					captives.append(ally)
			_choose_target("rescue", captives)
		"skill":
			_show_skills()
		"item":
			_show_items()
		"defend", "struggle", "wait":
			_confirm_target(action, null)
		"give_up":
			_show_give_up_confirmation()

func _show_give_up_confirmation() -> void:
	_clear_choices()
	show_message("Give up? This ends the battle in defeat.")
	_go_back = _show_actions
	_add_choice("Keep fighting", _show_actions)
	_add_choice("Give up", _confirm_target.bind("give_up", null))

func _show_skills(focus_skill: SkillData = null) -> void:
	_clear_choices()
	_showing_skill_list = true
	var caster := battle_manager.current_unit
	var can_cast := false
	var preferred: Button
	for skill in caster.character_data.get_available_skills():
		if skill == null:
			continue
		var label := "%s (%d MP)" % [skill.skill_name, skill.mp_cost]
		var description := skill.description.strip_edges()
		if caster.current_mp < skill.mp_cost:
			_wrap_choice(_add_choice(label + "  [LOW MP]", Callable(), description))
		else:
			var choice := _add_choice(label, _choose_skill.bind(skill), description if not description.is_empty() else "Choose a skill.")
			_wrap_choice(choice)
			if skill == focus_skill:
				preferred = choice
			can_cast = true
	var menu_hint := "Choose a skill."
	if not can_cast:
		menu_hint = "Not enough MP. %d MP available." % caster.current_mp if choices.get_child_count() > 0 else "No learned skills."
	_add_back(_show_actions.bind("skill"), menu_hint)
	_fit_primary_actions()
	if preferred != null:
		preferred.grab_focus()

func _choose_skill(skill: SkillData) -> void:
	selected_skill = skill
	var caster := battle_manager.current_unit
	if not BattleManager.is_healing_skill(skill):
		_choose_target("skill", battle_manager.get_valid_targets(caster))
		return
	_clear_choices()
	for ally in battle_manager.party_units:
		var healing := battle_manager.get_skill_healing(caster, skill, ally)
		if healing <= 0:
			continue
		var label := "%s  %d/%d HP  (+%d HP)" % [battle_manager.get_combat_name(ally), ally.current_hp, ally.character_data.max_hp, healing]
		_add_recovery_choice(label, Callable(self, "_confirm_target").bind("skill", ally))
	show_message("Choose who to heal." if choices.get_child_count() > 0 else "No one needs healing.")
	_add_back(_show_skills.bind(skill))

func _show_items(focus_item_id := "") -> void:
	_clear_choices()
	var preferred: Button
	for key in InventoryManager.items:
		var item_id := str(key)
		var quantity := InventoryManager.get_item_count(item_id)
		if quantity <= 0:
			continue
		var path := "res://data/items/%s.tres" % item_id
		if not ResourceLoader.exists(path):
			continue
		var item := load(path) as ItemData
		if item != null and not item.is_key_item and (item.hp_restore > 0 or item.mp_restore > 0):
			var recovery := BattleManager.format_recovery(Vector2i(item.hp_restore, item.mp_restore)).replace("+", "")
			var description := "Restores up to %s to one ally." % recovery
			var choice := _add_choice("%s x%d" % [item.item_name, quantity], _choose_item.bind(item_id), description)
			if item_id == focus_item_id:
				preferred = choice
	var menu_hint := "Choose an item." if choices.get_child_count() > 0 else "No usable consumables in your inventory."
	_add_back(_show_actions.bind("item"), menu_hint)
	if preferred != null:
		preferred.grab_focus()

func _choose_item(item_id: String) -> void:
	selected_item_id = item_id
	var item := load("res://data/items/%s.tres" % item_id) as ItemData
	_clear_choices()
	for unit in battle_manager.party_units:
		var recovery := battle_manager.get_item_recovery(item, unit)
		if recovery == Vector2i.ZERO:
			continue
		var stats := PackedStringArray()
		if recovery.x > 0:
			stats.append("%d/%d HP" % [unit.current_hp, unit.character_data.max_hp])
		if recovery.y > 0:
			stats.append("%d/%d MP" % [unit.current_mp, unit.character_data.max_mp])
		var label := "%s  %s  (%s)" % [battle_manager.get_combat_name(unit), ", ".join(stats), BattleManager.format_recovery(recovery)]
		_add_recovery_choice(label, Callable(self, "_confirm_target").bind("item", unit))
	show_message("Choose a target." if choices.get_child_count() > 0 else _no_item_target_message(item))
	_add_back(_show_items.bind(item_id))

func _no_item_target_message(item: ItemData) -> String:
	if item == null:
		return "This item is unavailable."
	if item.hp_restore > 0:
		if battle_manager.party_units.any(func(unit: CombatUnit) -> bool: return unit.is_defeated()):
			return "No valid target. Potions don’t revive allies."
		if item.mp_restore > 0:
			return "All allies are at full HP and MP."
		return "All allies are at full HP."
	return "Standing allies are at full MP."

func _choose_target(action: String, targets: Array[CombatUnit]) -> void:
	_clear_choices()
	var previous := Callable(self, "_show_actions")
	if action == "skill":
		previous = _show_skills.bind(selected_skill)
	elif action == "rescue":
		previous = _show_actions.bind("rescue")
	if targets.is_empty():
		show_message("No allies to free." if action == "rescue" else "No valid targets.")
	else:
		show_message("Choose an ally to free." if action == "rescue" else "Choose a target.")
		for target in targets:
			var name_for_ui := battle_manager.get_combat_name(target) if target.is_player else _stage.target_name(target)
			var label := "%s  [GRABBED]" % name_for_ui if action == "rescue" else "%s  (%d HP)" % [name_for_ui, target.current_hp]
			var button := _add_choice(label, Callable(self, "_confirm_target").bind(action, target))
			if not target.is_player:
				_bind_enemy_target_focus(button, target)
	var back := _add_back(previous)
	if targets.any(func(unit: CombatUnit) -> bool: return not unit.is_player):
		_bind_enemy_target_focus(back, null)

func _bind_enemy_target_focus(button: Button, target: CombatUnit) -> void:
	button.focus_entered.connect(_focus_enemy.bind(target))
	# Use the same focus for the stage outline, keyboard confirmation and pointer.
	# Ignore a stationary cursor when the menu opens or scrolls under it.
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative != Vector2.ZERO:
			button.grab_focus()
	)
	if button.has_focus():
		_focus_enemy(target)

func _focus_enemy(target: CombatUnit) -> void:
	_stage.focused_enemy = target
	_stage.queue_redraw()

func _confirm_target(action: String, target: CombatUnit) -> void:
	if not waiting_for_input:
		return
	waiting_for_input = false
	_clear_choices()
	action_selected.emit(action, target)

func _show_actions(focus_action := "") -> void:
	show_action_menu(battle_manager.current_unit, focus_action)

func _add_choice(text_value: String, callback: Callable, focus_message := "") -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 24 if _short_screen else (26 if _compact else 34)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size", 14 if _short_screen else 18)
	button.add_theme_stylebox_override("focus", _choice_focus)
	button.disabled = not callback.is_valid()
	if button.disabled:
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_color_override("font_disabled_color", Color(0.76, 0.73, 0.81))
	else:
		button.pressed.connect(callback)
		if not focus_message.is_empty():
			button.focus_entered.connect(show_message.bind(focus_message))
	button.tooltip_text = focus_message
	choices.add_child(button)
	var focused := get_viewport().gui_get_focus_owner()
	if not button.disabled and (focused == null or focused.get_parent() != choices):
		button.grab_focus()
	return button

func _add_recovery_choice(label: String, callback: Callable) -> void:
	_wrap_choice(_add_choice(label, callback))

func _wrap_choice(button: Button) -> void:
	# Keep important stats readable when a compact party narrows the picker.
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _add_back(callback: Callable, focus_message := "") -> Button:
	_go_back = callback
	return _add_choice("Back", callback, focus_message)

func _fit_primary_actions() -> void:
	# Fit the fifth command or wrapped skill rows in short battle windows.
	var tight_choices := _short_screen and (_showing_rescue_action or (_showing_skill_list and _dense_party_status()))
	choices.add_theme_constant_override("separation", 1 if tight_choices else (3 if _compact else 5))
	_stage.custom_minimum_size.y = (40.0 if tight_choices else 48.0) if _short_screen else (78.0 if _screen_extent().y < 400.0 else (108.0 if _compact else 210.0))
	if _showing_result and _compact and _dense_party_status() and not _short_screen:
		_stage.custom_minimum_size.y = minf(_stage.custom_minimum_size.y, 56.0)
	message_label.add_theme_font_size_override("font_size", 12 if tight_choices or _stacked_result() else (14 if _short_screen else (17 if _compact else 19)))
	for child in choices.get_children():
		child.custom_minimum_size.y = 22 if tight_choices else (24 if _short_screen else (26 if _compact else 34))
		child.add_theme_font_size_override("font_size", 12 if tight_choices else (14 if _short_screen else 18))
	if _showing_result and _compact:
		# Results have fewer choices than the combat menu. Keep the entire panel on screen.
		_action_scroll.custom_minimum_size.y = choices.get_combined_minimum_size().y
		return
	var standard_height := 121.0 if _short_screen and _dense_party_status() else (113.0 if _short_screen else (150.0 if _compact else 151.0))
	# Rescue is situational; don't make players scroll to discover it.
	_action_scroll.custom_minimum_size.y = maxf(standard_height, choices.get_combined_minimum_size().y) if _showing_rescue_action else standard_height

func _clear_choices() -> void:
	if _showing_result:
		_showing_result = false
		_showing_save_retry = false
		_layout_result_sidebar()
		_refresh_combat_history()
	_showing_rescue_action = false
	_showing_skill_list = false
	_fit_primary_actions()
	_focus_enemy(null)
	_go_back = Callable()
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()

func show_message(message: String) -> void:
	if message_label != null:
		message_label.text = message

func _record_combat_message(message: String) -> void:
	var clean := message.strip_edges()
	if clean.is_empty():
		return
	_recent_combat.push_front(clean)
	if _recent_combat.size() > RECENT_LIMIT:
		_recent_combat.resize(RECENT_LIMIT)
	_refresh_combat_history()

func _reset_combat_history() -> void:
	_recent_combat.clear()
	_refresh_combat_history()

func _refresh_combat_history() -> void:
	if _recent_panel == null:
		return
	var extent := _screen_extent()
	var compact := extent.y < COMPACT_HEIGHT or extent.x < 840.0
	var dense := _dense_party_status()
	var shown := mini(1 if _short_screen or dense else (2 if compact else RECENT_LIMIT), _recent_combat.size())
	_recent_title.visible = not dense
	var panel_style := _recent_panel.get_theme_stylebox("panel") as StyleBoxFlat
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		panel_style.set_content_margin(side, 2.0 if dense else 6.0)
	_recent_panel.visible = shown > 0 and not (_showing_result and _compact)
	for index in range(_recent_rows.size()):
		var row := _recent_rows[index]
		row.max_lines_visible = 1 if dense else 2
		row.add_theme_font_size_override("font_size", 12 if dense else 17)
		row.visible = index < shown
		row.text = _recent_combat[index] if index < shown else ""

func show_result(message: String, save_failed := false) -> void:
	keyboard_hint.hide()
	_clear_choices()
	show_message(message)
	update_battle_display()
	waiting_for_input = true
	if save_failed:
		_add_choice("Retry Save (Z)", _confirm_result.bind(true))
		_add_choice("Continue Unsaved", _confirm_result.bind(false))
	else:
		_add_choice("Continue (Z)", _confirm_result.bind(false))
	_showing_result = true
	_showing_save_retry = save_failed
	_layout_screen()

func _confirm_result(retry_save: bool) -> void:
	if not waiting_for_input:
		return
	waiting_for_input = false
	_clear_choices()
	result_confirmed.emit(retry_save)

func _on_turn_changed(unit: CombatUnit) -> void:
	update_battle_display()
	if unit.is_player:
		_show_active_party_art(unit.character_data)
		show_action_menu(unit)
	else:
		waiting_for_input = false
		_clear_choices()
		show_message("%s is acting." % battle_manager.get_combat_name(unit))

func _show_active_party_art(character: CharacterData) -> void:
	_foreground_battle_sprite = character.battle_sprite != null
	active_portrait.texture = character.battle_sprite if _foreground_battle_sprite else character.portrait
	_layout_active_party_art()

func _layout_active_party_art() -> void:
	if _foreground_battle_sprite and active_portrait.texture != null:
		# The battle reference frames the character as a close foreground
		# cut-in. Let the battlefield clip the lower figure at the menu line.
		active_portrait.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		var art_size := active_portrait.texture.get_size()
		var scale_factor := minf(_stage.size.x * 0.43 / art_size.x, _stage.size.y * 1.16 / art_size.y)
		active_portrait.size = art_size * scale_factor
		active_portrait.position = Vector2(_stage.size.x * 0.99 - active_portrait.size.x, _stage.size.y * 0.012)
	else:
		active_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		active_portrait.anchor_left = 0.64
		active_portrait.anchor_right = 0.98
		active_portrait.offset_top = 8
		active_portrait.offset_bottom = -8

func _on_unit_acted(_unit: CombatUnit, _action: String) -> void:
	update_battle_display()

func _on_unit_defeated(_unit: CombatUnit) -> void:
	update_battle_display()
