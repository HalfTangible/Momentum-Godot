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

	if not _run_party_and_multi_combat_checks(battle, game_state):
		return

	battle.free()
	print("Gameplay checks passed.")
	quit()


func _run_party_and_multi_combat_checks(battle, game_state) -> bool:
	game_state.reset_party_to_hero()
	if not _expect(game_state.get_party_size() == 1
			and game_state.get_party_member_path(0) == "res://data/characters/hero.tres",
			"The default party should stay a single Hero for overworld compatibility."):
		return false
	if not _expect(game_state.add_party_member("res://data/characters/vanguard.tres")
			and game_state.add_party_member("res://data/characters/mage.tres")
			and game_state.add_party_member("res://data/characters/scout.tres")
			and game_state.get_party_size() == 4,
			"The party roster should accept up to 4 members."):
		return false
	if not _expect(not game_state.add_party_member("res://data/characters/hero.tres"),
			"The party roster should reject a fifth member."):
		return false
	if not _expect(game_state.swap_party_members(0, 3)
			and game_state.get_party_member_path(0) == "res://data/characters/scout.tres",
			"Party helpers should swap member slots."):
		return false
	if not _expect(game_state.remove_party_member(0) and game_state.get_party_size() == 3,
			"Party helpers should remove a member without emptying the roster."):
		return false
	game_state.set_party([
		"res://data/characters/hero.tres",
		"res://data/characters/vanguard.tres",
		"res://data/characters/mage.tres",
		"res://data/characters/scout.tres",
		"res://data/characters/assassin.tres",
	])
	if not _expect(game_state.get_party_size() == 4, "set_party should clamp the roster to 4 members."):
		return false
	var vanguard_sheet: CharacterSheet = load("res://data/characters/vanguard.tres")
	var mage_sheet: CharacterSheet = load("res://data/characters/mage.tres")
	var scout_sheet: CharacterSheet = load("res://data/characters/scout.tres")
	if not _expect(vanguard_sheet.character_name == "Vanguard" and mage_sheet.character_name == "Mage"
			and scout_sheet.character_name == "Scout",
			"Companion sheets should load for Vanguard, Mage, and Scout."):
		return false
	if not _expect(vanguard_sheet.max_health > mage_sheet.max_health
			and scout_sheet.starting_momentum > vanguard_sheet.starting_momentum,
			"Companion sheets should be distinct enough to test frontline and assassin synergies."):
		return false

	battle.allies = [
		_slot_combatant("Hero", 12, "player", 0),
		_slot_combatant("Vanguard", 8, "player", 1),
		_slot_combatant("Mage", 12, "player", 2),
		_slot_combatant("Scout", 18, "player", 3),
	]
	battle.enemies = [
		_slot_combatant("Goblin", 10, "enemy", 0),
		_slot_combatant("Wolf", 18, "enemy", 1),
		_slot_combatant("Slime", 7, "enemy", 2),
		_slot_combatant("Assassin", 16, "enemy", 3),
	]
	var first_actor: Dictionary = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(first_actor["name"]) == "Scout",
			"The highest Momentum fighter should act first."):
		return false
	battle.allies[3]["momentum"] = 18
	battle.enemies[1]["momentum"] = 18
	var tied_actor: Dictionary = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(tied_actor["name"]) == "Scout",
			"Player side should win Momentum ties."):
		return false
	battle.allies[0]["momentum"] = 20
	battle.allies[3]["momentum"] = 20
	var slot_actor: Dictionary = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(slot_actor["name"]) == "Hero",
			"Tied fighters on the same side should use deterministic slot order."):
		return false

	battle.enemies[0]["health"] = 0
	battle.selected_enemy_slot = 0
	battle._ensure_valid_targets()
	if not _expect(battle.selected_enemy_slot == 1,
			"A KO'd target should retarget to the next living enemy slot."):
		return false
	if not _expect(not battle.select_enemy_target(0),
			"KO'd enemies should be excluded from targeting."):
		return false
	battle.cycle_enemy_target(1)
	if not _expect(battle.selected_enemy_slot == 2,
			"Cycling targets should skip KO'd enemies."):
		return false

	battle.allies[1]["health"] = 0
	battle.allies[1]["momentum"] = 0
	battle.allies[0]["momentum"] = 4
	battle.allies[2]["momentum"] = 5
	battle.allies[3]["momentum"] = 6
	battle.enemies[1]["momentum"] = 0
	battle.enemies[2]["momentum"] = 3
	battle.enemies[3]["momentum"] = 4
	battle.enemies[0]["momentum"] = 9
	var refreshed: bool = battle._refresh_round_for_sides(battle.allies, battle.enemies)
	if not _expect(refreshed, "Any single living fighter at 0 Momentum should start a New Round."):
		return false
	if not _expect(int(battle.enemies[1]["momentum"]) == 10,
			"A living fighter at 0 Momentum should receive +Motive on refresh."):
		return false
	if not _expect(int(battle.allies[1]["momentum"]) == 0,
			"KO'd fighters should be excluded from New Round refreshes."):
		return false
	if not _expect(int(battle.allies[0]["momentum"]) == 14,
			"Every living fighter should gain Motive when any living fighter is depleted."):
		return false

	var shield: AbilityDefinition = load("res://data/abilities/shield.tres")
	battle.allies[0]["momentum"] = 10
	battle.allies[2]["shield"] = 0
	battle.selected_ally_slot = 2
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	var shield_target: Dictionary = battle._target_for_ability(battle.allies[0], shield)
	if not _expect(str(shield_target["name"]) == "Mage",
			"Defensive skills should be able to target a selected ally."):
		return false
	battle._execute_ability(battle.allies[0], shield_target, shield)
	if not _expect(int(battle.allies[2]["shield"]) == 10,
			"Shield should apply to the selected ally."):
		return false

	game_state.reset_party_to_hero()
	return true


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


func _slot_combatant(character_name: String, current_momentum: int, side_name: String, slot: int) -> Dictionary:
	var combatant := _combatant(character_name, current_momentum)
	combatant["side"] = side_name
	combatant["slot"] = slot
	return combatant
