extends Node2D

const FOREST := "res://scenes/World/DarkForestTrail.tscn"
const LEGACY := ["goblin_caves_lookouts", "goblin_caves_patrol", "goblin_caves_guard"]
const CLEARED := "encounter_goblin_caves_guard"
const LEDGER := "goblin_caves_ledger_recovered"
const CHAPTER_COMPLETE := "greyhaven_chapter_one_complete"
const VAULT_LOOT := "goblin_caves_vault_loot"
const ENTRY_EXIT := Vector2(720, 1168)
const LEDGER_CHECKPOINT := Vector2(720, 387)
const WAYPOINT := preload("res://scenes/World/greyhaven_waypoint.gd")
const PATROL := preload("res://scenes/World/cave_patrol.gd")
const CAPTURE := preload("res://scenes/World/cave_capture.gd")
const PATROL_STATE := preload("res://scenes/World/cave_patrol_state.gd")
const RESCUE_LATCH := Vector2(1007, 301)
const RESCUE_CHECKPOINT := Vector2(1007, 335)
const TUTORIAL := preload("res://scenes/World/dungeon_tutorial.gd")
const CHEST := preload("res://scenes/World/treasure_chest.tscn")
const ENEMY := [
	"res://data/characters/cave_lookout.tres",
	"res://data/characters/cave_skirmisher.tres",
	"res://data/characters/cave_guard.tres",
	"res://data/characters/cave_elite.tres",
]
const TIER_NAMES := ["Goblin Lookouts", "Goblin Skirmishers", "Goblin Guards", "Elite Goblin Sentry"]
# x, y, party size. Routes oscillate horizontally, inside their own lanes.
const FORMATIONS := [
	[Vector3i(395, 813, 1), Vector3i(507, 814, 2), Vector3i(620, 788, 1), Vector3i(830, 798, 2),
	 Vector3i(1020, 814, 1), Vector3i(430, 741, 2), Vector3i(934, 736, 1)],
	[Vector3i(383, 659, 1), Vector3i(526, 683, 2), Vector3i(641, 660, 1), Vector3i(831, 680, 2),
	 Vector3i(1038, 667, 1), Vector3i(487, 599, 2), Vector3i(904, 608, 1)],
	[Vector3i(385, 549, 1), Vector3i(530, 551, 2), Vector3i(642, 571, 1), Vector3i(829, 566, 2),
	 Vector3i(1034, 541, 1), Vector3i(459, 480, 2), Vector3i(961, 474, 1)],
	[Vector3i(592, 480, 1), Vector3i(720, 487, 1), Vector3i(849, 480, 1)],
]

var _legacy_cleared := false

func _ready() -> void:
	GameState.world_progress.current_scene = scene_file_path
	if "goblin_caves" not in GameState.world_progress.visited_areas:
		GameState.world_progress.visited_areas.append("goblin_caves")
	var events: Array = GameState.world_progress.completed_events
	var elites_defeated := 0
	for i in range(FORMATIONS[3].size()):
		if "encounter_" + patrol_id(3, i) in events:
			elites_defeated += 1
	# The old inner guard flag still unlocks the vault for returning players
	# and remains the rest of the chapter's completion flag.
	_legacy_cleared = CLEARED in events and elites_defeated == 0
	var vault_open := CLEARED in events or elites_defeated == FORMATIONS[3].size()
	if vault_open and CLEARED not in events:
		events.append(CLEARED)
		SaveManager.save_game()
	_restore_arrival(vault_open)
	var pending: Variant = GameState.world_progress.get("pending_encounter")
	if pending is Dictionary and str(pending.get("id", "")).begins_with("goblin_caves_"):
		GameState.world_progress.erase("pending_encounter")
	$Bounds/GuardGate.set_deferred("disabled", vault_open)
	$GuardGateArt.visible = not vault_open
	var exit := WAYPOINT.new()
	exit.name = "BackToForest"
	exit.position = ENTRY_EXIT
	exit.inspected.connect(_return_to_forest)
	$Gameplay.add_child(exit)
	_refresh_patrols()
	TimeManager.time_changed.connect(_on_cave_clock_changed)
	var capture: Variant = GameState.world_progress.get("dungeon_capture")
	if GameState.hero_captured and capture is Dictionary and capture.get("origin") == scene_file_path:
		if PATROL_STATE.rescued():
			$HoldingRoom/Captives.hide()
		var escape := CAPTURE.new()
		escape.name = "CaveEscape"
		add_child(escape)
		escape.begin(self, capture)
		return
	if vault_open:
		_add_vault()
		_add_rescue()
	else:
		_compact_patrol_hud()
		$HUD/Objective.text = "South exit (Z). Patrols optional.\nNorth vault: defeat the elites (%d/3)." % elites_defeated
	TUTORIAL.show_if_unseen(self, $Gameplay/Player)

func _compact_patrol_hud() -> void:
	# The vault and capture sequence have separate HUD layouts.
	$HUD/Backdrop.offset_bottom = 117
	$HUD/AreaName.offset_top = 20
	$HUD/AreaName.add_theme_font_size_override("font_size", 22)
	$HUD/Controls.offset_top = 46
	$HUD/Controls.add_theme_font_size_override("font_size", 15)
	$HUD/Objective.offset_top = 69
	$HUD/Objective.add_theme_font_size_override("font_size", 15)
	var camera := $Gameplay/Player/Camera2D as Camera2D
	camera.offset.y = -39
	camera.reset_smoothing()
	camera.force_update_scroll()

func _on_cave_clock_changed(_hour: int, _minute: int) -> void:
	if get_tree().current_scene == self and not PATROL_STATE.rescued():
		_refresh_patrols()

func _refresh_patrols() -> void:
	if _legacy_cleared:
		return
	var events: Array = GameState.world_progress.completed_events
	var deadlines := PATROL_STATE.patrol_deadlines()
	var now := TimeManager.get_game_minute()
	var rescued := PATROL_STATE.rescued()
	var changed := false
	for tier in range(FORMATIONS.size()):
		if (tier == 0 and ("encounter_" + LEGACY[0] in events or "encounter_" + LEGACY[1] in events)) \
			or (tier == 1 and "encounter_" + LEGACY[1] in events):
			continue
		for index in range(FORMATIONS[tier].size()):
			var id := patrol_id(tier, index)
			var flag := "encounter_" + id
			var formation: Vector3i = FORMATIONS[tier][index]
			if flag in events:
				if tier == 3 or rescued:
					continue
				# Older saves with individually cleared patrols start a full timer
				# when they first revisit this cave on a build with respawns.
				if not deadlines.has(id):
					deadlines[id] = now + PATROL_STATE.RESPAWN_MINUTES
					changed = true
				if now < int(deadlines[id]):
					continue
				if not PATROL.has_room_to_respawn($Gameplay/Player.position, _patrol_origin(tier, formation), _patrol_path(tier, index), formation.z):
					continue
				events.erase(flag)
				deadlines.erase(id)
				changed = true
			if not $Gameplay.has_node("Encounter_" + id):
				_add_patrol(tier, index, id, formation)
	if changed:
		SaveManager.save_game()

func _patrol_origin(tier: int, formation: Vector3i) -> Vector2:
	return Vector2(formation.x, formation.y + [210, 125, 0, 0][tier])

func _patrol_path(tier: int, index: int) -> Vector2:
	return Vector2(19.0 if tier == 3 else 25.0, float(index % 3 - 1) * 7.0)

func patrol_id(tier: int, index: int) -> String:
	return "goblin_caves_%s_%02d" % [["lookout", "skirmisher", "guard", "elite"][tier], index + 1]

func _restore_arrival(vault_open: bool) -> void:
	var saved: Variant = GameState.world_progress.get("return_position", [])
	if not saved is Array or saved.size() != 2:
		return
	if not (saved[0] is float or saved[0] is int) or not (saved[1] is float or saved[1] is int):
		return
	var at := Vector2(float(saved[0]), float(saved[1]))
	if vault_open and Rect2(934, 250 if PATROL_STATE.rescued() else 317, 150, 154 if PATROL_STATE.rescued() else 87).has_point(at):
		$Gameplay/Player.position = at
	elif Rect2(338, 371 if vault_open else 460, 758, 837 if vault_open else 748).has_point(at):
		$Gameplay/Player.position = at
	elif Rect2(338, 371, 758, 89).has_point(at) and not vault_open:
		$Gameplay/Player.position = Vector2(720, 520)

func _add_patrol(tier: int, index: int, id: String, formation: Vector3i) -> void:
	var group := PATROL.new()
	group.name = "Encounter_" + id
	group.encounter_id = id
	group.encounter_name = TIER_NAMES[tier]
	group.enemy_path = ENEMY[tier]
	for _member in range(formation.z):
		group.enemy_paths.append(group.enemy_path)
	group.capture_on_defeat = true
	group.position = _patrol_origin(tier, formation)
	group.patrol_path = _patrol_path(tier, index)
	group.phase = float(index) * 0.9
	group.sprite_tier = tier
	$Gameplay.add_child(group)

func _add_vault() -> void:
	if LEDGER not in GameState.world_progress.completed_events:
		var cache := WAYPOINT.new()
		cache.name = "LedgerCache"
		cache.position = Vector2(765, 384)
		cache.inspected.connect(_inspect_cache)
		$Gameplay.add_child(cache)
	var chest := CHEST.instantiate()
	chest.name = "VaultLoot"
	chest.position = Vector2(693, 384)
	chest.chest_id = VAULT_LOOT
	chest.item_id = "large_potion"
	chest.amount = 2
	chest.looted.connect(_show_loot.bind(chest))
	$Gameplay.add_child(chest)
	if GameState.is_chest_open(VAULT_LOOT):
		chest.remove_from_group("interactable")
	_update_ledger_objective()

func _add_rescue() -> void:
	if PATROL_STATE.rescued():
		_open_holding_room()
		return
	$HUD/Backdrop.offset_bottom = 213
	$HUD/Rescue.visible = true
	var latch := WAYPOINT.new()
	latch.name = "CaptivesLatch"
	latch.position = RESCUE_LATCH
	latch.inspected.connect(_rescue_captives)
	$Gameplay.add_child(latch)

func _rescue_captives(_key: String) -> void:
	if PATROL_STATE.rescued():
		return
	GameState.world_progress.erase(PATROL_STATE.KEY)
	GameState.world_progress["return_position"] = [RESCUE_CHECKPOINT.x, RESCUE_CHECKPOINT.y]
	GameState.record_completed_event(PATROL_STATE.RESCUED)
	var latch := $Gameplay/CaptivesLatch
	latch.remove_from_group("interactable")
	latch.queue_free()
	_open_holding_room()
	$HUD/Rescue.text = "Captives freed. Defeated patrols will not return."

func _open_holding_room() -> void:
	$Bounds/CellBars.set_deferred("disabled", true)
	$HoldingRoom/Captives.hide()
	$HoldingRoom/Bars.hide()
	$HoldingRoom/LatchArt.hide()

func _show_loot(chest: Area2D) -> void:
	# Open chest art stays, but the chest must not eat Z meant for the ledger.
	chest.remove_from_group("interactable")
	_update_ledger_objective()
	var item_id := str(chest.get("item_id"))
	var item := load("res://data/items/%s.tres" % item_id) as ItemData
	var reward_name := item.item_name if item != null and not item.item_name.is_empty() else item_id.capitalize()
	$HUD/VaultLootNotice/Message.text = "Found: %s x%d" % [reward_name, int(chest.get("amount"))]
	$HUD/VaultLootNotice.show()
	$HUD/VaultLootNotice/Timeout.start()

func _inspect_cache(_key: String) -> void:
	if CLEARED not in GameState.world_progress.completed_events or LEDGER in GameState.world_progress.completed_events:
		return
	if not SaveManager.save_world_milestone(LEDGER, LEDGER_CHECKPOINT):
		$HUD/Objective.text = "Ledger not saved.\nPress Z at the stone to retry."
		return
	# The stone is permanent scenery; only the completed interaction goes away.
	var cache := $Gameplay/LedgerCache
	cache.remove_from_group("interactable")
	cache.queue_free()
	_update_ledger_objective()

func _update_ledger_objective() -> void:
	if CHAPTER_COMPLETE in GameState.world_progress.completed_events:
		$HUD/Objective.text = "Blake has the ledger. Press Z at the south end to leave."
	elif LEDGER in GameState.world_progress.completed_events:
		$HUD/Objective.text = "Ledger recovered. Return south.\nZ at exit. Report to Captain Blake."
	else:
		var objective := "Find the ledger at the violet stone (Z)."
		if not GameState.is_chest_open(VAULT_LOOT):
			objective += "\nOptional: vault chest (Z)."
		$HUD/Objective.text = objective

func _return_to_forest(_key: String) -> void:
	if get_tree().change_scene_to_file(FOREST) == OK:
		GameState.world_progress["return_position"] = [720.0, 529.0]
