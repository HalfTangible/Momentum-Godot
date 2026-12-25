extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var battle_script: Script = load("res://scripts/battle.gd")
	var battle = battle_script.new()
	battle.player = _combatant("Hero", 10)
	battle.enemy = _combatant("Goblin", 10)

	var basic_attack: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	battle._execute_ability(battle.player, battle.enemy, basic_attack)
	if not _expect(battle.enemy["health"] == 91, "Equal stats should not overwhelm."):
		return
	if not _expect(battle.player["momentum"] == 7, "An immediate ability pays its cost once."):
		return

	var combo: AbilityDefinition = load("res://data/abilities/combo.tres")
	battle.player["momentum"] = 26
	battle.enemy["momentum"] = 20
	battle.enemy["health"] = 100
	battle._execute_ability(battle.player, battle.enemy, combo)
	if not _expect(battle.enemy["health"] == 85, "Each combo hit should check its own Overwhelm."):
		return
	if not _expect(battle.player["momentum"] == 20, "Combo should pay Momentum for all three hits."):
		return

	battle.player["momentum"] = 26
	battle.enemy["momentum"] = 20
	battle.enemy["health"] = 100
	battle.enemy["wards"] = 1
	battle._execute_ability(battle.player, battle.enemy, combo)
	if not _expect(battle.enemy["health"] == 91, "A ward blocks one combo hit, not the whole ability."):
		return
	if not _expect(battle.enemy["wards"] == 0, "The ward should break on the first hit."):
		return
	if not _expect(battle.player["momentum"] == 20, "A warded hit still costs Momentum."):
		return

	var defender: Dictionary = _combatant("Defender", 4)
	defender["shield"] = 4
	defender["grit"] = 2
	battle._apply_damage(defender, 10)
	if not _expect(defender["health"] == 96, "Shield absorbs damage before Grit reduces the rest."):
		return
	if not _expect(defender["shield"] == 0, "Shield should absorb damage like temporary Health."):
		return

	var firebolt: AbilityDefinition = load("res://data/abilities/firebolt.tres")
	battle.player["momentum"] = 20
	battle.enemy["momentum"] = 10
	battle.enemy["health"] = 100
	battle._cast_spell(battle.player, true, firebolt)
	if not _expect(battle.player["momentum"] == 17, "Spell cost is paid when it is cast."):
		return
	if not _expect(battle.player["pending_spells"].size() == 1, "A cast spell should be queued."):
		return
	battle.player["momentum"] = 5
	battle._resolve_pending_spell(battle.player)
	if not _expect(battle.enemy["health"] == 80, "A delayed spell uses cast-time Momentum for Overwhelm."):
		return
	if not _expect(battle.player["momentum"] == 5, "Resolving a spell should not charge its cost again."):
		return
	if not _expect(battle.player["pending_spells"].is_empty(), "A resolved spell should leave the queue."):
		return

	var clamped_sheet := CharacterSheet.new()
	clamped_sheet.motive = 0
	if not _expect(clamped_sheet.create_runtime_combatant()["motive"] == 1,
			"Character sheets should clamp Motive to at least 1."):
		return
	var game_state := root.get_node("GameState")
	var zero_setup := {"motive": 0}
	var negative_setup := {"motive": -4}
	if not _expect(game_state.apply_combatant_setup(_combatant("Clamp", 10), zero_setup)["motive"] == 1,
			"A Motive override of 0 should clamp to 1."):
		return
	if not _expect(game_state.apply_combatant_setup(_combatant("Clamp", 10), negative_setup)["motive"] == 1,
			"A negative Motive override should clamp to 1."):
		return
	var assassin_sheet: CharacterSheet = load("res://data/characters/assassin.tres")
	var partial_setup := {"sheet_path": "res://data/characters/assassin.tres"}
	if not _expect(game_state.apply_combatant_setup(
			assassin_sheet.create_runtime_combatant(), partial_setup)["motive"] == assassin_sheet.motive,
			"A setup that omits Motive should keep the selected sheet's Motive."):
		return

	battle.player["motive"] = 0
	battle.player["momentum"] = 0
	battle.enemy["motive"] = 10
	battle.enemy["momentum"] = 6
	battle._finish_action()
	if not _expect(battle.player["motive"] == 1 and battle.player["momentum"] == 1,
			"A fighter should recover at least 1 Momentum on refresh because Motive cannot be less than 1."):
		return
	if not _expect(battle.enemy["momentum"] == 16,
			"Round refresh should add each fighter's clamped Motive once both sides can recover."):
		return
	if not _expect(battle._refresh_round_if_needed(battle.player, battle.enemy) == false,
			"A refresh should not report a new round when both fighters already have Momentum."):
		return
	battle.player["motive"] = 10
	battle.enemy["motive"] = 10

	var hero_sheet: CharacterSheet = load("res://data/characters/hero.tres")
	var goblin_sheet: CharacterSheet = load("res://data/characters/goblin.tres")
	if not _expect(hero_sheet.create_runtime_combatant()["abilities"].size() == 7,
			"CharacterSheet resources should define reusable character loadouts."):
		return
	if not _expect(goblin_sheet.character_name == "Goblin", "Enemy profiles should load from data."):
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
		"means": 10,
		"skill": 3,
		"shield": 0,
		"wards": 0,
		"grit": 0,
		"abilities": [],
		"pending_spells": [],
	}
