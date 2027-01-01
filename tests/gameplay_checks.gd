extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var battle_script: Script = load("res://scripts/battle.gd")
	var battle = battle_script.new()
	battle.allies = [_combatant("Hero", 10)]
	battle.enemies = [_combatant("Goblin", 10)]
	battle.allies[0]["side"] = "player"
	battle.allies[0]["slot"] = 0
	battle.enemies[0]["side"] = "enemy"
	battle.enemies[0]["slot"] = 0

	var basic_attack: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic_attack)
	if not _expect(battle.enemies[0]["health"] == 91, "Equal stats should not overwhelm."):
		return
	if not _expect(battle.allies[0]["momentum"] == 7, "An immediate ability pays its cost once."):
		return

	var combo: AbilityDefinition = load("res://data/abilities/combo.tres")
	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle.enemies[0]["health"] = 100
	battle._execute_ability(battle.allies[0], battle.enemies[0], combo)
	if not _expect(battle.enemies[0]["health"] == 85, "Each combo hit should check its own Overwhelm."):
		return
	if not _expect(battle.allies[0]["momentum"] == 20, "Combo should pay Momentum for all three hits."):
		return

	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 1
	battle._execute_ability(battle.allies[0], battle.enemies[0], combo)
	if not _expect(battle.enemies[0]["health"] == 94, "A ward blocks one combo hit, not the whole ability."):
		return
	if not _expect(battle.enemies[0]["wards"] == 0, "The ward should break on the first hit."):
		return
	if not _expect(battle.allies[0]["momentum"] == 18, "A warded hit still costs Momentum and drains 2 more from the attacker."):
		return

	var defender := _combatant("Defender", 4)
	defender["shield"] = 4
	defender["round_grit_bonus"] = 2
	battle._apply_damage(defender, 10)
	if not _expect(defender["health"] == 94, "Shield absorbs damage first, and Grit no longer reduces leftover damage."):
		return
	if not _expect(defender["shield"] == 0, "Shield should absorb damage like temporary Health."):
		return

	var firebolt: AbilityDefinition = load("res://data/abilities/firebolt.tres")
	battle.allies[0]["momentum"] = 20
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle._cast_spell(battle.allies[0], true, firebolt)
	if not _expect(battle.allies[0]["momentum"] == 17, "Spell cost is paid when it is cast."):
		return
	if not _expect(battle.allies[0]["pending_spells"].size() == 1, "A cast spell should be queued."):
		return
	battle.allies[0]["momentum"] = 5
	battle._resolve_pending_spell(battle.allies[0])
	if not _expect(battle.enemies[0]["health"] == 80, "A delayed spell uses cast-time Momentum for Overwhelm."):
		return
	if not _expect(battle.allies[0]["momentum"] == 5, "Resolving a spell should not charge its cost again."):
		return
	if not _expect(battle.allies[0]["pending_spells"].is_empty(), "A resolved spell should leave the queue."):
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

	battle.allies[0]["motive"] = 0
	battle.allies[0]["momentum"] = 0
	battle.enemies[0]["motive"] = 10
	battle.enemies[0]["momentum"] = 6
	battle._finish_action()
	if not _expect(battle.allies[0]["motive"] == 1 and battle.allies[0]["momentum"] == 1,
			"A fighter should recover at least 1 Momentum on refresh because Motive cannot be less than 1."):
		return
	if not _expect(battle.enemies[0]["momentum"] == 16,
			"Round refresh should add each fighter's clamped Motive once both sides can recover."):
		return
	if not _expect(battle._refresh_round_if_needed(battle.allies[0], battle.enemies[0]) == false,
			"A refresh should not report a new round when both fighters already have Momentum."):
		return
	battle.allies[0]["motive"] = 10
	battle.enemies[0]["motive"] = 10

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
	if not _run_defense_rework_checks(battle):
		return
	if not await _run_casting_marker_checks():
		return
	if not await _run_battlefield_presentation_checks():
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
	var first_actor: Variant = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(first_actor["name"]) == "Scout",
			"The highest Momentum fighter should act first."):
		return false
	battle.allies[3]["momentum"] = 18
	battle.enemies[1]["momentum"] = 18
	var tied_actor: Variant = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(tied_actor["name"]) == "Scout",
			"Player side should win Momentum ties."):
		return false
	battle.allies[0]["momentum"] = 20
	battle.allies[3]["momentum"] = 20
	var slot_actor: Variant = battle.select_next_actor(battle.allies, battle.enemies)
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
	var shield_target: Variant = battle._target_for_ability(battle.allies[0], shield)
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
	battle.enemies[0]["round_grit_bonus"] = 0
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
	battle.enemies[0]["round_grit_bonus"] = 2
	battle.enemies[0]["wards"] = 0
	var grit_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(grit_preview["damage_total"]) == 9
			and int(grit_preview["damage_after_defenses"]) == 9
			and int(grit_preview["hp_lost"]) == 9
			and int(grit_preview["grit_reduced"]) == 0,
			"Basic Attack preview should leave Grit out of damage reduction."):
		return false
	if not _expect(battle.overwhelm_threshold(battle.allies[0], battle.enemies[0]) == 15,
			"Grit should raise the Overwhelm threshold shown in previews."):
		return false
	live_enemy = _slot_combatant("Goblin", 10, "enemy", 0)
	live_enemy["health"] = 100
	live_enemy["round_grit_bonus"] = 2
	battle.allies[0]["momentum"] = 10
	battle._execute_ability(battle.allies[0], live_enemy, basic)
	if not _expect(int(live_enemy["health"]) == 91,
			"Live Grit resolution should match the defense-aware Basic Attack preview."):
		return false

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 4
	battle.enemies[0]["round_grit_bonus"] = 2
	battle.enemies[0]["wards"] = 0
	var stacked_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(stacked_preview["hp_lost"]) == 5
			and int(stacked_preview["shield_absorbed"]) == 4
			and int(stacked_preview["grit_reduced"]) == 0,
			"Preview should absorb Shield first and leave leftover damage uncut by Grit."):
		return false
	if not _expect(str(stacked_preview["summary"]).contains("9 dmg -> 5 after Shield"),
			"Stacked defense previews should name Shield without treating Grit as damage reduction."):
		return false

	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 0
	battle.enemies[0]["round_grit_bonus"] = 0
	battle.enemies[0]["wards"] = 1
	var ward_preview: Dictionary = battle.preview_player_ability(combo)
	if not _expect(int(ward_preview["warded_hits"]) == 1 and int(ward_preview["hp_lost"]) == 6,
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
	if not _expect(str(blocked_preview["summary"]).contains("Blocked by WARD")
			and str(blocked_preview["summary"]).contains("attacker -2 Mom"),
			"A fully warded hit should preview as Blocked by WARD and the attacker Momentum drain."):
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
	await process_frame
	var battle = _current_battle()
	if not _expect(battle != null and battle.has_method("defense_badge"),
			"A Quick Test battle should expose defense badges."):
		return false
	if not _expect(battle.allies.size() == 4 and battle.enemies.size() == 4,
			"Badge checks should run on a 4v4 battle."):
		return false

	battle.allies[0]["shield"] = 10
	battle.allies[1]["round_grit_bonus"] = 2
	battle.allies[2]["wards"] = 2
	battle._update_combatant_cards()
	if not _expect(int(battle.allies[2]["wards"]) == 1,
			"Ward should clamp to on/off even if a stacked value is assigned."):
		return false
	battle.enemies[0]["shield"] = 8
	battle.enemies[1]["wards"] = 1
	battle.enemies[2]["round_grit_bonus"] = 2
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
			and str(battle.defense_badge("player", 1, "grit").tooltip_text).contains("Round Grit bonus")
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
	if not _expect(_badge_shown(battle, "enemy", 0, "shield", 4),
			"A surviving Shield should recover 1 after absorbing a hit."):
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
	battle.enemies[2]["round_grit_bonus"] = 0
	battle.enemies[2]["wards"] = 0
	battle.enemies[2]["momentum"] = 10
	battle.log_lines.clear()
	battle._execute_ability(battle.enemies[2], battle.enemies[2], shield)
	if not _expect(_badge_shown(battle, "enemy", 2, "shield", 10),
			"Enemy Shield should appear on the enemy battler as soon as it is gained."):
		return false
	if not _expect(_log_contains(battle, "Shield"),
			"The battle log should name Shield when an enemy raises it."):
		return false
	battle.log_lines.clear()
	battle._execute_ability(battle.enemies[2], battle.enemies[2], grit)
	if not _expect(_badge_shown(battle, "enemy", 2, "grit", 2),
			"Enemy Grit should appear on the enemy battler as soon as it is gained."):
		return false
	if not _expect(_log_contains(battle, "Grit"),
			"The battle log should name Grit when an enemy braces."):
		return false
	battle.log_lines.clear()
	battle._execute_ability(battle.enemies[2], battle.enemies[2], ward)
	if not _expect(_badge_shown(battle, "enemy", 2, "ward", 1),
			"Enemy Ward should appear on the enemy battler as soon as it is gained."):
		return false
	if not _expect(_log_contains(battle, "Ward"),
			"The battle log should name Ward when an enemy prepares it."):
		return false

	battle.allies[1]["round_grit_bonus"] = 2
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
	if not _expect(int(battle.allies[1]["round_grit_bonus"]) == 0 and _badge_hidden(battle, "player", 1, "grit"),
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
	var next_after_pass: Variant = battle.select_next_actor(battle.allies, battle.enemies)
	if not _expect(str(next_after_pass.get_value("name", "")) == "Assassin",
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


func _run_defense_rework_checks(battle) -> bool:
	var basic: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	var combo: AbilityDefinition = load("res://data/abilities/combo.tres")
	var firebolt: AbilityDefinition = load("res://data/abilities/firebolt.tres")
	var cover: AbilityDefinition = load("res://data/abilities/cover.tres")
	var arcane_shield: AbilityDefinition = load("res://data/abilities/arcane_shield.tres")
	var ward: AbilityDefinition = load("res://data/abilities/ward.tres")
	var mage_sheet: CharacterSheet = load("res://data/characters/mage.tres")
	var vanguard_sheet: CharacterSheet = load("res://data/characters/vanguard.tres")
	var bruiser_sheet: CharacterSheet = load("res://data/characters/bruiser.tres")

	if not _expect(_sheet_has_ability(mage_sheet, "Arcane Shield") and _sheet_has_ability(mage_sheet, "Ward"),
			"The Mage sheet should have Arcane Shield alongside Ward."):
		return false
	if not _expect(_sheet_has_ability(vanguard_sheet, "Cover") and _sheet_has_ability(bruiser_sheet, "Cover"),
			"Vanguard-style sheets should include Cover."):
		return false
	if not _expect(int(cover.momentum_cost) == 3 and int(arcane_shield.momentum_cost) == 3
			and int(arcane_shield.shield_amount) == 10,
			"Cover and Arcane Shield should use the same 3 Momentum cost as the other defenses, with Shield 10."):
		return false

	battle.allies = [
		_slot_combatant("Hero", 16, "player", 0),
		_slot_combatant("Vanguard", 8, "player", 1),
		_slot_combatant("Mage", 12, "player", 2),
	]
	battle.enemies = [
		_slot_combatant("Goblin", 10, "enemy", 0),
		_slot_combatant("Bruiser", 9, "enemy", 1),
	]
	battle.allies[0]["skill"] = 3
	battle.enemies[0]["skill"] = 3
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["round_grit_bonus"] = 0
	if not _expect(battle.overwhelm_threshold(battle.allies[0], battle.enemies[0]) == 13,
			"With base Grit equal to Skill, Overwhelm should still need target Momentum + Skill + Grit - attacker Skill."):
		return false
	battle.enemies[0]["round_grit_bonus"] = 2
	if not _expect(battle.overwhelm_threshold(battle.allies[0], battle.enemies[0]) == 15,
			"A round Grit bonus should raise the Overwhelm threshold by that bonus."):
		return false
	if not _expect(not battle._is_overwhelming(battle.allies[0], battle.enemies[0], 14),
			"An attack that would Overwhelm without Grit should fail while Grit is up."):
		return false
	if not _expect(battle._is_overwhelming(battle.allies[0], battle.enemies[0], 15),
			"Overwhelm should succeed once attacker Momentum meets the Grit-raised threshold."):
		return false

	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	battle.selected_enemy_slot = 0
	battle.allies[0]["momentum"] = 14
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 0
	battle.enemies[0]["wards"] = 0
	var grit_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(grit_preview["overwhelming_hits"]) == 0 and int(grit_preview["damage_total"]) == 9,
			"Attack previews should respect Grit when deciding Overwhelm."):
		return false
	battle.allies[0]["momentum"] = 15
	var grit_ready_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(grit_ready_preview["overwhelming_hits"]) == 1 and int(grit_ready_preview["damage_total"]) == 18,
			"Attack previews should Overwhelm once Momentum meets the Grit-raised threshold."):
		return false
	battle.enemies[0]["round_grit_bonus"] = 0

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 1
	battle.log_lines.clear()
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(int(battle.enemies[0]["health"]) == 100 and int(battle.enemies[0]["wards"]) == 0,
			"Ward should still block the hit and turn off."):
		return false
	if not _expect(int(battle.allies[0]["momentum"]) == 5,
			"A Ward block should drain 2 Momentum from the attacker after the ability cost."):
		return false
	if not _expect(_log_contains(battle, "loses 2 Momentum"),
			"The battle log should record the Ward Momentum drain."):
		return false

	battle.allies[0]["momentum"] = 4
	battle.allies[0]["motive"] = 10
	battle.allies[1]["momentum"] = 8
	battle.allies[2]["momentum"] = 8
	battle.enemies[0]["momentum"] = 8
	battle.enemies[0]["wards"] = 1
	battle.enemies[0]["health"] = 100
	battle.enemies[1]["momentum"] = 8
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(int(battle.allies[0]["momentum"]) == -1,
			"Ward drain should be able to drop the attacker to 0 Momentum or below."):
		return false
	var drained_refresh: bool = battle._refresh_round_for_sides(battle.allies, battle.enemies)
	if not _expect(drained_refresh and int(battle.allies[0]["momentum"]) == 9,
			"A Ward drain that drops the attacker to 0 or below should trigger the normal New Round refresh."):
		return false

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["shield"] = 12
	battle.enemies[0]["round_grit_bonus"] = 0
	battle.log_lines.clear()
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(int(battle.enemies[0]["health"]) == 100 and int(battle.enemies[0]["shield"]) == 4,
			"A Shield that survives a hit should recover 1, never above the value before that hit."):
		return false
	if not _expect(_log_contains(battle, "Shield recovers 1"),
			"The battle log should show Shield recovering 1 after a surviving hit."):
		return false

	battle.enemies[0]["shield"] = 9
	battle.enemies[0]["health"] = 100
	battle.allies[0]["momentum"] = 10
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(int(battle.enemies[0]["shield"]) == 0 and int(battle.enemies[0]["health"]) == 100,
			"A Shield that is fully destroyed by a hit should not regenerate."):
		return false

	battle.enemies[0]["shield"] = 10
	battle.enemies[0]["health"] = 100
	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle._execute_ability(battle.allies[0], battle.enemies[0], combo)
	# Combo hits: Overwhelm 6, Overwhelm 6, then 3. Shield 10 absorbs 6 and
	# recovers to 5, then the second hit destroys the Shield with 1 leftover
	# damage, and the last hit deals 3. Destroyed Shield does not regen.
	if not _expect(int(battle.enemies[0]["shield"]) == 0 and int(battle.enemies[0]["health"]) == 96,
			"Multi-hit Shield regen should apply after each surviving hit and stop once the Shield is destroyed."):
		return false

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["shield"] = 12
	battle.enemies[0]["wards"] = 0
	var regen_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(regen_preview["hp_lost"]) == 0 and int(regen_preview["shield_regen"]) == 1
			and str(regen_preview["summary"]).contains("Shield +1"),
			"Shield previews should include the +1 recovery after a surviving hit."):
		return false

	battle.allies[1]["abilities"] = [cover]
	battle.allies[1]["momentum"] = 8
	battle.allies[2]["health"] = 100
	battle.allies[2]["shield"] = 0
	battle.allies[2]["wards"] = 0
	battle.allies[2]["round_grit_bonus"] = 0
	battle.allies[1]["shield"] = 0
	battle.allies[1]["wards"] = 0
	battle.allies[1]["round_grit_bonus"] = 0
	battle._execute_ability(battle.allies[1], battle.allies[2], cover)
	if not _expect(str(battle.allies[2].get_value("covered_by_side", "")) == "player"
			and int(battle.allies[2].get_value("covered_by_slot", -1)) == 1,
			"Cover should mark the chosen ally as covered by the Vanguard."):
		return false
	if not _expect(int(battle.allies[1]["momentum"]) == 5,
			"Cover should spend its Momentum cost."):
		return false

	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.allies[1]["momentum"] = 20
	battle.allies[1]["health"] = 140
	battle.allies[2]["health"] = 75
	battle._execute_ability(battle.enemies[0], battle.allies[2], basic)
	if not _expect(int(battle.allies[2]["health"]) == 75 and int(battle.allies[1]["health"]) == 131,
			"Cover should redirect the next single-target attack from the ally to the Vanguard."):
		return false
	if not _expect(str(battle.allies[2].get_value("covered_by_side", "")).is_empty(),
			"Cover should expire after it redirects an attack."):
		return false

	battle.allies[1]["momentum"] = 8
	battle._execute_ability(battle.allies[1], battle.allies[2], cover)
	battle._expire_covers_for_actor(battle.allies[1])
	if not _expect(str(battle.allies[2].get_value("covered_by_side", "")).is_empty(),
			"Cover should expire at the start of the covering fighter's next turn."):
		return false

	battle.enemies[1]["abilities"] = [cover]
	battle.enemies[1]["momentum"] = 9
	battle.enemies[0]["health"] = 100
	battle.enemies[1]["health"] = 140
	battle._execute_ability(battle.enemies[1], battle.enemies[0], cover)
	battle.enemies[1]["momentum"] = 20
	battle.allies[0]["momentum"] = 10
	battle.selected_enemy_slot = 0
	var cover_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(str(cover_preview.get("redirected_to", "")) == "Bruiser"
			and str(cover_preview["summary"]).contains("Cover redirects to Bruiser"),
			"Player attack previews should show Cover redirecting a hit onto the covering enemy."):
		return false
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	if not _expect(int(battle.enemies[0]["health"]) == 100 and int(battle.enemies[1]["health"]) == 131,
			"A covered enemy should redirect the player's attack onto the covering Bruiser."):
		return false

	battle.allies[2]["abilities"] = mage_sheet.abilities.duplicate()
	battle.allies[2]["momentum"] = 12
	battle.allies[0]["shield"] = 0
	battle.selected_ally_slot = 0
	battle.active_slot = 2
	var mage_shield_target: Variant = battle._target_for_ability(battle.allies[2], arcane_shield)
	if not _expect(str(mage_shield_target["name"]) == "Hero",
			"Arcane Shield should be able to target a selected ally."):
		return false
	battle._execute_ability(battle.allies[2], mage_shield_target, arcane_shield)
	if not _expect(int(battle.allies[0]["shield"]) == 10 and int(battle.allies[2]["momentum"]) == 9,
			"Arcane Shield should grant 10 Shield to the selected ally for 3 Momentum."):
		return false
	battle.allies[2]["shield"] = 0
	battle._execute_ability(battle.allies[2], battle.allies[2], arcane_shield)
	if not _expect(int(battle.allies[2]["shield"]) == 10,
			"Arcane Shield should also be able to target the Mage."):
		return false

	battle.allies[2]["pending_spells"] = []
	battle.allies[2]["momentum"] = 12
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 0
	battle._cast_spell(battle.allies[2], true, firebolt, 0)
	if not _expect(battle._casting_marker_text(battle.allies[2]).contains("Firebolt")
			and battle._casting_marker_text(battle.allies[2]).contains("Goblin"),
			"A casting fighter should be marked with the spell and its target."):
		return false
	if not _expect(battle._targeted_marker_text(battle.enemies[0]).contains("Firebolt"),
			"The spell target should be marked so a Ward can be prepared."):
		return false
	battle.enemies[0]["wards"] = 1
	battle.allies[2]["momentum"] = 9
	battle._resolve_pending_spell(battle.allies[2])
	if not _expect(int(battle.enemies[0]["health"]) == 100 and int(battle.enemies[0]["wards"]) == 0,
			"A Ward on the target should block a delayed spell when it resolves."):
		return false
	if not _expect(int(battle.allies[2]["momentum"]) == 7,
			"Ward blocking a delayed spell should drain Momentum from the caster."):
		return false

	battle.enemies[1]["abilities"] = [ward]
	battle.enemies[1]["wards"] = 0
	battle.enemies[1]["momentum"] = 12
	battle.enemies[1]["health"] = 80
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["pending_spells"] = []
	battle.allies[2]["pending_spells"] = [{
		"ability": firebolt,
		"target_is_enemy": true,
		"target_slot": 0,
		"momentum_at_cast": 12,
	}]
	var save_ability: AbilityDefinition = battle._choose_enemy_ability(battle.enemies[1])
	if not _expect(save_ability == ward,
			"Enemy AI should Ward a targeted ally when a delayed spell is pending."):
		return false
	var save_target: Variant = battle._target_for_ability(battle.enemies[1], ward)
	if not _expect(str(save_target.get_value("name", "")) == "Goblin",
			"Enemy AI should aim that Ward at the threatened ally."):
		return false
	battle.allies[2]["pending_spells"] = []

	battle.enemies[1]["abilities"] = [load("res://data/abilities/basic_attack.tres"), ward]
	battle.enemies[1]["wards"] = 0
	battle.enemies[1]["momentum"] = 12
	battle.enemies[1]["health"] = 80
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["health"] = 100
	battle.allies[2]["health"] = 0
	battle.allies[2]["pending_spells"] = [{
		"ability": firebolt,
		"target_is_enemy": true,
		"target_slot": 0,
		"momentum_at_cast": 12,
	}]
	if not _expect(battle._choose_enemy_ability(battle.enemies[1]) != ward,
			"Enemy AI should ignore a pending spell from a knocked-out caster."):
		return false
	battle.allies[2]["health"] = 75
	battle.enemies[0]["health"] = 100
	battle.allies[2]["pending_spells"] = []

	battle.allies = [
		_slot_combatant("Mage", 22, "player", 0),
		_slot_combatant("Hero", 8, "player", 1),
	]
	battle.enemies = [
		_slot_combatant("Goblin", 10, "enemy", 0),
		_slot_combatant("Bruiser", 18, "enemy", 1),
	]
	battle.allies[0]["skill"] = 3
	battle.enemies[0]["skill"] = 3
	battle.enemies[1]["skill"] = 3
	battle.enemies[0]["health"] = 100
	battle.enemies[1]["health"] = 140
	battle.enemies[0]["covered_by_side"] = "enemy"
	battle.enemies[0]["covered_by_slot"] = 1
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	battle.selected_enemy_slot = 0
	var cover_holds_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(str(cover_holds_preview.get("redirected_to", "")) == "Bruiser",
			"A delayed-spell preview should redirect Cover when the caster resolves before the coverer acts."):
		return false

	battle.allies[0]["momentum"] = 12
	battle.enemies[1]["momentum"] = 18
	battle.enemies[0]["covered_by_side"] = "enemy"
	battle.enemies[0]["covered_by_slot"] = 1
	var cover_expires_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(str(cover_expires_preview.get("redirected_to", "")).is_empty()
			and str(cover_expires_preview.get("target_name", "")) == "Goblin",
			"A delayed-spell preview should not assume Cover survives if the coverer acts before resolve."):
		return false

	var hero_sheet: CharacterSheet = load("res://data/characters/hero.tres")
	if not _expect(int(hero_sheet.grit) == int(hero_sheet.skill)
			and int(hero_sheet.create_runtime_combatant()["grit"]) == int(hero_sheet.skill),
			"Character sheets should start with base Grit equal to Skill."):
		return false
	var clamped := CharacterSheet.new()
	clamped.grit = -4
	if not _expect(int(clamped.create_runtime_combatant()["grit"]) == 0,
			"Base Grit should clamp to at least 0."):
		return false

	battle.allies = [_slot_combatant("Hero", 10, "player", 0)]
	battle.enemies = [_slot_combatant("Goblin", 10, "enemy", 0)]
	battle.allies[0]["skill"] = 3
	battle.enemies[0]["skill"] = 3
	battle.allies[0]["grit"] = 3
	battle.enemies[0]["grit"] = 3
	battle.allies[0]["round_grit_bonus"] = 0
	battle.enemies[0]["round_grit_bonus"] = 0
	if not _expect(battle.overwhelm_threshold(battle.allies[0], battle.enemies[0]) == 13
			and not battle._is_overwhelming(battle.allies[0], battle.enemies[0], 10),
			"Equal-stat fighters should keep the old Skill x 2 Overwhelm result when base Grit equals Skill."):
		return false

	var grit: AbilityDefinition = load("res://data/abilities/grit.tres")
	battle.allies[0]["momentum"] = 10
	battle.allies[0]["round_grit_bonus"] = 0
	battle._execute_ability(battle.allies[0], battle.allies[0], grit)
	if not _expect(int(battle.allies[0]["round_grit_bonus"]) == 2 and int(battle.allies[0]["grit"]) == 3,
			"A Grit ability should add a round bonus without changing base Grit."):
		return false
	battle.allies[0]["momentum"] = 10
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	battle.selected_ally_slot = 0
	var repeat_preview: Dictionary = battle.preview_player_ability(grit)
	if not _expect(str(repeat_preview.get("effect_text", "")).contains("Grit +2 (no change)"),
			"A Grit preview should say no change when the round bonus would not rise."):
		return false
	battle._execute_ability(battle.allies[0], battle.allies[0], grit)
	if not _expect(int(battle.allies[0]["round_grit_bonus"]) == 2,
			"Using the same Grit ability twice should not stack the round bonus."):
		return false
	battle.allies[0]["round_grit_bonus"] = 3
	battle._execute_ability(battle.allies[0], battle.allies[0], grit)
	if not _expect(int(battle.allies[0]["round_grit_bonus"]) == 3,
			"A smaller Grit ability should not lower a higher round bonus."):
		return false
	if not _expect(battle.effective_grit(battle.allies[0]) == 6,
			"Effective Grit should be base Grit plus the round bonus."):
		return false

	battle.allies[0]["momentum"] = 0
	battle.allies[0]["motive"] = 10
	battle.enemies[0]["momentum"] = 6
	battle.enemies[0]["motive"] = 10
	battle._finish_action()
	if not _expect(int(battle.allies[0]["round_grit_bonus"]) == 0 and int(battle.allies[0]["grit"]) == 3,
			"New Round should clear the round Grit bonus and leave base Grit unchanged."):
		return false

	battle.enemies[0]["abilities"] = [load("res://data/abilities/basic_attack.tres"), grit]
	battle.enemies[0]["health"] = 40
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["round_grit_bonus"] = 2
	var grit_options: Array = battle.enemy_ability_options(battle.enemies[0])
	var saw_grit := false
	for option in grit_options:
		if option == grit:
			saw_grit = true
	if not _expect(not saw_grit,
			"Enemy AI should skip a Grit ability that would not raise the round bonus."):
		return false
	battle.enemies[0]["round_grit_bonus"] = 0
	var open_grit_options: Array = battle.enemy_ability_options(battle.enemies[0])
	saw_grit = false
	for option in open_grit_options:
		if option == grit:
			saw_grit = true
	if not _expect(saw_grit,
			"Enemy AI should still consider Grit when it would raise the round bonus."):
		return false
	return true


func _run_casting_marker_checks() -> bool:
	var game_state := root.get_node("GameState")
	game_state.begin_combat_test(_badge_party_setups(), _badge_enemy_setups())
	await process_frame
	await process_frame
	await process_frame
	var battle = _current_battle()
	if not _expect(battle != null and battle.allies.size() == 4,
			"Casting marker checks should run on a 4v4 battle."):
		return false
	var firebolt: AbilityDefinition = load("res://data/abilities/firebolt.tres")
	battle.allies[2]["momentum"] = 12
	battle._cast_spell(battle.allies[2], true, firebolt, 1)
	battle.enemies[3]["pending_spells"] = [{
		"ability": firebolt,
		"target_is_enemy": false,
		"target_slot": 2,
		"momentum_at_cast": 16,
	}]
	battle._update_combatant_cards()
	await process_frame
	if not _expect(str(battle.ally_battlers[2].cast_label.text).contains("Casting Firebolt -> Wolf"),
			"A player caster should show Casting Firebolt and the target name."):
		return false
	if not _expect(str(battle.enemy_battlers[1].targeted_label.text).contains("Targeted by Firebolt"),
			"The targeted enemy should show Targeted by Firebolt."):
		return false
	if not _expect(str(battle.enemy_battlers[3].cast_label.text).contains("Casting Firebolt -> Mage"),
			"An enemy caster should show Casting Firebolt and the ally target."):
		return false
	if not _expect(str(battle.ally_battlers[2].cast_label.text).contains("Casting Firebolt -> Wolf")
			and battle.ally_battlers[2].targeted_label.visible
			and str(battle.ally_battlers[2].targeted_label.text).contains("Targeted by Firebolt"),
			"A fighter who is both casting and targeted should show both markers."):
		return false
	return true


func _run_battlefield_presentation_checks() -> bool:
	var game_state := root.get_node("GameState")
	game_state.combat_test_mode = false
	game_state.pending_world_battle = false
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var quest_manager := root.get_node("QuestManager")
	root.get_node("SaveManager").reset_save()
	quest_manager.reset_progress()
	game_state.reset_runtime_progress()
	game_state.set_party([
		"res://data/characters/hero.tres",
		"res://data/characters/vanguard.tres",
		"res://data/characters/mage.tres",
		"res://data/characters/scout.tres",
	])
	game_state.has_battle_result = false
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	if not await _finish_active_dialogue():
		return false
	var player: CharacterBody2D = world.get_node("Player")
	var start_position := player.global_position
	if not _expect(player.is_physics_processing() and player.movement_enabled,
			"Overworld movement should be active before an encounter."):
		return false
	game_state.begin_party_battle(["goblin", "wolf", "slime", "assassin"], "forest_edge", start_position)
	await process_frame
	await process_frame
	await process_frame
	var battle = game_state.current_battle()
	if not _expect(battle != null and battle.ally_battlers.size() == 4 and battle.enemy_battlers.size() == 4,
			"An overworld encounter should spawn a 4v4 battlefield on the map."):
		return false
	if not _expect(not player.visible and not player.is_physics_processing(),
			"Overworld input should pause while a battle is active."):
		return false
	var encounter_cell: Vector2i = battle.encounter_cell
	for key in battle.battler_cells.keys():
		var cell: Vector2i = battle.battler_cells[key]
		if not _expect(world.is_cell_walkable(cell),
				"Battler %s should spawn on a walkable tile, got %s." % [str(key), str(cell)]):
			return false
		if not _expect(Vector2(cell).distance_to(Vector2(encounter_cell)) <= 8.0,
				"Battler %s should spawn near the encounter spot." % str(key)):
			return false
	var ally_cells: Array[Vector2i] = []
	var enemy_cells: Array[Vector2i] = []
	for index in range(4):
		ally_cells.append(battle.battler_cells["player_%d" % index])
		enemy_cells.append(battle.battler_cells["enemy_%d" % index])
	var staggered := false
	for cell in ally_cells:
		if cell.y != ally_cells[0].y:
			staggered = true
	if not _expect(staggered, "Party formation should be staggered with front/back depth."):
		return false
	battle.allies[0]["health"] = 0
	battle._update_combatant_cards()
	await process_frame
	if not _expect(battle.ally_battlers[0].ko_played,
			"KO'd battlers should play a fade/fall and stay greyed out."):
		return false
	battle.allies[0]["shield"] = 10
	battle.allies[0]["health"] = 80
	battle._update_combatant_cards()
	await process_frame
	var hp_bar: ProgressBar = battle.ally_battlers[0].hp_bar
	if not _expect(hp_bar != null and int(hp_bar.value) == 80,
			"HP bars above battlers should update with Health."):
		return false
	if not _expect(battle.defense_badge("player", 0, "shield").visible,
			"Status icons above heads should update when Shield is raised."):
		return false
	if not _expect(str(battle.ally_battlers[0].stat_label.text).contains("Mom")
			or str(battle.ally_battlers[0].stat_label.text).contains("Sk"),
			"Debug stat lines should show Mom, Sk, Gr, and Mot."):
		return false
	battle.show_debug_stats = false
	battle._update_combatant_cards()
	if not _expect(not battle.ally_battlers[0].stat_label.visible,
			"show_debug_stats should hide the debug stat line."):
		return false
	battle.show_debug_stats = true
	game_state.finish_battle(true)
	await process_frame
	await process_frame
	if not _expect(player.visible and player.is_physics_processing(),
			"Overworld movement should resume after the fight ends."):
		return false
	if not _expect(player.global_position.distance_to(start_position) < 1.0,
			"Exploring should resume from the same encounter spot."):
		return false
	if not _expect(world.get_battle() == null,
			"Battlers should be removed when the fight ends."):
		return false
	world.queue_free()
	await process_frame
	game_state.reset_party_to_hero()
	return true


func _finish_active_dialogue() -> bool:
	var dialogue_manager := root.get_node("DialogueManager")
	if not _expect(dialogue_manager.is_dialogue_active(),
			"The forest map should open with starting dialogue."):
		return false
	var guard := 0
	while dialogue_manager.is_dialogue_active() and guard < 32:
		if dialogue_manager.is_waiting_for_choice():
			dialogue_manager.choose_dialogue_option(0)
		else:
			dialogue_manager.advance_dialogue()
		guard += 1
		await process_frame
	return _expect(not dialogue_manager.is_dialogue_active(),
			"Starting dialogue should finish so overworld checks can continue.")


func _current_battle():
	var game_state := root.get_node("GameState")
	if game_state.has_method("current_battle"):
		var battle = game_state.current_battle()
		if battle != null:
			return battle
	return current_scene


func _sheet_has_ability(sheet: CharacterSheet, ability_name: String) -> bool:
	for ability in sheet.abilities:
		if ability != null and str(ability.ability_name) == ability_name:
			return true
	return false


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


func _combatant(character_name: String, current_momentum: int) -> Combatant:
	var combatant := Combatant.new()
	combatant.name = character_name
	combatant.character_id = character_name.to_lower()
	combatant.health = 100
	combatant.max_health = 100
	combatant.momentum = current_momentum
	combatant.motive = 10
	combatant.skill = 3
	combatant.shield = 0
	combatant.wards = 0
	combatant.grit = 3
	combatant.round_grit_bonus = 0
	combatant.abilities = []
	combatant.pending_spells = []
	return combatant


func _slot_combatant(character_name: String, current_momentum: int, side_name: String, slot: int) -> Combatant:
	var combatant := _combatant(character_name, current_momentum)
	combatant.side = side_name
	combatant.slot = slot
	return combatant
