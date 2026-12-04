
extends Node

signal bond_increased(character: String, new_bond: int, max_bond: int)
signal bond_level_increased(character: String, new_level: int)
signal bond_event_triggered(character: String, event_type: String)

const MAX_BOND = 1000
const BOND_LEVEL_THRESHOLD = 200  # Points per level (0-4 = 5 levels)
const MAX_BOND_LEVEL = 5

# Companion bonds live in GameState, which SaveManager restores on Continue.
# A second in-memory copy would start at zero after restarting the game.
func get_bond_points(character_name: String) -> int:
	var companion: Variant = GameState.companions.get(character_name)
	if companion is Dictionary:
		return clampi(int(companion.get("bond", 0)), 0, MAX_BOND)
	return 0

## Increase bond with a character.
func increase_bond(character_name: String, amount: int = 10) -> void:
	if not GameState.companions.has(character_name) or amount <= 0:
		return
	var old_level := get_bond_level(character_name)
	var points := mini(MAX_BOND, get_bond_points(character_name) + amount)
	GameState.companions[character_name]["bond"] = points
	var new_level := get_bond_level(character_name)
	if new_level > old_level:
		bond_level_increased.emit(character_name, new_level)
		_trigger_bond_event(character_name, new_level)
	bond_increased.emit(character_name, points, MAX_BOND)

## Decrease bond with a character.
func decrease_bond(character_name: String, amount: int = 10) -> void:
	if not GameState.companions.has(character_name) or amount <= 0:
		return
	var points := maxi(0, get_bond_points(character_name) - amount)
	GameState.companions[character_name]["bond"] = points
	bond_increased.emit(character_name, points, MAX_BOND)

## Get bond level (0-5).
func get_bond_level(character_name: String) -> int:
	return mini(MAX_BOND_LEVEL, floori(float(get_bond_points(character_name)) / BOND_LEVEL_THRESHOLD))

## Get bond percentage for current level.
func get_bond_percentage(character_name: String) -> float:
	var level := get_bond_level(character_name)
	if level == MAX_BOND_LEVEL:
		return 100.0
	var progress := get_bond_points(character_name) - level * BOND_LEVEL_THRESHOLD
	return float(progress) / BOND_LEVEL_THRESHOLD * 100.0

## Get stat bonus from bond level
func get_bond_stat_bonus(character_name: String, stat: String) -> int:
	var level = get_bond_level(character_name)
	if level == 0:
		return 0
	
	# Bonuses scale with bond level
	match stat:
		"attack":
			return level * 2
		"defense":
			return level * 2
		"magic":
			return level * 3
		"speed":
			return level * 1
		"max_hp":
			return level * 10
		_:
			return 0

## Trigger special bond event
func _trigger_bond_event(character_name: String, level: int) -> void:
	var event_type = "bond_level_%d" % level
	
	match level:
		1:
			print("%s: First bond level reached! Trust is building." % character_name)
			EventManager.set_event_flag("bond_" + character_name + "_level_1")
		2:
			print("%s: Growing closer... Bond is strengthening." % character_name)
			EventManager.set_event_flag("bond_" + character_name + "_level_2")
		3:
			print("%s: Deep connection formed. Special dialogue available." % character_name)
			EventManager.set_event_flag("bond_" + character_name + "_level_3")
		4:
			print("%s: Unshakeable bond. They'll fight harder for you." % character_name)
			EventManager.set_event_flag("bond_" + character_name + "_level_4")
		5:
			print("%s: Maximum bond reached! They're your trusted ally." % character_name)
			EventManager.set_event_flag("bond_" + character_name + "_level_5")
	
	bond_event_triggered.emit(character_name, event_type)

## Get all character bonds
func get_all_bonds() -> Dictionary:
	var bonds := {}
	for character_name in GameState.companions:
		bonds[character_name] = {
			"points": get_bond_points(character_name),
			"level": get_bond_level(character_name),
			"events_triggered": [],
		}
	return bonds

## Apply bond stat modifiers to a character
func apply_bond_modifiers(character: CharacterData) -> void:
	var bonus = get_bond_stat_bonus(character.display_name, "attack")
	character.attack += bonus
	
	bonus = get_bond_stat_bonus(character.display_name, "defense")
	character.defense += bonus
	
	bonus = get_bond_stat_bonus(character.display_name, "magic")
	character.magic += bonus
	
	bonus = get_bond_stat_bonus(character.display_name, "speed")
	character.speed += bonus
	
	bonus = get_bond_stat_bonus(character.display_name, "max_hp")
	character.max_hp += bonus
