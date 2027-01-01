extends RefCounted
class_name Combatant

var character_id: String = ""
var name: String = "Fighter"
var health: int = 100
var max_health: int = 100
var momentum: int = 10
var motive: int = 10
var skill: int = 3
var grit: int = 3
var round_grit_bonus: int = 0
var shield: int = 0
var wards: int = 0
var side: String = ""
var slot: int = 0
var covered_by_side: String = ""
var covered_by_slot: int = -1
var abilities: Array = []
var pending_spells: Array = []
var cast_marker: String = ""
var targeted_marker: String = ""


func duplicate_combatant() -> Combatant:
	var clone := Combatant.new()
	clone.character_id = character_id
	clone.name = name
	clone.health = health
	clone.max_health = max_health
	clone.momentum = momentum
	clone.motive = motive
	clone.skill = skill
	clone.grit = grit
	clone.round_grit_bonus = round_grit_bonus
	clone.shield = shield
	clone.wards = wards
	clone.side = side
	clone.slot = slot
	clone.covered_by_side = covered_by_side
	clone.covered_by_slot = covered_by_slot
	clone.abilities = abilities
	clone.pending_spells = pending_spells.duplicate(true)
	clone.cast_marker = cast_marker
	clone.targeted_marker = targeted_marker
	return clone


func is_empty() -> bool:
	return name.is_empty() and character_id.is_empty() and health == 0 and max_health == 0


func get_value(property: String, default_value: Variant = null) -> Variant:
	var value: Variant = _get(StringName(property))
	return default_value if value == null else value


func has(property: String) -> bool:
	return _get(StringName(property)) != null or str(property) in [
		"character_id", "name", "health", "max_health", "momentum", "motive", "skill",
		"grit", "round_grit_bonus", "shield", "wards", "side", "slot",
		"covered_by_side", "covered_by_slot", "abilities", "pending_spells",
		"_cast_marker", "_targeted_marker",
	]


func _get(property: StringName) -> Variant:
	match str(property):
		"character_id":
			return character_id
		"name":
			return name
		"health":
			return health
		"max_health":
			return max_health
		"momentum":
			return momentum
		"motive":
			return motive
		"skill":
			return skill
		"grit":
			return grit
		"round_grit_bonus":
			return round_grit_bonus
		"shield":
			return shield
		"wards":
			return wards
		"side":
			return side
		"slot":
			return slot
		"covered_by_side":
			return covered_by_side
		"covered_by_slot":
			return covered_by_slot
		"abilities":
			return abilities
		"pending_spells":
			return pending_spells
		"_cast_marker":
			return cast_marker
		"_targeted_marker":
			return targeted_marker
		_:
			return null


func _set(property: StringName, value: Variant) -> bool:
	match str(property):
		"character_id":
			character_id = str(value)
		"name":
			name = str(value)
		"health":
			health = int(value)
		"max_health":
			max_health = int(value)
		"momentum":
			momentum = int(value)
		"motive":
			motive = int(value)
		"skill":
			skill = int(value)
		"grit":
			grit = int(value)
		"round_grit_bonus":
			round_grit_bonus = int(value)
		"shield":
			shield = int(value)
		"wards":
			wards = int(value)
		"side":
			side = str(value)
		"slot":
			slot = int(value)
		"covered_by_side":
			covered_by_side = str(value)
		"covered_by_slot":
			covered_by_slot = int(value)
		"abilities":
			abilities = value
		"pending_spells":
			pending_spells = value
		"_cast_marker":
			cast_marker = str(value)
		"_targeted_marker":
			targeted_marker = str(value)
		_:
			return false
	return true
