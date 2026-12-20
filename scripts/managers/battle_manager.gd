class_name BattleManager
extends Node

signal battle_started
signal turn_changed(current_unit: CombatUnit)
signal unit_acted(unit: CombatUnit, action: String)
signal unit_defeated(unit: CombatUnit)
signal battle_ended(victory: bool, rewards: Dictionary)
signal combat_message(message: String)

const APPROACH_SCOUT_ID := "greyhaven_approach_scout"

var party_units: Array[CombatUnit] = []
var enemy_units: Array[CombatUnit] = []
var all_units: Array[CombatUnit] = []
var current_turn_index := 0
var current_unit: CombatUnit = null
var battle_over := false
var standard_recovery := false
var scout_grab_target: CombatUnit
var _approach_scout: CombatUnit
var _scout_windup_used := false
var total_experience := 0
var total_gold := 0
var dropped_items: Dictionary = {}

func init_battle(party_members: Array[CharacterData], enemies: Array[CharacterData], encounter_id := "") -> void:
	party_units.clear()
	enemy_units.clear()
	all_units.clear()
	current_turn_index = 0
	current_unit = null
	battle_over = false
	total_experience = 0
	total_gold = 0
	dropped_items.clear()
	scout_grab_target = null
	_approach_scout = null
	_scout_windup_used = false

	for member in party_members:
		var unit := CombatUnit.new()
		unit.character_data = member.duplicate(true)
		unit.is_player = true
		unit.current_hp = maxi(1, member.hp)
		unit.current_mp = maxi(0, member.mp)
		party_units.append(unit)
		all_units.append(unit)

	for enemy in enemies:
		var unit := CombatUnit.new()
		unit.character_data = enemy.duplicate(true)
		unit.current_hp = enemy.hp
		unit.current_mp = enemy.mp
		enemy_units.append(unit)
		all_units.append(unit)

	if encounter_id == APPROACH_SCOUT_ID and enemy_units.size() == 1:
		_approach_scout = enemy_units[0]

	all_units.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool: return a.character_data.speed > b.character_data.speed)
	battle_started.emit()
	if party_units.is_empty() or enemy_units.is_empty():
		push_error("A battle needs a living party and at least one enemy.")
		battle_over = true
		return
	_advance_turn()

func _advance_turn() -> void:
	if battle_over:
		return
	for index in range(all_units.size()):
		if current_turn_index >= all_units.size():
			current_turn_index = 0
		current_unit = all_units[current_turn_index]
		current_turn_index += 1
		if current_unit.is_defeated():
			continue
		# Defend lasts through enemy attacks until this unit's next turn.
		current_unit.is_defending = false
		turn_changed.emit(current_unit)
		if not current_unit.is_player:
			_enemy_act()
		return
	_check_battle_end()

func execute_action(action: String, target: CombatUnit = null, skill: SkillData = null, item_id: String = "") -> bool:
	if current_unit == null or not current_unit.is_player or battle_over:
		return false
	if current_unit.is_restrained and action not in ["struggle", "wait", "give_up"]:
		_announce("%s is restrained! Struggle to break free." % get_combat_name(current_unit))
		return false

	var had_grab_immunity := current_unit.grab_immunity_turns > 0
	var succeeded := false
	match action:
		"attack":
			if _is_valid_enemy_target(target):
				_perform_attack(current_unit, target)
				succeeded = true
		"defend":
			current_unit.is_defending = true
			_announce("%s braces for the next attack." % get_combat_name(current_unit))
			succeeded = true
		"skill":
			succeeded = perform_skill(current_unit, skill, target)
		"item":
			succeeded = _use_item(current_unit, item_id, target)
		"struggle":
			if current_unit.is_restrained:
				current_unit.struggle_attempts += 1
				if current_unit.struggle_attempts >= 2 or randf() < 0.70:
					_release_restraint(current_unit)
					_announce("%s breaks free!" % get_combat_name(current_unit))
				else:
					_announce("%s struggles, but the grip holds!" % get_combat_name(current_unit))
				succeeded = true
		"wait":
			if current_unit.is_restrained:
				_announce("%s waits and stays restrained." % get_combat_name(current_unit))
				succeeded = true
		"give_up":
			if current_unit.is_restrained:
				battle_over = true
				_announce("%s surrenders. The battle is lost." % get_combat_name(current_unit))
				unit_acted.emit(current_unit, action)
				# Use the encounter's normal defeat result and checkpoint. No new event.
				battle_ended.emit(false, {})
				return true
		"rescue":
			if target != null and party_units.has(target) and target.is_restrained and not target.is_defeated():
				_release_restraint(target)
				_announce("%s rescues %s!" % [get_combat_name(current_unit), get_combat_name(target)])
				succeeded = true

	if not succeeded:
		_announce("That action is not available.")
		return false
	# A release during this action grants fresh protection; only spend immunity
	# the acting character already had when they committed a valid action.
	if had_grab_immunity and action != "struggle":
		current_unit.grab_immunity_turns -= 1
	unit_acted.emit(current_unit, action)
	if not battle_over:
		_advance_turn()
	return true

func _enemy_act() -> void:
	if current_unit == null or battle_over:
		return
	var targets := get_valid_targets(current_unit)
	if targets.is_empty():
		_check_battle_end()
		return
	var target: CombatUnit = targets.pick_random()
	if current_unit.character_data is BossData:
		var boss := current_unit.character_data as BossData
		if _try_boss_phase_skill(current_unit, boss, target):
			if not battle_over:
				_advance_turn()
			return
		var abilities: Array[SkillData] = []
		if boss.should_use_phase_ability():
			abilities = boss.get_phase_abilities()
		if not abilities.is_empty():
			var skill: SkillData = abilities.pick_random()
			if perform_skill(current_unit, skill, target):
				unit_acted.emit(current_unit, "skill")
				if not battle_over:
					_advance_turn()
				return

	if current_unit == _approach_scout:
		if scout_grab_target != null:
			var intended := scout_grab_target
			scout_grab_target = null
			if intended.is_defeated() or intended.is_restrained or intended.grab_immunity_turns > 0:
				_announce("The Goblin Scout's grab misses.")
				unit_acted.emit(current_unit, "grab_missed")
			elif intended.is_defending:
				_announce("%s blocks the Goblin Scout's grab!" % get_combat_name(intended))
				unit_acted.emit(current_unit, "grab_blocked")
			else:
				_grab(intended)
		elif not _scout_windup_used and not target.is_restrained and target.grab_immunity_turns == 0:
			_scout_windup_used = true
			scout_grab_target = target
			_announce("Goblin Scout winds up a grab at %s." % get_combat_name(target))
			unit_acted.emit(current_unit, "grab_windup")
		else:
			_perform_attack(current_unit, target)
			unit_acted.emit(current_unit, "attack")
	elif not target.is_restrained and target.grab_immunity_turns == 0 and randf() < 0.35:
		_grab(target)
	else:
		_perform_attack(current_unit, target)
		unit_acted.emit(current_unit, "attack")
	if not battle_over:
		_advance_turn()

func _grab(target: CombatUnit) -> void:
	target.is_restrained = true
	target.restrained_by = current_unit
	target.struggle_attempts = 0
	var ally_can_rescue := party_units.any(func(ally: CombatUnit) -> bool:
		return ally != target and not ally.is_defeated() and not ally.is_restrained
	)
	var hint := "Use Struggle or Rescue ally." if ally_can_rescue else "Struggle to break free."
	_announce("%s grabs %s! %s" % [get_combat_name(current_unit), get_combat_name(target), hint])
	unit_acted.emit(current_unit, "grab")

func _try_boss_phase_skill(unit: CombatUnit, boss: BossData, target: CombatUnit) -> bool:
	var skill := boss.one_time_phase_skill
	if skill == null or unit.phase_skill_used:
		return false
	if unit.current_hp * 100 > boss.max_hp * boss.phase_skill_below_percent:
		return false
	if not perform_skill(unit, skill, target):
		return false
	unit.phase_skill_used = true
	unit_acted.emit(unit, "skill")
	return true

func _is_valid_enemy_target(target: CombatUnit) -> bool:
	return target != null and enemy_units.has(target) and not target.is_defeated()

func _perform_attack(attacker: CombatUnit, defender: CombatUnit) -> void:
	if defender == null or defender.is_defeated():
		return
	var damage := maxi(1, attacker.character_data.get_attack() - defender.character_data.get_defense() + randi_range(-3, 3))
	var old_hp := defender.current_hp
	defender.take_damage(damage)
	var dealt := old_hp - defender.current_hp
	_announce("%s hits %s for %d damage." % [get_combat_name(attacker), get_combat_name(defender), dealt])
	if defender.is_defeated():
		_on_unit_killed(defender)
		_check_battle_end()

func perform_skill(attacker: CombatUnit, skill: SkillData, target: CombatUnit) -> bool:
	if attacker == null or skill == null or target == null or target.is_defeated():
		return false
	if attacker.current_mp < skill.mp_cost:
		_announce("Not enough MP for %s." % skill.skill_name)
		return false
	if is_healing_skill(skill):
		if target.is_player != attacker.is_player or (skill.target_type == "self" and attacker != target):
			return false
		var healed := get_skill_healing(attacker, skill, target)
		if healed <= 0:
			_announce("%s is already at full HP." % get_combat_name(target))
			return false
		attacker.current_mp -= skill.mp_cost
		target.restore_hp(healed)
		_announce_recovery(attacker, skill.skill_name, target, healed)
	else:
		if target.is_player == attacker.is_player:
			return false
		attacker.current_mp -= skill.mp_cost
		var damage := maxi(1, skill.power + attacker.character_data.get_magic() / 5 - target.character_data.get_magic() / 10)
		var old_hp := target.current_hp
		target.take_damage(damage)
		_announce("%s uses %s on %s for %d damage." % [get_combat_name(attacker), skill.skill_name, get_combat_name(target), old_hp - target.current_hp])
		if target.is_defeated():
			_on_unit_killed(target)
			_check_battle_end()
	return true

static func is_healing_skill(skill: SkillData) -> bool:
	return skill != null and (skill.effect.to_lower() == "heal" or skill.target_type in ["single_party", "self"])

func get_skill_healing(caster: CombatUnit, skill: SkillData, target: CombatUnit) -> int:
	if caster == null or target == null or target.is_defeated() or not is_healing_skill(skill):
		return 0
	if caster.is_player != target.is_player or (skill.target_type == "self" and caster != target):
		return 0
	# Use the same capped amount in the target picker and when casting.
	var amount := maxi(1, skill.power + caster.character_data.get_magic() / 5)
	return clampi(amount, 0, maxi(0, target.character_data.max_hp - target.current_hp))

func get_item_recovery(item: ItemData, target: CombatUnit) -> Vector2i:
	if item == null or item.is_key_item or target == null or not target.is_player or target.is_defeated():
		return Vector2i.ZERO
	# The item menu and the actual action use the same caps.
	return Vector2i(
		clampi(item.hp_restore, 0, maxi(0, target.character_data.max_hp - target.current_hp)),
		clampi(item.mp_restore, 0, maxi(0, target.character_data.max_mp - target.current_mp)),
	)

func _use_item(user: CombatUnit, item_id: String, target: CombatUnit) -> bool:
	if item_id.is_empty() or InventoryManager.get_item_count(item_id) <= 0:
		return false
	var item_path := "res://data/items/%s.tres" % item_id
	if not ResourceLoader.exists(item_path):
		return false
	var item := load(item_path) as ItemData
	var recovery := get_item_recovery(item, target)
	if recovery == Vector2i.ZERO:
		return false
	if recovery.x > 0:
		target.restore_hp(recovery.x)
	if recovery.y > 0:
		target.restore_mp(recovery.y)
	InventoryManager.remove_item(item_id, 1)
	_announce_recovery(user, item.item_name, target, recovery.x, recovery.y)
	return true

static func format_recovery(recovery: Vector2i) -> String:
	var restored := PackedStringArray()
	if recovery.x > 0:
		restored.append("+%d HP" % recovery.x)
	if recovery.y > 0:
		restored.append("+%d MP" % recovery.y)
	return ", ".join(restored)

func _announce_recovery(user: CombatUnit, source_name: String, target: CombatUnit, hp_gained: int, mp_gained: int = 0) -> void:
	var restored := format_recovery(Vector2i(hp_gained, mp_gained))
	var suffix := " (%s)" % restored if not restored.is_empty() else ""
	_announce("%s uses %s on %s%s." % [get_combat_name(user), source_name, get_combat_name(target), suffix])

func _release_restraint(unit: CombatUnit, grant_immunity: bool = true) -> void:
	unit.is_restrained = false
	unit.restrained_by = null
	unit.struggle_attempts = 0
	unit.grab_immunity_turns = 1 if grant_immunity else 0

func _on_unit_killed(unit: CombatUnit) -> void:
	if unit == _approach_scout:
		scout_grab_target = null
	_release_restraint(unit, false)
	if not unit.is_player:
		for ally in party_units:
			if ally.is_restrained and ally.restrained_by == unit:
				_release_restraint(ally)
				_announce("%s breaks free as %s falls!" % [get_combat_name(ally), get_combat_name(unit)])
	unit_defeated.emit(unit)
	if not unit.is_player:
		if unit.character_data is EnemyData:
			var enemy := unit.character_data as EnemyData
			total_experience += enemy.experience_reward
			total_gold += enemy.gold_reward
			for item_id in enemy.get_random_loot():
				dropped_items[item_id] = int(dropped_items.get(item_id, 0)) + 1
		else:
			total_experience += 25
			total_gold += 10

func _check_battle_end() -> bool:
	if battle_over:
		return true
	if enemy_units.all(func(u: CombatUnit) -> bool: return u.is_defeated()):
		battle_over = true
		battle_ended.emit(true, {"experience": total_experience, "gold": total_gold, "items": dropped_items.duplicate()})
		return true
	if party_units.all(func(u: CombatUnit) -> bool: return u.is_defeated()):
		battle_over = true
		if not standard_recovery:
			for enemy in enemy_units:
				if not enemy.is_defeated():
					var event: DefeatEventData = DefeatEventManager.check_defeat_event(enemy.character_data, _get_party_names())
					if event != null:
						DefeatEventManager.start_defeat_event(event)
						DefeatEventManager.complete_defeat_event("unavoidable")
					break
		battle_ended.emit(false, {})
		return true
	return false

func get_combat_name(unit: CombatUnit) -> String:
	if unit == _approach_scout:
		return "Goblin Scout"
	var base_name := unit.character_data.display_name
	if unit.is_player:
		return base_name

	# Use formation order, including defeated enemies, so labels never change
	# as entries leave the target picker. Do not modify the character resource.
	var match_count := 0
	var member_number := 0
	for enemy in enemy_units:
		if enemy.character_data.display_name != base_name:
			continue
		match_count += 1
		if enemy == unit:
			member_number = match_count
	if match_count <= 1 or member_number == 0:
		return base_name
	var suffix := String.chr(64 + member_number) if member_number <= 26 else str(member_number)
	return "%s %s" % [base_name, suffix]

func get_valid_targets(unit: CombatUnit) -> Array[CombatUnit]:
	if unit.is_player:
		return enemy_units.filter(func(e: CombatUnit) -> bool: return not e.is_defeated())
	return party_units.filter(func(p: CombatUnit) -> bool: return not p.is_defeated())

func is_boss_battle() -> bool:
	return enemy_units.any(func(e: CombatUnit) -> bool: return e.character_data is BossData)

func get_bosses() -> Array[CombatUnit]:
	return enemy_units.filter(func(e: CombatUnit) -> bool: return e.character_data is BossData)

func _get_party_names() -> Array[String]:
	var names: Array[String] = []
	for unit in party_units:
		names.append(unit.character_data.display_name)
	return names

func _announce(message: String) -> void:
	combat_message.emit(message)
	print(message)
