extends Node

const BATTLE_SCENE := "res://scenes/battle.tscn"
const WORLD_SCENE := "res://scenes/world.tscn"
const COMBAT_TEST_SCENE := "res://scenes/debug/combat_test_room.tscn"

var current_enemy_name := "Goblin"
var active_encounter_id := ""
var return_position := Vector2.ZERO
var has_return_position := false
var defeated_encounters: Array[String] = []
var last_battle_won := false
var has_battle_result := false
var combat_test_mode := false
var combat_test_player_setup: Dictionary = {}
var combat_test_enemy_setup: Dictionary = {}


func begin_battle(enemy_name: String, encounter_id: String, player_position: Vector2) -> void:
	combat_test_mode = false
	current_enemy_name = enemy_name
	active_encounter_id = encounter_id
	return_position = player_position
	has_return_position = true
	get_tree().change_scene_to_file(BATTLE_SCENE)


func begin_combat_test(player_setup: Dictionary, enemy_setup: Dictionary) -> void:
	combat_test_mode = true
	combat_test_player_setup = _normalize_setup(player_setup)
	combat_test_enemy_setup = _normalize_setup(enemy_setup)
	current_enemy_name = str(enemy_setup.get("name", "Enemy"))
	active_encounter_id = ""
	get_tree().change_scene_to_file(BATTLE_SCENE)


func rematch_combat_test() -> void:
	if not combat_test_mode:
		return
	get_tree().change_scene_to_file(BATTLE_SCENE)


func return_to_combat_test() -> void:
	combat_test_mode = true
	get_tree().change_scene_to_file(COMBAT_TEST_SCENE)


func finish_battle(won: bool) -> void:
	last_battle_won = won
	has_battle_result = true
	if combat_test_mode:
		return_to_combat_test()
		return
	if not active_encounter_id.is_empty() and not defeated_encounters.has(active_encounter_id):
		defeated_encounters.append(active_encounter_id)
	active_encounter_id = ""
	get_tree().change_scene_to_file(WORLD_SCENE)


func has_combat_test_setup() -> bool:
	return combat_test_mode \
		and not combat_test_player_setup.is_empty() \
		and not combat_test_enemy_setup.is_empty()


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
	if setup.has("motive"):
		combatant["motive"] = clamp_motive(int(setup["motive"]))
	else:
		combatant["motive"] = clamp_motive(int(combatant.get("motive", 1)))
	if setup.has("shield"):
		combatant["shield"] = int(setup["shield"])
	if setup.has("wards"):
		combatant["wards"] = int(setup["wards"])
	combatant["motive"] = clamp_motive(int(combatant.get("motive", 1)))
	return combatant


func clamp_motive(value: int) -> int:
	return maxi(1, value)


func _normalize_setup(setup: Dictionary) -> Dictionary:
	var normalized := setup.duplicate(true)
	if normalized.has("motive"):
		normalized["motive"] = clamp_motive(int(normalized["motive"]))
	return normalized
