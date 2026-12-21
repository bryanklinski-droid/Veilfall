extends Node2D

var battle_manager: BattleManager
var battle_ui: BattleUI

@export var default_enemies: Array[CharacterData] = []
@export var show_debug := false

const WORLD_SCENE := "res://scenes/World/WorldMap.tscn"
const CAVE_PATROL_STATE := preload("res://scenes/World/cave_patrol_state.gd")
const GOBLIN_CAVE := "res://scenes/World/GoblinCaves.tscn"
const HOLDING_CELL := "res://scenes/World/DungeonHoldingCell.tscn"
const CAPTURE_ORIGINS := [GOBLIN_CAVE, "res://scenes/World/ShadowCrypt.tscn"]
const BATTLE_ORIGINS := [
	"res://scenes/World/GreyhavenApproach.tscn",
	"res://scenes/World/GoblinCaves.tscn",
	"res://scenes/World/ShadowCrypt.tscn",
]

func _ready() -> void:
	battle_manager = BattleManager.new()
	battle_manager.name = "BattleManager"
	add_child(battle_manager)

	battle_ui = BattleUI.new()
	battle_ui.name = "BattleUI"
	battle_ui.battle_manager = battle_manager
	add_child(battle_ui)

	battle_manager.battle_ended.connect(_on_battle_ended)
	battle_ui.action_selected.connect(_on_action_selected)

	var party_members: Array[CharacterData] = []
	for member_name in GameState.party:
		var original := GameState.get_party_member(member_name)
		if original == null:
			continue
		var member := original.duplicate(true) as CharacterData
		if member_name == "Aria":
			member.hp = int(GameState.player_stats.get("hp", member.hp))
			member.mp = int(GameState.player_stats.get("mp", member.mp))
		BondManager.apply_bond_modifiers(member)
		party_members.append(member)

	var enemies: Array[CharacterData] = []
	var pending: Dictionary = GameState.world_progress.get("pending_encounter", {})
	battle_manager.standard_recovery = bool(pending.get("standard_recovery", false)) or bool(pending.get("capture_on_defeat", false))
	var paths: Variant = pending.get("enemy_paths", [])
	if not paths is Array or paths.is_empty():
		paths = [pending.get("enemy_path", "")]
	for path in paths:
		var enemy_path := str(path)
		if enemy_path.begins_with("res://data/characters/") and enemy_path.ends_with(".tres") and ResourceLoader.exists(enemy_path):
			var encounter_enemy := load(enemy_path) as CharacterData
			if encounter_enemy != null:
				enemies.append(encounter_enemy)
	if enemies.is_empty():
		for fallback_enemy in default_enemies:
			if fallback_enemy != null:
				enemies.append(fallback_enemy)
	if enemies.is_empty():
		enemies.append(load("res://data/characters/goblin.tres") as CharacterData)

	battle_ui.configure_battlefield(enemies, str(pending.get("return_scene", "")))
	battle_manager.init_battle(party_members, enemies, str(pending.get("id", "")))

func _on_action_selected(action: String, target: CombatUnit) -> void:
	var accepted := battle_manager.execute_action(action, target, battle_ui.selected_skill, battle_ui.selected_item_id)
	if not accepted and not battle_manager.battle_over:
		battle_ui.show_action_menu(battle_manager.current_unit)

func _on_battle_ended(victory: bool, rewards: Dictionary) -> void:
	var pending: Dictionary = GameState.world_progress.get("pending_encounter", {})
	var origin: String = str(pending.get("return_scene", WORLD_SCENE))
	# Legacy battles have no origin; never use an arbitrary scene from a save.
	var destination := origin if origin in BATTLE_ORIGINS else WORLD_SCENE
	var captured := not victory and origin in CAPTURE_ORIGINS and bool(pending.get("capture_on_defeat", false))
	if captured:
		destination = GOBLIN_CAVE if origin == GOBLIN_CAVE else HOLDING_CELL
	var level_ups: Dictionary[String, Array] = {}
	var saved := SaveManager.save_completed_update(_settle_battle.bind(victory, rewards, str(pending.get("id", "")), origin, destination, captured, level_ups))

	var result := "DEFEAT.  The party regroups."
	if victory:
		result = _victory_summary(rewards, level_ups)
	elif captured:
		if origin == GOBLIN_CAVE:
			result = "CAPTURED. The goblins take you to the holding room.\nContinue to start the escape timer."
		else:
			result = "CAPTURED. The dungeon guards take you to a holding cell."

	var had_save_error := not saved
	while not saved:
		battle_ui.show_result(result + "\nCheckpoint not saved. Quitting may lose this result.", true)
		var retry_save: bool = await battle_ui.result_confirmed
		if not retry_save:
			break
		# Rewards and the destination are already settled in memory. Only retry the write.
		saved = SaveManager.save_game()
	if saved:
		battle_ui.show_result(result + ("\nCheckpoint saved." if had_save_error else ""))
		await battle_ui.result_confirmed
	get_tree().change_scene_to_file(destination)

func _victory_summary(rewards: Dictionary, level_ups: Dictionary[String, Array]) -> String:
	var experience := maxi(0, int(rewards.get("experience", 0)))
	var gold := maxi(0, int(rewards.get("gold", 0)))
	var xp_text := "+%d XP" % experience
	if battle_manager.party_units.size() > 1:
		xp_text += " total (+%d each)" % _xp_per_party_member(experience)
	var result := "VICTORY!  %s  +%d gold" % [xp_text, gold]
	var items: Dictionary = rewards.get("items", {})
	var item_ids := items.keys()
	item_ids.sort()
	var drops := PackedStringArray()
	for item_id in item_ids:
		var amount := int(items[item_id])
		if amount <= 0:
			continue
		var name := str(item_id).capitalize()
		var path := "res://data/items/%s.tres" % item_id
		if ResourceLoader.exists(path):
			var item := load(path) as ItemData
			if item != null and not item.item_name.strip_edges().is_empty():
				name = item.item_name
		drops.append("%s x%d" % [name, amount])
	if not drops.is_empty():
		result += "\nLoot: " + ", ".join(drops)
	var levels := PackedStringArray()
	var unlocked := PackedStringArray()
	for member in level_ups:
		var reports := level_ups[member]
		levels.append("%s Lv. %d" % [member, reports.back().level])
		for report: Dictionary in reports:
			for skill: SkillData in report.new_skills:
				unlocked.append("%s (%s)" % [skill.skill_name, member])
	if not levels.is_empty():
		result += "\nLevel up: " + ", ".join(levels)
	if not unlocked.is_empty():
		result += ("\nNew skill: " if unlocked.size() == 1 else "\nNew skills: ") + ", ".join(unlocked)
	return result

func _settle_battle(victory: bool, rewards: Dictionary, encounter_id: String, origin: String, destination: String, captured: bool, level_ups: Dictionary[String, Array]) -> void:
	if victory:
		_apply_battle_rewards(rewards, level_ups)
	_persist_party_after_battle(victory)
	if victory and not encounter_id.is_empty():
		var completed_id := "encounter_" + encounter_id
		if not GameState.world_progress.completed_events.has(completed_id):
			GameState.world_progress.completed_events.append(completed_id)
		if origin == GOBLIN_CAVE:
			CAVE_PATROL_STATE.record_defeat(encounter_id)
	if captured:
		GameState.hero_captured = true
		GameState.world_progress["dungeon_capture"] = {
			"origin": origin,
			"position": GameState.world_progress.get("return_position", []),
			"latch_open": false,
		}
		GameState.world_progress.erase("return_position")
	GameState.world_progress.erase("pending_encounter")
	GameState.world_progress["current_scene"] = destination

func _xp_per_party_member(experience: int) -> int:
	return int(experience / maxi(1, battle_manager.party_units.size()))

func _apply_battle_rewards(rewards: Dictionary, level_ups: Dictionary[String, Array]) -> void:
	var experience := maxi(0, int(rewards.get("experience", 0)))
	var gold := maxi(0, int(rewards.get("gold", 0)))
	GameState.party_gold += gold
	GameState.party_experience += experience
	var per_member := _xp_per_party_member(experience)
	for unit in battle_manager.party_units:
		var original := GameState.get_party_member(unit.character_data.display_name)
		if original != null and per_member > 0:
			var growth := original.add_experience(per_member)
			if not growth.is_empty():
				level_ups[original.display_name] = growth
		if GameState.companions.has(unit.character_data.display_name):
			BondManager.increase_bond(unit.character_data.display_name, 5)
	var items: Dictionary = rewards.get("items", {})
	for item_id in items:
		var amount := int(items[item_id])
		if amount > 0:
			InventoryManager.add_item(str(item_id), amount)

func _persist_party_after_battle(victory: bool) -> void:
	for unit in battle_manager.party_units:
		var name := unit.character_data.display_name
		var original := GameState.get_party_member(name)
		if original == null:
			continue
		# Regrouping at half HP prevents a loss from producing an unwinnable reload.
		original.hp = maxi(1, unit.current_hp) if victory else maxi(1, int(original.max_hp / 2))
		original.mp = maxi(0, unit.current_mp)
		if name == "Aria":
			GameState.player_stats["hp"] = original.hp
			GameState.player_stats["mp"] = original.mp
			GameState.player_stats["max_hp"] = original.max_hp
			GameState.player_stats["max_mp"] = original.max_mp
			GameState.player_stats["level"] = original.level
			GameState.player_stats["experience"] = original.experience
			for stat in ["attack", "defense", "magic", "speed"]:
				GameState.player_stats[stat] = original.get(stat)
