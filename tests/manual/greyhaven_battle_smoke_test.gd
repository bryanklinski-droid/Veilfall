extends Node

# Run from the project root:
# godot --headless --path . --scene res://tests/manual/greyhaven_battle_smoke_test.tscn
# Exercises real BattleManager actions without altering the player's saved game.
var passed := 0
var failed := 0
var original_inventory: Dictionary = {}

func _ready() -> void:
	await get_tree().process_frame
	original_inventory = InventoryManager.items.duplicate(true)
	_test_starting_skills()
	_test_item_usage()
	_test_recovery_amounts()
	_test_struggle()
	_test_victory_and_rewards()
	_test_grab_and_ally_rescue()
	_test_defeating_the_captor()
	await _test_scout_windup()
	await _test_cave_pair_targeting()
	InventoryManager.items = original_inventory
	print("Greyhaven battle smoke test: %d passed, %d failed" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _make_battle(powerful: bool = false, with_companion: bool = false, two_enemies: bool = false, encounter_id := "") -> BattleManager:
	var aria := (load("res://data/characters/aria.tres") as CharacterData).duplicate(true) as CharacterData
	var goblin := (load("res://data/characters/goblin.tres") as CharacterData).duplicate(true) as CharacterData
	aria.hp = aria.max_hp
	aria.speed = 999
	if powerful:
		aria.attack = 999
	var members: Array[CharacterData] = [aria]
	if with_companion:
		var elara := (load("res://data/characters/elara.tres") as CharacterData).duplicate(true) as CharacterData
		elara.hp = elara.max_hp
		# Guarantee turn order: Aria, goblin, then Elara.
		goblin.speed = 500
		elara.speed = 1
		members.append(elara)
	var enemies: Array[CharacterData] = [goblin]
	if two_enemies:
		var second := goblin.duplicate(true) as CharacterData
		second.speed = 250
		enemies.append(second)
	var manager := BattleManager.new()
	add_child(manager)
	manager.init_battle(members, enemies, encounter_id)
	return manager

func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("PASS: ", message)
	else:
		failed += 1
		push_error("FAIL: " + message)

func _test_starting_skills() -> void:
	var aria := load("res://data/characters/aria.tres") as CharacterData
	var names: Array[String] = []
	for skill in aria.get_available_skills():
		names.append(skill.skill_name)
	_check(names.has("Arcane Strike"), "Aria can select her starting attack skill")

func _test_item_usage() -> void:
	var manager := _make_battle()
	var hero := manager.party_units[0]
	hero.current_hp = 20
	InventoryManager.items.clear()
	InventoryManager.add_item("small_potion", 1)
	_check(manager.execute_action("item", hero, null, "small_potion"), "potion action succeeds")
	_check(InventoryManager.get_item_count("small_potion") == 0, "potion is consumed exactly once")
	_check(hero.current_hp > 20, "potion heals a damaged ally")
	manager.queue_free()

	var second := _make_battle()
	var second_hero := second.party_units[0]
	second_hero.current_hp = 20
	_check(not second.execute_action("item", second_hero, null, "small_potion"), "missing potion cannot be used")
	second.queue_free()

func _test_recovery_amounts() -> void:
	var manager := _make_battle()
	var aria := manager.party_units[0]
	var messages: Array[String] = []
	manager.combat_message.connect(func(line: String) -> void: messages.append(line))
	aria.grab_immunity_turns = 10
	aria.current_hp = 20
	aria.current_mp = aria.character_data.max_mp - 4
	InventoryManager.items.clear()
	InventoryManager.add_item("mana_potion", 2)
	_check(manager.execute_action("item", aria, null, "mana_potion"), "a mana potion can target a unit missing MP")
	_check(aria.current_mp == aria.character_data.max_mp and InventoryManager.get_item_count("mana_potion") == 1, "mana recovery is capped and consumes exactly one potion")
	_check(messages.any(func(line: String): return "Mana Potion on Aria (+4 MP)" in line), "the mana potion reports 4 MP, not its nominal recovery or an HP gain")
	messages.clear()
	_check(not manager.execute_action("item", aria, null, "mana_potion") and InventoryManager.get_item_count("mana_potion") == 1, "a full-MP target does not consume a mana potion even if missing HP")
	_check(not messages.any(func(line: String): return "+4 MP" in line), "a rejected potion does not report recovery")

	var restore := load("res://data/skills/restore.tres") as SkillData
	aria.current_hp = aria.character_data.max_hp - 6
	var start_mp := aria.current_mp
	_check(manager.execute_action("skill", aria, restore), "Restore can heal Aria in a real combat turn")
	_check(aria.current_mp == start_mp - restore.mp_cost, "Restore spends the existing MP cost")
	_check(messages.any(func(line: String): return "Restore on Aria (+6 HP)" in line), "Restore reports the actual 6 HP before the enemy turn")
	manager.queue_free()

func _test_struggle() -> void:
	var manager := _make_battle()
	var hero := manager.party_units[0]
	var target := manager.enemy_units[0]
	hero.is_restrained = true
	hero.struggle_attempts = 1
	var notices: Array[String] = []
	manager.combat_message.connect(func(message: String) -> void: notices.append(message))
	_check(not manager.execute_action("attack", target), "grab blocks ordinary attacks")
	_check(manager.execute_action("struggle"), "grabbed party member can struggle")
	var freed := false
	for notice in notices:
		if notice.contains("breaks free"):
			freed = true
	_check(freed, "second struggle guarantees escape")
	manager.queue_free()

func _test_victory_and_rewards() -> void:
	var manager := _make_battle(true)
	var result := {"ended": false, "victory": false, "xp": 0}
	manager.battle_ended.connect(func(victory: bool, rewards: Dictionary) -> void:
		result["ended"] = true
		result["victory"] = victory
		result["xp"] = int(rewards.get("experience", 0))
	)
	_check(manager.execute_action("attack", manager.enemy_units[0]), "attack action succeeds")
	_check(result["ended"] and result["victory"], "defeating the enemy ends the battle in victory")
	_check(result["xp"] > 0, "victory awards enemy XP")
	manager.queue_free()


func _test_grab_and_ally_rescue() -> void:
	# Enemy targeting and grabs both use RNG. Try a bounded, repeatable set of
	# seeds with fresh battles so this exercises the real enemy turn.
	for trial_seed in range(64):
		var manager := _make_battle(false, true)
		var hero := manager.party_units[0]
		var ally := manager.party_units[1]
		var enemy := manager.enemy_units[0]
		var grab_events: Array[CombatUnit] = []
		manager.unit_acted.connect(func(unit: CombatUnit, action: String) -> void:
			if action == "grab":
				grab_events.append(unit)
		)

		seed(trial_seed)
		if not manager.execute_action("defend"):
			_check(false, "Aria can take the opening turn in the rescue test")
			manager.queue_free()
			return
		if not hero.is_restrained:
			manager.queue_free()
			continue

		_check(grab_events.has(enemy) and hero.restrained_by == enemy, "Goblin's grab records the enemy holding Aria")
		_check(manager.current_unit == ally and not ally.is_restrained, "Elara gets a turn while Aria is restrained")
		var outsider := CombatUnit.new()
		outsider.is_player = true
		outsider.is_restrained = true
		outsider.current_hp = 1
		_check(not manager.execute_action("rescue", outsider) and manager.current_unit == ally, "Rescue rejects targets outside the active party without spending a turn")
		_check(manager.execute_action("rescue", hero), "Elara can rescue Aria")
		_check(not hero.is_restrained and hero.restrained_by == null, "Rescue clears Aria's restraint and its source")
		_check(manager.current_unit == hero and hero.grab_immunity_turns == 1, "Rescue protection survives the start of Aria's next turn")
		_check(not manager.execute_action("struggle") and hero.grab_immunity_turns == 1 and manager.current_unit == hero, "Struggle cannot spend a turn or protection while free")
		_check(manager.execute_action("defend"), "Aria can take a normal action after rescue")
		_check(hero.grab_immunity_turns == 0, "Protection expires after Aria commits that action")
		manager.queue_free()
		return

	_check(false, "Goblin grabs Aria in at least one of the 64 seeded battles")


func _test_defeating_the_captor() -> void:
	for trial_seed in range(64):
		var manager := _make_battle(false, true, true)
		var hero := manager.party_units[0]
		var ally := manager.party_units[1]
		ally.grab_immunity_turns = 4
		seed(trial_seed)
		manager.execute_action("defend")
		if not hero.is_restrained or manager.current_unit != ally:
			manager.queue_free()
			continue

		var captor := hero.restrained_by
		if captor == null:
			_check(false, "A real enemy grab records its source")
			manager.queue_free()
			return
		var other_enemy := manager.enemy_units[1] if manager.enemy_units[0] == captor else manager.enemy_units[0]
		other_enemy.current_hp = 1
		_check(manager.execute_action("attack", other_enemy) and other_enemy.is_defeated(), "Elara can defeat a different enemy")
		_check(hero.is_restrained and hero.restrained_by == captor, "Defeating a different enemy does not release Aria")
		_check(manager.execute_action("wait") and manager.current_unit == ally, "Aria can wait for Elara's turn")
		captor.current_hp = 1
		_check(manager.execute_action("attack", captor) and captor.is_defeated(), "Elara can defeat the goblin holding Aria")
		_check(not hero.is_restrained and hero.restrained_by == null and hero.grab_immunity_turns == 1, "Defeating the captor releases Aria with fresh protection")
		manager.queue_free()
		return
	_check(false, "Two-goblin fixture produces a real grab in at least one seeded battle")

func _test_scout_windup() -> void:
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		var viewport := SubViewport.new()
		viewport.size = extent
		add_child(viewport)
		var manager := _make_battle(false, false, false, BattleManager.APPROACH_SCOUT_ID)
		manager.reparent(viewport)
		var ui := BattleUI.new()
		ui.battle_manager = manager
		viewport.add_child(ui)
		var aria := manager.party_units[0]
		var before := aria.current_hp
		_check(manager.execute_action("defend") and manager.scout_grab_target == aria and aria.current_hp == before, "Scout spends a turn winding up at Aria")
		await get_tree().process_frame
		ui._show_skills()
		await get_tree().process_frame
		await get_tree().process_frame
		var cue := ui.scout_warning
		var size_ok := cue.get_global_rect().size.x > 0 and Rect2(Vector2.ZERO, Vector2(extent)).encloses(cue.get_global_rect())
		var line_height := cue.get_theme_font("font").get_height(cue.get_theme_font_size("font_size"))
		var glyphs_fit := cue.get_line_count() * line_height <= cue.size.y + 1.0
		_check(cue.visible and "Aria. Grab is unblockable" in cue.text and size_ok and glyphs_fit, "Scout cue fits at %s and persists in Skill menu" % str(extent))
		ui.show_action_menu(aria)
		await get_tree().process_frame
		var defend: Button
		for child in ui.choices.get_children():
			if child is Button and child.text == "Defend":
				defend = child
		_check(defend != null and Rect2(Vector2.ZERO, Vector2(extent)).encloses(defend.get_global_rect()), "Defend is in view at %s" % str(extent))
		var scout := manager.enemy_units[0]
		_check(manager.execute_action("defend") and manager.scout_grab_target == null and aria.restrained_by == scout and aria.current_hp == before and not cue.visible, "The queued grab lands through Defend and clears the cue")
		var actions: Array[String] = []
		for child in ui.choices.get_children():
			if child is Button:
				actions.append(child.text)
		_check(actions == ["Struggle (escape by the second try)", "Wait and see", "Give up"], "A grabbed character only sees the restraint choices")
		var scout_hp := scout.current_hp
		_check(not manager.execute_action("attack", scout) and not manager.execute_action("defend") and manager.current_unit == aria and scout.current_hp == scout_hp, "Ordinary actions cannot bypass the grab or spend a turn")
		_check(manager.execute_action("wait") and aria.is_restrained and aria.struggle_attempts == 0, "Waiting does not break the grab")
		for _attempt in range(2):
			if aria.is_restrained:
				manager.execute_action("struggle")
		_check(not aria.is_restrained and manager.current_unit == aria, "Struggle breaks the grab within two tries")
		_check(manager.execute_action("attack", scout) and scout.current_hp < scout_hp, "After breaking the grab, Aria can fight again")
		viewport.queue_free()

	var exposed := _make_battle(false, false, false, BattleManager.APPROACH_SCOUT_ID)
	var enemy := exposed.enemy_units[0]
	enemy.current_hp = 999
	exposed.execute_action("attack", enemy)
	exposed.execute_action("attack", enemy)
	_check(exposed.party_units[0].restrained_by == enemy and exposed.scout_grab_target == null, "Attacking without defeating the Scout still lets the queued grab land")
	exposed.queue_free()

	var interrupted := _make_battle(true, false, false, BattleManager.APPROACH_SCOUT_ID)
	interrupted.execute_action("defend")
	interrupted.execute_action("attack", interrupted.enemy_units[0])
	_check(interrupted.battle_over and interrupted.scout_grab_target == null and not interrupted.party_units[0].is_restrained, "Defeating the Scout cancels the queued grab")
	interrupted.queue_free()


func _test_cave_pair_targeting() -> void:
	const CAVE := "res://scenes/World/GoblinCaves.tscn"
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		var viewport := SubViewport.new()
		viewport.size = extent
		add_child(viewport)
		var manager := BattleManager.new()
		viewport.add_child(manager)
		var ui := BattleUI.new()
		ui.battle_manager = manager
		viewport.add_child(ui)
		var aria := load("res://data/characters/aria.tres") as CharacterData
		var goblin := load("res://data/characters/cave_skirmisher.tres") as CharacterData
		var enemies: Array[CharacterData] = [goblin, goblin]
		ui.configure_battlefield(enemies, CAVE)
		manager.init_battle([aria], enemies)
		var first := manager.enemy_units[0]
		var second := manager.enemy_units[1]
		var hero := manager.party_units[0]
		ui.action_selected.connect(func(action: String, target: CombatUnit) -> void:
			manager.execute_action(action, target)
		)
		await get_tree().process_frame
		_pair_key(viewport, KEY_Z)
		await get_tree().process_frame
		await get_tree().process_frame

		var stage = ui._stage
		var left: Rect2 = stage._foe_label_rect(0, 2)
		var right: Rect2 = stage._foe_label_rect(1, 2)
		var bounds := Rect2(Vector2.ZERO, stage.size)
		var art_a: Rect2 = stage._concept_foes[0].get_rect()
		var art_b: Rect2 = stage._concept_foes[1].get_rect()
		_check(bounds.encloses(left.grow(2)) and bounds.encloses(right.grow(2)) and not left.grow(2).intersects(right.grow(2)), "Both stage labels fit without touching at %s" % str(extent))
		_check(bounds.encloses(art_a) and bounds.encloses(art_b) and not art_a.intersects(art_b), "Both cave cutouts fit without overlapping at %s" % str(extent))
		var choices := ui.choices.get_children()
		if choices.size() != 3:
			_check(false, "Attack opens two target choices and Back")
			viewport.queue_free()
			continue
		var labels_fit := true
		for i in range(2):
			var button := choices[i] as Button
			var button_font := button.get_theme_font("font")
			var font_size := button.get_theme_font_size("font_size")
			labels_fit = labels_fit and button_font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= button.size.x - button.get_theme_stylebox("normal").get_minimum_size().x
		_check(labels_fit and " A " in choices[0].text and " B " in choices[1].text and stage.focused_enemy == first, "Both target names fit and A is focused at %s" % str(extent))
		_pair_key(viewport, KEY_DOWN)
		_check(stage.focused_enemy == second, "Moving down highlights B at %s" % str(extent))
		_pair_key(viewport, KEY_X)
		_check(stage.focused_enemy == null and manager.current_unit == hero, "Back clears highlighting without spending a turn at %s" % str(extent))
		_pair_key(viewport, KEY_Z)
		_pair_key(viewport, KEY_DOWN)
		var first_hp := first.current_hp
		var second_hp := second.current_hp
		_pair_key(viewport, KEY_Z)
		_check(first.current_hp == first_hp and second.current_hp < second_hp, "Confirm damages only B at %s" % str(extent))
		viewport.queue_free()


func _pair_key(viewport: Viewport, key: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = true
	viewport.push_input(press)
