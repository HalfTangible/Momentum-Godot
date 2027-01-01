extends Resource
class_name CharacterSheet

@export var character_id: String = ""
@export var character_name: String = "Unnamed"
@export_range(1, 9999) var max_health: int = 100
@export_range(-999, 999) var starting_momentum: int = 10
@export_range(1, 999) var motive: int = 10
@export_range(0, 999) var skill: int = 3
@export_range(0, 999) var grit: int = 3
@export var abilities: Array[AbilityDefinition] = []


func create_runtime_combatant() -> Combatant:
	var combatant := Combatant.new()
	combatant.character_id = character_id
	combatant.name = character_name
	combatant.health = max_health
	combatant.max_health = max_health
	combatant.momentum = starting_momentum
	combatant.motive = maxi(1, motive)
	combatant.skill = skill
	combatant.shield = 0
	combatant.wards = 0
	combatant.grit = maxi(0, grit)
	combatant.round_grit_bonus = 0
	combatant.covered_by_side = ""
	combatant.covered_by_slot = -1
	combatant.abilities = abilities.duplicate()
	combatant.pending_spells = []
	return combatant
