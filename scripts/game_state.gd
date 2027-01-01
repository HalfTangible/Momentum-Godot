extends Node

const WORLD_SCENE := "res://scenes/world.tscn"
const COMBAT_TEST_SCENE := "res://scenes/debug/combat_test_room.tscn"
const MAX_PARTY_SIZE := 4
const DEFAULT_PARTY_PATH := "res://data/characters/hero.tres"

var current_enemy_name := "Goblin"
var current_enemy_names: Array[String] = ["Goblin"]
var active_encounter_id := ""
var return_position := Vector2.ZERO
var has_return_position := false
var defeated_encounters: Array[String] = []
var cleared_encounters: Array[String] = []
var party_health: Array[int] = []
var last_battle_won := false
var has_battle_result := false
var combat_test_mode := false
var combat_test_player_setup: Dictionary = {}
var combat_test_enemy_setup: Dictionary = {}
var combat_test_player_setups: Array[Dictionary] = []
var combat_test_enemy_setups: Array[Dictionary] = []
var party_sheet_paths: Array[String] = [DEFAULT_PARTY_PATH]
var pending_world_battle := false
var active_battle: Node = null
var encounter_position := Vector2.ZERO
var current_map_path := WORLD_SCENE
var overworld_host: Node = null


func _ready() -> void:
	_sync_party_health()


func begin_battle(enemy_name: String, encounter_id: String, player_position: Vector2) -> void:
	begin_party_battle([enemy_name], encounter_id, player_position)


func begin_party_battle(enemy_names: Array, encounter_id: String, player_position: Vector2) -> void:
	combat_test_mode = false
	current_enemy_names = _normalize_enemy_names(enemy_names)
	current_enemy_name = current_enemy_names[0]
	active_encounter_id = encounter_id
	return_position = player_position
	has_return_position = true
	_start_world_battle()


func begin_combat_test(player_setup: Variant, enemy_setup: Variant) -> void:
	combat_test_mode = true
	combat_test_player_setups = _normalize_setup_list(player_setup)
	combat_test_enemy_setups = _normalize_setup_list(enemy_setup)
	combat_test_player_setup = combat_test_player_setups[0] if not combat_test_player_setups.is_empty() else {}
	combat_test_enemy_setup = combat_test_enemy_setups[0] if not combat_test_enemy_setups.is_empty() else {}
	current_enemy_name = str(combat_test_enemy_setup.get("name", "Enemy"))
	current_enemy_names = []
	for setup in combat_test_enemy_setups:
		current_enemy_names.append(str(setup.get("name", "Enemy")))
	if current_enemy_names.is_empty():
		current_enemy_names = ["Enemy"]
	active_encounter_id = ""
	pending_world_battle = true
	get_tree().change_scene_to_file(WORLD_SCENE)


func rematch_combat_test() -> void:
	if not combat_test_mode:
		return
	pending_world_battle = true
	get_tree().change_scene_to_file(WORLD_SCENE)


func return_to_combat_test() -> void:
	combat_test_mode = true
	get_tree().change_scene_to_file(COMBAT_TEST_SCENE)


func register_overworld(host: Node) -> void:
	overworld_host = host
	if host != null and not str(host.scene_file_path).is_empty():
		current_map_path = host.scene_file_path


func unregister_overworld(host: Node) -> void:
	if overworld_host == host:
		overworld_host = null
		if active_battle != null and not is_instance_valid(active_battle):
			active_battle = null


func current_overworld() -> Node:
	if overworld_host != null and is_instance_valid(overworld_host):
		return overworld_host
	return null


func finish_battle(won: bool) -> void:
	last_battle_won = won
	has_battle_result = true
	if combat_test_mode:
		active_battle = null
		return_to_combat_test()
		return
	var host := current_overworld()
	if host != null and host.has_method("end_overworld_battle"):
		host.end_overworld_battle(won)
		return
	push_error("Cannot finish a battle without a registered overworld host.")
	complete_overworld_battle(won)


func complete_overworld_battle(won: bool) -> void:
	last_battle_won = won
	has_battle_result = true
	if won and not active_encounter_id.is_empty():
		mark_encounter_cleared(active_encounter_id)
	active_encounter_id = ""
	active_battle = null
	pending_world_battle = false


func current_battle() -> Node:
	if active_battle != null and is_instance_valid(active_battle):
		return active_battle
	var host := current_overworld()
	if host != null and host.has_method("get_battle"):
		return host.get_battle()
	return null


func _start_world_battle() -> void:
	var host := current_overworld()
	if host != null and host.has_method("start_overworld_battle"):
		host.start_overworld_battle()
		return
	pending_world_battle = true
	get_tree().change_scene_to_file(current_map_path)


func has_combat_test_setup() -> bool:
	return combat_test_mode \
		and not combat_test_player_setups.is_empty() \
		and not combat_test_enemy_setups.is_empty()


func apply_combatant_setup(combatant: Dictionary, setup: Dictionary) -> Dictionary:
	if setup.is_empty():
		return combatant
	if setup.has("name"):
		combatant["name"] = str(setup["name"])
	if setup.has("max_health"):
		combatant["max_health"] = int(setup["max_health"])
	if setup.has("health"):
		combatant["health"] = clampi(int(setup["health"]), 0, int(combatant["max_health"]))
	else:
		combatant["health"] = int(combatant["max_health"])
	if setup.has("momentum"):
		combatant["momentum"] = int(setup["momentum"])
	if setup.has("skill"):
		combatant["skill"] = int(setup["skill"])
	if setup.has("grit"):
		combatant["grit"] = clamp_grit(int(setup["grit"]))
	else:
		combatant["grit"] = clamp_grit(int(combatant.get("grit", 0)))
	if setup.has("motive"):
		combatant["motive"] = clamp_motive(int(setup["motive"]))
	else:
		combatant["motive"] = clamp_motive(int(combatant.get("motive", 1)))
	if setup.has("shield"):
		combatant["shield"] = int(setup["shield"])
	if setup.has("wards"):
		combatant["wards"] = clamp_ward(setup["wards"])
	else:
		combatant["wards"] = clamp_ward(combatant.get("wards", 0))
	combatant["motive"] = clamp_motive(int(combatant.get("motive", 1)))
	return combatant


func clamp_motive(value: int) -> int:
	return maxi(1, value)


func clamp_grit(value: int) -> int:
	return maxi(0, value)


func clamp_ward(value: Variant) -> int:
	if value is bool:
		return 1 if value else 0
	return 1 if int(value) > 0 else 0


func get_party_size() -> int:
	return party_sheet_paths.size()


func get_party_sheet_paths() -> Array[String]:
	return party_sheet_paths.duplicate()


func get_party_member_path(index: int) -> String:
	if index < 0 or index >= party_sheet_paths.size():
		return ""
	return party_sheet_paths[index]


func set_party(paths: Array) -> void:
	var cleaned: Array[String] = []
	for path in paths:
		var sheet_path := str(path).strip_edges()
		if sheet_path.is_empty():
			continue
		cleaned.append(sheet_path)
		if cleaned.size() >= MAX_PARTY_SIZE:
			break
	if cleaned.is_empty():
		cleaned = [DEFAULT_PARTY_PATH]
	party_sheet_paths = cleaned
	_sync_party_health()


func add_party_member(path: String) -> bool:
	var sheet_path := str(path).strip_edges()
	if sheet_path.is_empty() or party_sheet_paths.size() >= MAX_PARTY_SIZE:
		return false
	party_sheet_paths.append(sheet_path)
	_sync_party_health()
	return true


func remove_party_member(index: int) -> bool:
	if party_sheet_paths.size() <= 1:
		return false
	if index < 0 or index >= party_sheet_paths.size():
		return false
	party_sheet_paths.remove_at(index)
	_sync_party_health()
	return true


func swap_party_members(first_index: int, second_index: int) -> bool:
	if first_index < 0 or second_index < 0:
		return false
	if first_index >= party_sheet_paths.size() or second_index >= party_sheet_paths.size():
		return false
	if first_index == second_index:
		return true
	var held := party_sheet_paths[first_index]
	party_sheet_paths[first_index] = party_sheet_paths[second_index]
	party_sheet_paths[second_index] = held
	return true


func reset_party_to_hero() -> void:
	party_sheet_paths = [DEFAULT_PARTY_PATH]
	_sync_party_health()


func mark_encounter_cleared(encounter_id: String) -> void:
	var cleaned := encounter_id.strip_edges()
	if cleaned.is_empty():
		return
	if not cleared_encounters.has(cleaned):
		cleared_encounters.append(cleaned)
	if not defeated_encounters.has(cleaned):
		defeated_encounters.append(cleaned)


func is_encounter_cleared(encounter_id: String) -> bool:
	return cleared_encounters.has(encounter_id) or defeated_encounters.has(encounter_id)


func reset_runtime_progress() -> void:
	cleared_encounters.clear()
	defeated_encounters.clear()
	has_return_position = false
	return_position = Vector2.ZERO
	reset_party_to_hero()


func export_party_save_data() -> Array[Dictionary]:
	_sync_party_health()
	var party: Array[Dictionary] = []
	for index in range(party_sheet_paths.size()):
		party.append({
			"sheet_path": party_sheet_paths[index],
			"health": party_health[index],
		})
	return party


func import_save_data(parsed: Dictionary) -> bool:
	var saved_party: Variant = parsed.get("party", [])
	var saved_cleared: Variant = parsed.get("cleared_encounters", [])
	if not saved_party is Array or not saved_cleared is Array:
		return false
	var paths: Array[String] = []
	var healths: Array[int] = []
	for entry in saved_party:
		if not entry is Dictionary:
			return false
		var sheet_path := str(entry.get("sheet_path", "")).strip_edges()
		if sheet_path.is_empty():
			return false
		paths.append(sheet_path)
		healths.append(maxi(0, int(entry.get("health", 0))))
	if paths.is_empty():
		reset_party_to_hero()
	else:
		set_party(paths)
		party_health = healths
		_sync_party_health()
	cleared_encounters.clear()
	defeated_encounters.clear()
	for encounter_id in saved_cleared:
		mark_encounter_cleared(str(encounter_id))
	return true


func _sync_party_health() -> void:
	while party_health.size() < party_sheet_paths.size():
		var sheet: CharacterSheet = load(party_sheet_paths[party_health.size()]) as CharacterSheet
		party_health.append(sheet.max_health if sheet != null else 100)
	while party_health.size() > party_sheet_paths.size():
		party_health.remove_at(party_health.size() - 1)


func get_party_runtime_combatants() -> Array[Dictionary]:
	var combatants: Array[Dictionary] = []
	for path in party_sheet_paths:
		var sheet: CharacterSheet = load(path) as CharacterSheet
		if sheet == null:
			sheet = load(DEFAULT_PARTY_PATH) as CharacterSheet
		combatants.append(sheet.create_runtime_combatant())
	if combatants.is_empty():
		var fallback: CharacterSheet = load(DEFAULT_PARTY_PATH)
		combatants.append(fallback.create_runtime_combatant())
	return combatants


func _normalize_setup(setup: Dictionary) -> Dictionary:
	var normalized := setup.duplicate(true)
	if normalized.has("motive"):
		normalized["motive"] = clamp_motive(int(normalized["motive"]))
	if normalized.has("grit"):
		normalized["grit"] = clamp_grit(int(normalized["grit"]))
	if normalized.has("wards"):
		normalized["wards"] = clamp_ward(normalized["wards"])
	return normalized


func _normalize_setup_list(setup: Variant) -> Array[Dictionary]:
	var setups: Array[Dictionary] = []
	if setup is Array:
		for entry in setup:
			if entry is Dictionary and not entry.is_empty():
				setups.append(_normalize_setup(entry))
			if setups.size() >= MAX_PARTY_SIZE:
				break
	elif setup is Dictionary and not setup.is_empty():
		setups.append(_normalize_setup(setup))
	if setups.is_empty():
		setups.append({})
	return setups


func _normalize_enemy_names(enemy_names: Array) -> Array[String]:
	var names: Array[String] = []
	for enemy_name in enemy_names:
		var cleaned := str(enemy_name).strip_edges()
		if cleaned.is_empty():
			continue
		names.append(cleaned)
		if names.size() >= MAX_PARTY_SIZE:
			break
	if names.is_empty():
		names.append("Goblin")
	return names
