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
	if not _run_defense_preview_checks(battle):
		return
	if not await _run_defense_badge_checks():
		return
	if not _run_pass_checks(battle):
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


func _run_defense_preview_checks(battle) -> bool:
	var heavy: AbilityDefinition = load("res://data/abilities/heavy_attack.tres")
	var basic: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	var combo: AbilityDefinition = load("res://data/abilities/combo.tres")
	battle.allies = [_slot_combatant("Hero", 20, "player", 0)]
	battle.enemies = [_slot_combatant("Goblin", 10, "enemy", 0)]
	battle.allies[0]["skill"] = 3
	battle.enemies[0]["skill"] = 3
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 22
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["grit"] = 0
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	battle.selected_enemy_slot = 0
	var shield_preview: Dictionary = battle.preview_player_ability(heavy)
	if not _expect(int(shield_preview["damage_total"]) == 34
			and int(shield_preview["damage_after_defenses"]) == 12
			and int(shield_preview["hp_lost"]) == 12
			and int(shield_preview["shield_absorbed"]) == 22,
			"Heavy Attack preview should show Shield absorbing Overwhelm damage."):
		return false
	if not _expect(str(shield_preview["summary"]).contains("34 dmg -> 12 after Shield"),
			"Shield previews should show incoming damage and the remaining amount after Shield."):
		return false

	var live_enemy := _slot_combatant("Goblin", 10, "enemy", 0)
	live_enemy["health"] = 100
	live_enemy["shield"] = 22
	battle.allies[0]["momentum"] = 20
	battle._execute_ability(battle.allies[0], live_enemy, heavy)
	if not _expect(int(live_enemy["health"]) == 88 and int(live_enemy["shield"]) == 0,
			"Live Shield resolution should match the defense-aware Heavy Attack preview."):
		return false
	if not _expect(100 - int(live_enemy["health"]) == int(shield_preview["hp_lost"]),
			"Defense-aware previews should match actual HP lost after Shield."):
		return false

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 0
	battle.enemies[0]["grit"] = 2
	battle.enemies[0]["wards"] = 0
	var grit_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(grit_preview["damage_total"]) == 9
			and int(grit_preview["damage_after_defenses"]) == 7
			and int(grit_preview["hp_lost"]) == 7
			and int(grit_preview["grit_reduced"]) == 2,
			"Basic Attack preview should apply Grit after the incoming hit."):
		return false
	if not _expect(str(grit_preview["summary"]).contains("9 dmg -> 7 after Grit"),
			"Grit previews should show the reduced damage after Grit."):
		return false
	live_enemy = _slot_combatant("Goblin", 10, "enemy", 0)
	live_enemy["health"] = 100
	live_enemy["grit"] = 2
	battle.allies[0]["momentum"] = 10
	battle._execute_ability(battle.allies[0], live_enemy, basic)
	if not _expect(int(live_enemy["health"]) == 93,
			"Live Grit resolution should match the defense-aware Basic Attack preview."):
		return false

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 4
	battle.enemies[0]["grit"] = 2
	battle.enemies[0]["wards"] = 0
	var stacked_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(stacked_preview["hp_lost"]) == 3
			and int(stacked_preview["shield_absorbed"]) == 4
			and int(stacked_preview["grit_reduced"]) == 2,
			"Preview should absorb Shield first, then apply Grit to the remainder."):
		return false
	if not _expect(str(stacked_preview["summary"]).contains("9 dmg -> 3 after Shield+Grit"),
			"Stacked defense previews should name Shield and Grit together."):
		return false

	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 0
	battle.enemies[0]["grit"] = 0
	battle.enemies[0]["wards"] = 1
	var ward_preview: Dictionary = battle.preview_player_ability(combo)
	if not _expect(int(ward_preview["warded_hits"]) == 1 and int(ward_preview["hp_lost"]) == 9,
			"Combo preview should still match live Ward blocking on one hit."):
		return false
	if not _expect(str(ward_preview["summary"]).contains("after WARD"),
			"Partial Ward previews should say the remaining damage is after WARD."):
		return false

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["wards"] = 1
	var blocked_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(blocked_preview["hp_lost"]) == 0 and int(blocked_preview["warded_hits"]) == 1,
			"A Ward should preview zero HP loss on a single-hit attack."):
		return false
	if not _expect(str(blocked_preview["summary"]).contains("Blocked by WARD"),
			"A fully warded hit should preview as Blocked by WARD."):
		return false
	live_enemy = _slot_combatant("Goblin", 10, "enemy", 0)
	live_enemy["health"] = 100
	live_enemy["wards"] = 1
	battle.allies[0]["momentum"] = 10
	battle._execute_ability(battle.allies[0], live_enemy, basic)
	if not _expect(int(live_enemy["health"]) == 100 and int(live_enemy["wards"]) == 0,
			"Live Ward resolution should match the Blocked by WARD preview."):
		return false
	return true


func _run_defense_badge_checks() -> bool:
	var game_state := root.get_node("GameState")
	game_state.begin_combat_test(_badge_party_setups(), _badge_enemy_setups())
	await process_frame
	await process_frame
	var battle := current_scene
	if not _expect(battle != null and battle.has_method("defense_badge"),
			"A Quick Test battle should expose defense badges."):
		return false
	if not _expect(battle.allies.size() == 4 and battle.enemies.size() == 4,
			"Badge checks should run on a 4v4 battle."):
		return false

	battle.allies[0]["shield"] = 10
	battle.allies[1]["grit"] = 2
	battle.allies[2]["wards"] = 2
	battle._update_combatant_cards()
	if not _expect(int(battle.allies[2]["wards"]) == 1,
			"Ward should clamp to on/off even if a stacked value is assigned."):
		return false
	battle.enemies[0]["shield"] = 8
	battle.enemies[1]["wards"] = 1
	battle.enemies[2]["grit"] = 2
	battle.enemies[3]["shield"] = 5
	battle.enemies[3]["wards"] = 1
	battle._update_combatant_cards()
	await process_frame

	if not _expect(_badge_shown(battle, "player", 0, "shield", 10)
			and _badge_hidden(battle, "player", 0, "grit")
			and _badge_hidden(battle, "player", 0, "ward"),
			"An ally Shield badge should show its remaining points and hide empty defenses."):
		return false
	if not _expect(_badge_shown(battle, "player", 1, "grit", 2)
			and _badge_shown(battle, "player", 2, "ward", 1),
			"Ally Grit badges should show their value, and Ward badges should show Ward without a count."):
		return false
	if not _expect(str(battle.defense_badge("player", 2, "ward").get_node("Value").text) == "Ward",
			"A Ward badge should show just Ward, with no stack count."):
		return false
	if not _expect(_badge_shown(battle, "enemy", 0, "shield", 8)
			and _badge_shown(battle, "enemy", 1, "ward", 1)
			and _badge_shown(battle, "enemy", 2, "grit", 2)
			and _badge_shown(battle, "enemy", 3, "shield", 5)
			and _badge_shown(battle, "enemy", 3, "ward", 1),
			"Enemy defense badges should be as visible as ally badges."):
		return false
	if not _expect(str(battle.defense_badge("player", 0, "shield").tooltip_text).contains("Shield absorbs")
			and str(battle.defense_badge("player", 1, "grit").tooltip_text).contains("Grit reduces")
			and str(battle.defense_badge("enemy", 1, "ward").tooltip_text).contains("blocks the next hit"),
			"Defense badges should explain Shield, Grit, and Ward on hover."):
		return false

	var basic: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 4
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(_badge_hidden(battle, "enemy", 0, "shield"),
			"A Shield badge should hide when the remaining Shield is consumed to 0."):
		return false

	battle.enemies[0]["shield"] = 12
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(_badge_shown(battle, "enemy", 0, "shield", 3),
			"A Shield badge should update live as Shield absorbs damage."):
		return false

	battle.enemies[1]["wards"] = 1
	battle.enemies[1]["health"] = 100
	battle.allies[0]["momentum"] = 10
	battle._execute_ability(battle.allies[0], battle.enemies[1], basic)
	if not _expect(_badge_hidden(battle, "enemy", 1, "ward"),
			"A Ward badge should hide after the Ward is broken."):
		return false

	var shield: AbilityDefinition = load("res://data/abilities/shield.tres")
	var grit: AbilityDefinition = load("res://data/abilities/grit.tres")
	var ward: AbilityDefinition = load("res://data/abilities/ward.tres")
	battle.enemies[2]["health"] = 40
	battle.enemies[2]["shield"] = 0
	battle.enemies[2]["grit"] = 0
	battle.enemies[2]["wards"] = 0
	battle.enemies[2]["momentum"] = 10
	battle.log_lines.clear()
	battle._execute_ability(battle.enemies[2], battle.enemies[2], shield)
	if not _expect(_badge_shown(battle, "enemy", 2, "shield", 10),
			"Enemy Shield should appear on the enemy card as soon as it is gained."):
		return false
	if not _expect(_log_contains(battle, "Shield"),
			"The battle log should name Shield when an enemy raises it."):
		return false
	battle.log_lines.clear()
	battle._execute_ability(battle.enemies[2], battle.enemies[2], grit)
	if not _expect(_badge_shown(battle, "enemy", 2, "grit", 2),
			"Enemy Grit should appear on the enemy card as soon as it is gained."):
		return false
	if not _expect(_log_contains(battle, "Grit"),
			"The battle log should name Grit when an enemy braces."):
		return false
	battle.log_lines.clear()
	battle._execute_ability(battle.enemies[2], battle.enemies[2], ward)
	if not _expect(_badge_shown(battle, "enemy", 2, "ward", 1),
			"Enemy Ward should appear on the enemy card as soon as it is gained."):
		return false
	if not _expect(_log_contains(battle, "Ward"),
			"The battle log should name Ward when an enemy prepares it."):
		return false

	battle.allies[1]["grit"] = 2
	battle.allies[1]["momentum"] = 0
	battle.allies[1]["motive"] = 10
	battle.allies[0]["momentum"] = 6
	battle.allies[2]["momentum"] = 6
	battle.allies[3]["momentum"] = 6
	battle.enemies[0]["momentum"] = 6
	battle.enemies[1]["momentum"] = 6
	battle.enemies[2]["momentum"] = 6
	battle.enemies[3]["momentum"] = 6
	battle._finish_action()
	if not _expect(int(battle.allies[1]["grit"]) == 0 and _badge_hidden(battle, "player", 1, "grit"),
			"Grit badges should hide when Grit resets on New Round."):
		return false
	if not _expect(_badge_shown(battle, "enemy", 2, "shield", 10)
			and _badge_shown(battle, "enemy", 2, "ward", 1),
			"Shield and Ward badges should stay visible through a New Round refresh."):
		return false

	battle.allies[0]["wards"] = 1
	battle.allies[0]["momentum"] = 10
	battle.selected_ally_slot = 0
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	var already_preview: Dictionary = battle.preview_player_ability(ward)
	if not _expect(str(already_preview.get("effect_text", "")).contains("Already warded")
			and str(already_preview.get("summary", "")).contains("Already warded"),
			"Warding an already-warded fighter should preview Already warded."):
		return false
	battle._execute_ability(battle.allies[0], battle.allies[0], ward)
	if not _expect(int(battle.allies[0]["wards"]) == 1 and int(battle.allies[0]["momentum"]) == 10,
			"Using Ward on an already-warded fighter should not add a second Ward or spend Momentum."):
		return false
	battle._select_ability(ward)
	if not _expect(battle.player_turn and int(battle.allies[0]["wards"]) == 1,
			"Selecting Ward on an already-warded ally should be blocked."):
		return false

	battle.enemies[3]["abilities"] = [ward]
	battle.enemies[3]["wards"] = 1
	battle.enemies[3]["momentum"] = 12
	var warded_options: Array = battle.enemy_ability_options(battle.enemies[3])
	if not _expect(warded_options.is_empty(),
			"Enemy AI should skip Ward when that enemy is already warded."):
		return false
	if not _expect(battle._choose_enemy_ability(battle.enemies[3]) == null,
			"Enemy AI should not fall back to Ward after skipping it on an already-warded fighter."):
		return false
	battle.enemies[3]["wards"] = 0
	var open_options: Array = battle.enemy_ability_options(battle.enemies[3])
	if not _expect(open_options.size() == 1 and open_options[0] == ward,
			"Enemy AI should still consider Ward when the enemy is not warded."):
		return false
	return true


func _run_pass_checks(battle) -> bool:
	battle.allies = [
		_slot_combatant("Hero", 24, "player", 0),
		_slot_combatant("Vanguard", 8, "player", 1),
	]
	battle.enemies = [
		_slot_combatant("Goblin", 10, "enemy", 0),
		_slot_combatant("Assassin", 12, "enemy", 1),
	]
	if not _expect(battle.pass_momentum_after(battle.allies[0], battle.allies, battle.enemies) == 11,
			"Passing should set Momentum to one below the highest other living fighter."):
		return false
	battle.allies[0]["momentum"] = 12
	battle.enemies[1]["momentum"] = 12
	if not _expect(battle.pass_momentum_after(battle.allies[0], battle.allies, battle.enemies) == 11,
			"A pass on a Momentum tie should still drop the passer just below the tied fighter."):
		return false
	battle.allies[0]["momentum"] = 9
	battle.enemies[1]["momentum"] = 12
	if not _expect(battle.pass_momentum_after(battle.allies[0], battle.allies, battle.enemies) == 9,
			"Passing should never raise Momentum."):
		return false

	battle.allies[0]["momentum"] = 24
	battle.allies[0]["motive"] = 10
	battle.allies[1]["momentum"] = 8
	battle.allies[1]["motive"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["motive"] = 10
	battle.enemies[1]["momentum"] = 12
	battle.enemies[1]["motive"] = 10
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	var pass_preview: Dictionary = battle.preview_player_pass()
	if not _expect(int(pass_preview["momentum_before"]) == 24 and int(pass_preview["momentum_after"]) == 11,
			"Pass preview should show the Momentum drop from the pass rule."):
		return false
	if not _expect(str(pass_preview["next_action"]) == "Assassin acts",
			"Pass preview should name the fighter who acts next."):
		return false
	if not _expect(str(pass_preview["summary"]) == "Pass: Mom 24 -> 11  ·  Assassin acts",
			"Pass preview text should match the requested Mom and next-actor format."):
		return false

	battle.log_lines.clear()
	battle._apply_pass(battle.allies[0])
	if not _expect(int(battle.allies[0]["momentum"]) == 11,
			"Applying a pass should use the same Momentum math as the preview."):
		return false
	if not _expect(_log_contains(battle, "Hero passes (Mom 24 -> 11)"),
			"The battle log should record a pass and the Momentum change."):
		return false
	var next_after_pass: Dictionary = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(next_after_pass.get("name", "")) == "Assassin",
			"After a pass, the next highest living fighter should act."):
		return false

	battle.allies[0]["momentum"] = 5
	battle.allies[0]["motive"] = 10
	battle.allies[1]["momentum"] = 1
	battle.allies[1]["motive"] = 4
	battle.enemies[0]["momentum"] = 1
	battle.enemies[0]["motive"] = 6
	battle.enemies[1]["momentum"] = 1
	battle.enemies[1]["motive"] = 3
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	var round_preview: Dictionary = battle.preview_player_pass()
	if not _expect(int(round_preview["momentum_after"]) == 0
			and str(round_preview["next_action"]) == "New Round (+Motive)",
			"A pass preview that drops Momentum to 0 should report New Round."):
		return false
	battle._apply_pass(battle.allies[0])
	if not _expect(int(battle.allies[0]["momentum"]) == 0,
			"Passing against a next-highest Momentum of 1 should drop the passer to 0."):
		return false
	var refreshed: bool = battle._refresh_round_for_sides(battle.allies, battle.enemies)
	if not _expect(refreshed and int(battle.allies[0]["momentum"]) == 10
			and int(battle.enemies[0]["momentum"]) == 7,
			"A pass that drops Momentum to 0 should trigger the normal New Round refresh."):
		return false

	battle.enemies[1]["abilities"] = [load("res://data/abilities/ward.tres")]
	battle.enemies[1]["wards"] = 1
	battle.enemies[1]["momentum"] = 18
	battle.allies[0]["momentum"] = 9
	battle.allies[1]["momentum"] = 7
	battle.enemies[0]["momentum"] = 6
	if not _expect(battle._choose_enemy_ability(battle.enemies[1]) == null,
			"A warded enemy whose only ability is Ward should have no usable ability."):
		return false
	battle._apply_pass(battle.enemies[1])
	if not _expect(int(battle.enemies[1]["momentum"]) == 8 and int(battle.enemies[1]["wards"]) == 1,
			"The enemy AI fallback should use the same pass rule instead of spending 1 Momentum."):
		return false
	return true


func _badge_shown(battle, side_name: String, slot: int, kind: String, value: int) -> bool:
	var badge: PanelContainer = battle.defense_badge(side_name, slot, kind)
	if badge == null or not badge.visible:
		return false
	if int(badge.get_meta("defense_value", -1)) != value:
		return false
	var label := badge.get_node_or_null("Value") as Label
	if label == null:
		return false
	if kind == "ward":
		return label.text == "Ward"
	return label.text.contains(str(value))


func _badge_hidden(battle, side_name: String, slot: int, kind: String) -> bool:
	var badge: PanelContainer = battle.defense_badge(side_name, slot, kind)
	return badge != null and not badge.visible


func _log_contains(battle, needle: String) -> bool:
	for line in battle.log_lines:
		if str(line).contains(needle):
			return true
	return false


func _badge_party_setups() -> Array[Dictionary]:
	return [
		_badge_setup("hero", "res://data/characters/hero.tres", "Hero", 22),
		_badge_setup("vanguard", "res://data/characters/vanguard.tres", "Vanguard", 8),
		_badge_setup("mage", "res://data/characters/mage.tres", "Mage", 12),
		_badge_setup("scout", "res://data/characters/scout.tres", "Scout", 18),
	]


func _badge_enemy_setups() -> Array[Dictionary]:
	return [
		_badge_setup("goblin", "res://data/characters/goblin.tres", "Goblin", 10),
		_badge_setup("wolf", "res://data/characters/wolf.tres", "Wolf", 12),
		_badge_setup("slime", "res://data/characters/slime.tres", "Slime", 8),
		_badge_setup("assassin", "res://data/characters/assassin.tres", "Assassin", 16),
	]


func _badge_setup(preset: String, path: String, fighter_name: String, momentum: int) -> Dictionary:
	return {
		"preset": preset,
		"sheet_path": path,
		"name": fighter_name,
		"max_health": 100,
		"health": 100,
		"momentum": momentum,
		"skill": 3,
		"motive": 10,
		"shield": 0,
		"wards": 0,
	}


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
