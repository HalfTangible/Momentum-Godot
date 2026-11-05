extends Node

var current_enemy_name := "Goblin"
var active_encounter_id := ""
var return_position := Vector2.ZERO
var has_return_position := false
var defeated_encounters: Array[String] = []
var last_battle_won := false
var has_battle_result := false


func begin_battle(enemy_name: String, encounter_id: String, player_position: Vector2) -> void:
	current_enemy_name = enemy_name
	active_encounter_id = encounter_id
	return_position = player_position
	has_return_position = true
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


func finish_battle(won: bool) -> void:
	last_battle_won = won
	has_battle_result = true
	if not active_encounter_id.is_empty() and not defeated_encounters.has(active_encounter_id):
		defeated_encounters.append(active_encounter_id)
	active_encounter_id = ""
	get_tree().change_scene_to_file("res://scenes/world.tscn")
