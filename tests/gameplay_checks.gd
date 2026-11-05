extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var battle_script: Script = load("res://scripts/battle.gd")
	var battle = battle_script.new()
	battle.player = _combatant("Hero", 10)
	battle.enemy = _combatant("Goblin", 10)

	var attack := {
		"name": "Basic Attack",
		"cost": 3,
		"damage": 9,
		"momentum_bonus": 0,
	}
	battle._execute_ability(battle.player, battle.enemy, attack)
	if not _expect(battle.enemy["health"] == 91, "Equal stats should not overwhelm."):
		return
	if not _expect(battle.player["momentum"] == 7, "An ability should pay its Momentum cost."):
		return

	battle.player["momentum"] = 10
	battle.enemy["momentum"] = 7
	battle._execute_ability(battle.player, battle.enemy, attack)
	if not _expect(battle.enemy["health"] == 73, "Overwhelming damage should be doubled."):
		return

	var defender: Dictionary = _combatant("Defender", 4)
	defender["wards"] = 1
	defender["shield"] = 4
	defender["grit"] = 2
	battle._apply_damage(defender, 10)
	if not _expect(defender["health"] == 100, "A ward should cancel one incoming hit."):
		return
	if not _expect(defender["wards"] == 0, "A ward should be consumed by a hit."):
		return
	battle._apply_damage(defender, 10)
	if not _expect(defender["health"] == 96, "Shield and Grit should reduce incoming damage."):
		return

	battle.player["momentum"] = 0
	battle.enemy["momentum"] = 5
	battle._finish_action()
	if not _expect(battle.player["momentum"] == 10, "A new round should restore Momentum."):
		return
	if not _expect(battle.enemy["momentum"] == 15, "A new round should refresh both combatants."):
		return

	if not _expect(load("res://scenes/world.tscn") != null, "The overworld scene should load."):
		return
	if not _expect(load("res://scenes/battle.tscn") != null, "The battle scene should load."):
		return
	battle.free()
	print("Gameplay checks passed.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true


func _combatant(character_name: String, current_momentum: int) -> Dictionary:
	return {
		"name": character_name,
		"health": 100,
		"max_health": 100,
		"momentum": current_momentum,
		"motive": 10,
		"skill": 3,
		"shield": 0,
		"wards": 0,
		"grit": 0,
	}
