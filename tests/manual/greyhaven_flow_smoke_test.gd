extends Node

# Use run_greyhaven_flow.sh to create a throwaway save profile and exercise
# New Game, defeat, retry, victory, recruitment, and Continue in isolated processes.
const TITLE := "res://scenes/title/TitleScreen.tscn"
const WORLD := "res://scenes/World/WorldMap.tscn"
const GATEHOUSE := "res://scenes/World/GreyhavenGatehouse.tscn"
const LEDGER := "goblin_caves_ledger_recovered"
const CHAPTER_COMPLETE := "greyhaven_chapter_one_complete"
const CHAPTER_POTIONS := "user://greyhaven_chapter_expected_potions.txt"
const CRYPT := "res://scenes/World/ShadowCrypt.tscn"
const CAPTAIN := "Gameplay/Encounter_shadow_crypt_captain"
const CAPTAIN_CLEARED := "encounter_shadow_crypt_captain"
const CAPTAIN_ENTRY := Vector2(720, 365)
const ORDERS := "shadow_crypt_orders_read"
const WEST_WARD := "shadow_crypt_west_ward"
const EAST_WARD := "shadow_crypt_east_ward"
const CRYPT_OPEN := "shadow_crypt_gate_open"
const CELL := "res://scenes/World/DungeonHoldingCell.tscn"
const TAVERN := "res://scenes/World/GreyhavenTavern.tscn"
const CAVES := "res://scenes/World/GoblinCaves.tscn"
const CAVE_GUARD := "Gameplay/Encounter_goblin_caves_elite_03"
const PATROL_STATE := preload("res://scenes/World/cave_patrol_state.gd")
const REWARD_PATROL := "goblin_caves_lookout_01"
const REWARD_SNAPSHOT := "user://before_victory_settlement.json"
const CAVE_LOOT := "goblin_caves_vault_loot"
const CAVE_CLEARED := "encounter_goblin_caves_guard"
const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const TRACE := "dark_forest_trace_found"
const TRACE_REPORTED := "dark_forest_trace_reported"
const REPORT_EVENT := "greyhaven_watch_report_filed"
const APPROACH := "res://scenes/World/GreyhavenApproach.tscn"
const NORTH_EXIT := "Gameplay/NorthRoadToGreyhaven"
const CHECKPOINT_EVENT := "greyhaven_north_checkpoint_checked"
const SCOUT_ID := "greyhaven_approach_scout"
const SCOUT := "Gameplay/Encounter_" + SCOUT_ID
const SCOUT_CLEARED := "encounter_" + SCOUT_ID
const SCOUT_ENTRY := Vector2(720, 468)
const BATTLE := "res://scenes/battle/Battle.tscn"
const CHEST := "Gameplay/RoadsideChest"
const ENCOUNTER := preload("res://scenes/World/battle_encounter.gd")
const FIXTURE_ID := "qa_goblin"
const GOBLIN := "Gameplay/Encounter_qa_goblin"
const POTION := "small_potion"
const CHEST_ID := "worldmap_potions_1"
const MARKER_ID := "encounter_qa_goblin"
const FREYA := "Gameplay/FreyaRecruit"
const DRINK_DAY := "freya_tavern_drink_day"
const SIGN := "Gameplay/CrossroadsSign"
const CHAPEL_EVENT := "greyhaven_chapel_surveyed"
const BOUNTY_EVENT := "greyhaven_patrol_bounty_claimed"
const EXPECTED_GOLD := "user://greyhaven_flow_expected_gold.txt"
const EXPECTED_POTIONS := "user://greyhaven_flow_expected_potions.txt"

var failures := 0
var _inspect_victory := false

func _ready() -> void:
	await get_tree().process_frame
	var tree := get_tree()
	if OS.get_environment("VEILFALL_FLOW_TMP").is_empty() or OS.get_environment("XDG_DATA_HOME") != OS.get_environment("VEILFALL_FLOW_TMP"):
		push_error("Use run_greyhaven_flow.sh to isolate the test save.")
		tree.quit(1)
		return
	var mode := OS.get_cmdline_user_args()
	if mode.size() != 1 or mode[0] not in ["play", "continue", "recruited", "surveyed", "approach", "checkpoint", "scout_retry", "scout_cleared", "gatehouse", "tavern", "after_tavern", "freya_drink", "freya_absent", "briefing", "reported", "forest", "trace", "forest_return", "cave_trail", "cave_tutorial_quit", "cave_fight", "cave_cell", "cave_return", "ledger", "greyhaven_return", "chapter_complete", "crypt_trail", "crypt_west", "crypt_east", "crypt_open", "captain", "captain_orders", "captain_orders_continue", "crypt_return", "approach_return", "back", "bond_reload", "cave_legacy", "cave_respawn", "cave_rescue", "cave_rescue_reload", "cave_legacy_capture", "save_interrupted", "save_primary_continue", "save_backup_continue", "save_unreadable", "save_numeric_fallback", "reward_settlement", "reward_continue", "reward_retry", "potion_quit", "potion_retry", "potion_continue", "no_grind_route", "solo_route", "battle_keys", "battle_grab_hints", "battle_grab_choices", "battle_restore", "level_earned", "level_continue", "capture_result_quit", "capture_result_resume", "cave_retreat"]:
		tree.quit(1)
		return
	if mode[0] == "play" and SaveManager.has_save_file():
		push_error("The play phase requires an empty save profile.")
		tree.quit(1)
		return

	# Keep the runner alive while the game replaces its current scene.
	reparent(tree.root)
	# Most phases check the destination, not the result UI. Clear their
	# results with the same input a player uses once synchronous assertions run.
	if mode[0] not in ["reward_settlement", "reward_retry", "capture_result_quit", "battle_grab_choices", "level_earned"]:
		tree.scene_changed.connect(_connect_result_for_flow)
	tree.create_timer(100.0 if mode[0] == "cave_cell" else (26.0 if mode[0] in ["no_grind_route", "solo_route"] else 18.0)).timeout.connect(func() -> void:
		push_error("Greyhaven flow timed out waiting for a scene.")
		tree.quit(1)
	)
	tree.change_scene_to_file(TITLE)
	await tree.scene_changed
	var title := tree.current_scene
	_expect(title.scene_file_path == TITLE, "Title scene loaded")
	if mode[0] == "play":
		await _play(title)
	elif mode[0] == "continue":
		await _continue_game(title)
	elif mode[0] == "recruited":
		await _verify_recruited_save(title)
	elif mode[0] == "surveyed":
		await _verify_survey_save(title)
	elif mode[0] == "approach":
		await _verify_approach_save(title)
	elif mode[0] == "checkpoint":
		await _verify_checkpoint_save(title)
	elif mode[0] == "scout_retry":
		await _retry_scout(title)
	elif mode[0] == "scout_cleared":
		await _verify_scout_cleared(title)
	elif mode[0] == "gatehouse":
		await _verify_gatehouse(title)
	elif mode[0] == "tavern":
		await _verify_tavern(title)
	elif mode[0] == "after_tavern":
		await _verify_tavern_save(title)
	elif mode[0] == "freya_drink":
		await _verify_freya_drink()
	elif mode[0] == "freya_absent":
		await _verify_freya_absence(title)
	elif mode[0] == "briefing":
		await _verify_briefing(title)
	elif mode[0] == "reported":
		await _verify_reported_save(title)
	elif mode[0] == "forest":
		await _verify_forest(title)
	elif mode[0] == "trace":
		await _verify_trace_save(title)
	elif mode[0] == "forest_return":
		await _verify_forest_return(title)
	elif mode[0] == "cave_trail":
		await _verify_cave_trail(title)
	elif mode[0] == "cave_tutorial_quit":
		await _verify_unread_dungeon_warning()
	elif mode[0] == "cave_fight":
		await _verify_cave_fight(title)
	elif mode[0] == "cave_cell":
		await _verify_cave_cell(title)
	elif mode[0] == "cave_return":
		await _verify_cave_return(title)
	elif mode[0] == "cave_retreat":
		await _verify_cave_retreat()
	elif mode[0] == "ledger":
		await _verify_ledger_save(title)
	elif mode[0] == "greyhaven_return":
		await _verify_greyhaven_return(title)
	elif mode[0] == "chapter_complete":
		await _verify_chapter_complete(title)
	elif mode[0] == "crypt_trail":
		await _verify_crypt_trail(title)
	elif mode[0] == "crypt_west":
		await _verify_crypt_west(title)
	elif mode[0] == "crypt_east":
		await _verify_crypt_east(title)
	elif mode[0] == "crypt_open":
		await _verify_crypt_open(title)
	elif mode[0] == "captain":
		await _verify_captain(title)
	elif mode[0] == "captain_orders":
		await _verify_captain_orders(title)
	elif mode[0] == "captain_orders_continue":
		await _verify_captain_orders_continue(title)
	elif mode[0] == "crypt_return":
		await _verify_crypt_return(title)
	elif mode[0] == "approach_return":
		await _verify_approach_return(title)
	elif mode[0] == "back":
		await _verify_back_save(title)
	elif mode[0] == "cave_legacy":
		await _verify_cave_legacy()
	elif mode[0] == "cave_respawn":
		await _prepare_cave_respawn()
	elif mode[0] == "cave_rescue":
		await _verify_cave_rescue(title)
	elif mode[0] == "cave_rescue_reload":
		await _verify_cave_rescue_reload(title)
	elif mode[0] == "cave_legacy_capture":
		await _verify_cave_legacy_capture(title)
	elif mode[0] == "save_interrupted":
		_prepare_interrupted_save()
	elif mode[0] == "save_primary_continue":
		await _verify_primary_continue(title)
	elif mode[0] == "save_backup_continue":
		await _verify_backup_continue(title)
	elif mode[0] == "save_unreadable":
		await _verify_unreadable_saves(title)
	elif mode[0] == "save_numeric_fallback":
		await _verify_numeric_save_fallback(title)
	elif mode[0] == "reward_settlement":
		await _verify_reward_settlement()
	elif mode[0] == "reward_continue":
		await _verify_reward_continue(title)
	elif mode[0] == "reward_retry":
		await _verify_reward_retry(title)
	elif mode[0] == "potion_quit":
		await _verify_potion_quit()
	elif mode[0] == "potion_retry":
		await _verify_potion_retry(title)
	elif mode[0] == "potion_continue":
		await _verify_potion_continue(title)
	elif mode[0] in ["no_grind_route", "solo_route"]:
		await _verify_no_grind_route(mode[0] == "solo_route")
	elif mode[0] == "battle_keys":
		await _verify_battle_keyboard()
	elif mode[0] == "battle_grab_hints":
		await _verify_battle_grab_hints()
	elif mode[0] == "battle_grab_choices":
		await _verify_battle_grab_choices()
	elif mode[0] == "battle_restore":
		await _verify_battle_restore()
	elif mode[0] == "level_earned":
		await _verify_level_earned(title)
	elif mode[0] == "level_continue":
		await _verify_level_continue()
	elif mode[0] == "capture_result_quit":
		await _quit_on_capture_result()
	elif mode[0] == "capture_result_resume":
		await _resume_capture_result(title)
	else:
		await _verify_bond_reload(title)
	print("Greyhaven flow (%s): %d failures" % [mode[0], failures])
	tree.quit(0 if failures == 0 else 1)

func _connect_result_for_flow() -> void:
	var battle := get_tree().current_scene
	if battle.scene_file_path != BATTLE:
		return
	var manager := battle.get_node("BattleManager") as BattleManager
	manager.battle_ended.connect(func(_victory: bool, _rewards: Dictionary) -> void:
		if not _inspect_victory:
			_continue_battle_for_flow.call_deferred(battle)
	, CONNECT_ONE_SHOT)

func _continue_battle_for_flow(battle: Node) -> void:
	if get_tree().current_scene == battle and _battle_focus_text() == "Continue (Z)":
		_tap_key(KEY_Z)

func _play(title: Node) -> void:
	await _verify_compact_title(title, false)
	var continue_button := title.get("continue_button") as Button
	_expect(continue_button.disabled, "A fresh profile has no Continue option")
	var new_game_button := title.get("new_game_button") as Button
	var hint := title.get("controls_label") as Label
	_expect("Select" in hint.text and "Z  Confirm" in hint.text and not "Interact" in hint.text, "Title shows menu controls rather than overworld controls")
	_expect(get_viewport().gui_get_focus_owner() == new_game_button, "New Game has keyboard focus when no save exists")
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var world := get_tree().current_scene
	_expect(world.scene_file_path == WORLD, "New Game enters Greyhaven")
	_expect(GameState.party.size() == 1 and GameState.party[0] == "Aria", "New Game starts with Aria alone")
	var player := world.get_node_or_null("Gameplay/Player") as CharacterBody2D
	var chest := world.get_node_or_null(CHEST) as Area2D
	_expect_no_enemies(world, "New Game spawns no enemy encounters")
	await _verify_compact_outskirts_hud(world, player)
	await _verify_waypoint(world, player, NORTH_EXIT, "Survey the ruined chapel")
	player.global_position = Vector2(990, 930)
	await _wait_for_physics()
	var interactables := 0
	for target in get_tree().get_nodes_in_group("interactable"):
		if world.is_ancestor_of(target):
			interactables += 1
			_expect(_has_no_overhead_text(target), "%s has no floating interaction text" % target.name)
	_expect(interactables == 7, "Two chests, four landmarks and the north exit are interactable")
	if not _expect(player != null and chest != null, "Greyhaven contains Aria and a roadside chest"):
		return
	await _wait_for_physics()
	_expect(not player.test_move(Transform2D(0.0, Vector2(895, 605)), Vector2(-340, 0)),
		"The cottage approach is clear westbound with no leftover prop collision")
	_expect(not player.test_move(Transform2D(0.0, Vector2(555, 605)), Vector2(0, -48)),
		"The cottage walkway is clear up to the door")
	await _verify_controls(player, chest)
	_expect(InventoryManager.get_item_count(POTION) == 3, "Roadside chest grants three potions")
	var toast := world.get_node_or_null("HUD/LandmarkObservation") as PanelContainer
	var toast_label := world.get("observation_label") as Label
	_expect(toast != null and toast.visible and toast_label.text == "Found: Small Potion x3", "Opening the roadside chest names the reward and quantity on the HUD")
	if toast != null:
		var toast_timer := world.get("observation_timer") as Timer
		_expect(not toast_timer.is_stopped(), "The reward notice will clear on its own")
		toast_timer.stop()
		toast_timer.timeout.emit()
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count(POTION) == 3, "Roadside chest pays out only once")
	_expect(toast == null or not toast.visible, "Reopening the roadside chest does not repeat the notice")
	var ruin_chest := world.get_node("Gameplay/RuinChest") as Area2D
	player.global_position = ruin_chest.global_position
	await _wait_for_physics()
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count("cell_key") == 1 and toast != null and toast.visible and toast_label.text == "Found: Cell Key x1", "The ruins chest shows the actual key reward, not a potion message")
	player.global_position = chest.global_position
	var old_gold: int = GameState.party_gold
	var old_xp: int = GameState.party_experience
	_spawn_qa_encounter(world).call("interact")
	await get_tree().scene_changed
	var battle := get_tree().current_scene
	_expect(battle.scene_file_path == BATTLE, "Goblin Scout enters the playable battle scene")
	var manager := battle.get_node_or_null("BattleManager") as BattleManager
	if not _expect(manager != null and manager.current_unit != null and manager.current_unit.is_player, "Battle reaches Aria's turn"):
		return
	# Force a one-hit loss without modifying the saved character or enemy assets.
	var expected_hp := maxi(1, int(GameState.get_party_member("Aria").max_hp / 2))
	manager.current_unit.current_hp = 1
	manager.current_unit.grab_immunity_turns = 2
	if not _expect(manager.execute_action("defend"), "Aria can take the opening turn"):
		return
	await get_tree().scene_changed
	var recovery_world := get_tree().current_scene
	_expect(recovery_world.scene_file_path == WORLD, "Defeat returns to Greyhaven")
	_expect(int(GameState.player_stats["hp"]) == expected_hp, "Defeat restores Aria to half HP")
	var recovery_player := recovery_world.get_node("Gameplay/Player") as CharacterBody2D
	var recovery_menu := recovery_player.get("menu_panel") as Panel
	_tap_key(KEY_X)
	var vitals := recovery_menu.get_node_or_null("PartyVitals") as Label
	var aria := GameState.get_party_member("Aria")
	var actual := "Aria  %d/%d HP  %d/%d MP" % [expected_hp, aria.max_hp, int(GameState.player_stats["mp"]), aria.max_mp]
	_expect(recovery_menu.visible and vitals != null and actual in vitals.text, "The X menu shows Aria’s remaining HP and MP after a defeat")
	_tap_key(KEY_X)
	_expect(GameState.party_gold == old_gold and GameState.party_experience == old_xp, "Defeat awards no gold or XP")
	_expect(not GameState.world_progress.completed_events.has(MARKER_ID), "Defeat does not clear the encounter")
	_expect(not GameState.world_progress.has("pending_encounter"), "Defeat clears the pending encounter")
	_expect_no_enemies(recovery_world, "Returning from test combat cannot spawn prologue enemies")
	_spawn_qa_encounter(recovery_world).call("interact")
	await get_tree().scene_changed
	var retry_battle := get_tree().current_scene
	_expect(retry_battle.scene_file_path == BATTLE, "Retry re-enters battle")
	manager = retry_battle.get_node_or_null("BattleManager") as BattleManager
	if not _expect(manager != null and manager.current_unit != null and manager.current_unit.is_player, "Retry reaches Aria's turn"):
		return
	_expect(manager.current_unit.current_hp == expected_hp, "Retry starts with recovered HP")
	# Boost only the temporary combat unit to make the victory deterministic.
	manager.current_unit.character_data.attack = 999
	if not _expect(manager.execute_action("attack", manager.enemy_units[0]), "Aria's attack is accepted"):
		return
	await get_tree().scene_changed
	var returned := get_tree().current_scene
	_expect(returned.scene_file_path == WORLD, "Victory returns to Greyhaven")
	_expect(returned.get_node_or_null(GOBLIN) == null, "Victory clears the Goblin Scout marker")
	_expect(GameState.party_gold > old_gold and GameState.party_experience > old_xp, "Victory grants gold and XP")
	_expect(SaveManager.has_save_file(), "The game wrote a save")
	# The goblin may drop an extra potion. Record the live count instead of
	# assuming that the saved inventory still matches the chest payout.
	var snapshot := FileAccess.open(EXPECTED_POTIONS, FileAccess.WRITE)
	if _expect(snapshot != null, "The smoke test can record the final potion count"):
		snapshot.store_string(str(InventoryManager.get_item_count(POTION)))
		snapshot.close()

	# Simulate an old save interrupted immediately before a patrol battle.
	GameState.world_progress["pending_encounter"] = {"id": "road_goblin", "enemy_path": "res://data/characters/goblin.tres"}
	GameState.world_progress["current_scene"] = BATTLE
	GameState.record_completed_event(BOUNTY_EVENT)
	var gold_file := FileAccess.open(EXPECTED_GOLD, FileAccess.WRITE)
	if _expect(gold_file != null, "The smoke test can record the pre-upgrade gold"):
		gold_file.store_string(str(GameState.party_gold))
		gold_file.close()
	SaveManager.save_game()

func _spawn_qa_encounter(world: Node) -> Area2D:
	# Only the smoke test adds a fight; the shipped prologue never instantiates one.
	var marker := ENCOUNTER.new()
	marker.name = "Encounter_" + FIXTURE_ID
	marker.encounter_id = FIXTURE_ID
	marker.encounter_name = "QA goblin"
	world.get_node("Gameplay").add_child(marker)
	return marker

func _expect_no_enemies(world: Node, message: String) -> void:
	var encounters := 0
	for node in world.get_node("Gameplay").find_children("*", "", true, false):
		if node.get_script() == ENCOUNTER or str(node.name).begins_with("Encounter_") or node.is_in_group("enemies"):
			encounters += 1
	_expect(encounters == 0, message)

func _verify_aria_walk_cycle(player: CharacterBody2D) -> void:
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var original := player.global_position
	var keys := [KEY_DOWN, KEY_UP, KEY_LEFT, KEY_RIGHT]
	var directions := ["down", "up", "left", "right"]
	for i in range(keys.size()):
		player.global_position = Vector2(1000, 750)
		await _wait_for_physics()
		var animation := StringName("walk_" + directions[i])
		var idle := StringName("idle_" + directions[i])
		var frames := sprite.sprite_frames
		_expect(frames.get_frame_count(animation) == 4 and frames.get_animation_loop(animation) and is_equal_approx(frames.get_animation_speed(animation), 7.0 if i < 2 else 6.0), "%s has four looping frames at its direction-specific pace" % animation)
		for j in range(4):
			var texture := frames.get_frame_texture(animation, j) as AtlasTexture
			_expect(texture != null and texture.region == Rect2(j * 384, i * 544, 384, 544) and texture.get_size() == Vector2(384, 544), "%s frame %d is an isolated, fixed-size atlas region" % [animation, j])
		var seen: Array[int] = []
		_send_key(keys[i], true)
		for f in range(46):
			await get_tree().physics_frame
			if sprite.animation == animation and sprite.frame not in seen:
				seen.append(sprite.frame)
		_send_key(keys[i], false)
		await _wait_for_physics()
		_expect(seen.size() == 4, "Arrow movement plays every %s pose" % animation)
		_expect(sprite.animation == idle and frames.get_frame_count(idle) == 1, "Releasing the arrow returns to the existing %s sprite" % idle)
		_expect(sprite.position == Vector2(0, -35) and sprite.scale == Vector2(0.15, 0.15), "The cycle does not move or scale Aria's visual anchor")
	player.global_position = original
	await _wait_for_physics()

func _verify_controls(player: CharacterBody2D, chest: Area2D) -> void:
	await _verify_aria_walk_cycle(player)
	await _verify_arrow(player, KEY_RIGHT, Vector2.RIGHT, "Right arrow moves Aria east")
	await _verify_arrow(player, KEY_LEFT, Vector2.LEFT, "Left arrow moves Aria west")
	await _verify_arrow(player, KEY_UP, Vector2.UP, "Up arrow moves Aria north")
	await _verify_arrow(player, KEY_DOWN, Vector2.DOWN, "Down arrow moves Aria south")

	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count(POTION) == 0, "Z cannot open a chest out of range")
	player.global_position = chest.global_position
	await _wait_for_physics()

	var menu := player.get("menu_panel") as Panel
	_tap_key(KEY_X)
	_expect(menu.visible, "X opens the world menu")
	var hud_backdrop := get_tree().current_scene.get_node("HUD/Backdrop") as Control
	_expect(not menu.get_rect().intersects(hud_backdrop.get_rect()), "The open menu does not overlap the area HUD")
	var instructions := menu.get_node("Instructions") as Label
	_expect("Battle supplies (up to)\nSmall Potion x0 · 50 HP\nLarge Potion x0 · 80 HP\nMana Potion x0 · 50 MP" in instructions.text, "The field menu distinguishes the three battle supplies, counts, and recovery limits")
	var vitals_column := menu.get_node("PartyVitals") as Label
	_expect(vitals_column.visible and not instructions.visible, "The field menu opens to party status")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_expect(instructions.visible and not vitals_column.visible and instructions.get_minimum_size().y <= instructions.size.y, "Items opens a separate, fully visible supply page")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	var skills := menu.get_node("SkillList") as Label
	_expect(skills.visible and not instructions.visible and "Arcane Strike" in skills.text, "Skills shows Aria's learned starting skill")
	_tap_key(KEY_UP)
	_tap_key(KEY_Z)
	_expect(instructions.visible and not skills.visible, "Keyboard can return directly to Items")
	var original_minute := TimeManager.get_game_minute()
	_expect(instructions.text.contains("Day %d, %s" % [TimeManager.current_day, TimeManager.get_time_string()]) and not instructions.text.contains("Days Remaining"), "The menu shows the real day and time instead of an inactive countdown")
	TimeManager.set_time(14, 37)
	_expect(instructions.text.contains("Day %d, 14:37" % TimeManager.current_day), "The open menu follows changes to the game clock")
	var start := player.global_position
	_send_key(KEY_RIGHT, true)
	await _wait_for_physics()
	_send_key(KEY_RIGHT, false)
	_expect(player.global_position.is_equal_approx(start), "The open menu blocks movement")
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count(POTION) == 0, "The open menu blocks world interactions")
	_tap_key(KEY_X)
	_expect(not menu.visible, "X closes the world menu")
	TimeManager.restore_game_minute(original_minute)
	_tap_key(KEY_Z)

func _verify_arrow(player: CharacterBody2D, key: Key, direction: Vector2, message: String) -> void:
	var start := player.global_position
	_send_key(key, true)
	await _wait_for_physics()
	_send_key(key, false)
	var movement := player.global_position - start
	_expect(movement.dot(direction) > 0.0 and is_zero_approx(movement.cross(direction)), message)

func _wait_for_physics() -> void:
	for frame in range(5):
		await get_tree().physics_frame

func _tap_key(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)

func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _continue_game(title: Node) -> void:
	var continue_button := title.get("continue_button") as Button
	if not _expect(not continue_button.disabled, "A fresh process recognizes the previous save"):
		return
	continue_button.pressed.emit()
	await get_tree().scene_changed
	var world := get_tree().current_scene
	_expect(world.scene_file_path == WORLD, "Continue returns to Greyhaven")
	_expect(GameState.is_chest_open(CHEST_ID), "Continue restores the opened chest")
	_expect(world.get_node_or_null("HUD/LandmarkObservation") == null, "Continue does not replay a chest reward notice")
	var expected_potions := FileAccess.get_file_as_string(EXPECTED_POTIONS)
	_expect(expected_potions.is_valid_int() and InventoryManager.get_item_count(POTION) == int(expected_potions), "Continue restores the exact potion count after possible loot")
	_expect(GameState.world_progress.completed_events.has(MARKER_ID) and world.get_node_or_null(GOBLIN) == null, "Continue preserves the cleared encounter")
	_expect(not GameState.world_progress.has("pending_encounter"), "Continue discards the retired patrol from the legacy save")
	_expect_no_enemies(world, "Continue does not introduce enemy encounters")
	_expect(GameState.world_progress.completed_events.has(BOUNTY_EVENT), "Continue preserves earned legacy bounty history")
	var balance := FileAccess.get_file_as_string(EXPECTED_GOLD)
	_expect(balance.is_valid_int() and GameState.party_gold == int(balance), "Continue preserves the exact legacy gold balance")
	_expect(world.get_node_or_null(FREYA) == null, "Freya does not spawn in the Outskirts")
	_expect(not GameState.party.has("Freya"), "Continuing does not recruit Freya")

func _verify_recruited_save(title: Node) -> void:
	var continue_button := title.get("continue_button") as Button
	if not _expect(not continue_button.disabled, "The prologue has a save"):
		return
	continue_button.pressed.emit()
	await get_tree().scene_changed
	var world := get_tree().current_scene
	_expect(GameState.party == ["Aria"], "The prologue continues with Aria alone")
	_expect(world.get_node_or_null(FREYA) == null, "The recruit marker stays gone after restart")
	var player := world.get_node_or_null("Gameplay/Player") as CharacterBody2D
	if not _expect(player != null, "Aria is present to explore the prologue"):
		return
	_expect_no_enemies(world, "The prologue remains combat-free")
	var objective := world.get("objective_label") as Label
	_expect("survey the ruined chapel" in objective.text, "The opening objective points to the chapel")
	var before: int = GameState.party_gold
	await _verify_waypoint(world, player, NORTH_EXIT, "Survey the ruined chapel")
	await _verify_crossroads_sign(world, player)
	await _verify_waypoint(world, player, "Gameplay/WaysideWell", "well rope")
	await _verify_waypoint(world, player, "Gameplay/TravellersRest", "rolled blanket")
	var prior := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	if not _expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture blocks the chapel survey save"):
		return
	await _verify_waypoint(world, player, "Gameplay/ChapelThreshold", "Chapel survey not saved")
	_expect(CHAPEL_EVENT not in GameState.world_progress.completed_events and FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == prior, "A failed survey keeps the old checkpoint")
	await _verify_waypoint(world, player, NORTH_EXIT, "Survey the ruined chapel")
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture unblocks the chapel survey retry")
	await _verify_waypoint(world, player, "Gameplay/ChapelThreshold", "Violet threads")
	_expect(GameState.world_progress.completed_events.count(CHAPEL_EVENT) == 1, "Surveying records prologue progress once")
	_expect("Follow the north road" in objective.text, "The chapel survey unlocks the route north")
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(CHAPEL_EVENT) == 1, "Reading a landmark again does not duplicate progress")
	_expect(GameState.party_gold == before, "Reading landmarks cannot pay the retired patrol bounty")

func _verify_crossroads_sign(world: Node, player: CharacterBody2D) -> void:
	_expect(world.get_node_or_null("Gameplay/GreyhavenNoticeBoard") == null, "The old notice board is gone")
	var signpost := world.get_node_or_null(SIGN) as Area2D
	if not _expect(signpost != null, "Greyhaven has a crossroads sign"):
		return
	player.global_position = signpost.global_position + Vector2(0, 33)
	await _wait_for_physics()
	_expect(world.get_node_or_null("HUD/CrossroadsDirections") == null,
		"Approaching the sign does not open its directions on its own")
	_tap_key(KEY_Z)
	var box := world.get_node_or_null("HUD/CrossroadsDirections") as PanelContainer
	if not _expect(box != null and box.visible, "Z opens the sign's directions box"):
		return
	var lines := ["North - Greyhaven", "East - Ruined Chapel", "South - Woodlands", "West - Roadside Cottage"]
	for expected in lines:
		var direction: String = expected.get_slice(" ", 0)
		var destination := box.get_node_or_null("Roads/" + direction) as Label
		_expect(destination != null and destination.text == expected, "The sign reads: " + expected)
	await _verify_compact_outskirts_message(box, world.get_node("HUD/Backdrop"), true)
	var before := player.global_position
	_send_key(KEY_RIGHT, true)
	await _wait_for_physics()
	_send_key(KEY_RIGHT, false)
	_expect(before.is_equal_approx(player.global_position), "Aria waits while the directions box is open")
	_tap_key(KEY_Z)
	_expect(not box.visible and world.get_node("HUD/Backdrop").visible, "Z closes the directions box and restores the field HUD")
	await _verify_arrow(player, KEY_RIGHT, Vector2.RIGHT, "Aria can walk again after closing the directions")
	_tap_key(KEY_Z)
	_expect(box.visible, "The sign can be read a second time")
	_tap_key(KEY_X)
	_expect(not box.visible and not bool(player.get("menu_open")), "X closes the directions without opening the menu")

func _verify_compact_outskirts_hud(world: Node, player: CharacterBody2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := (world.get_node("HUD/Backdrop") as Control).get_global_rect()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		_expect(bounds.size == Vector2(extent) and bounds.encloses(panel), "Outskirts field HUD fits at %s" % extent)
		_expect(bounds.encloses(player_area) and not panel.intersects(player_area), "Outskirts field HUD leaves Aria visible at %s" % extent)
		var previous := Rect2()
		for label: Label in [world.get_node("HUD/AreaName"), world.get_node("HUD/Subtitle"), world.get_node("HUD/Controls"), world.get("objective_label")]:
			var rect := label.get_global_rect()
			_expect(panel.encloses(rect) and not rect.intersects(previous) and label.size.x >= label.get_combined_minimum_size().x, "Outskirts %s fits without overlap at %s" % [label.text, extent])
			previous = rect
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _verify_compact_outskirts_message(panel: PanelContainer, heading: Control, is_modal: bool) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for frame in range(3):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var card := panel.get_global_rect()
		_expect(bounds.size == Vector2(extent) and bounds.grow(-12).encloses(card), "%s fits inside the window at %s" % [panel.name, extent])
		_expect(not heading.visible or not heading.get_global_rect().intersects(card), "%s does not cover the active directions HUD at %s" % [panel.name, extent])
		var content := panel.get_child(0) as Control
		_expect(card.encloses(content.get_global_rect()) and content.size.y >= content.get_combined_minimum_size().y, "%s fits all text and controls at %s" % [panel.name, extent])
		if is_modal:
			_expect(not heading.visible, "The crossroads card is the only active directions panel at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _verify_waypoint(world: Node, player: CharacterBody2D, node_path: String, expected_text: String) -> void:
	var point := world.get_node_or_null(node_path) as Area2D
	if not _expect(point != null, "%s is present" % node_path):
		return
	player.global_position = point.global_position
	await _wait_for_physics()
	_expect(_has_no_overhead_text(point), "%s stays unlabelled when approached" % point.name)
	_tap_key(KEY_Z)
	var note := world.get("observation_label") as Label
	_expect(note != null and expected_text in note.text, "Z reads %s" % point.name)
	_expect(get_tree().current_scene == world, "Inspecting the landmark never enters combat")
	if note != null and (node_path == "Gameplay/ChapelThreshold" or node_path == "Gameplay/WaysideWell"):
		await _verify_compact_outskirts_message(note.get_parent(), world.get_node("HUD/Backdrop"), false)

func _verify_survey_save(title: Node) -> void:
	var continue_button := title.get("continue_button") as Button
	if not _expect(not continue_button.disabled, "The completed prologue has a save"):
		return
	continue_button.pressed.emit()
	await get_tree().scene_changed
	var world := get_tree().current_scene
	_expect(world.scene_file_path == WORLD, "The completed prologue continues in Greyhaven")
	_expect_no_enemies(world, "The completed prologue still spawns no enemies")
	_expect(GameState.world_progress.completed_events.count(CHAPEL_EVENT) == 1, "Continue preserves the chapel survey")
	_expect(GameState.party == ["Aria"], "Aria travels to Greyhaven alone")
	var objective := world.get("objective_label") as Label
	_expect("Follow the north road" in objective.text, "Continue points the player to the open north road")
	var balance := FileAccess.get_file_as_string(EXPECTED_GOLD)
	_expect(balance.is_valid_int() and GameState.party_gold == int(balance), "The prologue preserves the prior balance")

	var player := world.get_node("Gameplay/Player") as CharacterBody2D
	# Walk into Z range along the normal road rather than interacting from a test warp.
	player.global_position = Vector2(1000, 178)
	_send_key(KEY_UP, true)
	for i in range(15):
		await get_tree().physics_frame
	_send_key(KEY_UP, false)
	await _wait_for_physics()
	_expect(player.position.y < 147, "The north road is walkable")
	await _verify_compact_north_road(world, player)
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	_expect(approach.scene_file_path == APPROACH, "Z at the north road enters a new map")
	player = approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 742), "Map travel drops old Outskirts coordinates")
	_expect(GameState.world_progress.current_scene == APPROACH, "Travel records the new playable scene")
	_expect(GameState.party == ["Aria"], "Solo Aria can enter the Approach")

func _verify_compact_north_road(world: Node, player: CharacterBody2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var road := world.get_node(NORTH_EXIT) as Node2D
	var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		for frame in range(3):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := (world.get_node("HUD/Backdrop") as Control).get_global_rect()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		var marker := road.get_global_transform_with_canvas().origin
		var controls := (world.get_node("HUD/Controls") as Label).get_global_rect()
		var objective := (world.get("objective_label") as Label).get_global_rect()
		_expect(bounds.size == Vector2(extent) and bounds.encloses(player_area) and not panel.intersects(player_area), "The Outskirts HUD leaves Aria visible near the north exit at %s" % extent)
		_expect(bounds.has_point(marker) and not panel.has_point(marker), "The Outskirts HUD leaves the north exit visible at %s" % extent)
		_expect(bounds.encloses(panel) and panel.encloses(objective) and panel.encloses(controls) and not controls.intersects(objective), "North road directions and controls fit without overlapping at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _verify_compact_road_hud(road: Node, player: CharacterBody2D, waypoint: Node2D, landmarks: Array[Node2D]) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := (road.get_node("HUD/Backdrop") as Control).get_rect()
		var controls := (road.get_node("HUD/Controls") as Label).get_rect()
		var objective := (road.get_node("HUD/Objective") as Label).get_rect()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		var marker := waypoint.get_global_transform_with_canvas().origin
		_expect(bounds.size == Vector2(extent) and bounds.encloses(player_area) and not panel.intersects(player_area), "The road HUD leaves Aria visible at %s" % extent)
		_expect(bounds.has_point(marker) and not panel.has_point(marker), "%s interaction stays visible at %s" % [waypoint.name, extent])
		for landmark in landmarks:
			var center := landmark.get_global_transform_with_canvas().origin
			_expect(bounds.has_point(center) and not panel.has_point(center), "%s stays visible at %s" % [landmark.name, extent])
		_expect(bounds.encloses(panel) and panel.encloses(objective) and not controls.intersects(objective), "The road directions fit the panel at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	camera.reset_smoothing()
	camera.force_update_scroll()

func _verify_approach_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	if not _expect(approach.scene_file_path == APPROACH, "Continue enters the same map after crossing north"):
		return
	var player := approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 742), "Continue starts at the southern entry before the checkpoint")
	await _verify_arrow(player, KEY_UP, Vector2.UP, "Aria can walk to the checkpoint")
	_expect(approach.get_node_or_null(SCOUT) == null, "No scout spawns until the barricade is checked")
	var gate := approach.get_node("Gameplay/NorthCheckpoint") as Area2D
	_expect(_has_no_overhead_text(gate), "The checkpoint has no floating interaction label")
	player.position = gate.position + Vector2(0, 45)
	await _wait_for_physics()
	await _verify_compact_road_hud(approach, player, gate, [approach.get_node("WestLantern"), approach.get_node("EastLantern")])
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(CHECKPOINT_EVENT) == 1, "Checking the gate completes the new objective")
	var objective := approach.get_node("HUD/Objective") as Label
	_expect("violet tracks" in objective.text, "The barricade gives a clear next objective")
	_expect(approach.get_node_or_null(SCOUT) != null, "The tracks appear after checking the barricade")
	var scout_art := approach.get_node_or_null(SCOUT + "/GoblinSprite") as Sprite2D
	_expect(scout_art != null and scout_art.region_rect == Rect2(0, 0, 56, 56), "The Approach Scout uses its own overworld sprite")
	_expect(get_tree().current_scene == approach, "The north barricade cannot be passed while the scout is active")
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(CHECKPOINT_EVENT) == 1, "Repeated checks cannot duplicate the checkpoint event")

func _verify_checkpoint_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	if not _expect(approach.scene_file_path == APPROACH, "Continue still uses the approach after finding the gate"):
		return
	var player := approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 355), "Continue respawns at the checked gate")
	_expect(GameState.world_progress.completed_events.count(CHECKPOINT_EVENT) == 1, "Continue remembers the checkpoint objective")
	var scout := approach.get_node_or_null(SCOUT)
	if not _expect(scout != null and _has_no_overhead_text(scout), "The Approach encounter has no floating label"):
		return
	player.position = SCOUT_ENTRY
	await _wait_for_physics()
	await _verify_compact_road_hud(approach, player, scout, [scout.get_node("GoblinSprite")])
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == BATTLE, "Z on the tracks enters the actual scout battle")
	var pending: Dictionary = GameState.world_progress.get("pending_encounter", {})
	_expect(pending.get("id") == SCOUT_ID and pending.get("return_scene") == APPROACH, "The battle records its encounter and origin")
	var manager := get_tree().current_scene.get_node("BattleManager") as BattleManager
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var aria := manager.party_units[0]
	var hp_before := aria.current_hp
	_expect(manager.execute_action("defend") and ui.scout_warning.visible, "The real Approach Scout announces its wind-up")
	_expect(manager.execute_action("defend") and aria.is_restrained and aria.current_hp == hp_before and not ui.scout_warning.visible, "The real Approach Scout grabs through Defend")
	_expect(not manager.execute_action("attack", manager.enemy_units[0]) and manager.current_unit == aria, "The grabbed hero cannot attack or lose a turn by trying")
	for _attempt in range(2):
		if aria.is_restrained:
			manager.execute_action("struggle")
	_expect(not aria.is_restrained and _battle_focus_text() == "Attack", "Struggling free restores the normal battle actions")
	# Leave the save in combat, then relaunch to test recovering the prior map.

func _retry_scout(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	if not _expect(approach.scene_file_path == APPROACH, "Continue after quitting battle loads the Approach"):
		return
	var player := approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == SCOUT_ENTRY, "Continue resumes where Aria investigated the tracks")
	_expect(not GameState.world_progress.has("pending_encounter"), "Continue clears only the interrupted scout battle")
	var before_gold: int = GameState.party_gold
	var before_xp: int = GameState.party_experience
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var manager := get_tree().current_scene.get_node("BattleManager") as BattleManager
	_expect(manager.party_units.size() == 1, "Aria faces the scout before recruiting Freya")

	# Force a loss on the live encounter without changing any saved assets.
	for unit in manager.party_units:
		unit.current_hp = 1
		unit.grab_immunity_turns = 20
	for i in range(6):
		if manager.battle_over:
			break
		_expect(manager.execute_action("defend"), "A party member can defend in the scout fight")
	await get_tree().scene_changed
	approach = get_tree().current_scene
	if not _expect(approach.scene_file_path == APPROACH, "Defeat returns to the Approach, not the prologue"):
		return
	player = approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == SCOUT_ENTRY, "Defeat restores the original interaction position")
	_expect(approach.get_node_or_null(SCOUT) != null, "The scout is available again after a loss")
	_expect(GameState.party_gold == before_gold and GameState.party_experience == before_xp, "Losing to the scout pays nothing")
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	manager = get_tree().current_scene.get_node("BattleManager") as BattleManager
	# Win at the shipped stats with normal attacks and struggle if grabbed.
	for i in range(12):
		if manager.battle_over:
			break
		var unit := manager.current_unit
		if not _expect(unit != null and unit.is_player, "The scout passes control back to the party"):
			return
		if unit.is_restrained:
			_expect(manager.execute_action("struggle"), "A restrained party member can struggle")
		else:
			_expect(manager.execute_action("attack", manager.enemy_units[0]), "A party member can attack the scout")
	await get_tree().scene_changed
	approach = get_tree().current_scene
	_expect(approach.scene_file_path == APPROACH, "Victory returns to the Approach")
	_expect(GameState.world_progress.completed_events.count(SCOUT_CLEARED) == 1, "Victory clears the live encounter exactly once")
	_expect(approach.get_node_or_null(SCOUT) == null, "The tracks disappear after the scout is defeated")
	_expect(GameState.party_gold == before_gold + 35 and GameState.party_experience == before_xp + 80, "Victory pays the scout's gold and XP once")
	var balance := FileAccess.open(EXPECTED_GOLD, FileAccess.WRITE)
	if _expect(balance != null, "The awarded gold can be verified at the next launch"):
		balance.store_string(str(GameState.party_gold))
		balance.close()

func _verify_scout_cleared(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	if not _expect(approach.scene_file_path == APPROACH, "Continue after scout victory keeps the Approach"):
		return
	var player := approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == SCOUT_ENTRY, "Continue recalls the Approach return position after victory")
	_expect(approach.get_node_or_null(SCOUT) == null, "The defeated scout does not respawn after restart")
	var balance := FileAccess.get_file_as_string(EXPECTED_GOLD)
	_expect(balance.is_valid_int() and GameState.party_gold == int(balance), "Continuing cannot grant the scout reward again")
	_expect("enter Greyhaven" in (approach.get_node("HUD/Objective") as Label).text, "Victory points Aria back to the north barricade")
	player.position = Vector2(720, 336)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	_expect(gatehouse.scene_file_path == GATEHOUSE, "Z at the cleared barricade enters Greyhaven Gatehouse")
	_expect((gatehouse.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 742), "The party arrives on the south side of the gatehouse")
	_expect(GameState.party == ["Aria"], "Aria enters Greyhaven before meeting Freya")

func _verify_gatehouse(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Continue restores the newly entered gatehouse"):
		return
	var player := gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 742), "Continue loads the town entrance")
	var objective := gatehouse.get_node("HUD/Objective") as Label
	_expect("North: report to Captain Blake" in objective.text and "West lantern: tavern (Freya, optional)" in objective.text and objective.get_line_count() == 2, "Greyhaven gives a separate direction for the watch door and optional tavern")
	player.position = Vector2(695, 660)
	await _wait_for_physics()
	await _verify_compact_road_hud(gatehouse, player, gatehouse.get_node("Gameplay/TavernDoor"), [gatehouse.get_node("TavernLantern")])
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == TAVERN, "The west lantern leads to the tavern")

func _verify_tavern(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var tavern := get_tree().current_scene
	if not _expect(tavern.scene_file_path == TAVERN, "Continue restores the tavern"):
		return
	var player := tavern.get_node("Gameplay/Player") as CharacterBody2D
	var recruit := tavern.get_node_or_null(FREYA)
	if not _expect(recruit != null and _has_no_overhead_text(recruit), "Freya waits by the bar without an overhead prompt"):
		return
	_expect(recruit.get_node_or_null("FreyaSprite") != null, "Freya still uses her overworld sprite")
	var panel := tavern.get_node("HUD/Report") as PanelContainer
	player.position = Vector2(728, 418)
	await _wait_for_physics()
	await _verify_compact_road_hud(tavern, player, recruit, [])
	await _verify_compact_freya_sprite(tavern, player, recruit.get_node("FreyaSprite") as Sprite2D)
	_tap_key(KEY_Z)
	_expect(panel.visible and not GameState.party.has("Freya"), "Talking does not automatically recruit Freya")
	var choices := panel.get_node_or_null("Lines/Choices") as VBoxContainer
	if not _expect(choices != null and choices.visible, "Freya’s answers appear as separate rows"):
		return
	await _verify_compact_tavern_dialogue(tavern, panel, choices)
	var first := choices.get_node("First") as PanelContainer
	var second := choices.get_node("Second") as PanelContainer
	var selected_style := first.get_theme_stylebox("panel")
	_expect(selected_style != second.get_theme_stylebox("panel") and (first.get_node("Text") as Label).text.begins_with("›"), "The selected reply has both a highlight and a marker")
	_tap_key(KEY_DOWN)
	_expect(second.get_theme_stylebox("panel") == selected_style and (second.get_node("Text") as Label).text.begins_with("›"), "Down moves the highlight and marker to the second reply")
	_tap_key(KEY_X)
	_expect(not panel.visible and not GameState.party.has("Freya"), "X leaves without answering")
	_tap_key(KEY_Z)
	_expect(first.get_theme_stylebox("panel") == selected_style, "Reopening the conversation resets the selection")
	_tap_key(KEY_Z)
	_expect(not GameState.party.has("Freya") and not choices.visible, "Freya turns down an unconvincing offer and hides the choices")
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_expect(GameState.party.count("Freya") == 1 and not choices.visible, "Explaining the chapel clue convinces Freya to join")

	await _verify_compact_tavern_dialogue(tavern, panel, choices)
	_tap_key(KEY_Z)
	_expect(not panel.visible and (tavern.get_node("HUD/Objective") as Label).visible, "Closing the response restores the tavern objective")

func _verify_compact_freya_sprite(tavern: Node, player: CharacterBody2D, sprite: Sprite2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	var camera := player.get_node("Camera2D") as Camera2D
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
		var screen_sprite := sprite.get_global_transform_with_canvas() * sprite.get_rect()
		var panel := (tavern.get_node("HUD/Backdrop") as Control).get_rect()
		_expect(window.get_visible_rect().encloses(screen_sprite) and not panel.intersects(screen_sprite), "Freya's sprite is fully visible at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	camera.reset_smoothing()
	camera.force_update_scroll()

func _verify_compact_tavern_dialogue(tavern: Node, panel: PanelContainer, choices: VBoxContainer) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var labels: Array[Label] = [panel.get_node("Lines/Speaker"), panel.get_node("Lines/Body")]
	var mode := "choices" if choices.visible else "response"
	if choices.visible:
		for row in choices.get_children():
			labels.append(row.get_node("Text") as Label)
	labels.append(panel.get_node("Lines/CloseHint") as Label)
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		var viewport := window.get_visible_rect()
		var bounds := panel.get_global_rect()
		_expect(viewport.size == Vector2(extent) and viewport.encloses(bounds) and panel.visible, "Freya’s %s fit at %s (panel: %s)" % [mode, extent, bounds])
		var previous_bottom := bounds.position.y
		for label in labels:
			var rect := label.get_global_rect()
			_expect(bounds.encloses(rect) and rect.position.y >= previous_bottom and rect.size.y >= label.get_minimum_size().y, "%s fits without overlap at %s" % [label.get_path(), extent])
			previous_bottom = rect.end.y
		_expect(not (tavern.get_node("HUD/Objective") as Label).visible, "The tavern objective is hidden during %s at %s" % [mode, extent])
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	for _frame in range(4):
		await get_tree().process_frame

func _verify_tavern_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var tavern := get_tree().current_scene
	if not _expect(tavern.scene_file_path == TAVERN, "Continue returns to the tavern after recruiting Freya"):
		return
	var player := tavern.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 431), "The tavern saves a safe checkpoint after recruitment")
	_expect(tavern.get_node_or_null(FREYA) == null and GameState.party.count("Freya") == 1 and GameState.companions["Freya"]["recruited"], "Recruitment persists exactly once")
	_tap_key(KEY_X)
	var menu := player.get("menu_panel") as Panel
	var vitals := menu.get_node_or_null("PartyVitals") as Label
	_expect(menu.visible and vitals != null and "Freya  115/115 HP  20/20 MP" in vitals.text, "Continue shows Freya’s HP and MP alongside Aria’s")
	var progression := menu.get_node_or_null("PartyProgression") as Label
	var aria := GameState.get_party_member("Aria")
	var expected := "Lv. %d  |  %d/%d XP\nLv. 1  |  0/100 XP" % [aria.level, aria.experience, aria.get_exp_for_next_level()]
	_expect(progression != null and progression.text.ends_with(expected), "The field menu shows matching progression rows for Aria and newly recruited Freya")
	_tap_key(KEY_X)
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	await _verify_compact_road_hud(tavern, player, tavern.get_node("Gameplay/ReturnDoor"), [])
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == GATEHOUSE, "The tavern door returns to Greyhaven")

func _verify_freya_drink() -> void:
	TimeManager.pause_time()
	GameState.reset_new_game()
	TimeManager.restore_game_minute(1439) # Day 1, one minute before midnight.
	GameState.world_progress.current_scene = TAVERN
	# A valid older file can list Elara without a record for Freya.
	GameState.companions = {"Elara": {"bond": 195}}
	_expect(SaveManager.save_game() and SaveManager.load_game(), "An older partial companion record can be loaded")
	_expect(GameState.companions.has("Freya") and BondManager.get_bond_points("Elara") == 195, "Adding the missing Freya record preserves Elara's bond")
	get_tree().change_scene_to_file(TAVERN)
	await get_tree().scene_changed
	var tavern := get_tree().current_scene
	await _use_world_z(tavern, Vector2(728, 418))
	var panel := tavern.get_node("HUD/Report") as PanelContainer
	_tap_key(KEY_UP)
	var third := panel.get_node("Lines/Choices/Third/Text") as Label
	_expect(third.text.begins_with("›") and "round" in third.text, "Up wraps to Freya's third dialogue choice")
	_tap_key(KEY_Z)
	_expect("drunk" in (panel.get_node("Lines/Body") as Label).text and not GameState.party.has("Freya"), "Freya stays for drinks rather than joining the party")
	_expect(tavern.has_node(FREYA) and GameState.world_progress.get(DRINK_DAY) == 1, "Freya stays at the bar until the day changes")
	_tap_key(KEY_Z)
	await _use_world_z(tavern, Vector2(720, 774))
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	var objective := gatehouse.get_node("HUD/Objective") as Label
	_expect("Report to Captain Blake" in objective.text and "Optional:" not in objective.text, "The briefing is already the objective on the night Freya stops talking")
	await _use_world_z(gatehouse, Vector2(695, 660))
	await get_tree().scene_changed
	tavern = get_tree().current_scene
	panel = tavern.get_node("HUD/Report") as PanelContainer
	await _use_world_z(tavern, Vector2(728, 418))
	_expect(panel.visible and "No more road talk" in (panel.get_node("Lines/Body") as Label).text, "The remaining night's dialogue cannot restart recruitment")
	TimeManager.advance_minutes(1)
	await get_tree().process_frame
	_expect(not tavern.has_node(FREYA) and not panel.visible and not tavern.get_node("Gameplay/Player").world_text_open, "At midnight Freya is absent and any open dialogue releases movement")
	_expect(SaveManager.save_game(), "The next day's absence can be saved")

func _verify_freya_absence(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var tavern := get_tree().current_scene
	if not _expect(tavern.scene_file_path == TAVERN and TimeManager.current_day == 2 and not tavern.has_node(FREYA), "Continue keeps Freya absent the next day"):
		return
	TimeManager.restore_game_minute(2879)
	TimeManager.advance_minutes(1)
	_expect(TimeManager.current_day == 3 and not tavern.has_node(FREYA), "Freya does not return after the next midnight")
	TimeManager.restore_game_minute(15839) # Late on day eleven.
	TimeManager.advance_minutes(1)
	await _use_world_z(tavern, Vector2(728, 418))
	_expect(TimeManager.current_day == 12 and not (tavern.get_node("HUD/Report") as PanelContainer).visible and not tavern.has_node(FREYA), "Freya remains unavailable much later in the same save")
	get_tree().change_scene_to_file("res://scenes/title/TitleScreen.tscn")
	await get_tree().scene_changed
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	tavern = get_tree().current_scene
	if not _expect(tavern.scene_file_path == TAVERN and TimeManager.current_day == 12 and not tavern.has_node(FREYA) and GameState.party == ["Aria"], "Continue again preserves the empty tavern and the solo party"):
		return
	_expect(BondManager.get_bond_points("Elara") == 195, "The departure does not alter Elara's existing bond")
	await _use_world_z(tavern, Vector2(720, 774))
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Z at the tavern exit returns to the gatehouse"):
		return
	var objective := gatehouse.get_node("HUD/Objective") as Label
	var report := gatehouse.get_node("HUD/Report") as PanelContainer
	var note := report.get_node("Lines/Body") as Label
	_expect("Report to Captain Blake" in objective.text and "tavern" not in objective.text, "Town directions don't point to the empty tavern")
	await _use_world_z(gatehouse, Vector2(720, 410))
	_expect(report.visible and "Dark Forest" in note.text and GameState.world_progress.completed_events.has(REPORT_EVENT), "Blake opens the east trail without Freya in the party")
	_tap_key(KEY_Z)
	await _use_world_z(gatehouse, Vector2(747, 575))
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Aria can follow the east trail alone"):
		return
	await _use_world_z(forest, Vector2(720, 422))
	await _use_world_z(forest, Vector2(720, 774))
	await get_tree().scene_changed
	gatehouse = get_tree().current_scene
	await _use_world_z(gatehouse, Vector2(720, 410))
	_expect(GameState.world_progress.completed_events.has(TRACE_REPORTED), "Aria can file the forest report alone")
	_tap_key(KEY_Z)
	await _use_world_z(gatehouse, Vector2(747, 575))
	await get_tree().scene_changed
	await _use_world_z(get_tree().current_scene, Vector2(745, 529))
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES and GameState.party == ["Aria"], "The main route reaches Goblin Caves without Freya")

func _verify_compact_watch_report(gatehouse: Node, report: PanelContainer) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var objective := gatehouse.get_node("HUD/Objective") as Label
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(4):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := report.get_global_rect()
		var speaker := (report.get_node("Lines/Speaker") as Label).get_global_rect()
		var body := (report.get_node("Lines/Body") as Label).get_global_rect()
		var hint := (report.get_node("Lines/CloseHint") as Label).get_global_rect()
		_expect(bounds.size == Vector2(extent) and bounds.encloses(panel) and report.visible, "The watch dialogue fits inside %s" % extent)
		_expect(panel.encloses(speaker) and panel.encloses(body) and panel.encloses(hint) and not speaker.intersects(body) and not hint.intersects(body), "The watch dialogue text and close hint do not overlap at %s" % extent)
		_expect(not objective.visible, "The field objective does not compete with the watch dialogue at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _verify_briefing(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Continue restores Greyhaven after leaving the bar"):
		return
	var player := gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	var report := gatehouse.get_node("HUD/Report") as PanelContainer
	_expect(player.position == Vector2(720, 660), "The return checkpoint is next to the tavern")
	_expect("Captain Blake" in (gatehouse.get_node("HUD/Objective") as Label).text, "The gatehouse gives a clear objective")
	_expect(_has_no_overhead_text(gatehouse.get_node("Gameplay/WatchDoor")), "The watch door has no floating label")
	_expect_no_enemies(gatehouse, "The gatehouse is safe")
	_tap_key(KEY_Z)
	_expect(not report.visible, "The report cannot be filed out of range")
	player.position = Vector2(747, 575)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	_expect(report.visible and get_tree().current_scene == gatehouse, "The forest is gated by Blake's briefing")
	_expect(not GameState.world_progress.completed_events.has(REPORT_EVENT), "Checking the gate does not file the report")
	_tap_key(KEY_Z)
	player.position = Vector2(720, 410)
	await _wait_for_physics()
	await _verify_compact_road_hud(gatehouse, player, gatehouse.get_node("Gameplay/WatchDoor"), [gatehouse.get_node("WestLantern"), gatehouse.get_node("EastLantern")])
	_check_early_report_save_failure(gatehouse, REPORT_EVENT)
	_tap_key(KEY_Z)
	_expect(report.visible and (report.get_node("Lines/Speaker") as Label).text == "Captain Blake", "Z opens Captain Blake's dialogue")
	_expect("Dark Forest" in (report.get_node("Lines/Body") as Label).text, "The watch links the chapel to the Dark Forest")
	_expect((report.get_node("Lines/CloseHint") as Label).text == "Z / X  Close", "The report shows both close keys")
	var objective := gatehouse.get_node("HUD/Objective") as Label
	_expect("Head east to the Dark Forest" in objective.text and "Press Z at the trail lantern" in objective.text, "Filing the report immediately names the east trail and how to use it")
	_expect(GameState.world_progress.completed_events.count(REPORT_EVENT) == 1, "Speaking to the watch records the report")
	var at := player.position
	_send_key(KEY_UP, true)
	await _wait_for_physics()
	_send_key(KEY_UP, false)
	_expect(player.position == at, "Aria cannot move while talking to the watch")
	_tap_key(KEY_Z)
	_expect(not report.visible, "Z closes the gatehouse dialogue")
	await _verify_arrow(player, KEY_DOWN, Vector2.DOWN, "Aria can walk again after reporting")

func _check_early_report_save_failure(gatehouse: Node, event_id: String) -> void:
	var prior := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	if not _expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture blocks the watch report save"):
		return
	_tap_key(KEY_Z)
	var report := gatehouse.get_node("HUD/Report") as PanelContainer
	var body := report.get_node("Lines/Body") as Label
	_expect(report.visible and "Report not filed" in body.text and "retry" in body.text, "A failed report offers a retry without announcing the next route")
	_expect(event_id not in GameState.world_progress.completed_events and FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == prior, "The next route stays locked and the previous checkpoint survives")
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture unblocks the watch report retry")
	_tap_key(KEY_Z)

func _verify_reported_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Continue remains in Greyhaven after the report"):
		return
	var player := gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 431), "Continue respawns safely by the watch")
	await get_tree().process_frame
	var at := player.get_global_transform_with_canvas().origin
	_expect(get_viewport().get_visible_rect().grow(-64.0).has_point(at), "Continue frames the watch checkpoint before the first move")
	_expect(GameState.world_progress.completed_events.count(REPORT_EVENT) == 1, "Continue remembers the filed report")
	player.position = Vector2(720, 407)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	var report := gatehouse.get_node("HUD/Report") as PanelContainer
	_expect(report.visible and "logged your report" in (report.get_node("Lines/Body") as Label).text, "Blake acknowledges a previous report")
	_expect(GameState.world_progress.completed_events.count(REPORT_EVENT) == 1, "Revisiting cannot file the same report twice")
	_tap_key(KEY_X)
	_expect(not report.visible and not bool(player.get("menu_open")), "X dismisses dialogue without opening the menu")
	player.position = Vector2(747, 575)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	_expect(forest.scene_file_path == FOREST, "The briefing opens the east trail to the Dark Forest")
	_expect((forest.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 742), "Arrival starts at the trail entrance")

func _verify_compact_trail_hud(forest: Node, player: CharacterBody2D, waypoint: Node2D, landmark: Node2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := (forest.get_node("HUD/Backdrop") as Control).get_rect()
		var controls := (forest.get_node("HUD/Controls") as Label).get_rect()
		var objective := (forest.get_node("HUD/Objective") as Label).get_rect()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		var marker := waypoint.get_global_transform_with_canvas().origin
		_expect(bounds.size == Vector2(extent) and bounds.encloses(player_area) and not panel.intersects(player_area), "The trail HUD leaves Aria visible at %s" % extent)
		var landmark_center := landmark.get_global_transform_with_canvas().origin
		_expect(bounds.has_point(marker) and not panel.has_point(marker) and bounds.has_point(landmark_center) and not panel.has_point(landmark_center), "%s is visible next to Aria at %s" % [waypoint.name, extent])
		_expect(bounds.encloses(panel) and panel.encloses(objective) and not controls.intersects(objective), "The trail directions fit the panel at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	camera.reset_smoothing()
	camera.force_update_scroll()

func _verify_forest(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue restores the forest entrance"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 742), "The briefing spawn does not bleed into forest coordinates")
	_expect(forest.get_node_or_null("Gameplay/CaveEntrance") == null, "The cave fork is unavailable before the watch gets the report")
	_expect(forest.get_node_or_null("Gameplay/CryptEntrance") == null, "The crypt is unavailable before Chapter 1 ends")
	var stone := forest.get_node("Gameplay/OldTrailStone") as Area2D
	_expect(_has_no_overhead_text(stone), "No floating prompt appears at the trail stone")
	player.position = Vector2(720, 422)
	await _wait_for_physics()
	await _verify_compact_trail_hud(forest, player, stone, forest.get_node("TrailStone"))
	_check_milestone_save_failure(forest, TRACE, "Trail finding not saved")
	_tap_key(KEY_Z)
	var objective := forest.get_node("HUD/Objective") as Label
	_expect("violet veins match" in objective.text, "Inspecting the trail stone confirms the chapel clue")
	_expect(not stone.is_in_group("interactable"), "Reading the stone leaves the landmark art but retires its interaction")
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(TRACE) == 1, "Inspecting the evidence twice records one finding")

func _verify_trace_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue restores the forest after the investigation"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 427), "Continue resumes beside the trail stone")
	await get_tree().process_frame
	var at := player.get_global_transform_with_canvas().origin
	_expect(get_viewport().get_visible_rect().grow(-64.0).has_point(at), "Continue keeps Aria beside the visible trail stone before the first move")
	_expect(GameState.world_progress.completed_events.count(TRACE) == 1, "The finding survives a new process")
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	_expect(gatehouse.scene_file_path == GATEHOUSE, "Leaving the forest returns to Greyhaven")
	_expect((gatehouse.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 575), "Backtracking returns to the east fork")

func _verify_forest_return(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Continue uses Greyhaven after leaving the trail"):
		return
	var player := gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 575), "Continue restores the east fork after backtracking")
	_expect("Tell Captain Blake" in (gatehouse.get_node("HUD/Objective") as Label).text, "The forest finding is ready to turn in")
	player.position = Vector2(720, 410)
	await _wait_for_physics()
	_check_early_report_save_failure(gatehouse, TRACE_REPORTED)
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(TRACE_REPORTED) == 1, "Reporting the finding completes the investigation")
	var body := gatehouse.get_node("HUD/Report/Lines/Body") as Label
	_expect("east trail" in body.text and "Dark Forest" in body.text and "east fork" in body.text and "Goblin Caves" in body.text, "Blake tells the player which exit and which forest fork to use")
	await _verify_compact_watch_report(gatehouse, gatehouse.get_node("HUD/Report"))
	_tap_key(KEY_Z)
	var objective := gatehouse.get_node("HUD/Objective") as Label
	_expect(objective.visible, "Closing the watch report restores the field objective")
	_expect(objective.text.begins_with("East trail to the Dark Forest") and "\nThen: east fork to Goblin Caves." in objective.text and objective.get_line_count() == 2, "The directions remain readable in two lines after closing the briefing")
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(TRACE_REPORTED) == 1, "Blake cannot repeat the same turn-in")
	_tap_key(KEY_Z)
	await _walk_rescue_return(player, KEY_DOWN, 575.0, 60)
	_send_key(KEY_RIGHT, true)
	for _frame in range(18):
		if player.position.x >= 747.0:
			break
		await get_tree().physics_frame
	_send_key(KEY_RIGHT, false)
	await _wait_for_physics()
	if not _expect(player.position.distance_to(Vector2(747, 575)) < 10.0, "The player can walk south from the watch door and turn right to the trail"):
		return
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == FOREST, "The party can head back to the forest after turning in the report")

func _verify_cave_trail(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue restores the forest after the turn-in"):
		return
	var objective := forest.get_node("HUD/Objective") as Label
	_expect("north to the east fork" in objective.text and "Z at the lantern" in objective.text, "The forest distinguishes the cave fork from the lantern at the entrance")
	var entrance := forest.get_node_or_null("Gameplay/CaveEntrance")
	if not _expect(entrance != null and _has_no_overhead_text(entrance), "The report opens the cave fork without floating prompts"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	player.position = Vector2(745, 529)
	await _wait_for_physics()
	await _verify_compact_trail_hud(forest, player, entrance, forest.get_node("CaveLantern"))
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var caves := get_tree().current_scene
	_expect(caves.scene_file_path == CAVES, "Z at the marked fork enters Goblin Caves")
	_expect((caves.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 1096), "The party starts at the cave entrance")

func _verify_unread_dungeon_warning() -> void:
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var cave := get_tree().current_scene
	if not _expect(cave.scene_file_path == CAVES and cave.has_node("DungeonTutorial"), "Continue shows the unread dungeon warning"):
		return
	var player := cave.get_node("Gameplay/Player") as CharacterBody2D
	var before := player.position
	_send_key(KEY_UP, true)
	await _wait_for_physics()
	_send_key(KEY_UP, false)
	_expect(player.position == before and player.world_text_open, "The dungeon warning blocks movement until acknowledged")
	SaveManager.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	_expect("dungeon_tutorial_seen" not in save.world_progress.completed_events, "Closing with the warning open keeps it unread in the checkpoint")

func _verify_compact_dungeon_tutorial(panel: PanelContainer, warning: Label, advance: Button) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var card := panel.get_global_rect()
		var body := warning.get_global_rect()
		var button := advance.get_global_rect()
		var title := (warning.get_parent().get_child(0) as Label).get_global_rect()
		var hint := (advance.get_parent().get_child(0) as Label).get_global_rect()
		_expect(bounds.size == Vector2(extent) and bounds.grow(-12.0).encloses(card), "Dungeon tutorial fits at %s (panel: %s)" % [extent, card])
		_expect(card.encloses(title) and card.encloses(body) and card.encloses(hint) and card.encloses(button) and not title.intersects(body) and not body.intersects(hint) and not body.intersects(button) and not hint.intersects(button) and body.size.y >= warning.get_minimum_size().y, "The capture warning and both controls are fully readable at %s" % extent)
		_expect(window.gui_get_focus_owner() == advance, "Resizing the dungeon warning preserves Continue focus at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _verify_cave_fight(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var caves := get_tree().current_scene
	if not _expect(caves.scene_file_path == CAVES, "Continue loads the cave entrance"):
		return
	var player := caves.get_node("Gameplay/Player") as CharacterBody2D
	var tutorial := caves.get_node_or_null("DungeonTutorial")
	if not _expect(tutorial != null, "First dungeon visit shows the tutorial"):
		return
	var warning := tutorial.get_node("Panel/Content/Body") as Label
	_expect("dangerous" in warning.text and "captured" in warning.text, "The tutorial explains dungeon capture")
	var advance := tutorial.find_child("ContinueButton", true, false) as Button
	_expect(advance != null and advance.text == "Continue (Z)" and get_viewport().gui_get_focus_owner() == advance, "The tutorial has a visible, focused Continue button")
	await _verify_compact_dungeon_tutorial(tutorial.get_node("Panel") as PanelContainer, warning, advance)
	_tap_key(KEY_Z)
	await get_tree().process_frame
	_expect(caves.get_node_or_null("DungeonTutorial") == null and not bool(player.get("world_text_open")), "Dismissal releases movement and stays acknowledged")
	await _verify_compact_road_hud(caves, player, caves.get_node("Gameplay/BackToForest"), [])
	var patrols := caves.get_node("Gameplay").get_children().filter(func(node: Node): return node is Area2D and str(node.name).begins_with("Encounter_"))
	_expect(patrols.size() == 24, "The cave starts with 24 separate patrol encounters")
	var lookup := caves.get_node("Gameplay/Encounter_goblin_caves_lookout_02") as Area2D
	var before := lookup.position
	var first_figure := lookup.get_node_or_null("Goblin1") as Sprite2D
	if not _expect(first_figure != null, "A moving patrol has an animated sprite"):
		return
	var patrol_motion := preload("res://scenes/World/cave_patrol.gd")
	var art := preload("res://scenes/World/goblin_overworld_sprite.gd")
	_expect(patrol_motion.pose_at(0, 0.0, 0, 0.0, 1.0) == art.Pose.FRONT and patrol_motion.pose_at(0, 0.0, 0, 0.0, -1.0) == art.Pose.BACK, "Turns use front and back poses at opposite lane ends")
	_expect(patrol_motion.pose_at(0, 7.0, 0, 28.0, 0.0) == art.Pose.STEP_B and patrol_motion.pose_at(3, 7.0, 0, 28.0, 0.0) == art.Pose.STEP_A, "Lookouts and elites do not share the same stride timing")
	_expect(patrol_motion.pose_at(1, 0.0, 0, 28.0, 0.0) != patrol_motion.pose_at(1, 0.0, 1, 28.0, 0.0), "Paired goblins start their footfalls out of sync")
	var first_pose := first_figure.region_rect.position.y
	var changed_pose := false
	for _frame in range(7):
		await get_tree().create_timer(0.08).timeout
		changed_pose = changed_pose or first_figure.region_rect.position.y != first_pose
	_expect(lookup.position.distance_to(before) > 1.0 and changed_pose, "Visible goblins move and change their walking frame")
	var rank_columns: Array[int] = []
	for patrol: Area2D in patrols:
		var size: int = patrol.enemy_paths.size()
		_expect(size >= 1 and size <= 2 and patrol.get_child_count() == size + 1 and _has_no_overhead_text(patrol), "Each patrol has one or two actual sprites and no floating prompt")
		var first := patrol.get_node("Goblin1") as Sprite2D
		var column := int(first.region_rect.position.x / 56.0)
		if column not in rank_columns:
			rank_columns.append(column)
		if size == 2:
			var second := patrol.get_node("Goblin2") as Sprite2D
			_expect(absf(second.position.x - first.position.x) >= 46 and second.region_rect.position.x == first.region_rect.position.x, "Paired goblins share a rank but have clear space between sprites")
	rank_columns.sort()
	_expect(rank_columns == [1, 2, 3, 4], "The cave uses four distinct goblin rank sprites and never spawns the reserved Warlord")
	_expect(not player.test_move(Transform2D(0.0, Vector2(720, 714)), Vector2(0, -120)), "The basic patrols do not gate the route north")
	_expect(player.test_move(Transform2D(0.0, Vector2(720, 475)), Vector2(0, -100)), "The elite gate physically protects the vault")
	_expect(player.test_move(Transform2D(0.0, Vector2(1035, 475)), Vector2(0, -100)), "The vault cannot be bypassed along the outer wall")
	_expect(caves.get_node_or_null("Gameplay/VaultLoot") == null, "Loot is not interactable through the locked vault")
	player.position = lookup.position + Vector2(0, 39)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var manager := get_tree().current_scene.get_node("BattleManager") as BattleManager
	_expect(manager.enemy_units.size() == 2, "A paired entrance patrol starts a two-goblin battle")
	for unit in manager.party_units:
		unit.current_hp = 1
		unit.grab_immunity_turns = 20
	for i in range(9):
		if manager.battle_over:
			break
		manager.execute_action("defend")
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES and GameState.hero_captured and get_tree().current_scene.has_node("CaveEscape"), "A Goblin Cave loss moves Aria to the captives’ room, not a separate prison")

# The two result phases run in different processes with the same disposable profile.
func _quit_on_capture_result() -> void:
	TimeManager.pause_time()
	_expect(SaveManager.delete_save(), "The capture result check uses a clean profile")
	GameState.reset_new_game()
	InventoryManager.items.clear()
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol("goblin_caves_lookout_02")
	if manager == null:
		return
	var battle := get_tree().current_scene
	for unit in manager.party_units:
		unit.current_hp = 1
		unit.grab_immunity_turns = 10
	manager.execute_action("defend")
	if not _expect(manager.battle_over and GameState.hero_captured, "An actual cave defeat settles capture before Continue"):
		return
	var ui := battle.get_node("BattleUI") as BattleUI
	_expect("CAPTURED" in ui.message_label.text and _battle_focus_text() == "Continue (Z)", "The capture result is waiting for the player")
	_expect("Continue to start the escape timer." in ui.message_label.text, "The cave defeat screen explains when the escape timer starts")
	var advance := get_viewport().gui_get_focus_owner() as Button
	await _verify_compact_cave_result(ui.message_label, advance)
	var settled := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	await get_tree().create_timer(2.1).timeout
	_expect(get_tree().current_scene == battle and not GameState.world_progress.dungeon_capture.has("escape_remaining"), "Reading the capture result does not start the escape countdown")
	# Simulate the normal close notification without skipping the test output.
	SaveManager.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == settled, "Closing on the capture result preserves the settled checkpoint")

func _verify_compact_cave_result(message: Label, advance: Button) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var result := message.get_global_rect()
		var button := advance.get_global_rect()
		var scroll := advance.get_parent().get_parent() as ScrollContainer
		_expect(bounds.size == Vector2(extent) and bounds.encloses(result) and result.size.y >= message.get_minimum_size().y, "Cave defeat text is fully visible at %s (text: %s)" % [extent, result])
		_expect(bounds.encloses(button) and scroll.get_global_rect().encloses(button) and not result.intersects(button) and window.gui_get_focus_owner() == advance, "Continue stays visible and focused at %s (button: %s)" % [extent, button])
		_expect(not GameState.world_progress.dungeon_capture.has("escape_remaining"), "Resizing the defeat screen does not start the escape timer")
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _resume_capture_result(title: Node) -> void:
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var cave := get_tree().current_scene
	if not _expect(cave.scene_file_path == CAVES and cave.has_node("CaveEscape") and GameState.hero_captured, "Continue after closing on the result opens the cave holding room"):
		return
	var capture: Dictionary = GameState.world_progress.dungeon_capture
	var player := cave.get_node("Gameplay/Player") as CharacterBody2D
	_expect(float(capture.get("escape_remaining", 0.0)) > 19.9 and "20s" in (cave.get_node("HUD/Rescue") as Label).text, "The resumed escape starts with the full 20 seconds")
	_expect(player.position == Vector2(943, 261) and player.world_text_open and int(capture.get("rope_cuts", 0)) == 0, "Aria starts at the holding-room checkpoint with all three knots")
	var room_center := player.get_global_transform_with_canvas().origin
	_expect(get_viewport().get_visible_rect().grow(-64.0).has_point(room_center), "The captured player is fully in frame immediately on Continue")
	_expect("Z  Loosen ropes" in (cave.get_node("HUD/Controls") as Label).text and "0 / 3" in (cave.get_node("HUD/Objective") as Label).text, "The capture HUD shows the correct key and knot count")
	_tap_key(KEY_Z)
	_expect(int(capture.get("rope_cuts", 0)) == 1 and player.world_text_open, "The first Z after loading loosens only one knot")

func _verify_compact_escape_hud(room: Node, player: CharacterBody2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	# Headless has a square host window; use the requested logical aspect.
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.force_update_scroll()
		await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var backdrop := (room.get_node("HUD/Backdrop") as Control).get_rect()
		var objective := (room.get_node("HUD/Objective") as Label).get_rect()
		var countdown := (room.get_node("HUD/Rescue") as Label).get_rect()
		var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
		var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		var hatch := room.get_node("HoldingRoom/HatchArt") as Polygon2D
		var hatch_area := hatch.get_global_transform_with_canvas() * Rect2(1044, 247, 42, 29)
		var title := (room.get_node("HUD/AreaName") as Label).get_rect()
		var controls := (room.get_node("HUD/Controls") as Label).get_rect()
		_expect(bounds.size == Vector2(extent) and bounds.encloses(backdrop) and bounds.encloses(player_area) and not backdrop.intersects(player_area), "Aria is visible below the escape HUD at %s" % extent)
		_expect(hatch.visible and bounds.encloses(hatch_area) and not backdrop.intersects(hatch_area), "The hatch is visible below the escape HUD at %s" % extent)
		_expect(backdrop.encloses(objective) and backdrop.encloses(countdown) and not objective.intersects(countdown) and not title.intersects(countdown) and not controls.intersects(objective), "Retry directions and countdown have room at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	camera.force_update_scroll()

func _verify_cave_cell(title: Node) -> void:
	seed(1721)
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var room := get_tree().current_scene
	if not _expect(room.scene_file_path == CAVES and room.has_node("CaveEscape") and GameState.hero_captured, "Continue preserves the timed cave capture"):
		return
	var prisoner := room.get_node("Gameplay/Player") as CharacterBody2D
	var captivity: Dictionary = GameState.world_progress.dungeon_capture
	_expect(prisoner.world_text_open and room.get_node("HoldingRoom/Captives").visible, "Aria starts tied in the same room as the women")
	_expect((room.get_node("Bounds/CellBars") as CollisionShape2D).disabled == false and room.get_node_or_null("Gameplay/CaptivesLatch") == null, "Capture does not unlock the regular vault route")
	_tap_key(KEY_Z)
	_expect(captivity.rope_cuts == 1 and prisoner.world_text_open, "One Z loosens one knot but does not free Aria")
	captivity.escape_remaining = 0.01
	# Wait for the escape node to process the expiry rather than sampling the
	# HUD after a second, independent timer. Stop at the first reset frame.
	for _frame in range(60):
		if int(captivity.rope_cuts) == 0:
			break
		await get_tree().process_frame
	var objective := room.get_node("HUD/Objective") as Label
	var countdown := room.get_node("HUD/Rescue") as Label
	_expect(captivity.rope_cuts == 0 and prisoner.world_text_open and "caught you" in objective.text, "When goblins return, the escape attempt resets")
	_expect("0 / 3" in objective.text and countdown.text == "Goblins return in 20s", "The reset HUD keeps the knot count and fresh timer separate")
	await _verify_compact_escape_hud(room, prisoner)
	for _attempt in range(3):
		_tap_key(KEY_Z)
	_expect(not prisoner.world_text_open and captivity.rope_cuts == 3, "Three Z presses free Aria to move")
	_expect("right to the floor hatch" in objective.text and "Press Z" in objective.text, "The freed HUD names the hatch, its direction, and the interact key")
	prisoner.position = Vector2(1040, 261)
	captivity.escape_remaining = 0.01
	for _frame in range(60):
		if int(captivity.rope_cuts) == 0:
			break
		await get_tree().process_frame
	_expect(prisoner.position == Vector2(943, 261) and prisoner.world_text_open and float(captivity.escape_remaining) > 19.9, "An attempt that expires near the hatch returns Aria to the start with a fresh timer")
	for _attempt in range(3):
		_tap_key(KEY_Z)
	_expect(not prisoner.world_text_open and captivity.rope_cuts == 3, "The retry still allows Aria to untie all three knots")
	_expect(not prisoner.test_move(Transform2D(0.0, Vector2(943, 261)), Vector2(103, 0)), "The path to the east hatch is physically clear")
	prisoner.position = Vector2(1040, 261)
	await _wait_for_physics()
	if not _check_escape_save_failure(room):
		return
	_expect(int(captivity.rope_cuts) == 3 and not prisoner.world_text_open, "Save failure does not retie Aria before the clock runs out")
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var caves := get_tree().current_scene
	if not _expect(caves.scene_file_path == CAVES and not GameState.hero_captured, "Escape clears capture and returns to the cave"):
		return
	_expect(caves.get_node_or_null("DungeonTutorial") == null, "The dungeon tutorial does not repeat on escape")
	var last_strength := 0
	var gold: int = GameState.party_gold
	var xp: int = GameState.party_experience
	var tier_sizes := [7, 7, 7, 3]
	var first_exit := (caves.get_node("Gameplay/Player") as Node2D).position
	_expect(first_exit.x > 450 and first_exit.x < 560 and first_exit.y > 1035, "Escape returns to the actual lost patrol location")
	for tier in range(tier_sizes.size()):
		for index: int in range(tier_sizes[tier]):
			var id: String = caves.patrol_id(tier, index)
			var patrol := caves.get_node("Gameplay/Encounter_" + id) as Area2D
			var player := caves.get_node("Gameplay/Player") as CharacterBody2D
			var count: int = patrol.enemy_paths.size()
			player.position = patrol.position + Vector2(0, 12)
			await _wait_for_physics()
			_tap_key(KEY_Z)
			await get_tree().scene_changed
			var battle := get_tree().current_scene
			if not _expect(battle.scene_file_path == BATTLE and GameState.world_progress.pending_encounter.id == id, "Z initiates the selected patrol: " + id):
				return
			var manager := battle.get_node("BattleManager") as BattleManager
			_expect(manager.enemy_units.size() == count, "The fight matches the overworld formation")
			if index == 0:
				var strength := manager.enemy_units[0].character_data.max_hp
				_expect(strength > last_strength, "Goblins get tougher at the next cave depth")
				last_strength = strength
			_fight_normally(manager)
			if not _expect(manager.battle_over, "The party can beat " + id + " with normal actions"):
				return
			await get_tree().scene_changed
			caves = get_tree().current_scene
			if not _expect(caves.scene_file_path == CAVES and ("encounter_" + id) in GameState.world_progress.completed_events, "Victory clears the selected encounter: " + id):
				return
			_expect(caves.get_node_or_null("Gameplay/Encounter_" + id) == null, "The cleared patrol is gone on return")
			var deadlines := PATROL_STATE.patrol_deadlines()
			if tier < 3:
				_expect(int(deadlines.get(id, 0)) - TimeManager.get_game_minute() in [5700, 5760], "A real victory stamps a four-day deadline")
			else:
				_expect(not deadlines.has(id), "The elite sentries never enter the basic patrol respawn cycle")
			if tier == 3 and index < 2:
				_expect(caves.get_node_or_null("Gameplay/VaultLoot") == null, "The vault stays locked until all three elites fall")
	_expect(GameState.party_gold > gold and GameState.party_experience > xp, "Cave victories grant gold and experience")
	_expect(CAVE_CLEARED in GameState.world_progress.completed_events, "Beating the third elite permanently unlocks the vault")

func _verify_compact_cell_hud(cell: Node, player: CharacterBody2D, waypoint: Node2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := (cell.get_node("HUD/Backdrop") as Control).get_rect()
		var controls := (cell.get_node("HUD/Controls") as Label).get_rect()
		var objective := (cell.get_node("HUD/Objective") as Label).get_rect()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		var marker := waypoint.get_global_transform_with_canvas().origin
		_expect(bounds.size == Vector2(extent) and bounds.encloses(player_area) and not panel.intersects(player_area), "The cell HUD leaves Aria visible at %s" % extent)
		_expect(bounds.has_point(marker) and not panel.has_point(marker), "%s is visible next to Aria at %s" % [waypoint.name, extent])
		_expect(bounds.encloses(panel) and panel.encloses(objective) and not controls.intersects(objective), "The cell directions fit the panel at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	camera.reset_smoothing()
	camera.force_update_scroll()

func _escape_cell(cell: Node, check_retry := false) -> void:
	var player := cell.get_node("Gameplay/Player") as CharacterBody2D
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	var objective := cell.get_node("HUD/Objective") as Label
	_expect(get_tree().current_scene == cell and "Exit locked" in objective.text and "north" in objective.text, "The locked cell exit points the player back to the latch")
	if not check_retry:
		await _verify_compact_cell_hud(cell, player, cell.get_node("Gameplay/EscapeDoor") as Node2D)
	player.position = Vector2(720, 420)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	_expect("Latch released" in objective.text and "south to the lantern" in objective.text, "Z opens the latch and points to the lit exit")
	if not check_retry:
		await _verify_compact_cell_hud(cell, player, cell.get_node("Gameplay/LooseLatch") as Node2D)
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	if check_retry and not _check_escape_save_failure(cell):
		return
	_tap_key(KEY_Z)
	await get_tree().scene_changed

func _check_escape_save_failure(room: Node) -> bool:
	var primary := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH)
	if not _expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture blocks the escape checkpoint write"):
		return false
	_tap_key(KEY_Z)
	var stayed := get_tree().current_scene == room and GameState.hero_captured and GameState.world_progress.has("dungeon_capture")
	var objective := room.get_node("HUD/Objective") as Label
	_expect(stayed and "Escape not saved" in objective.text and "Press Z" in objective.text and objective.get_line_count() <= 2, "A failed escape save stays in the room with a short Z-to-retry notice")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup, "A failed escape keeps both Continue checkpoint files intact")
	return _expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture unblocks the retry") and stayed

func _fight_normally(manager: BattleManager) -> void:
	for i in range(45):
		if manager.battle_over:
			break
		var unit := manager.current_unit
		if unit == null or not unit.is_player:
			break
		if unit.is_restrained:
			manager.execute_action("struggle")
		elif unit.current_hp < 30 and InventoryManager.has_item(POTION):
			manager.execute_action("item", unit, null, POTION)
		else:
			manager.execute_action("attack", manager.get_valid_targets(unit)[0])

func _verify_cave_retreat() -> void:
	TimeManager.pause_time()
	GameState.reset_new_game()
	GameState.player_stats["hp"] = 9
	GameState.player_stats["mp"] = 0
	InventoryManager.add_item(POTION, 1)
	var elite := "goblin_caves_elite_01"
	GameState.world_progress.completed_events.assign([
		TRACE, TRACE_REPORTED, "dungeon_tutorial_seen", "encounter_" + REWARD_PATROL, "encounter_" + elite,
	])
	PATROL_STATE.record_defeat(REWARD_PATROL)
	var deadline := int(PATROL_STATE.patrol_deadlines()[REWARD_PATROL])
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	if not _expect(SaveManager.save_new_game(), "The low-HP cave fixture has a working checkpoint"):
		return
	var cave := get_tree().current_scene
	var objective := cave.get_node("HUD/Objective") as Label
	await _wait_for_physics()
	_expect("South exit (Z)" in objective.text and "Patrols optional" in objective.text and "(1/3)" in objective.text and objective.get_line_count() == 2, "Before the vault opens, the cave names the south exit and preserves the patrol/elite directions in two lines")

	var player := cave.get_node("Gameplay/Player") as CharacterBody2D
	await _verify_compact_road_hud(cave, player, cave.get_node("Gameplay/BackToForest"), [])
	await _walk_rescue_return(player, KEY_DOWN, 1145.0, 40)
	_expect(player.position.y >= 1145.0, "Arrows reach the exit from the cave entrance")
	await _verify_compact_road_hud(cave, player, cave.get_node("Gameplay/BackToForest"), [cave.get_node("EntryLantern")])
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	if not _expect(get_tree().current_scene.scene_file_path == FOREST, "Z leaves the cave before the vault opens"):
		return

	get_tree().change_scene_to_file(TITLE)
	await get_tree().scene_changed
	(get_tree().current_scene.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue after retreat returns to the forest"):
		return
	player = forest.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 529), "Continue places the party at the cave fork")
	_send_key(KEY_RIGHT, true)
	for _frame in range(30):
		if player.position.x >= 750.0:
			break
		await get_tree().physics_frame
	_send_key(KEY_RIGHT, false)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	cave = get_tree().current_scene
	if not _expect(cave.scene_file_path == CAVES, "Z at the forest lantern re-enters the cave"):
		return
	player = cave.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 1096) and not cave.has_node("DungeonTutorial"), "Re-entry returns to the cave entrance without replaying the tutorial")
	_expect(GameState.player_stats.hp == 9 and GameState.player_stats.mp == 0 and InventoryManager.get_item_count(POTION) == 1, "Retreat, Continue, and re-entry preserve HP, MP, and supplies")
	_expect(not cave.has_node("Gameplay/Encounter_" + REWARD_PATROL) and int(PATROL_STATE.patrol_deadlines().get(REWARD_PATROL, -1)) == deadline, "Retreat keeps the defeated patrol and its original respawn deadline")
	_expect(not cave.has_node("Gameplay/Encounter_" + elite) and cave.has_node(CAVE_GUARD) and cave.get_node_or_null("Gameplay/LedgerCache") == null, "Retreat preserves partial elite progress without opening the vault")

func _verify_compact_vault_hud(caves: Node) -> void:
	var hud := caves.get_node("HUD") as CanvasLayer
	var viewport := SubViewport.new()
	add_child(viewport)
	hud.reparent(viewport, false)
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		viewport.size = extent
		await get_tree().process_frame
		await get_tree().process_frame
		var bounds := viewport.get_visible_rect()
		var backdrop := (hud.get_node("Backdrop") as Control).get_rect()
		var objective := (hud.get_node("Objective") as Label).get_rect()
		var rescue := (hud.get_node("Rescue") as Label).get_rect()
		var notice := (hud.get_node("VaultLootNotice") as Control).get_rect()
		_expect(bounds.size == Vector2(extent) and bounds.encloses(backdrop) and bounds.encloses(notice), "Vault HUD and loot notice fit %s" % extent)
		_expect(backdrop.grow(-8.0).encloses(rescue) and not objective.intersects(rescue) and not backdrop.intersects(notice), "Rescue instructions and loot notice have separate readable space at %s" % extent)
	hud.reparent(caves, false)
	viewport.queue_free()

func _verify_cave_return(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var caves := get_tree().current_scene
	if not _expect(caves.scene_file_path == CAVES, "Continue keeps the party in Goblin Caves after victory"):
		return
	var player := caves.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position.x > 824 and player.position.x < 874 and player.position.y >= 475 and player.position.y <= 510, "Continue restores the final elite battle location")
	_expect(caves.get_node_or_null(CAVE_GUARD) == null, "The guard does not respawn after restart")
	var cache := caves.get_node_or_null("Gameplay/LedgerCache")
	if not _expect(cache != null and _has_no_overhead_text(cache), "Victory unlocks the cave ledger without a floating prompt"):
		return
	_expect(not LEDGER in GameState.world_progress.completed_events, "The ledger is not automatically collected")
	var chest := caves.get_node_or_null("Gameplay/VaultLoot") as Area2D
	if not _expect(chest != null and _has_no_overhead_text(chest), "The three elites guard a real loot chest with no floating prompt"):
		return
	var before := InventoryManager.get_item_count("large_potion")
	var rescue := caves.get_node("HUD/Rescue") as Label
	var rescue_before := rescue.text
	var objective := caves.get_node("HUD/Objective") as Label
	_expect(_has_separate_vault_objectives(caves), "Continue gives the required ledger and optional chest separate directions")
	# Approach from the final sentry checkpoint through the open vault.
	await _walk_rescue_return(player, KEY_LEFT, chest.position.x, 70)
	_send_key(KEY_UP, true)
	for _frame in range(45):
		if player.position.y <= chest.position.y + 40.0:
			break
		await get_tree().physics_frame
	_send_key(KEY_UP, false)
	await _wait_for_physics()
	_expect(player.position.distance_to(chest.position + Vector2(0.0, 40.0)) < 8.0, "Arrow keys reach the front of the chest through the vault opening")
	_tap_key(KEY_Z)
	var notice := caves.get_node_or_null("HUD/VaultLootNotice") as PanelContainer
	_expect(notice != null and notice.visible and (notice.get_node("Message") as Label).text == "Found: Large Potion x2", "The vault names the item and quantity in a separate notice")
	_expect(objective.text == "Find the ledger at the violet stone (Z)." and rescue.visible and rescue.text == rescue_before, "Opening the chest preserves clean ledger and rescue directions")
	if notice != null:
		await _verify_compact_vault_hud(caves)
		var notice_timer := notice.get_node("Timeout") as Timer
		_expect(not notice_timer.is_stopped(), "The vault notice clears without blocking movement")
		notice_timer.stop()
		notice_timer.timeout.emit()
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count("large_potion") == before + 2, "Taking the vault loot grants two Large Potions only once")
	_expect(notice == null or not notice.visible, "Rechecking the looted vault chest does not repeat the notice")
	_expect(not chest.is_in_group("interactable"), "Looting leaves the chest art without intercepting Z")

	# Reopen through the title before taking the ledger, not just after both
	# objectives are complete.
	get_tree().change_scene_to_file(TITLE)
	await get_tree().scene_changed
	var return_title := get_tree().current_scene
	(return_title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	caves = get_tree().current_scene
	if not _expect(caves.scene_file_path == CAVES and GameState.is_chest_open(CAVE_LOOT) and not LEDGER in GameState.world_progress.completed_events, "Continue keeps the chest open without collecting the ledger"):
		return
	chest = caves.get_node("Gameplay/VaultLoot") as Area2D
	_expect(chest.get_node("ChestArt/Open").visible and not (caves.get_node("HUD/VaultLootNotice") as PanelContainer).visible and InventoryManager.get_item_count("large_potion") == before + 2, "The open chest reloads without replaying its reward")
	objective = caves.get_node("HUD/Objective") as Label
	_expect(objective.text == "Find the ledger at the violet stone (Z).", "The reloaded vault points only to the unfinished ledger")
	player = caves.get_node("Gameplay/Player") as CharacterBody2D
	# This spot is in reach of both, but closer to the looted chest.
	player.position = Vector2(720, 389)
	await _wait_for_physics()
	_expect(player.position.distance_to(chest.position) < player.position.distance_to((caves.get_node("Gameplay/LedgerCache") as Node2D).position), "The approach is closer to the now looted chest")
	_check_milestone_save_failure(caves, LEDGER, "Ledger not saved")
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(LEDGER) == 1, "Searching twice only collects the ledger once")
	_expect("Return south" in (caves.get_node("HUD/Objective") as Label).text, "The objective points back to Blake")

func _has_separate_vault_objectives(cave: Node) -> bool:
	var objective := cave.get_node("HUD/Objective") as Label
	var lines := objective.text.split("\n")
	return lines.size() == 2 and "ledger at the violet stone (Z)" in lines[0] and lines[1].begins_with("Optional: vault chest")


func _check_milestone_save_failure(room: Node, event_id: String, notice: String) -> void:
	var prior := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var at: Variant = GameState.world_progress.get("return_position")
	if not _expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture blocks the milestone save"):
		return
	_tap_key(KEY_Z)
	var objective := room.get_node("HUD/Objective") as Label
	_expect(not event_id in GameState.world_progress.completed_events and notice in objective.text and "Press Z" in objective.text and objective.get_line_count() == 2, "Failed %s displays a retry instead of completion" % event_id)
	_expect(GameState.world_progress.get("return_position") == at and FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == prior, "Failed %s preserves the previous Continue checkpoint" % event_id)
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture unblocks the milestone retry")

func _verify_ledger_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var caves := get_tree().current_scene
	if not _expect(caves.scene_file_path == CAVES, "Continue keeps the party in Goblin Caves after taking the ledger"):
		return
	var player := caves.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 387), "The ledger records its own safe checkpoint")
	_expect(GameState.world_progress.completed_events.count(LEDGER) == 1, "Continue keeps the cave evidence")
	_expect(GameState.is_chest_open(CAVE_LOOT) and InventoryManager.get_item_count("large_potion") == 2, "Continue persists vault loot and an opened chest")
	_expect(not (caves.get_node("HUD/VaultLootNotice") as Control).visible, "Continue does not replay the vault loot notice")
	_expect(not CHAPTER_COMPLETE in GameState.world_progress.completed_events, "Collecting the evidence alone does not finish the chapter")
	player.position = Vector2(720, 1145)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	_expect(forest.scene_file_path == FOREST, "Leaving the caves returns to the forest trail")
	_expect((forest.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 529), "Backtracking returns to the cave fork")

func _verify_greyhaven_return(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue restores the forest after leaving the cave"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 529), "Continue restores the cave fork")
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Backtracking from caves reaches Greyhaven"):
		return
	player = gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	_expect("Bring the cave ledger" in (gatehouse.get_node("HUD/Objective") as Label).text, "Greyhaven directs Aria to turn in the ledger")
	player.position = Vector2(720, 410)
	await _wait_for_physics()
	var potions := InventoryManager.get_item_count(POTION)
	var inventory_before := InventoryManager.items.duplicate()
	var checkpoint_before := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var position_before: Variant = GameState.world_progress.get("return_position")
	if not _expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture blocks the chapter turn-in save"):
		return
	var report := gatehouse.get_node("HUD/Report") as PanelContainer
	var body := report.get_node("Lines/Body") as Label
	_tap_key(KEY_Z)
	_expect(report.visible and "Ledger not turned in" in body.text and "retry" in body.text, "A failed turn-in offers a retry rather than announcing the Crypt")
	_expect(not CHAPTER_COMPLETE in GameState.world_progress.completed_events and "Bring the cave ledger" in (gatehouse.get_node("HUD/Objective") as Label).text, "The ledger remains ready to hand in after a failed save")
	_expect(InventoryManager.items == inventory_before and GameState.world_progress.get("return_position") == position_before and FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == checkpoint_before, "Failed turn-in changes neither supplies nor the last checkpoint")
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture unblocks the chapter turn-in retry")
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	_expect(report.visible and "east trail into the Dark Forest" in body.text and "west lantern" in body.text and "Shadow Crypt" in body.text, "Blake explains both parts of the route when the ledger is turned in")
	_expect(GameState.world_progress.completed_events.count(CHAPTER_COMPLETE) == 1, "Turning in the ledger completes Chapter 1")
	_expect(InventoryManager.get_item_count(POTION) == potions + 2, "The watch grants two potions for the turn-in")
	_tap_key(KEY_Z)
	_expect(not report.visible and _has_crypt_route_hint(gatehouse), "The same route stays on the HUD after closing the dialogue")
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count(POTION) == potions + 2, "Repeated dialogue does not grant more supplies")
	var f := FileAccess.open(CHAPTER_POTIONS, FileAccess.WRITE)
	if _expect(f != null, "The test records the chapter reward total"):
		f.store_string(str(potions + 2))
		f.close()

func _has_crypt_route_hint(gatehouse: Node) -> bool:
	var hud := gatehouse.get_node("HUD/Objective") as Label
	var lines := hud.text.split("\n")
	return lines.size() == 2 and "East trail" in lines[0] and "Dark Forest" in lines[0] and "(Z)" in lines[0] and lines[1].begins_with("Then: west lantern") and "Shadow Crypt" in lines[1]

func _verify_chapter_complete(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "Continue restores Greyhaven after the chapter ending"):
		return
	var player := gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 431), "The chapter ending saves at the watch")
	_expect(GameState.world_progress.completed_events.count(CHAPTER_COMPLETE) == 1, "Continue remembers the chapter ending")
	_expect(_has_crypt_route_hint(gatehouse), "Continue keeps both route directions without reopening Blake’s dialogue")
	var expected := FileAccess.get_file_as_string(CHAPTER_POTIONS)
	_expect(expected.is_valid_int() and InventoryManager.get_item_count(POTION) == int(expected), "Continue keeps exactly the earned supplies")
	player.position = Vector2(747, 575)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == FOREST, "The party can follow the new lead into the forest")

func _verify_crypt_trail(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue restores the forest approach to the crypt"):
		return
	var hud := forest.get_node("HUD/Objective") as Label
	_expect("press Z" in hud.text and "west edge" in hud.text and "Shadow Crypt" in hud.text, "The forest HUD confirms which lantern leads to the Crypt")
	var exit := forest.get_node_or_null("Gameplay/CryptEntrance")
	if not _expect(exit != null and _has_no_overhead_text(exit), "Chapter 1 unlocks a crypt entrance without a floating prompt"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	# In reach of the west entrance and the slightly closer, already-read stone.
	player.position = Vector2(697, 419)
	await _wait_for_physics()
	var reach := player.get_node("InteractionArea") as Area2D
	_expect(exit in reach.get_overlapping_areas(), "The northwest approach is inside the Crypt entrance range")
	await _verify_compact_trail_hud(forest, player, exit, forest.get_node("CryptLantern"))
	_tap_key(KEY_Z)
	for _frame in range(10):
		if get_tree().current_scene != forest and get_tree().current_scene != null:
			break
		await get_tree().process_frame
	var crypt := get_tree().current_scene
	if not _expect(crypt != null and crypt != forest, "The already-read trail stone does not intercept Z within reach of the west entrance"):
		return
	_expect(crypt.scene_file_path == CRYPT, "Z at the forest's west lantern enters Shadow Crypt")
	_expect((crypt.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 805), "The party enters at the south end")

func _verify_compact_ward_hud(crypt: Node, player: CharacterBody2D, waypoint: Node2D) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var camera := player.get_node("Camera2D") as Camera2D
	var sprite := player.get_node("Sprite2D") as AnimatedSprite2D
	var texture_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	var landmark_name := "Gate" if waypoint.name == &"NorthSeal" else ("WestStone" if waypoint.name == &"WestWard" else "EastStone")
	var landmark := crypt.get_node(landmark_name) as Node2D
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		await get_tree().process_frame
		camera.reset_smoothing()
		camera.force_update_scroll()
		await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var panel := (crypt.get_node("HUD/Backdrop") as Control).get_rect()
		var controls := (crypt.get_node("HUD/Controls") as Label).get_rect()
		var objective := (crypt.get_node("HUD/Objective") as Label).get_rect()
		var player_area := sprite.get_global_transform_with_canvas() * Rect2(-texture_size / 2.0, texture_size)
		var progress := crypt.get_node("HUD/WardProgress") as Label
		var heading := (crypt.get_node("HUD/AreaName") as Label).get_rect()
		var tracker_fits := not progress.visible or (panel.encloses(progress.get_rect()) and not progress.get_rect().intersects(heading) and not progress.get_rect().intersects(controls) and not progress.get_rect().intersects(objective))
		var marker := waypoint.get_global_transform_with_canvas().origin
		_expect(bounds.size == Vector2(extent) and bounds.encloses(player_area) and not panel.intersects(player_area), "The crypt HUD leaves Aria visible at %s" % extent)
		var landmark_center := landmark.get_global_transform_with_canvas().origin
		_expect(bounds.has_point(marker) and not panel.has_point(marker) and bounds.has_point(landmark_center) and not panel.has_point(landmark_center), "%s is visible next to Aria at %s" % [waypoint.name, extent])
		_expect(bounds.encloses(panel) and panel.encloses(objective) and not heading.intersects(controls) and not controls.intersects(objective) and tracker_fits, "The crypt directions and ward counter fit without overlap at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	camera.reset_smoothing()
	camera.force_update_scroll()

func _verify_crypt_west(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT, "Continue restores Shadow Crypt"):
		return
	var player := crypt.get_node("Gameplay/Player") as CharacterBody2D
	await _wait_for_physics()
	var blocked := player.test_move(Transform2D(0.0, Vector2(720, 485)), Vector2(0, -160))
	_expect(blocked, "The closed north seal physically blocks the chamber")
	player.position = Vector2(720, 464)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	_expect(not CRYPT_OPEN in GameState.world_progress.completed_events, "Pressing Z before activating the wards cannot open the seal")
	_expect("Seal still locked" in (crypt.get_node("HUD/Objective") as Label).text and "0 / 2" in (crypt.get_node("HUD/WardProgress") as Label).text, "The seal explains the lock and shows zero wards quiet")
	await _verify_compact_ward_hud(crypt, player, crypt.get_node("Gameplay/NorthSeal"))
	player.position = Vector2(478, 572)
	await _wait_for_physics()
	await _verify_compact_ward_hud(crypt, player, crypt.get_node("Gameplay/WestWard"))
	_check_milestone_save_failure(crypt, WEST_WARD, "Checkpoint not saved")
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(WEST_WARD) == 1, "The west ward can be activated only once")
	_expect(not crypt.get_node("WestGlow").visible and crypt.get_node("EastGlow").visible, "The ward art clearly shows progress")
	_expect(not CRYPT_OPEN in GameState.world_progress.completed_events, "A single ward cannot open the seal")

func _verify_crypt_east(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT, "Continue keeps the party in the crypt after one ward"):
		return
	var player := crypt.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(478, 588), "Continue resumes at the ward checkpoint")
	_expect(GameState.world_progress.completed_events.count(WEST_WARD) == 1, "Continue remembers the west ward")
	_expect("1 / 2" in (crypt.get_node("HUD/WardProgress") as Label).text and "east ward" in (crypt.get_node("HUD/Objective") as Label).text, "Continue shows the remaining ward and one of two progress")
	await _use_world_z(crypt, Vector2(720, 464))
	var hud := crypt.get_node("HUD/Objective") as Label
	_expect("Seal still locked" in hud.text and "east ward" in hud.text, "The north seal points to the remaining ward")
	player.position = Vector2(962, 572)
	await _wait_for_physics()
	await _verify_compact_ward_hud(crypt, player, crypt.get_node("Gameplay/EastWard"))
	_check_milestone_save_failure(crypt, EAST_WARD, "Checkpoint not saved")
	var saved := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	await _use_world_z(crypt, Vector2(478, 572))
	_expect("West ward quiet" in hud.text and "east ward" in hud.text and not "here to retry" in hud.text, "Rechecking the quiet ward replaces the stale retry with the remaining direction")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == saved, "Checking the quiet ward does not write a checkpoint")
	await _use_world_z(crypt, Vector2(962, 572))
	_expect(GameState.world_progress.completed_events.count(EAST_WARD) == 1, "Z activates the east ward")
	_expect("Both wards" in (crypt.get_node("HUD/Objective") as Label).text and "2 / 2" in (crypt.get_node("HUD/WardProgress") as Label).text, "Two wards point the player back to the seal and show full progress")
	player.position = Vector2(720, 464)
	await _wait_for_physics()
	await _verify_compact_ward_hud(crypt, player, crypt.get_node("Gameplay/NorthSeal"))
	_tap_key(KEY_Z)
	await _wait_for_physics()
	_expect(GameState.world_progress.completed_events.count(CRYPT_OPEN) == 1, "Both wards let Z open the seal")
	_expect(not (crypt.get_node("HUD/WardProgress") as Label).visible, "Opening the seal replaces ward progress with the next objective")
	_expect(not player.test_move(Transform2D(0.0, Vector2(720, 485)), Vector2(0, -160)), "After opening the seal, the chamber is physically reachable")

func _verify_crypt_open(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT, "Continue restores the opened crypt"):
		return
	var player := crypt.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 486), "The seal records its own approach checkpoint")
	await _wait_for_physics()
	_expect((crypt.get_node("Bounds/Seal") as CollisionShape2D).disabled, "The opened route stays unlocked after restart")
	_expect(crypt.get_node_or_null("Gameplay/NorthSeal") == null, "The inactive seal does not intercept the boss interaction")
	var captain := crypt.get_node_or_null(CAPTAIN)
	if not _expect(captain != null and _has_no_overhead_text(captain), "The captain awaits beyond the seal without a floating prompt"):
		return
	var objective := crypt.get_node("HUD/Objective") as Label
	_expect("North: challenge Aldric Vane (Z)" in objective.text and "South: return to the forest (Z)" in objective.text and objective.get_line_count() == 2 and (crypt.get_node("HUD/Backdrop") as ColorRect).get_global_rect().encloses(objective.get_global_rect()), "The open crypt names both choices and fits them inside the HUD")
	await _walk_rescue_return(player, KEY_DOWN, 835.0, 180)
	if not _expect(player.position.y >= 835.0, "The south exit is walkable from the seal checkpoint"):
		return
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Z at the south exit returns to the forest"):
		return
	player = forest.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 462) and "Press Z at the west lantern" in (forest.get_node("HUD/Objective") as Label).text, "The west fork shows the way back to the crypt")
	await _walk_rescue_return(player, KEY_LEFT, 685.0, 30)
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	crypt = get_tree().current_scene
	await _wait_for_physics()
	if not _expect(crypt.scene_file_path == CRYPT and crypt.has_node(CAPTAIN) and (crypt.get_node("Bounds/Seal") as CollisionShape2D).disabled, "Re-entry keeps the seal open and Vane available"):
		return
	player = crypt.get_node("Gameplay/Player") as CharacterBody2D
	_send_key(KEY_UP, true)
	for _frame in range(200):
		if player.position.y <= CAPTAIN_ENTRY.y:
			break
		await get_tree().physics_frame
	_send_key(KEY_UP, false)
	await _wait_for_physics()
	if not _expect(player.position.y <= CAPTAIN_ENTRY.y, "Arrows lead back through the open seal to Vane"):
		return
	# Keep the exact boss approach checkpoint used by the next restart phase.
	player.position = CAPTAIN_ENTRY
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == BATTLE, "Z starts the boss battle")

func _verify_captain(title: Node) -> void:
	seed(1717)
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT and not GameState.world_progress.has("pending_encounter"), "Continue after quitting the boss resumes in the chamber"):
		return
	var player := crypt.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == CAPTAIN_ENTRY, "Continue restores the approach to the boss")
	var gold: int = GameState.party_gold
	var xp: int = GameState.party_experience
	var corruption: int = GameState.corruption_level
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var battle := get_tree().current_scene
	var manager := battle.get_node("BattleManager") as BattleManager
	_expect(manager.standard_recovery, "The boss uses standard combat recovery")
	for unit in manager.party_units:
		unit.current_hp = 1
		unit.grab_immunity_turns = 20
	for i in range(6):
		if manager.battle_over:
			break
		manager.execute_action("defend")
	if not _expect(manager.battle_over, "The fight can resolve in defeat"):
		return
	await get_tree().scene_changed
	var cell := get_tree().current_scene
	if not _expect(cell.scene_file_path == CELL and GameState.hero_captured, "Defeat to the Captain captures Aria"):
		return
	_expect(GameState.corruption_level == corruption, "Dungeon capture does not trigger a separate defeat event")
	await _escape_cell(cell)
	crypt = get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT and crypt.get_node_or_null(CAPTAIN) != null, "Escaping restores the unlocked chamber and retry"):
		return
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	battle = get_tree().current_scene
	manager = battle.get_node("BattleManager") as BattleManager
	var enemy := manager.enemy_units[0]
	var ui := battle.get_node("BattleUI") as BattleUI
	_expect(enemy.character_data.display_name == "Aldric Vane, the Crimson Captain", "The Captain has his own name")
	var warned := [false]
	manager.combat_message.connect(func(line: String) -> void:
		if "readies" in line or "should Defend" in line:
			warned[0] = true
	)
	_fight_normally(manager)
	_expect(enemy.phase_skill_used and enemy.current_mp == 0 and not warned[0] and not "CHARGING" in ui.enemy_status_label.text, "The Captain uses Arcane Strike without a warning")
	if not _expect(manager.battle_over, "Normal party actions resolve the boss fight"):
		return
	await get_tree().scene_changed
	crypt = get_tree().current_scene
	_expect(crypt.scene_file_path == CRYPT, "Victory returns to the crypt")
	_expect(GameState.world_progress.completed_events.count(CAPTAIN_CLEARED) == 1, "Victory clears the captain")
	_expect(GameState.party_gold == gold + 120 and GameState.party_experience == xp + 220, "The boss grants one set of rewards")

func _verify_captain_orders(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT, "Continue restores the crypt after the boss"):
		return
	_expect(crypt.get_node_or_null(CAPTAIN) == null, "The captain does not respawn")
	_expect(crypt.get_node_or_null("Gameplay/CaptainOrders") != null, "Victory unlocks the captain's orders")
	if not _expect("north to the banner" in (crypt.get_node("HUD/Objective") as Label).text and ORDERS not in GameState.world_progress.completed_events, "Continue directs the party north before the orders are read"):
		return
	await get_tree().process_frame
	var objective := crypt.get_node("HUD/Objective") as Label
	_expect(objective.get_line_count() == 2 and (crypt.get_node("HUD/Backdrop") as ColorRect).get_global_rect().encloses(objective.get_global_rect()), "The post-victory directions fit the dark HUD in two lines")
	await _use_world_z(crypt, Vector2(720, 835))
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST and "Orders unread" in (forest.get_node("HUD/Objective") as Label).text and "west lantern" in (forest.get_node("HUD/Objective") as Label).text, "Leaving before reading the orders points back to the correct entrance"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	await _walk_rescue_return(player, KEY_LEFT, 685.0, 30)
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	crypt = get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT and crypt.get_node_or_null(CAPTAIN) == null and "north to the banner" in (crypt.get_node("HUD/Objective") as Label).text, "Returning through the west lantern restores the unread-orders objective without respawning Vane"):
		return
	player = crypt.get_node("Gameplay/Player") as CharacterBody2D
	_send_key(KEY_UP, true)
	for frame in range(180):
		if player.position.y <= 353.0:
			break
		await get_tree().physics_frame
	_send_key(KEY_UP, false)
	await _wait_for_physics()
	if not _expect(player.position.y <= 353.0, "The route back to the banner is walkable from the south entrance"):
		return
	_check_milestone_save_failure(crypt, ORDERS, "Checkpoint not saved")
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	_expect(GameState.world_progress.completed_events.count(ORDERS) == 1, "The stronghold clue is read once")
	var crypt_objective := (crypt.get_node("HUD/Objective") as Label).text
	_expect("Stronghold clue found" in crypt_objective and "Exit south" in crypt_objective and "End of the current story" in crypt_objective, "Reading the orders marks the story endpoint and keeps the exit direction")
	# This process ends in the chamber without another scene transition.

func _verify_captain_orders_continue(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT, "A fresh Continue resumes in the Crypt after quitting at the orders"):
		return
	var player := crypt.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 357), "Continue resumes at the banner checkpoint")
	var position_on_screen := player.get_global_transform_with_canvas().origin
	_expect(get_viewport().get_visible_rect().grow(-64.0).has_point(position_on_screen), "The banner checkpoint is fully in view immediately after Continue")
	_expect(GameState.world_progress.completed_events.count(ORDERS) == 1 and GameState.world_progress.completed_events.count(CAPTAIN_CLEARED) == 1, "The clue and Vane's defeat are already saved before leaving the chamber")
	_expect(crypt.get_node_or_null(CAPTAIN) == null and crypt.get_node_or_null("Gameplay/CaptainOrders") == null, "Continue does not respawn Vane or reopen the orders interaction")
	_expect("Stronghold clue found" in (crypt.get_node("HUD/Objective") as Label).text, "The resumed chamber shows the story endpoint")
	var gold: int = GameState.party_gold
	var xp: int = GameState.party_experience
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await _wait_for_physics()
	if not _expect(get_tree().current_scene == crypt and GameState.party_gold == gold and GameState.party_experience == xp, "Pressing Z at the resumed banner does not start another battle or pay rewards"):
		return
	await _use_world_z(crypt, Vector2(720, 835))
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	_expect(forest.scene_file_path == FOREST, "The south exit returns from the resumed crypt to the forest")
	_expect((forest.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 462), "The party returns to the west fork")
	_expect("End of the current story" in (forest.get_node("HUD/Objective") as Label).text, "The forest replaces the unread reminder with the story endpoint")

func _verify_crypt_return(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	if not _expect(forest.scene_file_path == FOREST, "Continue after leaving the crypt restores the west fork"):
		return
	var player := forest.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 462), "The west fork persists across restart")
	_expect(GameState.world_progress.completed_events.count(ORDERS) == 1, "The evidence survives backtracking and restart")
	_expect("Stronghold clue found" in (forest.get_node("HUD/Objective") as Label).text, "Continue shows the completed lead instead of sending the party back to the Crypt")
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	if not _expect(gatehouse.scene_file_path == GATEHOUSE, "The forest still connects back to the watch"):
		return
	_expect("End of the current story" in (gatehouse.get_node("HUD/Objective") as Label).text, "The Gatehouse stops listing Shadow Crypt as the next lead")
	var potions := InventoryManager.get_item_count(POTION)
	await _use_world_z(gatehouse, Vector2(720, 406))
	_expect("stronghold" in (gatehouse.get_node("HUD/Report/Lines/Body") as Label).text and (gatehouse.get_node("HUD/Report") as PanelContainer).visible, "Blake recaps the recovered clue rather than repeating the Crypt directions")
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count(POTION) == potions and GameState.world_progress.completed_events.count(ORDERS) == 1, "Revisiting Blake changes no rewards or story flags")
	player = gatehouse.get_node("Gameplay/Player") as CharacterBody2D
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	_expect(approach.scene_file_path == APPROACH, "Leaving the gatehouse returns to the Approach")
	_expect((approach.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 355), "Returning lands near the north barricade")

func _verify_approach_return(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	if not _expect(approach.scene_file_path == APPROACH, "Continue restores the Approach after backing out of Greyhaven"):
		return
	var player := approach.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(720, 355), "Continue preserves the arrival from the gatehouse")
	_expect(approach.get_node_or_null(SCOUT) == null, "Returning from town does not respawn the scout")
	player.position = Vector2(720, 774)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var world := get_tree().current_scene
	_expect(world.scene_file_path == WORLD, "Z at the south exit returns to the Outskirts")
	player = world.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(1000, 175), "Southbound travel places Aria on the Outskirts side of the road")
	_expect_no_enemies(world, "Returning from the approach does not spawn prologue enemies")

func _verify_back_save(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var world := get_tree().current_scene
	if not _expect(world.scene_file_path == WORLD, "Continue honors the last southbound transition"):
		return
	var player := world.get_node("Gameplay/Player") as CharacterBody2D
	_expect(player.position == Vector2(1000, 175), "Continue restores the southbound arrival")
	_expect(GameState.world_progress.completed_events.count(CHECKPOINT_EVENT) == 1, "The checkpoint event survives travel back")
	_expect(GameState.party.count("Freya") == 1, "Freya remains recruited after travelling back")
	_expect(GameState.world_progress.opened_chests.has(CHEST_ID), "Loot history survives both map transitions")
	_expect(GameState.world_progress.completed_events.count(REPORT_EVENT) == 1, "The watch report persists when returning to the prologue")
	_expect(GameState.world_progress.completed_events.count(TRACE_REPORTED) == 1, "The forest investigation stays completed after returning to the prologue")
	# Freya was in 24 cave victories and the captain victory.
	_expect(BondManager.get_bond_points("Freya") == 125, "Freya's 25 battle victories retain all earned bond points")
	BondManager.increase_bond("Freya", 80)
	_expect(BondManager.get_bond_points("Freya") == 205, "New bond gain starts at the persisted total")
	_expect(BondManager.get_bond_stat_bonus("Freya", "attack") == 2, "Level 1 grants the existing attack bonus")
	SaveManager.save_game()

func _verify_bond_reload(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	_expect(BondManager.get_bond_points("Freya") == 205 and BondManager.get_bond_level("Freya") == 1, "Continue restores both Freya's points and her level")
	var combatant := GameState.get_party_member("Freya").duplicate(true) as CharacterData
	var original_attack := combatant.attack
	BondManager.apply_bond_modifiers(combatant)
	_expect(combatant.attack == original_attack + 2, "Continue preserves the combat bonus")
	BondManager.decrease_bond("Freya", 10)
	_expect(BondManager.get_bond_points("Freya") == 195 and BondManager.get_bond_level("Freya") == 0, "Dropping below a threshold immediately removes that tier")
	BondManager.increase_bond("Freya", 10)
	get_tree().change_scene_to_file(TITLE)
	await get_tree().scene_changed
	var new_title := get_tree().current_scene
	(new_title.get("new_game_button") as Button).pressed.emit()
	await get_tree().process_frame
	_tap_key(KEY_DOWN)
	_expect(get_viewport().gui_get_focus_owner() == new_title.get("replace_save_button"), "Down deliberately selects Replace Save")
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(BondManager.get_bond_points("Freya") == 0 and BondManager.get_bond_stat_bonus("Freya", "attack") == 0, "New Game does not inherit bond points or combat bonuses")


func _has_no_overhead_text(target: Node) -> bool:
	return (target.find_children("*", "Label", true, false).is_empty()
		and target.find_children("*", "RichTextLabel", true, false).is_empty())

func _expect(condition: bool, message: String) -> bool:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)
	return condition


func _verify_cave_legacy() -> void:
	var tree := get_tree()
	GameState.world_progress.completed_events = ["dungeon_tutorial_seen", CAVE_CLEARED, LEDGER]
	GameState.world_progress["return_position"] = [720.0, 438.0]
	tree.change_scene_to_file(CAVES)
	await tree.scene_changed
	var cave := tree.current_scene
	_expect(cave.get_node_or_null("Gameplay/VaultLoot") != null and cave.get_node_or_null(CAVE_GUARD) == null, "Old cave victories remain complete and can access the loot")
	_expect(LEDGER in GameState.world_progress.completed_events, "Migration does not award or reset the old ledger")
	var potions := InventoryManager.get_item_count("large_potion")
	await _use_world_z(cave, Vector2(740, 389))
	_expect(GameState.is_chest_open(CAVE_LOOT) and InventoryManager.get_item_count("large_potion") == potions + 2, "Collecting the ledger first does not let its stone intercept Z meant for the chest")
	_expect(GameState.world_progress.completed_events.count(LEDGER) == 1, "Opening the chest does not repeat the ledger objective")

	GameState.world_progress.completed_events = ["dungeon_tutorial_seen", "encounter_goblin_caves_elite_01", "encounter_goblin_caves_elite_02", "encounter_goblin_caves_elite_03"]
	tree.change_scene_to_file(CAVES)
	await tree.scene_changed
	cave = tree.current_scene
	_expect(cave.get_node_or_null("Gameplay/VaultLoot") != null, "The three elites unlock loot without requiring any basic encounters")
	_expect(cave.get_node_or_null("Gameplay/Encounter_goblin_caves_lookout_01") != null and cave.get_node_or_null("Gameplay/Encounter_goblin_caves_guard_07") != null, "Optional uncleared basic patrols remain after the vault opens")


func _prepare_cave_respawn() -> void:
	TimeManager.pause_time()
	GameState.reset_new_game()
	var events: Array = ["dungeon_tutorial_seen", CAVE_CLEARED, "encounter_goblin_caves_elite_01",
		"encounter_goblin_caves_elite_02", "encounter_goblin_caves_elite_03",
		"encounter_goblin_caves_lookout_01", "encounter_goblin_caves_lookout_02", "encounter_goblin_caves_guard_01"]
	GameState.world_progress.completed_events.assign(events)
	PATROL_STATE.record_defeat("goblin_caves_lookout_01")
	PATROL_STATE.record_defeat("goblin_caves_lookout_02")
	TimeManager.advance_hour()
	PATROL_STATE.record_defeat("goblin_caves_guard_01")
	TimeManager.restore_game_minute(6119) # Day 5, 05:59: one minute before the first patrol is due.
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var room := get_tree().current_scene
	_expect(room.get_node_or_null("Gameplay/Encounter_goblin_caves_lookout_01") == null, "A defeated patrol stays gone one minute before four full days")
	_expect(room.get_node_or_null("Gameplay/Encounter_goblin_caves_guard_01") == null, "Separate patrols have separate defeat times")
	SaveManager.save_game()

func _verify_cave_rescue(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var room := get_tree().current_scene
	_expect(TimeManager.get_game_minute() == 6119, "Continue keeps the exact in-game clock for patrol deadlines")
	var player := room.get_node("Gameplay/Player") as CharacterBody2D
	var pair_id := "goblin_caves_lookout_02"
	var pair_path := "Gameplay/Encounter_" + pair_id
	# This is outside the old 64 px center check, but inside the second goblin's path.
	player.position = Vector2(573, 1029)
	await _wait_for_physics()
	TimeManager.advance_minutes(1)
	_expect(room.has_node("Gameplay/Encounter_goblin_caves_lookout_01"), "The first patrol returns exactly four days after its defeat")
	_expect(not room.has_node(pair_path) and PATROL_STATE.patrol_deadlines().has(pair_id), "A due pair waits when one goblin would return on top of Aria")
	_expect(not room.has_node("Gameplay/Encounter_goblin_caves_guard_01") and not room.has_node(CAVE_GUARD), "A later patrol and the defeated elites do not return early")
	player.position = Vector2(720, 1096)
	await _wait_for_physics()
	TimeManager.advance_minutes(1)
	var pair := room.get_node_or_null(pair_path) as Area2D
	if _expect(pair != null and not PATROL_STATE.patrol_deadlines().has(pair_id), "The due pair returns at the next clock check once Aria leaves the lane"):
		var first := pair.get_node_or_null("Goblin1") as Sprite2D
		var second := pair.get_node_or_null("Goblin2") as Sprite2D
		_expect(first != null and second != null and first.global_position.distance_to(second.global_position) > 56.0 and second.global_position.distance_to(player.global_position) > 64.0, "The two returning sprites have space from each other and Aria")
	_expect(room.get_node("HoldingRoom/Captives").get_child_count() == 3, "Three women wait inside the room")
	var latch := room.get_node_or_null("Gameplay/CaptivesLatch")
	if not _expect(latch != null and _has_no_overhead_text(latch), "The holding-room latch uses ordinary Z interaction without a floating prompt"):
		return
	player.position = Vector2(1007, 337)
	await _wait_for_physics()
	_expect(player.test_move(Transform2D(0.0, player.position), Vector2(0, -90)), "Closed bars physically block entry")
	var latch_uses := [0]
	latch.inspected.connect(func(_key: String) -> void: latch_uses[0] += 1)
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	await _wait_for_physics()
	_expect(PATROL_STATE.rescued() and not room.get_node("HoldingRoom/Captives").visible, "Z frees all three women and records the rescue")
	_expect(latch_uses[0] == 1 and not room.has_node("Gameplay/CaptivesLatch"), "An immediate second Z does not reach the completed latch")
	_expect(not player.test_move(Transform2D(0.0, player.position), Vector2(0, -90)), "The bars are open after rescue")
	_expect(not GameState.world_progress.has(PATROL_STATE.KEY), "Rescuing the women permanently cancels pending patrol respawns")
	TimeManager.restore_game_minute(12 * 1440)
	TimeManager.set_time(0, 0)
	_expect(not room.has_node("Gameplay/Encounter_goblin_caves_guard_01"), "A canceled patrol never returns even several days later")
	_expect(room.has_node("Gameplay/Encounter_goblin_caves_lookout_01"), "A patrol already back when the rescue happened is not magically removed")
	PATROL_STATE.record_defeat("goblin_caves_lookout_01")
	_expect(not GameState.world_progress.has(PATROL_STATE.KEY), "Defeating a patrol after the rescue cannot schedule a return")
	SaveManager.save_game()

func _verify_cave_rescue_reload(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var room := get_tree().current_scene
	var player := room.get_node("Gameplay/Player") as CharacterBody2D
	_expect(PATROL_STATE.rescued() and not room.get_node("HoldingRoom/Captives").visible and not room.has_node("Gameplay/CaptivesLatch"), "Continue keeps the room empty and does not repeat the rescue")
	_expect(player.position == Vector2(1007, 335) and not room.has_node("Gameplay/Encounter_goblin_caves_guard_01"), "Continue retains the safe rescue checkpoint and canceled patrol")
	var objective := room.get_node("HUD/Objective") as Label
	_expect(not (room.get_node("HUD/Rescue") as Label).visible and "violet stone" in objective.text, "After rescue, Continue points to the ledger instead of replaying the optional objective")
	# Follow the existing corridor from the saved latch position, through the
	# vault gate and south past the patrols without teleporting or fighting.
	await _walk_rescue_return(player, KEY_DOWN, 387.0, 45)
	await _walk_rescue_return(player, KEY_LEFT, 765.0, 115)
	_tap_key(KEY_Z)
	await _wait_for_physics()
	if not _expect(LEDGER in GameState.world_progress.completed_events and "Z at exit" in objective.text and "Captain Blake" in objective.text and objective.get_line_count() == 2, "The two-line ledger objective names the exit action and Captain Blake"):
		return
	await _walk_rescue_return(player, KEY_LEFT, 720.0, 45)
	await _walk_rescue_return(player, KEY_DOWN, 1146.0, 305)
	if not _expect(player.position.y >= 1146.0 and get_tree().current_scene == room, "The full south passage is walkable after rescue without forcing another fight"):
		return
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var forest := get_tree().current_scene
	_expect(forest.scene_file_path == FOREST and (forest.get_node("Gameplay/Player") as Node2D).position == Vector2(720, 529), "Z at the cave exit returns to the correct forest fork")
	_expect(PATROL_STATE.rescued() and LEDGER in GameState.world_progress.completed_events and "Captain Blake" in (forest.get_node("HUD/Objective") as Label).text, "The forest preserves the rescue and directs the ledger back to Blake")
	# Simulate an older save made during Goblin Cave capture.
	GameState.hero_captured = true
	GameState.world_progress.current_scene = CELL
	GameState.world_progress["dungeon_capture"] = {"origin": CAVES, "position": [720.0, 1096.0], "latch_open": true}
	SaveManager.save_game()

func _walk_rescue_return(player: CharacterBody2D, key: Key, limit: float, frames: int) -> void:
	_send_key(key, true)
	for frame in range(frames):
		if (key == KEY_DOWN and player.position.y >= limit) or (key == KEY_LEFT and player.position.x <= limit):
			break
		await get_tree().physics_frame
	_send_key(key, false)
	await _wait_for_physics()

func _verify_cave_legacy_capture(title: Node) -> void:
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var room := get_tree().current_scene
	_expect(room.scene_file_path == CAVES and room.has_node("CaveEscape"), "An old cave prison save migrates into the new escape")
	_expect(not room.get_node("HoldingRoom/Captives").visible, "Later capture does not bring resurrected captives back")


# These fixtures are only written in the runner's throwaway user-data directory.
func _prepare_interrupted_save() -> void:
	TimeManager.pause_time()
	_expect(SaveManager.delete_save(), "Both old save generations can be cleared")
	GameState.reset_new_game()
	InventoryManager.items.clear()
	GameState.world_progress.current_scene = CAVES
	GameState.world_progress.completed_events.append_array(["dungeon_tutorial_seen", CAVE_CLEARED, PATROL_STATE.RESCUED])
	GameState.world_progress["return_position"] = [1007.0, 335.0]
	GameState.party_gold = 41
	_expect(SaveManager.save_game(), "The first save can be written")
	GameState.party_gold = 63
	TimeManager.restore_game_minute(1806)
	InventoryManager.add_item(POTION, 2)
	InventoryManager.add_item("large_potion", 3)
	InventoryManager.add_item("mana_potion", 4)
	_expect(SaveManager.save_game(), "The next save atomically replaces the first")
	var before := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	GameState.party_gold = 87
	var complete: Array = GameState.world_progress.completed_events.duplicate()
	GameState.world_progress.completed_events = [5]
	_expect(not SaveManager.save_game() and FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == before, "An unusable new checkpoint cannot replace a usable save")
	GameState.world_progress.completed_events = complete
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture discards the unusable staged checkpoint")
	_expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture prevents a staged write")
	_expect(not SaveManager.save_game() and FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == before, "A failed write cannot truncate the previous checkpoint")
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture removes the staged-write obstruction")
	_write_save_fixture(SaveManager.SAVE_STAGE, "{unfinished")
	_write_save_fixture(SaveManager.BACKUP_STAGE, "{unfinished backup")

func _verify_compact_title(title: Node, has_save: bool) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var new_game := title.get("new_game_button") as Button
	var continue_game := title.get("continue_button") as Button
	var quit := title.get("quit_button") as Button
	var keep := title.get("keep_save_button") as Button
	var replace := title.get("replace_save_button") as Button
	var primary_before := FileAccess.get_file_as_string(SaveManager.SAVE_PATH) if has_save else ""
	var backup_before := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) if has_save else ""
	for extent in [Vector2i(480, 270), Vector2i(640, 360), Vector2i(1280, 720)]:
		window.content_scale_size = extent
		for frame in range(4):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		_expect(bounds.size == Vector2(extent), "Title viewport matches %s" % extent)
		var last := Rect2()
		for control: Control in [title.title_label, title.subtitle_label, new_game, continue_game, quit, title.status_label, title.controls_label]:
			var rect := control.get_global_rect()
			_expect(bounds.encloses(rect) and not rect.intersects(last), "Title %s fits at %s without overlap" % [control.text, extent])
			last = rect
		_expect(get_viewport().gui_get_focus_owner() == (continue_game if has_save else new_game), "Resizing keeps safe default focus at %s" % extent)
		if has_save:
			_tap_key(KEY_UP)
			_tap_key(KEY_Z)
			for frame in range(4):
				await get_tree().process_frame
			_expect(title.replacement_options.visible and get_viewport().gui_get_focus_owner() == keep, "Replacement opens with safe focus at %s" % extent)
			last = Rect2()
			for control: Control in [title.title_label, title.subtitle_label, title.replacement_options.get_child(0), keep, replace, title.status_label, title.controls_label]:
				var rect := control.get_global_rect()
				_expect(bounds.encloses(rect) and not rect.intersects(last), "Replacement %s fits at %s" % [control.text, extent])
				last = rect
			_tap_key(KEY_DOWN)
			_expect(get_viewport().gui_get_focus_owner() == replace, "Replacement keyboard selection works at %s" % extent)
			_tap_key(KEY_X)
			_expect(not title.replacement_options.visible and get_viewport().gui_get_focus_owner() == continue_game, "Cancel restores Continue at %s" % extent)
	if has_save:
		_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary_before and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup_before, "Resizing and cancellation leave both saves untouched")
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	for frame in range(4):
		await get_tree().process_frame

func _verify_primary_continue(title: Node) -> void:
	TimeManager.pause_time()
	await _verify_compact_title(title, true)
	# Default arrow navigation uses the buttons' laid-out positions.
	for frame in range(3):
		await get_tree().process_frame
	var primary_before := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var backup_before := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH)
	var continue_button := title.get("continue_button") as Button
	var new_game_button := title.get("new_game_button") as Button
	var keep_save_button := title.get("keep_save_button") as Button
	var replace_save_button := title.get("replace_save_button") as Button
	var hint := title.get("controls_label") as Label
	_expect(get_viewport().gui_get_focus_owner() == continue_button and not "Cancel" in hint.text, "Continue has safe default focus when a save exists")
	_tap_key(KEY_UP)
	_expect(get_viewport().gui_get_focus_owner() == new_game_button, "Up selects New Game from Continue")
	_tap_key(KEY_Z)
	var options := title.get("replacement_options") as Control
	if not _expect(options != null and options.visible, "New Game prompts before replacing an existing save"):
		return
	_expect(get_viewport().gui_get_focus_owner() == keep_save_button, "Keep Save is the safe default")
	_expect("Z  Confirm" in hint.text and "X  Cancel" in hint.text, "The replacement prompt advertises the working confirm and cancel keys")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary_before and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup_before, "Opening the prompt does not touch either save")
	_tap_key(KEY_DOWN)
	_expect(get_viewport().gui_get_focus_owner() == replace_save_button, "Down selects Replace Save without activating it")
	_tap_key(KEY_UP)
	_expect(get_viewport().gui_get_focus_owner() == keep_save_button, "Up returns to Keep Save")
	_tap_key(KEY_Z)
	_expect(not options.visible and get_viewport().gui_get_focus_owner() == continue_button and not "Cancel" in hint.text, "Z on Keep Save restores Continue and its regular controls")
	_tap_key(KEY_UP)
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_X)
	_expect(not options.visible and get_viewport().gui_get_focus_owner() == continue_button and not "Cancel" in hint.text, "X cancels even with Replace Save highlighted and restores the regular controls")
	_tap_key(KEY_UP)
	_tap_key(KEY_Z)
	_tap_key(KEY_ESCAPE)
	_expect(not options.visible and get_viewport().gui_get_focus_owner() == continue_button, "Escape also restores safe focus")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary_before and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup_before, "Cancelling leaves the primary and backup intact")
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture removes old staging data")
	_expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture blocks the first write for New Game")
	(title.get("new_game_button") as Button).pressed.emit()
	(title.get("replace_save_button") as Button).pressed.emit()
	_expect(get_tree().current_scene == title and "Couldn't create the new save" in title.status_label.text, "A failed replacement stays on the title with an explanation")
	var originals_intact := FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary_before and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup_before
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Fixture unblocks staging")
	if not _expect(originals_intact and not continue_button.disabled, "A failed New Game leaves both old save copies unchanged and Continue available"):
		return
	_write_save_fixture(SaveManager.SAVE_STAGE, "{unfinished")
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES and GameState.party_gold == 63 and not SaveManager.recovered_backup, "Continue prefers the newest complete primary over unfinished files")
	_expect(InventoryManager.get_item_count(POTION) == 2 and TimeManager.get_game_minute() == 1806, "Primary recovery preserves inventory and the game clock")
	var menu := get_tree().current_scene.get_node("Gameplay/Player").get("menu_panel") as Panel
	_tap_key(KEY_X)
	_expect(menu.visible and (menu.get_node("Instructions") as Label).text.contains("Day 2, 06:06"), "The field menu displays the restored day and time after Continue")
	var instructions := menu.get_node("Instructions") as Label
	_expect("Small Potion x2 · 50 HP\nLarge Potion x3 · 80 HP\nMana Potion x4 · 50 MP" in instructions.text, "Continue displays separate counts and recovery limits for all three saved potion types")
	_tap_key(KEY_X)
	GameState.party_gold = 87
	_expect(SaveManager.save_game(), "A new committed checkpoint rotates an intact previous copy")
	_write_save_fixture(SaveManager.SAVE_PATH, "{}")
	_write_save_fixture(SaveManager.SAVE_STAGE, "{unfinished")

func _verify_backup_continue(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var cave := get_tree().current_scene
	_expect(cave.scene_file_path == CAVES and SaveManager.recovered_backup and GameState.party_gold == 63, "Continue falls back from an invalid primary to its previous checkpoint")
	_expect(PATROL_STATE.rescued() and (cave.get_node("Gameplay/Player") as Node2D).position == Vector2(1007, 335), "The recovered backup keeps the latest complete rescue and checkpoint")
	var backup := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH)
	_expect(int(JSON.parse_string(backup).get("party_gold", -1)) == 63, "Repairing the primary does not overwrite the backup with damaged data")
	var primary := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	_expect(int(JSON.parse_string(primary).get("party_gold", -1)) == 63, "Normal autosave rebuilds the primary after recovery")
	_write_save_fixture(SaveManager.SAVE_PATH, "{truncated primary")
	_write_save_fixture(SaveManager.BACKUP_PATH, "[]")
	_write_save_fixture(SaveManager.SAVE_STAGE, "{old scratch")

func _verify_unreadable_saves(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().process_frame
	_expect(get_tree().current_scene == title and "could not be loaded" in title.status_label.text, "If neither copy is valid, Continue stays on the title with an explanation")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == "{truncated primary" and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == "[]", "A failed Continue leaves both files untouched")
	(title.get("new_game_button") as Button).pressed.emit()
	_expect((title.get("replacement_options") as Control).visible, "Unreadable saves are also protected from accidental replacement")
	(title.get("replace_save_button") as Button).pressed.emit()
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == WORLD and GameState.party_gold == 0 and not PATROL_STATE.rescued(), "New Game replaces the invalid save with fresh progress")
	_expect(not FileAccess.file_exists(SaveManager.SAVE_STAGE) and not FileAccess.file_exists(SaveManager.BACKUP_STAGE), "Fresh saves leave no stale staging files")
	_expect(not SaveManager.recovered_backup and InventoryManager.get_item_count(POTION) == 0, "New Game cannot inherit old progress or recovery status")

func _verify_numeric_save_fallback(title: Node) -> void:
	TimeManager.pause_time()
	# Older saves may have only a subset of player stats and no character snapshots.
	var backup := {
		"party": ["Aria"], "party_gold": 23, "player_stats": {"hp": 87},
		"inventory": {POTION: 3}, "world_progress": {"current_scene": WORLD}
	}
	var backup_text := JSON.stringify(backup)
	var cases := [
		["inventory", POTION, "broken"],
		["inventory", POTION, -1],
		["inventory", POTION, 1.5],
		["player_stats", "hp", "broken"],
		["player_stats", "mp", []]
	]
	for index in range(cases.size()):
		if index > 0:
			get_tree().change_scene_to_file(TITLE)
			await get_tree().scene_changed
			title = get_tree().current_scene
		var fixture: Array = cases[index]
		var primary := backup.duplicate(true)
		primary[fixture[0]][fixture[1]] = fixture[2]
		primary.party_gold = 99
		_write_save_fixture(SaveManager.SAVE_PATH, JSON.stringify(primary))
		_write_save_fixture(SaveManager.BACKUP_PATH, backup_text)
		# The first title was loaded before these fixtures were installed.
		title.call("_refresh_save_state")
		(title.get("continue_button") as Button).grab_focus()
		_tap_key(KEY_Z)
		await get_tree().scene_changed
		if not _expect(get_tree().current_scene.scene_file_path == WORLD and SaveManager.recovered_backup and GameState.party_gold == 23, "Continue restores the valid backup for malformed field %s.%s (case %d)" % [fixture[0], fixture[1], index + 1]):
			return
		_expect(GameState.player_stats.get("hp") == 87 and InventoryManager.get_item_count(POTION) == 3, "Older backup retains its actual HP and potion count")
		# The world can autosave more than once. Any resulting backup should
		# contain the repaired progress, never the damaged primary.
		var saved_backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.BACKUP_PATH))
		_expect(saved_backup is Dictionary and saved_backup.party_gold == 23 and saved_backup.player_stats.hp == 87 and saved_backup.inventory.get(POTION) == 3, "Recovery never rotates the damaged primary into the backup")

func _write_save_fixture(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if _expect(file != null, "Can write an isolated save fixture"):
		file.store_string(contents)
		file.close()


func _verify_reward_settlement() -> void:
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	InventoryManager.items.clear()
	GameState.recruit_companion("Elara")
	BondManager.increase_bond("Elara", 195)
	GameState.party_gold = 27
	GameState.party_experience = 81
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _start_reward_patrol()
	if manager == null:
		return
	var before := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH)
	var crossed_threshold: Array[bool] = [false]
	# This signal fires after the bond event's nested autosave attempt, but
	# before battle rewards and the encounter are completely settled.
	BondManager.bond_event_triggered.connect(func(member: String, event: String) -> void:
		if member != "Elara" or event != "bond_level_1":
			return
		crossed_threshold[0] = true
		var interrupted := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
		_expect(interrupted == before, "No partial reward reaches the primary at the bond threshold")
		_expect(FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup, "In-flight rewards never rotate the backup")
		_write_save_fixture(REWARD_SNAPSHOT, interrupted)
	, CONNECT_ONE_SHOT)
	_fight_normally(manager)
	_expect(crossed_threshold[0], "A real victory crosses Elara's bond threshold during payout")
	_expect(manager.battle_over, "The fight finishes by normal battle actions")
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	_expect("+8 XP total (+4 each)" in ui.message_label.text and "+4 gold" in ui.message_label.text and "Loot: Small Potion x1" in ui.message_label.text, "Victory distinguishes total XP from each share alongside gold and named loot")
	_expect(GameState.get_party_member("Aria").experience == 4 and GameState.get_party_member("Elara").experience == 4, "Both members gain the displayed 4 XP share")
	_expect(InventoryManager.get_item_count(POTION) == 1, "Victory lists the same one potion that entered the inventory")
	_expect_paid_reward()
	var battle := get_tree().current_scene
	await get_tree().create_timer(2.1).timeout
	if not _expect(get_tree().current_scene == battle, "The outcome stays open past the old automatic return"):
		return
	_tap_key(KEY_X)
	_expect(get_tree().current_scene == battle and _battle_focus_text() == "Continue (Z)", "Only Continue closes the result; X does not skip it")
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES, "A fresh Z press continues to the settled checkpoint")

func _verify_reward_continue(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES, "Continue reopens the cave after the settled victory")
	_expect(not get_tree().current_scene.has_node("Gameplay/Encounter_" + REWARD_PATROL), "Continue does not respawn the rewarded patrol")
	_expect(BondManager.get_bond_points("Elara") == 200 and GameState.party_gold == 31 and GameState.party_experience == 89 and InventoryManager.get_item_count(POTION) == 1, "Continue preserves one payout, with no duplicate gold, XP, bond, or loot")
	_expect(GameState.get_party_member("Aria").experience == 4 and GameState.get_party_member("Elara").experience == 4, "Continue preserves the displayed personal XP shares")
	# Recreate the earlier interruption from the bytes observed during payout.
	_write_save_fixture(SaveManager.SAVE_PATH, FileAccess.get_file_as_string(REWARD_SNAPSHOT))

func _verify_reward_retry(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	_expect(GameState.party_gold == 27 and GameState.party_experience == 81 and BondManager.get_bond_points("Elara") == 195 and InventoryManager.get_item_count(POTION) == 0, "Interrupting the payout leaves all rewards ungranted")
	var manager := await _start_reward_patrol()
	if manager == null:
		return
	GameState.get_party_member("Elara").experience = 98
	var prior := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	_expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "The fixture blocks the battle checkpoint write")
	_fight_normally(manager)
	var battle := get_tree().current_scene
	var ui := battle.get_node("BattleUI") as BattleUI
	if not _expect("Checkpoint not saved" in ui.message_label.text and _battle_focus_text() == "Retry Save (Z)", "The result explains the failed save and defaults to Retry Save"):
		DirAccess.remove_absolute(SaveManager.SAVE_STAGE)
		return
	_expect("+8 XP total (+4 each)" in ui.message_label.text, "The XP split stays visible alongside the save warning")
	_expect("Level up: Elara Lv. 2" in ui.message_label.text, "A level-up stays visible alongside a failed checkpoint warning")
	await _verify_compact_reward_retry(ui)
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Continue Unsaved", "The unsaved path requires a separate choice")
	_tap_key(KEY_UP)
	_tap_key(KEY_Z)
	_expect(get_tree().current_scene == battle and _battle_focus_text() == "Retry Save (Z)", "Retry stays on the result if the write still fails")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == prior, "Failed result writes keep the pre-battle checkpoint")
	_expect(InventoryManager.get_item_count(POTION) == 1 and GameState.party_gold == 31, "Repeated save attempts don't settle the rewards again")
	_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "The fixture unblocks the next save attempt")
	_tap_key(KEY_Z)
	_expect(get_tree().current_scene == battle and "Checkpoint saved" in ui.message_label.text and _battle_focus_text() == "Continue (Z)", "A successful retry confirms the save before continuing")
	_expect(ui.message_label.text.count("Elara Lv. 2") == 1 and GameState.get_party_member("Elara").experience == 2, "Retrying the save keeps the same level-up and does not grant XP again")
	_expect_paid_reward()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(not get_tree().current_scene.has_node("Gameplay/Encounter_" + REWARD_PATROL), "The retried patrol only pays once and remains defeated")

func _verify_compact_reward_retry(ui: BattleUI) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var retry := ui.choices.get_child(0) as Button
	var unsaved := ui.choices.get_child(1) as Button
	var scroll := ui.choices.get_parent() as ScrollContainer
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var message := ui.message_label.get_global_rect()
		var retry_rect := retry.get_global_rect()
		var unsaved_rect := unsaved.get_global_rect()
		var visible_choices := bounds.intersection(scroll.get_global_rect())
		_expect(bounds.size == Vector2(extent) and bounds.encloses(message) and message.size.y >= ui.message_label.get_minimum_size().y, "Reward, level-up, and save warning fit at %s (%s)" % [extent, message])
		_expect(visible_choices.encloses(retry_rect) and visible_choices.encloses(unsaved_rect) and not message.intersects(retry_rect) and not retry_rect.intersects(unsaved_rect) and window.gui_get_focus_owner() == retry, "Both save choices are visible with Retry focused at %s (%s, %s)" % [extent, retry_rect, unsaved_rect])
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _start_reward_patrol() -> BattleManager:
	var manager := await _enter_cave_patrol()
	if manager == null:
		return null
	# Make the test loot deterministic without altering the enemy's shared resource.
	var enemy := manager.enemy_units[0].character_data as EnemyData
	enemy.loot_table = [POTION]
	enemy.loot_chances = [1.0]
	manager.party_units[0].current_hp = 98
	return manager

func _enter_cave_patrol(patrol_id: String = REWARD_PATROL) -> BattleManager:
	var cave := get_tree().current_scene
	var marker := cave.get_node_or_null("Gameplay/Encounter_" + patrol_id) as Area2D
	if not _expect(marker != null, "The undefeated patrol is available for a normal encounter"):
		return null
	(cave.get_node("Gameplay/Player") as Node2D).position = marker.position + Vector2(0, 14)
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	return get_tree().current_scene.get_node("BattleManager") as BattleManager

func _expect_paid_reward() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	if not _expect(data is Dictionary, "The actual battle result writes a usable checkpoint"):
		return
	_expect(int(data.party_gold) == 31 and int(data.party_experience) == 89 and int(data.companions.Elara.bond) == 200 and int(data.inventory.get(POTION, 0)) == 1, "Gold, XP, bond, and loot are saved in the same checkpoint")
	var progress: Dictionary = data.world_progress
	_expect("encounter_" + REWARD_PATROL in progress.completed_events and not progress.has("pending_encounter") and progress.current_scene == CAVES and int(data.player_stats.hp) == 98, "The same checkpoint records encounter clear, destination, and remaining HP")
	_expect(progress.get(PATROL_STATE.KEY, {}).has(REWARD_PATROL), "The patrol respawn deadline is saved with victory")


func _verify_potion_quit() -> void:
	seed(9401)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	InventoryManager.items.clear()
	InventoryManager.add_item(POTION, 2)
	GameState.player_stats["hp"] = 54
	GameState.get_party_member("Aria").hp = 54
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	GameState.world_progress.current_scene = CAVES
	TimeManager.restore_game_minute(1439)
	SaveManager.save_game()
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol()
	if manager == null:
		return
	var primary := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH)
	_use_potion_in_fixture_battle(manager)
	SaveManager.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary, "Closing the window mid-fight does not save a spent potion without its healing")
	TimeManager.advance_minutes(1)
	_expect(TimeManager.current_day == 2, "The in-game clock actually passes midnight during the fight")
	_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup, "Midnight does not replace either checkpoint during a live fight")
	# End the process without resolving the fight. The next phase uses real Continue.

func _verify_potion_retry(title: Node) -> void:
	seed(9401)
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES and int(GameState.player_stats.hp) == 54 and InventoryManager.get_item_count(POTION) == 2, "Continue restores both pre-fight HP and unspent potions")
	_expect(TimeManager.get_game_minute() == 1439 and not GameState.world_progress.has("pending_encounter"), "Continue returns to the last complete checkpoint, not a partially saved turn")
	var manager := await _enter_cave_patrol()
	if manager == null:
		return
	_use_potion_in_fixture_battle(manager)
	_fight_normally(manager)
	if not _expect(manager.battle_over, "The player can still finish the retried fight"):
		return
	await get_tree().scene_changed
	_expect(InventoryManager.get_item_count(POTION) == 1 and int(GameState.player_stats.hp) > 54, "A finished fight keeps both the potion cost and its healing")

func _verify_potion_continue(title: Node) -> void:
	TimeManager.pause_time()
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	_expect(InventoryManager.get_item_count(POTION) == 1 and int(GameState.player_stats.hp) > 54, "Continue preserves healing and the potion cost after the victory")
	_expect(GameState.party_gold == 4 and not get_tree().current_scene.has_node("Gameplay/Encounter_" + REWARD_PATROL), "The completed encounter and reward remain saved")
	GameState.party_gold += 1
	TimeManager.restore_game_minute(2879)
	TimeManager.advance_minutes(1)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	_expect(data is Dictionary and int(data.party_gold) == 5 and int(data.game_minute) == 2880, "Daily autosaves still work outside battle")

func _use_potion_in_fixture_battle(manager: BattleManager) -> void:
	var aria := manager.party_units[0]
	_expect(manager.execute_action("item", aria, null, POTION), "The party uses a real healing potion in combat")
	_expect(not manager.battle_over and aria.current_hp > 54 and InventoryManager.get_item_count(POTION) == 1, "A live turn heals Aria and spends one potion in memory")


func _verify_no_grind_route(solo: bool) -> void:
	seed(2531)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	InventoryManager.items.clear()
	if solo:
		GameState.world_progress[DRINK_DAY] = 1
		TimeManager.restore_game_minute(1440)
	else:
		GameState.recruit_companion("Freya")
	# Start at the forest fork after the watch report. Use starting stats and
	# no optional loot or Scout experience, so leveling up isn't required.
	GameState.world_progress.completed_events.append_array([REPORT_EVENT, TRACE, TRACE_REPORTED])
	get_tree().change_scene_to_file(FOREST)
	await get_tree().scene_changed
	await _use_world_z(get_tree().current_scene, Vector2(745, 529))
	await get_tree().scene_changed
	var cave := get_tree().current_scene
	if not _expect(cave.scene_file_path == CAVES, "The marked fork opens the cave on the low-level route"):
		return
	_tap_key(KEY_Z) # First-visit tutorial.
	var objective := cave.get_node("HUD/Objective") as Label
	_expect("optional" in objective.text and "elites (0/3)" in objective.text and objective.get_line_count() == 2, "The cave HUD distinguishes optional patrols from the required elites in two lines")
	var player := cave.get_node("Gameplay/Player") as CharacterBody2D
	await _wait_for_physics()
	_send_key(KEY_UP, true)
	await get_tree().create_timer(3.6).timeout
	_send_key(KEY_UP, false)
	_expect(get_tree().current_scene == cave and player.position.y < 550, "Ordinary movement past the basic patrols reaches the vault approach without forced battles")
	for i in range(3):
		var id: String = cave.patrol_id(3, i)
		var marker := cave.get_node("Gameplay/Encounter_" + id) as Node2D
		await _use_world_z(cave, marker.position + Vector2(0, 27))
		await get_tree().scene_changed
		var battle := get_tree().current_scene
		if not _expect(battle.scene_file_path == BATTLE and GameState.world_progress.pending_encounter.id == id, "Z challenges the intended elite sentry"):
			return
		var manager := battle.get_node("BattleManager") as BattleManager
		_expect(int(manager.party_units[0].character_data.level) == 1, "No leveling is necessary for the cave elites")
		_fight_normally(manager)
		if not _expect(manager.battle_over, "Normal combat actions finish the sentry fight"):
			return
		await get_tree().scene_changed
		cave = get_tree().current_scene
		if not _expect(not GameState.hero_captured and ("encounter_" + id) in GameState.world_progress.completed_events, "The party wins the sentry fight without grinding"):
			return
	_expect(InventoryManager.items.is_empty() and cave.has_node("Gameplay/VaultLoot"), "Three elite victories open the vault even without supplies")
	_expect(_has_separate_vault_objectives(cave), "The last elite victory identifies the ledger as the goal and the chest as optional")
	await _use_world_z(cave, Vector2(765, 390))
	_expect(LEDGER in GameState.world_progress.completed_events and not GameState.is_chest_open(CAVE_LOOT), "The ledger can be taken without relying on optional vault loot")
	var taken_cache := cave.get_node_or_null("Gameplay/LedgerCache")
	_expect(taken_cache == null or not taken_cache.is_in_group("interactable"), "Collecting the ledger immediately frees Z for nearby objects")
	await _use_world_z(cave, Vector2(720, 1145))
	await get_tree().scene_changed
	await _use_world_z(get_tree().current_scene, Vector2(720, 774))
	await get_tree().scene_changed
	var gatehouse := get_tree().current_scene
	await _use_world_z(gatehouse, Vector2(720, 410))
	_expect(CHAPTER_COMPLETE in GameState.world_progress.completed_events and InventoryManager.get_item_count(POTION) == 2, "Only the two guaranteed watch potions are available for the Crypt route")
	_tap_key(KEY_Z)
	await _use_world_z(gatehouse, Vector2(747, 575))
	await get_tree().scene_changed
	await _use_world_z(get_tree().current_scene, Vector2(695, 462))
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	await _use_world_z(crypt, Vector2(478, 572))
	await _use_world_z(crypt, Vector2(962, 572))
	await _use_world_z(crypt, Vector2(720, 464))
	if not _expect(CRYPT_OPEN in GameState.world_progress.completed_events, "The no-grind route follows the actual wards and seal"):
		return
	if solo:
		# Model arriving after spending the two supplies and all MP. Keep the
		# actual earned level, equipment and HP from the route above.
		InventoryManager.remove_item(POTION, 2)
		GameState.player_stats["mp"] = 0
	await _use_world_z(crypt, CAPTAIN_ENTRY)
	await get_tree().scene_changed
	var manager := get_tree().current_scene.get_node("BattleManager") as BattleManager
	var gold := GameState.party_gold
	var xp := GameState.party_experience
	if solo:
		_expect(manager.party_units.size() == 1 and manager.party_units[0].character_data.level == 2, "Aria earns level two from the required sentries alone")
		manager = await _retry_captain_without_supplies(manager)
		if manager == null:
			return
	else:
		_expect(manager.party_units.size() == 2 and manager.party_units.all(func(unit: CombatUnit) -> bool: return unit.character_data.level == 1), "Both companions face the Captain at starting level")
	var strike_stayed_readable := [false]
	if not solo:
		var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
		var previous_outcome := ui.find_child("Entry1", true, false) as Label
		manager.combat_message.connect(func(_line: String) -> void:
			if previous_outcome.visible and "uses Arcane Strike" in previous_outcome.text:
				strike_stayed_readable[0] = (
					previous_outcome.text.ends_with("damage.")
					and previous_outcome.max_lines_visible == 2
					and previous_outcome.get_theme_font_size("font_size") >= ui.enemy_status_label.get_theme_font_size("font_size")
				)
		)
	if not solo:
		# Let the test inspect the live result before confirming it.
		_inspect_victory = true
	_fight_normally(manager)
	if not solo:
		_expect(strike_stayed_readable[0], "Arcane Strike retains its damage and readable wrapping after the next action")
	if not _expect(manager.battle_over, "Normal combat actions finish the Captain fight without grinding"):
		return
	if not solo:
		var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
		await _verify_compact_victory_result(ui, ui.get("_party_status") as Label)
		_inspect_victory = false
		_tap_key(KEY_Z)
	await get_tree().scene_changed
	if not _expect(get_tree().current_scene.scene_file_path == CRYPT and CAPTAIN_CLEARED in GameState.world_progress.completed_events and not GameState.hero_captured, "The no-grind party wins and returns to the captain's chamber"):
		return
	await _use_world_z(get_tree().current_scene, Vector2(720, 353))
	var basic_defeats := 0
	for flag in GameState.world_progress.completed_events:
		if PATROL_STATE.is_regular_patrol(str(flag).trim_prefix("encounter_")):
			basic_defeats += 1
	_expect(basic_defeats == 0 and ORDERS in GameState.world_progress.completed_events, "The party reaches the current story endpoint after skipping all 21 basic cave patrols")
	if solo:
		_expect(GameState.party_gold == gold + 120 and GameState.party_experience == xp + 220, "The solo retry awards exactly one boss payout")

func _retry_captain_without_supplies(manager: BattleManager) -> BattleManager:
	var half_hp := int(manager.party_units[0].character_data.max_hp / 2)
	for _turn in range(140):
		if manager.battle_over:
			break
		var unit := manager.current_unit
		if not manager.execute_action("give_up" if unit.is_restrained else "defend"):
			break
	if not _expect(manager.battle_over, "A solo loss resolves with no remaining supplies"):
		return null
	await get_tree().scene_changed
	var cell := get_tree().current_scene
	if not _expect(cell.scene_file_path == CELL and GameState.hero_captured, "The solo loss opens the Crypt holding cell"):
		return null
	await _escape_cell(cell, true)
	if not _expect(get_tree().current_scene.scene_file_path == CRYPT, "The solo escape returns Aria to the Crypt"):
		return null
	get_tree().change_scene_to_file(TITLE)
	await get_tree().scene_changed
	var title := get_tree().current_scene
	(title.get("continue_button") as Button).pressed.emit()
	await get_tree().scene_changed
	var crypt := get_tree().current_scene
	if not _expect(crypt.scene_file_path == CRYPT and not GameState.hero_captured and crypt.has_node(CAPTAIN), "Continue restores the escaped checkpoint rather than the cell"):
		return null
	var player := crypt.get_node("Gameplay/Player") as Node2D
	_expect(player.position == CAPTAIN_ENTRY, "Continue puts solo Aria back at the challenge spot")
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var battle := get_tree().current_scene
	if not _expect(battle.scene_file_path == BATTLE, "Z retries the boss from the saved spot"):
		return null
	var retry := battle.get_node("BattleManager") as BattleManager
	var aria := retry.party_units[0]
	_expect(retry.party_units.size() == 1 and aria.current_hp == half_hp and aria.current_mp == 0 and InventoryManager.items.is_empty(), "The retry has half HP and no MP, potions, or companion")
	return retry

func _use_world_z(world: Node, at: Vector2) -> void:
	(world.get_node("Gameplay/Player") as Node2D).position = at
	await _wait_for_physics()
	_tap_key(KEY_Z)


func _verify_battle_grab_hints() -> void:
	TimeManager.pause_time()
	for roster in ["solo", "ready ally", "defeated ally"]:
		seed(2531)
		SaveManager.delete_save()
		GameState.reset_new_game()
		InventoryManager.items.clear()
		if roster != "solo":
			GameState.recruit_companion("Freya")
		GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
		get_tree().change_scene_to_file(CAVES)
		await get_tree().scene_changed
		var manager := await _enter_cave_patrol()
		if manager == null:
			return
		var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
		if roster == "defeated ally":
			manager.execute_action("defend") # Advance from Freya's turn before marking her down.
			manager.party_units[1].current_hp = 0
		var grabbed: CombatUnit = null
		for _turn in range(24):
			if manager.battle_over or not manager.execute_action("defend"):
				break
			for member in manager.party_units:
				if member.is_restrained:
					grabbed = member
					break
			if grabbed != null:
				break
		if not _expect(grabbed != null, "A live goblin grabs a player in the %s case" % roster):
			return
		var history := _visible_battle_history(ui)
		var grab_message := history.filter(func(line: String) -> bool: return " grabs " in line)
		if not _expect(grab_message.size() == 1, "The real grab appears in the visible combat log"):
			return
		if roster == "ready ally":
			_expect("Rescue ally" in grab_message[0] and "Struggle" in grab_message[0], "The log names both usable actions when an ally can help")
			if manager.current_unit == grabbed:
				_tap_key(KEY_Z)
			if not _expect(grabbed.is_restrained and manager.current_unit != grabbed, "The seeded grab reaches a free ally's turn"):
				return
			for _frame in range(4):
				await get_tree().process_frame
			var scroll := ui.get("_action_scroll") as ScrollContainer
			var rescue := ui.choices.get_child(-1) as Button
			_expect(rescue.text == "Rescue ally" and scroll.get_global_rect().grow(0.5).encloses(rescue.get_global_rect()) and not scroll.get_v_scroll_bar().visible, "Rescue is visible beside the four basic actions before any scrolling")
			for _step in range(4):
				_tap_key(KEY_DOWN)
			_expect(_battle_focus_text() == "Rescue ally", "A free ally can reach Rescue ally by keyboard")
			var rescuer := manager.current_unit
			_tap_key(KEY_Z)
			_expect(ui.message_label.text == "Choose an ally to free." and _battle_focus_text() == "%s  [GRABBED]" % manager.get_combat_name(grabbed), "The rescue picker identifies the grabbed ally and what the action does")
			_tap_key(KEY_X)
			_expect(_battle_focus_text() == "Rescue ally" and ui.message_label.text.ends_with("choose an action.") and grabbed.is_restrained and manager.current_unit == rescuer, "X cancels rescue and returns focus without spending a turn")
			_tap_key(KEY_Z)
			_tap_key(KEY_DOWN)
			_expect(_battle_focus_text() == "Back", "The rescue picker also offers Back")
			_tap_key(KEY_Z)
			_expect(_battle_focus_text() == "Rescue ally" and grabbed.is_restrained and manager.current_unit == rescuer, "Confirming Back returns focus without spending a turn")
			_tap_key(KEY_Z)
			_tap_key(KEY_Z)
			_expect(not grabbed.is_restrained, "Confirming Rescue ally frees the grabbed character")
		else:
			_expect("Struggle" in grab_message[0] and "rescue" not in grab_message[0].to_lower(), "The log offers only Struggle in the %s case" % roster)
			_expect(_battle_focus_text().begins_with("Struggle") and ui.choices.get_child_count() == 3, "Struggle starts focused with two other choices below it")
			for _attempt in range(2):
				if grabbed.is_restrained:
					_tap_key(KEY_Z)
			_expect(not grabbed.is_restrained and _battle_focus_text() == "Attack", "Z frees the solo fighter and restores the normal actions")


func _verify_battle_grab_choices() -> void:
	seed(2531)
	TimeManager.pause_time()
	_expect(SaveManager.delete_save(), "The grab choices use a clean profile")
	GameState.reset_new_game()
	InventoryManager.items.clear()
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol()
	if manager == null:
		return
	var battle := get_tree().current_scene
	var ui := battle.get_node("BattleUI") as BattleUI
	var aria := manager.party_units[0]
	_expect(not manager.execute_action("wait") and not manager.execute_action("give_up") and manager.current_unit == aria and not manager.battle_over, "Both new actions are unavailable before a grab")
	for _turn in range(24):
		if aria.is_restrained or manager.battle_over:
			break
		manager.execute_action("defend")
	if not _expect(aria.is_restrained and _battle_focus_text().begins_with("Struggle"), "A regular enemy grab opens the new menu with Struggle focused"):
		return
	var attempts := aria.struggle_attempts
	var hp := aria.current_hp
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Wait and see", "Down reaches Wait and see")
	_tap_key(KEY_Z)
	_expect(aria.current_hp < hp and aria.is_restrained and aria.struggle_attempts == attempts, "Waiting uses a turn without breaking free or counting as a struggle")
	_expect(_visible_battle_history(ui).any(func(line: String) -> bool: return "waits and stays restrained" in line), "The combat log explains the wait")
	hp = aria.current_hp
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Give up", "Give up is a separate action below Wait and see")
	_tap_key(KEY_Z)
	_expect("ends the battle in defeat" in ui.message_label.text and _battle_focus_text() == "Keep fighting" and not manager.battle_over, "Give up explains the result and defaults to keeping the fight")
	_tap_key(KEY_Z)
	_expect(_battle_focus_text().begins_with("Struggle") and aria.current_hp == hp and not manager.battle_over, "The default confirmation choice cancels without using a turn")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_tap_key(KEY_X)
	_expect(_battle_focus_text().begins_with("Struggle") and aria.current_hp == hp and not manager.battle_over, "X also cancels without using a turn")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	if not _expect(manager.battle_over and GameState.hero_captured and "CAPTURED" in ui.message_label.text and _battle_focus_text() == "Continue (Z)", "Confirming Give up uses the normal dungeon defeat result"):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	_expect(saved is Dictionary and saved.hero_captured and saved.world_progress.has("dungeon_capture") and not saved.world_progress.has("pending_encounter"), "Giving up saves the usual capture checkpoint")
	_expect(GameState.party_experience == 0 and GameState.party_gold == 0 and not ("encounter_" + REWARD_PATROL) in GameState.world_progress.completed_events, "Giving up pays no reward and leaves the patrol undefeated")
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var room := get_tree().current_scene
	_expect(room.scene_file_path == CAVES and room.has_node("CaveEscape") and "20s" in (room.get_node("HUD/Rescue") as Label).text, "Continue starts the existing escape with its full timer")


func _verify_level_earned(title: Node) -> void:
	var progression := CharacterData.new()
	var earned := progression.add_experience(325)
	_expect(earned.size() == 2 and progression.level == 3 and progression.experience == 25 and progression.skill_points == 2, "A large XP award pays two thresholds and keeps the remainder")
	progression.add_experience(275)
	_expect(progression.level == 4 and progression.experience == 0, "An exact XP threshold leaves no remainder")
	TimeManager.pause_time()
	seed(902)
	SaveManager.delete_save()
	# Start just shy of Restore's unlock with a legacy checkpoint that has
	# Aria's progression in player_stats rather than character_states.
	var stats := GameState.STARTING_PLAYER_STATS.duplicate(true)
	stats["level"] = 2
	stats["experience"] = 196
	_write_save_fixture(SaveManager.SAVE_PATH, JSON.stringify({
		"party": ["Aria"],
		"player_stats": stats,
		"world_progress": {"current_scene": CAVES, "completed_events": ["dungeon_tutorial_seen"]},
	}))
	title.call("_refresh_save_state")
	(title.get("continue_button") as Button).grab_focus()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol()
	if manager == null:
		return
	var unit := manager.party_units[0]
	_expect(unit.character_data.level == 2 and unit.character_data.experience == 196, "A live battle keeps level and XP from an older checkpoint")
	var old_max_hp := unit.character_data.max_hp
	_fight_normally(manager)
	if not _expect(manager.battle_over, "The lookout pays enough real XP to level up"):
		return
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var result := ui.message_label.text
	var party_status := ui.get("_party_status") as Label
	var vitals := "HP %d/%d   MP %d/%d" % [unit.current_hp, old_max_hp, unit.current_mp, unit.character_data.max_mp]
	_expect(vitals in party_status.text, "Victory keeps the battle's HP and MP values rather than replacing them with level-up values")
	_expect(result.begins_with("VICTORY!  +8 XP  +4 gold"), "A solo victory shows one XP amount without a party split")
	_expect("Level up: Aria Lv. 3" in result and "New skill: Restore (Aria)" in result, "The victory shows the earned level and newly unlocked Restore")
	await _verify_compact_victory_result(ui, party_status)
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	_expect(saved is Dictionary and int(saved.character_states.Aria.level) == 3 and int(saved.character_states.Aria.max_hp) > old_max_hp, "Victory banks level three and the increased max HP")
	_expect(GameState.get_party_member("Aria").level == 3 and GameState.player_stats.level == 3, "The level survives leaving the battle scene")
	_expect(int(saved.character_states.Aria.experience) == 4 and int(saved.player_stats.experience) == 4, "Four XP above the threshold carry into level three")


func _verify_compact_victory_result(ui: BattleUI, party_status: Label) -> void:
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var advance := ui.choices.get_child(0) as Button
	var scroll := ui.choices.get_parent() as ScrollContainer
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		var bounds := window.get_visible_rect()
		var result := ui.message_label.get_global_rect()
		var button := advance.get_global_rect()
		var status := party_status.get_global_rect()
		var panel := scroll.get_parent().get_parent().get_parent() as PanelContainer
		_expect(bounds.encloses(panel.get_global_rect()), "The complete victory panel fits at %s (%s)" % [extent, panel.get_global_rect()])
		_expect(bounds.size == Vector2(extent) and bounds.encloses(result) and result.size.y >= ui.message_label.get_minimum_size().y, "The victory details fit at %s (%s)" % [extent, result])
		_expect(bounds.intersection(scroll.get_global_rect()).encloses(button) and not result.intersects(button) and window.gui_get_focus_owner() == advance, "Continue stays visible and focused at %s (%s)" % [extent, button])
		_expect(party_status.is_visible_in_tree() and bounds.encloses(status) and not result.intersects(status) and not button.intersects(status), "Battle HP and MP stay visible next to the result at %s" % extent)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _verify_level_continue() -> void:
	TimeManager.pause_time()
	seed(903)
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	if not _expect(get_tree().current_scene.scene_file_path == CAVES, "A new process resumes at the cave checkpoint"):
		return
	_expect_field_progression("Lv. 3", "4/300 XP")
	var manager := await _enter_cave_patrol("goblin_caves_lookout_02")
	if manager == null:
		return
	var unit := manager.party_units[0]
	_expect(unit.character_data.level == 3 and unit.character_data.max_hp > 120, "The next battle keeps Aria's earned level and stat growth after Continue")
	_expect(unit.character_data.experience == 4, "A fresh Continue keeps the four carried XP")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Restore (20 MP)", "Restore remains unlocked in the battle menu")
	_tap_key(KEY_X)
	_fight_normally(manager)
	if not _expect(manager.battle_over, "The next live encounter can be completed"):
		return
	var result := (get_tree().current_scene.get_node("BattleUI") as BattleUI).message_label.text
	_expect("Level up:" not in result and "New skill:" not in result, "A later victory without a level-up does not repeat the notice")
	await get_tree().scene_changed
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	_expect(int(saved.character_states.Aria.experience) == 20 and int(saved.player_stats.experience) == 20, "The next victory adds sixteen more XP to the carried four")
	_expect_field_progression("Lv. 3", "20/300 XP")


func _expect_field_progression(level: String, xp: String) -> void:
	var player := get_tree().current_scene.get_node("Gameplay/Player")
	_tap_key(KEY_X)
	var menu := player.get("menu_panel") as Panel
	var progression := menu.get_node_or_null("PartyProgression") as Label
	_expect(menu.visible and progression != null and level in progression.text and xp in progression.text, "X menu shows the actual progression: %s, %s" % [level, xp])
	_tap_key(KEY_X)
	_expect(not menu.visible, "X closes the field menu again")


func _verify_battle_restore() -> void:
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	var aria_base := GameState.get_party_member("Aria")
	aria_base.level = 3
	GameState.player_stats["level"] = 3
	GameState.recruit_companion("Elara")
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol()
	if manager == null:
		return
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var aria := manager.party_units[0]
	var elara := manager.party_units[1]
	if not _expect(manager.current_unit == aria and aria.character_data.level == aria_base.level and aria_base.level == 3, "The live fight starts on Aria's turn with Restore unlocked"):
		return
	var mp := aria.current_mp
	aria.current_mp = 19
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	var restore_button := ui.choices.get_child(1) as Button
	_expect(ui.message_label.text == "Deal magic damage to one enemy." and restore_button.tooltip_text == "Restore HP to one injured ally.", "An available spell describes its effect on focus and a disabled spell retains its description")
	_expect(restore_button.text == "Restore (20 MP)  [LOW MP]" and restore_button.disabled and _battle_focus_text() == "Arcane Strike (15 MP)", "A learned but unaffordable skill stays visible and disabled")
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Back" and ui.message_label.text == "Choose a skill.", "Arrow navigation skips an unaffordable skill and clears the previous description")
	_tap_key(KEY_X)
	_expect(_battle_focus_text() == "Skill", "X returns focus to Skill, not Attack")
	aria.current_mp = 14
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Back" and ui.choices.get_child_count() == 3 and "14 MP available" in ui.message_label.text, "When no skill is affordable, both costs stay visible and Back has focus")
	_tap_key(KEY_Z)
	_expect(aria.current_mp == 14 and manager.current_unit == aria and _battle_focus_text() == "Skill", "Back returns to Skill without casting or costing a turn")
	aria.current_mp = mp
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	if not _expect(_battle_focus_text() == "Restore (20 MP)" and ui.message_label.text == "Restore HP to one injured ally." and aria.current_mp == mp, "Focusing Restore explains what it does without spending MP"):
		return
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Back" and ui.choices.get_child_count() == 1 and "No one needs healing" in ui.message_label.text, "Restore doesn't offer a full-health ally")
	_tap_key(KEY_X)
	_expect(aria.current_mp == mp and manager.current_unit == aria and _battle_focus_text() == "Restore (20 MP)", "Canceling an empty picker returns focus to Restore without taking a turn")

	aria.current_hp -= 6
	elara.current_hp = 0
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Aria  114/120 HP  (+6 HP)" and ui.choices.get_child_count() == 2, "A defeated ally is not a target and a nearly full ally previews only missing HP")
	_tap_key(KEY_X)
	_expect(aria.current_hp == 114 and aria.current_mp == mp and _battle_focus_text() == "Restore (20 MP)" and ui.message_label.text == "Restore HP to one injured ally.", "Canceling restores the spell and its description without healing or spending MP")

	elara.current_hp = 45
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Elara  45/160 HP  (+43 HP)", "Restore previews spell power when the target is missing more HP")
	_tap_key(KEY_Z)
	_expect(elara.current_hp == 88 and aria.current_mp == mp - 20, "Confirming Restore gives exactly the previewed HP and uses the original MP cost")
	_expect(_visible_battle_history(ui).any(func(line: String) -> bool: return "Restore on Elara (+43 HP)" in line), "The combat log reports the healing that actually happened")

	# Let the actual enemy turn take Aria down, then check that the UI
	# shows why she stops getting turns while her companion can still act.
	seed(5321)
	aria.current_hp = 1
	aria.grab_immunity_turns = 20
	elara.grab_immunity_turns = 20
	for turn in range(16):
		if aria.is_defeated() or manager.battle_over:
			break
		for action in range(3):
			_tap_key(KEY_DOWN)
		_tap_key(KEY_Z)
	var party_status := ui.get("_party_status") as Label
	if not _expect(aria.is_defeated() and not manager.battle_over and manager.current_unit == elara, "A real enemy attack knocks Aria out and the turn passes to Elara"):
		return
	var aria_row := party_status.text.split("\n")[0]
	_expect(aria_row.begins_with("Aria") and "HP 0/" in aria_row and "[KNOCKED OUT]" in aria_row and "[DEFENDING]" not in aria_row, "Aria's battle row shows her knockout instead of any earlier defense")
	_expect(party_status.text.count("[KNOCKED OUT]") == 1 and _battle_focus_text() == "Attack", "Elara is available and the knockout affects only Aria")
	_fight_normally(manager)
	_expect(manager.battle_over and "VICTORY!" in ui.message_label.text and "[KNOCKED OUT]" not in party_status.text, "The marker is for live combat only")


func _verify_battle_keyboard() -> void:
	seed(5321)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	InventoryManager.items.clear()
	InventoryManager.add_item(POTION, 2)
	GameState.recruit_companion("Elara")
	GameState.player_stats["hp"] = 54
	GameState.get_party_member("Aria").hp = 54
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol()
	if manager == null:
		return
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var aria := manager.party_units[0]
	var elara := manager.party_units[1]
	var enemy := manager.enemy_units[0]
	if not _expect(_battle_focus_text() == "Attack", "Keyboard focus starts on Attack when the party's turn begins"):
		return
	_expect("Z Confirm" in ui.keyboard_hint.text and "X Back" in ui.keyboard_hint.text, "The battle screen shows the same Z and X controls as exploration")
	var party_portraits: Array[Texture2D] = []
	for member in ["Aria", "Elara", "Lyra", "Selene", "Vivienne", "Freya"]:
		var portrait := GameState.get_party_member(member).portrait
		if portrait != null and portrait not in party_portraits:
			party_portraits.append(portrait)
	_expect(party_portraits.size() == 6, "Aria and all five companions have distinct portrait art")
	var aria_sprite := ui.active_portrait.texture
	if not _expect(aria_sprite != null and aria_sprite == aria.character_data.battle_sprite and aria_sprite.resource_path.ends_with("/battle/aria.png"), "Aria’s turn shows her dedicated battle PNG, not her portrait"):
		return
	for _frame in range(3):
		await get_tree().process_frame
	var battlefield := ui.active_portrait.get_parent() as Control
	_expect(aria_sprite.get_image().get_pixel(0, 0).a == 0.0 and battlefield.clip_contents, "The clean PNG draws in a clipped stage rather than painting over the menu")
	_expect(ui.active_portrait.position.x > battlefield.size.x * 0.5 and ui.active_portrait.get_rect().end.x <= battlefield.size.x, "Aria’s foreground art stays on the player side")
	_expect(_visible_battle_history(ui).is_empty(), "A fresh battle starts without old action messages")
	var mp := aria.current_mp
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Skill", "Down moves focus to Skill")
	_tap_key(KEY_Z)
	_expect("MP" in _battle_focus_text() and ui.message_label.text == "Deal magic damage to one enemy.", "Z focuses an affordable skill and shows what it does")
	_tap_key(KEY_Z)
	_expect("Goblin Lookout" in _battle_focus_text() and "Choose a target" in ui.message_label.text, "Z opens the target picker without spending MP")
	_tap_key(KEY_X)
	_expect("MP" in _battle_focus_text() and aria.current_mp == mp and manager.current_unit == aria, "X from a skill target goes back to the skill list without taking a turn")
	_tap_key(KEY_X)
	_expect(_battle_focus_text() == "Skill", "Returning to actions restores keyboard focus to Skill")

	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Item", "Arrows reach the Item menu")
	_tap_key(KEY_Z)
	_expect("Small Potion x2" == _battle_focus_text() and ui.message_label.text == "Restores up to 50 HP to one ally.", "Z opens the items list and shows the count and HP recovery before choosing a target")
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Aria  54/120 HP  (+50 HP)", "A badly hurt target previews the potion’s full 50 HP")
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Back" and elara.current_hp == elara.character_data.max_hp, "Potion targeting skips a full-health ally")
	_tap_key(KEY_X)
	elara.current_hp = elara.character_data.max_hp - 7 # A potion should report only the HP this target can gain.
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Elara  %d/%d HP  (+7 HP)" % [elara.current_hp, elara.character_data.max_hp], "Elara’s target row previews only the 7 HP she is missing")
	_tap_key(KEY_X)
	_expect("Small Potion x2" == _battle_focus_text() and InventoryManager.get_item_count(POTION) == 2, "Canceling an item target does not consume it")
	_tap_key(KEY_Z)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_UP)
	_expect("Aria" in _battle_focus_text(), "Up returns to the previous target")
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_expect(InventoryManager.get_item_count(POTION) == 1 and elara.current_hp == elara.character_data.max_hp and aria.current_hp == 54, "Z uses one potion on the chosen ally")
	_expect(manager.current_unit == elara and _battle_focus_text() == "Attack", "The next ally's turn gets working keyboard focus")
	_expect(ui.active_portrait.texture == elara.character_data.portrait and ui.active_portrait.anchor_bottom == 1.0 and ui.active_portrait.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Elara's turn swaps portraits without taking menu focus")

	var potion_history := _visible_battle_history(ui)
	_expect(potion_history.any(func(line: String): return "Small Potion on Elara (+7 HP)" in line), "A capped potion reports the actual 7 HP in the visible history on the next turn")
	var enemy_hp := enemy.current_hp
	_tap_key(KEY_Z)
	_expect("Goblin Lookout" in _battle_focus_text(), "Keyboard opens the basic attack target picker")
	_expect(not potion_history.is_empty() and _visible_battle_history(ui) == potion_history, "Target prompts do not replace or enter the recent combat history")
	_tap_key(KEY_X)
	_expect(_battle_focus_text() == "Attack" and enemy.current_hp == enemy_hp, "Backing out of an attack leaves the enemy unharmed")
	aria.grab_immunity_turns = 10
	elara.grab_immunity_turns = 10
	for _action in range(3):
		_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_expect(_visible_battle_history(ui).any(func(line: String): return "Goblin Lookout hits" in line), "Enemy damage remains visible after the player menu returns")
	var party_status := ui.get("_party_status") as Label
	var party_rows := party_status.text.split("\n")
	_expect(manager.current_unit == aria and elara.is_defending and "[DEFENDING]" in party_rows[1] and "[DEFENDING]" not in party_rows[0], "Elara remains visibly defending after the enemy acts")
	for _action in range(3):
		_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	party_rows = party_status.text.split("\n")
	_expect(manager.current_unit == elara and not elara.is_defending and "[DEFENDING]" not in party_rows[1] and "[DEFENDING]" in party_rows[0], "Elara's tag clears at her next turn and Aria's tag stays active")
	for _turn in range(14):
		if manager.battle_over:
			break
		_tap_key(KEY_Z)
	_expect(manager.battle_over and enemy.is_defeated() and not ui.keyboard_hint.visible, "The player can finish a real battle entirely by keyboard")
	_expect("VICTORY!" in ui.message_label.text and "Loot:" not in ui.message_label.text, "A victory without any drops does not show an empty loot line")
	_expect("[DEFENDING]" not in party_status.text, "The victory status never carries a temporary defending tag")
	var final_history := _visible_battle_history(ui)
	_expect(not final_history.is_empty() and final_history.size() <= 3 and "hits Goblin Lookout" in final_history[0] and not final_history.any(func(line: String): return "Small Potion" in line), "Victory retains the final hit and drops older messages from the three-row history")
	await get_tree().scene_changed
	if _expect(get_tree().current_scene.scene_file_path == CAVES, "Keyboard combat returns to the normal cave checkpoint"):
		await _verify_paired_battle_keyboard()
		await _verify_full_party_battle_layout()
		await _verify_full_party_low_mp_labels()
		await _verify_full_party_scout_layout()
		await _verify_full_party_victory()
		await _verify_full_party_victory(true)

func _verify_paired_battle_keyboard() -> void:
	var manager := await _enter_cave_patrol("goblin_caves_lookout_02")
	if manager == null:
		return
	if not _expect(manager.enemy_units.size() == 2, "The normal cave entry loads the two-goblin patrol"):
		return
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var first := manager.enemy_units[0]
	var second := manager.enemy_units[1]
	var first_hp := first.current_hp
	var base_name := first.character_data.display_name
	var name_a := base_name + " A"
	var name_b := base_name + " B"
	_expect(first_hp == second.current_hp and name_a in ui.enemy_status_label.text and name_b in ui.enemy_status_label.text, "Matching, full-health goblins get distinct labels in the HP list")
	# The picker omits the shared Goblin prefix to fit small windows.
	var picker_a := name_a.trim_prefix("Goblin ")
	var picker_b := name_b.trim_prefix("Goblin ")
	var stage := ui.find_child("Battlefield", true, false)
	if not _expect(stage != null, "A real battle loads the battlefield"):
		return
	var displayed := stage.get("_concept_foes") as Array
	if not _expect(displayed.size() == 2 and displayed[0] is TextureRect and displayed[1] is TextureRect, "Each Lookout has a separate picture"):
		return
	var first_art := displayed[0] as TextureRect
	var second_art := displayed[1] as TextureRect
	_expect(first_art.texture.resource_path.ends_with("/goblin_battle/lookout.png") and second_art.texture == first_art.texture, "Both battle Lookouts use the approved club-bearing PNG")
	var cutout := first_art.texture.get_image()
	_expect(first_art.material == null and cutout.get_pixel(0, 0).a == 0.0, "The battle sprite has real transparency without a parchment shader")
	var aria := manager.party_units[0]
	var elara := manager.party_units[1]
	aria.current_hp = aria.character_data.max_hp
	aria.current_mp = aria.character_data.max_mp - 4
	elara.current_hp = elara.character_data.max_hp - 5
	elara.current_mp = elara.character_data.max_mp
	InventoryManager.items.clear()
	InventoryManager.add_item(POTION, 1)
	InventoryManager.add_item("mana_potion", 1)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Small Potion x1", "Entering the item list starts on its first entry")
	elara.current_hp = elara.character_data.max_hp
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Back" and ui.choices.get_child_count() == 1 and ui.message_label.text == "All allies are at full HP.", "A health potion explains why a full party cannot use it")
	_tap_key(KEY_X)
	elara.current_hp = 0
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Back" and "don’t revive allies" in ui.message_label.text, "A Potion explains that it will not revive a knocked-out ally")
	_tap_key(KEY_X)
	elara.current_hp = elara.character_data.max_hp - 5
	_tap_key(KEY_DOWN)
	aria.current_mp = aria.character_data.max_mp
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Back" and ui.message_label.text == "Standing allies are at full MP.", "Mana Potion explains full MP even when one ally is missing HP")
	_tap_key(KEY_X)
	_expect(manager.current_unit == aria and InventoryManager.get_item_count(POTION) == 1 and InventoryManager.get_item_count("mana_potion") == 1, "Leaving unusable items spends no item and no turn")
	aria.current_mp = aria.character_data.max_mp - 4
	_expect(_battle_focus_text() == "Mana Potion x1" and ui.message_label.text == "Restores up to 50 MP to one ally.", "Focusing a Mana Potion shows MP rather than HP before choosing a target")
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Back" and ui.message_label.text == "Choose an item.", "Moving to Back clears the item description")
	_tap_key(KEY_UP)
	_expect("50 MP" in ui.message_label.text and InventoryManager.get_item_count("mana_potion") == 1, "Showing the preview again does not use the item")
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Aria  %d/%d MP  (+4 MP)" % [aria.current_mp, aria.character_data.max_mp], "A mana potion previews MP, not HP, with the actual recovery cap")
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Back", "A hurt ally with full MP is not shown as a mana potion target")
	_tap_key(KEY_Z)
	_expect(_battle_focus_text() == "Mana Potion x1" and "50 MP" in ui.message_label.text, "Confirming Back refocuses the second item and its MP preview")
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text() == "Back", "Items offer Back after the last potion")
	_tap_key(KEY_Z)
	_expect(manager.current_unit == aria and _battle_focus_text() == "Item" and InventoryManager.get_item_count("mana_potion") == 1 and aria.current_mp == aria.character_data.max_mp - 4, "Back returns to Item without spending a turn, potion, or MP")
	_tap_key(KEY_Z)
	_tap_key(KEY_X)
	_expect(_battle_focus_text() == "Item", "X also returns focus to Item")
	_tap_key(KEY_UP)
	_tap_key(KEY_UP)
	_tap_key(KEY_Z)
	_expect(_battle_focus_text().begins_with(picker_a + " "), "The first identical-looking target is marked A")
	_tap_key(KEY_DOWN)
	_expect(_battle_focus_text().begins_with(picker_b + " "), "Down selects the matching goblin marked B")
	_expect(stage != null and stage.get("focused_enemy") == second, "Focusing the target highlights the matching goblin on the battlefield")
	var first_option := ui.choices.get_child(0) as Button
	var second_option := ui.choices.get_child(1) as Button
	var back_option := ui.choices.get_child(2) as Button
	for _frame in range(3):
		await get_tree().process_frame
	# Hover must change the actual Z selection, not only the stage outline.
	_move_battle_pointer_to(first_option)
	_expect(_battle_focus_text().begins_with(picker_a + " ") and stage.get("focused_enemy") == first, "Moving the pointer to A selects and highlights A together")
	_move_battle_pointer_to(back_option)
	_expect(_battle_focus_text() == "Back" and stage.get("focused_enemy") == null, "Moving the pointer to Back clears the target highlight")
	_tap_key(KEY_UP)
	_expect(_battle_focus_text() == second_option.text and stage.get("focused_enemy") == second, "Up from Back brings both focus and highlight back to B")
	# Guarantee that this selected attack also checks the defeated-target case.
	second.current_hp = 1
	_tap_key(KEY_Z)
	_expect(second.is_defeated() and first.current_hp == first_hp, "Confirming B hits B, not A")
	_expect(stage != null and stage.get("focused_enemy") == null, "Confirming the attack clears the targeting highlight")
	_expect(_visible_battle_history(ui).any(func(line: String): return ("hits " + name_b + " for") in line), "The damage report retains the full name and the B identifier")
	_expect((name_b + "    HP 0/") in ui.enemy_status_label.text and "[DEFEATED]" in ui.enemy_status_label.text, "The defeated goblin remains identifiable on the HP list")
	_tap_key(KEY_Z)
	_expect(_battle_focus_text().begins_with(picker_a + " ") and ui.choices.get_child_count() == 2, "The survivor stays A and the defeated B is no longer selectable")
	for _turn in range(18):
		if manager.battle_over:
			break
		_tap_key(KEY_Z)
	_expect(manager.battle_over and first.is_defeated(), "The paired fight can still be cleared with the keyboard")
	if manager.battle_over:
		await get_tree().scene_changed

func _move_battle_pointer_to(button: Button) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	motion.global_position = motion.position
	motion.relative = Vector2.DOWN
	get_viewport().push_input(motion, true)

func _visible_battle_history(ui: BattleUI) -> Array[String]:
	var history := ui.find_child("RecentCombat", true, false)
	var lines: Array[String] = []
	if history == null:
		return lines
	for child in history.get_children():
		if child is Label and child.visible and str(child.name).begins_with("Entry"):
			lines.append(child.text)
	return lines

func _battle_focus_text() -> String:
	var button := get_viewport().gui_get_focus_owner() as Button
	return button.text if button != null else ""

func _verify_full_party_battle_layout() -> void:
	seed(2531)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	for name in ["Elara", "Lyra", "Selene", "Vivienne", "Freya"]:
		GameState.recruit_companion(name)
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol("goblin_caves_lookout_02")
	if manager == null:
		return
	_expect(manager.party_units.size() == 6, "The real battle has all six party members")
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		_check_six_party_battle_bounds(ui, "initial " + str(extent))
	await _check_full_party_item_targets(ui, manager)
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	for _frame in range(6):
		await get_tree().process_frame
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		_check_six_party_battle_bounds(ui, "after attack " + str(extent))
	# Use the patrol's actual grab, not a manually opened rescue menu.
	for _turn in range(90):
		if manager.battle_over or _battle_has_rescue(ui):
			break
		var action := "wait" if manager.current_unit.is_restrained else "defend"
		if not manager.execute_action(action):
			break
	if _expect(_battle_has_rescue(ui), "A live patrol grab exposes Rescue ally in the full party"):
		for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
			window.content_scale_size = extent
			for _frame in range(6):
				await get_tree().process_frame
			_check_six_party_battle_bounds(ui, "with Rescue " + str(extent))
		window.content_scale_size = Vector2i(480, 270)
		for _frame in range(6):
			await get_tree().process_frame
		var rescuer := manager.current_unit
		for _step in range(4):
			_tap_key(KEY_DOWN)
		_expect(_battle_focus_text() == "Rescue ally", "All five commands remain reachable by keyboard")
		_tap_key(KEY_Z)
		_expect("[GRABBED]" in _battle_focus_text(), "Rescue still opens the grabbed ally picker")
		_tap_key(KEY_X)
		_expect(_battle_focus_text() == "Rescue ally" and manager.current_unit == rescuer, "Cancel restores Rescue focus without spending a turn")

	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame

func _battle_has_rescue(ui: BattleUI) -> bool:
	return ui.choices.get_child_count() == 5 and (ui.choices.get_child(-1) as Button).text == "Rescue ally"

func _check_six_party_battle_bounds(ui: BattleUI, context: String) -> void:
	var bounds := get_viewport().get_visible_rect()
	for label in [ui.get("_party_status"), ui.get("_party_status_extra"), ui.enemy_status_label, ui.keyboard_hint, ui.message_label]:
		if label.visible:
			_expect(bounds.encloses(label.get_global_rect()), "%s: %s fits %s within %s" % [context, label.text.replace("\n", " / "), label.get_global_rect(), bounds])
	var recent := ui.get("_recent_panel") as PanelContainer
	_expect(not recent.visible or bounds.encloses(recent.get_global_rect()), "%s: recent combat remains on screen (%s)" % [context, recent.get_global_rect()])
	var scroll := ui.choices.get_parent() as ScrollContainer
	for node in ui.choices.get_children():
		var button := node as Button
		if button != null:
			_expect(bounds.intersection(scroll.get_global_rect()).encloses(button.get_global_rect()), "%s: %s fits %s inside %s" % [context, button.text, button.get_global_rect(), scroll.get_global_rect()])

func _check_full_party_item_targets(ui: BattleUI, manager: BattleManager) -> void:
	var window := get_tree().root
	window.content_scale_size = Vector2i(480, 270)
	for _frame in range(6):
		await get_tree().process_frame
	for member in manager.party_units:
		member.current_hp -= 1
	InventoryManager.items.clear()
	InventoryManager.add_item(POTION, 1)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_DOWN)
	_tap_key(KEY_Z)
	_tap_key(KEY_Z)
	var scroll := ui.choices.get_parent() as ScrollContainer
	_expect(ui.choices.get_child_count() == 7, "The potion lists all six hurt allies and Back")
	for index in range(7):
		for _frame in range(4):
			await get_tree().process_frame
		var button := window.gui_get_focus_owner() as Button
		if button != null:
			var font := button.get_theme_font("font")
			var style_padding := button.get_theme_stylebox("normal").get_minimum_size()
			var font_size := button.get_theme_font_size("font_size")
			var one_line := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var usable := button.size - style_padding
			var wrapped := font.get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, usable.x, font_size)
			_expect(scroll.get_global_rect().grow(0.5).encloses(button.get_global_rect()), "Focused target scrolls into view: " + button.text)
			_expect(one_line.x <= usable.x or (button.autowrap_mode != TextServer.AUTOWRAP_OFF and wrapped.y <= usable.y + 0.5), "Focused target label is readable: %s (%s available, %s needed)" % [button.text, usable, wrapped])
		if index < 6:
			_tap_key(KEY_DOWN)
	_tap_key(KEY_X)
	_tap_key(KEY_X)
	_expect(_battle_focus_text() == "Item" and InventoryManager.get_item_count(POTION) == 1, "Backing out does not use the potion")
	_tap_key(KEY_UP)
	_tap_key(KEY_UP)


func _verify_full_party_low_mp_labels() -> void:
	seed(2531)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	GameState.get_party_member("Aria").level = 3
	GameState.player_stats["level"] = 3
	for name in ["Elara", "Lyra", "Selene", "Vivienne", "Freya"]:
		GameState.recruit_companion(name)
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _enter_cave_patrol("goblin_caves_lookout_02")
	if manager == null:
		return
	var aria := manager.party_units[0]
	for _turn in range(12):
		if manager.current_unit == aria or not manager.execute_action("defend"):
			break
	if not _expect(manager.current_unit == aria and not aria.is_restrained, "Aria reaches her turn in a full-party patrol fight"):
		return
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		aria.current_mp = 14
		_tap_key(KEY_DOWN)
		_tap_key(KEY_Z)
		for _frame in range(6):
			await get_tree().process_frame
		_expect(ui.choices.get_child_count() == 3 and _battle_focus_text() == "Back", "Keyboard skips both unaffordable skills at %s" % extent)
		for index in range(2):
			var button := ui.choices.get_child(index) as Button
			var font := button.get_theme_font("font")
			var font_size := button.get_theme_font_size("font_size")
			var usable := button.size - button.get_theme_stylebox("disabled").get_minimum_size()
			var wrapped := font.get_multiline_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, usable.x, font_size)
			var visible_choices := (ui.choices.get_parent() as ScrollContainer).get_global_rect().intersection(window.get_visible_rect())
			_expect(button.disabled and button.text.ends_with("[LOW MP]") and wrapped.y <= usable.y + 0.5 and button.autowrap_mode != TextServer.AUTOWRAP_OFF, "%s: %s is fully readable (%s available; %s needed)" % [extent, button.text, usable, wrapped])
			_expect(visible_choices.grow(0.5).encloses(button.get_global_rect()), "The disabled spell is fully on screen at %s: %s in %s" % [extent, button.get_global_rect(), visible_choices])
		_tap_key(KEY_X)
		_expect(_battle_focus_text() == "Skill" and aria.current_mp == 14 and manager.current_unit == aria, "Cancel spends no MP or turn at %s" % extent)
		_tap_key(KEY_UP)
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame


func _verify_full_party_scout_layout() -> void:
	seed(2531)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	for name in ["Elara", "Lyra", "Selene", "Vivienne", "Freya"]:
		GameState.recruit_companion(name)
	GameState.world_progress.completed_events.append(CHECKPOINT_EVENT)
	get_tree().change_scene_to_file(APPROACH)
	await get_tree().scene_changed
	var approach := get_tree().current_scene
	if not _expect(approach.get_node_or_null(SCOUT) != null, "A real Approach Scout is available"):
		return
	(approach.get_node("Gameplay/Player") as Node2D).position = SCOUT_ENTRY
	await _wait_for_physics()
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	var manager := get_tree().current_scene.get_node("BattleManager") as BattleManager
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	for _turn in range(12):
		if manager.scout_grab_target != null or not manager.execute_action("defend"):
			break
	if not _expect(manager.scout_grab_target != null and ui.scout_warning.visible, "The real Scout warning is active in the full party"):
		return
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		_check_six_party_battle_bounds(ui, "with Scout warning " + str(extent))
		var heading := ui.get("_battle_heading") as Label
		_expect(window.get_visible_rect().encloses(heading.get_global_rect()) and not heading.get_global_rect().intersects(ui.keyboard_hint.get_global_rect()), "The heading and key legend fit without overlap at %s" % extent)
		_expect(_battle_focus_text() == "Attack" and ui.message_label.text == "%s's turn." % manager.get_combat_name(manager.current_unit), "Resize preserves action focus and shortens the current-turn prompt")
		var cue := ui.scout_warning
		_expect(window.get_visible_rect().encloses(cue.get_global_rect()) and cue.size.y >= cue.get_minimum_size().y and manager.get_combat_name(manager.scout_grab_target) in cue.text and "unblockable" in cue.text, "The whole warning remains readable at %s (%s)" % [extent, cue.get_global_rect()])
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame


func _verify_full_party_victory(fail_save := false) -> void:
	seed(2531)
	TimeManager.pause_time()
	SaveManager.delete_save()
	GameState.reset_new_game()
	InventoryManager.items.clear()
	for name in ["Elara", "Lyra", "Selene", "Vivienne", "Freya"]:
		GameState.recruit_companion(name)
	for name in GameState.party:
		var member := GameState.get_party_member(name)
		member.level = 2
		member.experience = 199
	GameState.player_stats["level"] = 2
	GameState.player_stats["experience"] = 199
	GameState.world_progress.completed_events.append("dungeon_tutorial_seen")
	get_tree().change_scene_to_file(CAVES)
	await get_tree().scene_changed
	var manager := await _start_reward_patrol()
	if manager == null:
		return
	var primary := FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(SaveManager.BACKUP_PATH)
	if fail_save and not _expect(DirAccess.make_dir_absolute(SaveManager.SAVE_STAGE) == OK, "Block the full-party victory checkpoint"):
		return
	_inspect_victory = true
	_fight_normally(manager)
	if not _expect(manager.battle_over, "The full party defeats a live cave patrol"):
		return
	var ui := get_tree().current_scene.get_node("BattleUI") as BattleUI
	_expect("New skill: Restore (Aria)" in ui.message_label.text and "Loot: Small Potion x1" in ui.message_label.text, "The victory includes actual loot and Restore")
	for name in GameState.party:
		_expect("%s Lv. 3" % name in ui.message_label.text, "The victory names %s's earned level" % name)
	if fail_save:
		_expect("Checkpoint not saved" in ui.message_label.text and _battle_focus_text() == "Retry Save (Z)", "Full-party victory offers Retry Save")
		await _verify_compact_reward_retry(ui)
		var battle := get_tree().current_scene
		var paid_gold := GameState.party_gold
		var paid_exp := GameState.party_experience
		_tap_key(KEY_Z)
		_expect(get_tree().current_scene == battle and _battle_focus_text() == "Retry Save (Z)", "Retry stays on result if still blocked")
		_expect(FileAccess.get_file_as_string(SaveManager.SAVE_PATH) == primary and FileAccess.get_file_as_string(SaveManager.BACKUP_PATH) == backup, "Both checkpoints are unchanged after failed save")
		_expect(InventoryManager.get_item_count(POTION) == 1 and GameState.party_gold == paid_gold and GameState.party_experience == paid_exp, "Failed retry never duplicates full-party loot or XP")
		_expect(DirAccess.remove_absolute(SaveManager.SAVE_STAGE) == OK, "Unblock the checkpoint write")
		_tap_key(KEY_Z)
		_expect(get_tree().current_scene == battle and "Checkpoint saved" in ui.message_label.text and _battle_focus_text() == "Continue (Z)", "Successful retry keeps the victory result open")
		_expect(InventoryManager.get_item_count(POTION) == 1 and GameState.party_gold == paid_gold and GameState.party_experience == paid_exp, "Successful retry never duplicates full-party loot or XP")
	await _verify_compact_victory_result(ui, ui.get("_party_status") as Label)
	var window := get_tree().root
	var original := window.content_scale_size
	var original_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for extent in [Vector2i(480, 270), Vector2i(640, 360)]:
		window.content_scale_size = extent
		for _frame in range(6):
			await get_tree().process_frame
		var first := ui.get("_party_status") as Label
		var extra := ui.get("_party_status_extra") as Label
		var bounds := window.get_visible_rect()
		_expect(first.visible and extra.visible and bounds.encloses(first.get_global_rect()) and bounds.encloses(extra.get_global_rect()) and not first.get_global_rect().intersects(extra.get_global_rect()), "Both party status columns fit without overlap at %s" % extent)
		var displayed := first.text + "\n" + extra.text
		for unit in manager.party_units:
			var row := "%s %d/%d · %d/%d" % [manager.get_combat_name(unit), unit.current_hp, unit.character_data.max_hp, unit.current_mp, unit.character_data.max_mp]
			_expect(row in displayed, "Victory shows actual battle vitals for %s at %s" % [manager.get_combat_name(unit), extent])
	window.content_scale_size = original
	window.content_scale_aspect = original_aspect
	await get_tree().process_frame
	_tap_key(KEY_Z)
	await get_tree().scene_changed
	_expect(get_tree().current_scene.scene_file_path == CAVES and GameState.party.size() == 6, "Continue returns all six party members to the cave")
	for name in GameState.party:
		_expect(GameState.get_party_member(name).level == 3, "%s retains the actual earned level after Continue" % name)
	_inspect_victory = false
