extends Resource
class_name CharacterSheet

@export var character_name: String = "Unnamed"
@export_range(1, 9999) var max_health: int = 100
@export_range(-999, 999) var starting_momentum: int = 10
@export_range(1, 999) var motive: int = 10
@export_range(0, 999) var means: int = 10
@export_range(0, 999) var skill: int = 3
@export_range(0, 999) var grit: int = 3
@export var abilities: Array[AbilityDefinition] = []


func create_runtime_combatant() -> Dictionary:
	return {
		"name": character_name,
		"health": max_health,
		"max_health": max_health,
		"momentum": starting_momentum,
		"motive": maxi(1, motive),
		"means": means,
		"skill": skill,
		"shield": 0,
		"wards": 0,
		"grit": maxi(0, grit),
		"round_grit_bonus": 0,
		"covered_by_side": "",
		"covered_by_slot": -1,
		"abilities": abilities.duplicate(),
		"pending_spells": [],
	}
