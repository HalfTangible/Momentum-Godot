extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var room: Control = load("res://scenes/debug/combat_test_room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	await process_frame

	var start_button: Button = room.get_node_or_null("TestMargin/TestLayout/StartFight")
	if start_button == null:
		start_button = room.find_child("StartFight", true, false) as Button
	if not _expect(start_button != null, "The Quick Test room should expose a Start Fight button."):
		return
	if not _expect(Rect2(Vector2.ZERO, Vector2(480, 270)).encloses(start_button.get_global_rect()),
			"Start Fight should stay inside the 480x270 viewport."):
		return

	room.player_fields["preset"].select(0)
	room._apply_preset(room.player_fields, "hero")
	room.enemy_fields["preset"].select(4)
	room._apply_preset(room.enemy_fields, "assassin")
	room.player_fields["max_health"].value = 88
	room.player_fields["health"].value = 77
	room.player_fields["momentum"].value = 18
	room.player_fields["skill"].value = 4
	room.player_fields["motive"].value = 6
	room.player_fields["shield"].value = 5
	room.player_fields["wards"].button_pressed = true
	room.enemy_fields["max_health"].value = 64
	room.enemy_fields["health"].value = 60
	room.enemy_fields["momentum"].value = 21
	room.enemy_fields["skill"].value = 5
	room.enemy_fields["motive"].value = 3
	room.enemy_fields["shield"].value = 2
	room.enemy_fields["wards"].button_pressed = false

	var player_setup: Dictionary = room.collect_player_setup()
	var enemy_setup: Dictionary = room.collect_enemy_setup()
	if not _expect(player_setup["health"] == 77 and player_setup["momentum"] == 18,
			"The Quick Test room should collect custom player starting values."):
		return
	if not _expect(room.player_fields.has("grit") and int(player_setup.get("grit", -1)) == 3,
			"Quick Test should default the Hero Grit input to the sheet Grit."):
		return
	room.player_fields["grit"].value = 6
	player_setup = room.collect_player_setup()
	if not _expect(int(player_setup["grit"]) == 6,
			"Quick Test should collect a custom base Grit override."):
		return
	if not _expect(enemy_setup["preset"] == "assassin" and enemy_setup["motive"] == 3,
			"The Quick Test room should collect the Assassin preset overrides."):
		return

	room.start_fight()
	await process_frame
	await process_frame
	await process_frame
	var game_state := root.get_node("GameState")
	var battle = _current_battle()
	if not _expect(battle != null and battle.has_method("preview_player_ability"),
			"Start Fight should launch the battlefield presentation."):
		return
	if not _expect(current_scene != null and current_scene.has_method("start_overworld_battle"),
			"Quick Test should launch the battlefield on the overworld map."):
		return
	if not _expect(battle.ally_battlers.size() >= 1 and battle.enemy_battlers.size() >= 1,
			"Quick Test should spawn battlers on the battlefield."):
		return
	if not _expect(bool(game_state.combat_test_mode),
			"Start Fight should mark the battle as a Quick Test."):
		return
	if not _expect(not root.get_node("DialogueManager").is_dialogue_active(),
			"Quick Test should not start overworld quest dialogue."):
		return
	if not _expect(int(battle.allies[0]["health"]) == 77 and int(battle.allies[0]["max_health"]) == 88,
			"A test fight should use the custom player Health values."):
		return
	if not _expect(int(battle.allies[0]["momentum"]) == 18 and int(battle.allies[0]["skill"]) == 4
			and int(battle.allies[0]["grit"]) == 6
			and int(battle.allies[0]["motive"]) == 6 and int(battle.allies[0]["shield"]) == 5
			and int(battle.allies[0]["wards"]) == 1,
			"A test fight should use the custom player Momentum, Skill, Grit, Motive, Shield, and Ward."):
		return
	if not _expect(int(battle.enemies[0]["health"]) == 60 and int(battle.enemies[0]["momentum"]) == 21
			and battle.enemies[0]["name"] == "Assassin",
			"A test fight should use the custom enemy starting values."):
		return

	var rematch_setup: Dictionary = game_state.combat_test_player_setup.duplicate(true)
	game_state.rematch_combat_test()
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(int(battle.allies[0]["health"]) == 77 and int(battle.allies[0]["momentum"]) == 18
			and int(battle.enemies[0]["momentum"]) == 21 and int(battle.allies[0]["wards"]) == 1
			and int(battle.allies[0]["grit"]) == 6,
			"Rematch should restore the same custom starting values, including Grit."):
		return
	if not _expect(int(game_state.combat_test_player_setup["shield"]) == int(rematch_setup["shield"]),
			"Rematch should keep the stored Quick Test overrides."):
		return

	game_state.return_to_combat_test()
	await process_frame
	await process_frame
	var restored_room := current_scene
	if not _expect(restored_room != null and restored_room.has_method("collect_player_setup"),
			"Edit Values should return to the Quick Test room."):
		return
	var restored_player: Dictionary = restored_room.collect_player_setup()
	if not _expect(int(restored_player["health"]) == 77 and int(restored_player["momentum"]) == 18
			and int(restored_player["grit"]) == 6
			and int(restored_player["shield"]) == 5 and int(restored_player["wards"]) == 1
			and restored_room.player_fields["wards"].button_pressed,
			"Edit Values should restore the previous custom starting values, including Grit and Ward."):
		return
	if not _expect(int(restored_room.player_fields["motive"].min_value) == 1
			and int(restored_room.enemy_fields["motive"].min_value) == 1,
			"Quick Test Motive inputs should not allow values below 1."):
		return
	restored_room.player_fields["motive"].value = 0
	if not _expect(int(restored_room.collect_player_setup()["motive"]) == 1,
			"Quick Test should clamp a Motive override of 0 up to 1."):
		return
	restored_room.player_fields["motive"].value = 6

	game_state.begin_combat_test(player_setup, enemy_setup)
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(battle != null and battle.has_method("preview_player_ability"),
			"The restored Quick Test values should still launch a fight."):
		return

	battle.allies[0]["momentum"] = 20
	battle.allies[0]["skill"] = 3
	battle.allies[0]["motive"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["skill"] = 3
	battle.enemies[0]["motive"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["max_health"] = 100
	battle.enemies[0]["shield"] = 0
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["grit"] = 3
	battle.enemies[0]["round_grit_bonus"] = 0
	battle.allies[0]["health"] = 100
	battle.allies[0]["shield"] = 0
	battle.allies[0]["wards"] = 0
	battle.allies[0]["grit"] = 3
	battle.allies[0]["round_grit_bonus"] = 0
	var heavy: AbilityDefinition = load("res://data/abilities/heavy_attack.tres")
	var heavy_preview: Dictionary = battle.preview_player_ability(heavy)
	if not _expect(int(heavy_preview["overwhelming_hits"]) == 1,
			"Heavy Attack preview should apply Momentum bonus before the Overwhelm check."):
		return
	if not _expect(int(heavy_preview["damage_total"]) == 34,
			"An overwhelming Heavy Attack should preview doubled damage."):
		return
	if not _expect(int(heavy_preview["player_momentum_after"]) == 16,
			"Heavy Attack preview should add the bonus, then pay the Momentum cost."):
		return
	if not _expect(str(heavy_preview["next_action"]) == "Act again",
			"Preview should report Act again when player Momentum stays ahead."):
		return
	if not _expect(str(heavy_preview["summary"]).contains("OVERWHELM (2×)"),
			"Overwhelm previews should clearly mark doubled damage."):
		return

	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	var basic: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	var basic_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(basic_preview["overwhelming_hits"]) == 0 and int(basic_preview["damage_total"]) == 9,
			"Equal stats should preview normal Basic Attack damage."):
		return
	if not _expect(str(basic_preview["next_action"]) == "Enemy acts",
			"Preview should report Enemy acts when the player falls behind on Momentum."):
		return

	battle.allies[0]["momentum"] = 3
	battle.enemies[0]["momentum"] = 4
	var round_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(str(round_preview["next_action"]) == "New Round (+Motive)",
			"Preview should report a new round when the action spends the last Momentum."):
		return

	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 1
	var combo: AbilityDefinition = load("res://data/abilities/combo.tres")
	var combo_preview: Dictionary = battle.preview_player_ability(combo)
	if not _expect(int(combo_preview["warded_hits"]) == 1,
			"Combo preview should account for a Ward blocking one hit."):
		return
	if not _expect(int(combo_preview["hp_lost"]) == 6,
			"Combo preview should match live damage after the Ward breaks and drains Momentum."):
		return
	if not _expect(int(combo_preview["player_momentum_after"]) == 18,
			"Combo preview should spend Momentum for every hit and drain 2 more when a Ward blocks."):
		return

	battle.allies[0]["momentum"] = 20
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 0
	var firebolt: AbilityDefinition = load("res://data/abilities/firebolt.tres")
	var firebolt_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(bool(firebolt_preview["cast_only"]) and int(firebolt_preview["damage_total"]) == 20,
			"Firebolt preview should use cast-time Momentum for Overwhelm damage."):
		return
	if not _expect(int(firebolt_preview["player_momentum_after"]) == 17,
			"Firebolt preview should pay the cast cost immediately."):
		return
	if not _expect(str(firebolt_preview["next_action"]) == "Spell resolves",
			"Firebolt preview should say the pending spell resolves instead of promising a free action."):
		return
	if not _expect(str(firebolt_preview["summary"]).contains("resolves at 20 Mom")
			and not str(firebolt_preview["summary"]).contains("uses 20 Mom"),
			"Firebolt preview should describe cast-time Overwhelm Momentum, not a 20-point spend."):
		return

	battle.allies[0]["momentum"] = 3
	battle.allies[0]["motive"] = 10
	battle.allies[0]["skill"] = 3
	battle.enemies[0]["momentum"] = 0
	battle.enemies[0]["motive"] = 10
	battle.enemies[0]["skill"] = 3
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["round_grit_bonus"] = 2
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["shield"] = 0
	var refresh_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(int(refresh_preview["damage_total"]) == 10 and int(refresh_preview["overwhelming_hits"]) == 0,
			"Firebolt preview should use refreshed enemy Momentum and cleared Grit when the cast starts a new round."):
		return
	if not _expect(str(refresh_preview["next_action"]) == "Spell resolves",
			"After a cast refresh, Firebolt should still preview the pending spell resolve when the player keeps the turn."):
		return

	battle.allies[0]["momentum"] = 20
	battle.allies[0]["skill"] = 3
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["skill"] = 3
	battle.enemies[0]["health"] = 10
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["shield"] = 0
	battle.enemies[0]["grit"] = 3
	battle.enemies[0]["round_grit_bonus"] = 0
	var lethal_cast_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(int(lethal_cast_preview["damage_total"]) == 20,
			"A lethal Firebolt preview should still report resolve damage."):
		return
	if not _expect(str(lethal_cast_preview["next_action"]) == "Spell resolves",
			"A delayed spell preview should not report Victory before the spell actually resolves."):
		return
	if not _expect(int(battle.enemies[0]["health"]) == 10,
			"Previewing a delayed spell should leave the live target's Health unchanged."):
		return

	var game_state_setup := {
		"preset": "hero",
		"sheet_path": "res://data/characters/hero.tres",
		"name": "Hero",
		"max_health": 100,
		"health": 100,
		"momentum": 10,
		"skill": 3,
		"motive": -2,
		"shield": 0,
		"wards": 0,
	}
	game_state.begin_combat_test(game_state_setup, enemy_setup)
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(int(battle.allies[0]["motive"]) == 1,
			"Combat setup should clamp a negative Motive override to 1."):
		return
	var partial_player := {
		"preset": "assassin",
		"sheet_path": "res://data/characters/assassin.tres",
		"name": "Assassin",
	}
	game_state.begin_combat_test(partial_player, enemy_setup)
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(int(battle.allies[0]["motive"]) == 4,
			"A partial Quick Test setup should keep the Assassin sheet Motive."):
		return
	if not _expect(int(game_state.combat_test_player_setup.get("motive", 4)) == 4
			and not game_state.combat_test_player_setup.has("motive"),
			"A partial setup should not store a substituted Motive of 1."):
		return
	battle.allies[0]["motive"] = 0
	battle.allies[0]["momentum"] = 0
	battle.enemies[0]["motive"] = 10
	battle.enemies[0]["momentum"] = 8
	battle._finish_action()
	if not _expect(int(battle.allies[0]["motive"]) == 1 and int(battle.allies[0]["momentum"]) == 1,
			"A fighter should recover at least 1 Momentum on refresh because Motive cannot be less than 1."):
		return
	battle.allies[0]["motive"] = 10

	if not _expect(battle.find_child("HitFeedback", true, false) != null,
			"Battle should create a HitFeedback layer for floating damage numbers."):
		return
	battle.hit_feedback_events.clear()
	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["shield"] = 0
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	await process_frame
	var regular_numbers := _damage_numbers(battle)
	if not _expect(regular_numbers.size() == 1, "A regular hit should spawn one floating damage number."):
		return
	if not _expect(str(regular_numbers[0].text) == "9" and not bool(regular_numbers[0].get_meta("overwhelming")),
			"A regular hit should spawn a standard damage number."):
		return
	var regular_font_size := regular_numbers[0].get_theme_font_size("font_size")
	if not _expect(battle.hit_feedback_events.size() == 1
			and str(battle.hit_feedback_events[0]["flash"]) == "regular",
			"A regular hit should trigger a single hit flash."):
		return

	battle.hit_feedback_events.clear()
	_clear_damage_numbers(battle)
	battle.allies[0]["momentum"] = 20
	battle.enemies[0]["momentum"] = 10
	battle.enemies[0]["health"] = 100
	battle._execute_ability(battle.allies[0], battle.enemies[0], heavy)
	await process_frame
	var overwhelm_numbers := _damage_numbers(battle)
	if not _expect(overwhelm_numbers.size() == 1, "An Overwhelming hit should spawn one floating damage number."):
		return
	if not _expect(str(overwhelm_numbers[0].text) == "34" and bool(overwhelm_numbers[0].get_meta("overwhelming")),
			"An Overwhelming hit should spawn a distinct doubled damage number."):
		return
	if not _expect(overwhelm_numbers[0].get_theme_font_size("font_size") > regular_font_size,
			"Overwhelming damage numbers should be larger than regular hits."):
		return
	if not _expect(battle.hit_feedback_events.size() == 1
			and str(battle.hit_feedback_events[0]["flash"]) == "overwhelm",
			"An Overwhelming hit should trigger the heavier hit flash."):
		return

	battle.hit_feedback_events.clear()
	_clear_damage_numbers(battle)
	battle.allies[0]["momentum"] = 26
	battle.enemies[0]["momentum"] = 20
	battle.enemies[0]["health"] = 100
	battle.enemies[0]["wards"] = 1
	battle._execute_ability(battle.allies[0], battle.enemies[0], combo)
	await process_frame
	var combo_numbers := _damage_numbers(battle)
	if not _expect(combo_numbers.size() == 4, "Combo should spawn a floating number for each hit plus the Ward drain."):
		return
	if not _expect(str(combo_numbers[0].text) == "WARD",
			"A warded hit should spawn a WARD popup instead of damage."):
		return
	if not _expect(str(combo_numbers[1].text) == "-2",
			"A Ward block should spawn a floating Momentum drain on the attacker."):
		return
	if not _expect(combo_numbers[0].position != combo_numbers[1].position
			and combo_numbers[1].position != combo_numbers[2].position,
			"Multi-hit damage numbers should be staggered so they do not overlap."):
		return

	battle.hit_feedback_events.clear()
	_clear_damage_numbers(battle)
	battle.enemies[0]["wards"] = 0
	battle.enemies[0]["shield"] = 12
	battle.enemies[0]["health"] = 100
	battle.allies[0]["momentum"] = 10
	battle.enemies[0]["momentum"] = 10
	battle._execute_ability(battle.allies[0], battle.enemies[0], basic)
	await process_frame
	var shielded_numbers := _damage_numbers(battle)
	var saw_zero := false
	for number in shielded_numbers:
		if str(number.text) == "0":
			saw_zero = true
	if not _expect(saw_zero,
			"A fully shielded hit should spawn a clean 0 popup."):
		return

	game_state.return_to_combat_test()
	await process_frame
	await process_frame
	var party_room := current_scene
	if not _expect(party_room != null and party_room.has_method("apply_match_preset"),
			"The Quick Test room should support 4v4 match presets."):
		return
	party_room.apply_match_preset("4v4")
	await process_frame
	if not _expect(party_room.player_slots.size() == 4 and party_room.enemy_slots.size() == 4,
			"The 4v4 preset should enable four player slots and four enemy slots."):
		return
	party_room.player_slots[0]["momentum"].value = 22
	party_room.player_slots[1]["health"].value = 120
	party_room.player_slots[3]["motive"].value = 6
	party_room.enemy_slots[3]["momentum"].value = 19
	party_room.enemy_slots[1]["wards"].button_pressed = true
	var party_player_setups: Array = party_room.collect_player_setups()
	var party_enemy_setups: Array = party_room.collect_enemy_setups()
	if not _expect(party_player_setups.size() == 4 and str(party_player_setups[1]["preset"]) == "vanguard",
			"The 4v4 room should collect every player slot."):
		return
	if not _expect(int(party_player_setups[0]["momentum"]) == 22
			and int(party_enemy_setups[3]["momentum"]) == 19,
			"The 4v4 room should collect per-slot Momentum overrides."):
		return
	party_room.start_fight()
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(battle.allies.size() == 4 and battle.enemies.size() == 4,
			"Start Fight should launch a 4v4 battle from the Quick Test room."):
		return
	if not _expect(int(battle.allies[0]["momentum"]) == 22 and int(battle.allies[1]["health"]) == 120
			and battle.allies[3]["name"] == "Scout",
			"A 4v4 test fight should use the custom party starting values."):
		return
	if not _expect(int(battle.enemies[3]["momentum"]) == 19 and int(battle.enemies[1]["wards"]) == 1,
			"A 4v4 test fight should use the custom enemy starting values."):
		return

	battle.selected_enemy_slot = 1
	battle.active_side = "player"
	battle.active_slot = 0
	battle.player_turn = true
	heavy = load("res://data/abilities/heavy_attack.tres")
	battle.allies[0]["momentum"] = 20
	battle.allies[0]["skill"] = 3
	battle.enemies[1]["momentum"] = 10
	battle.enemies[1]["skill"] = 3
	battle.enemies[1]["health"] = 100
	battle.enemies[1]["wards"] = 0
	battle.enemies[1]["shield"] = 0
	battle.enemies[1]["grit"] = 3
	battle.enemies[1]["round_grit_bonus"] = 0
	var slot_preview: Dictionary = battle.preview_player_ability(heavy)
	if not _expect(str(slot_preview.get("target_name", "")) == "Wolf",
			"Ability previews should use the currently selected enemy slot."):
		return
	if not _expect(int(slot_preview["overwhelming_hits"]) == 1,
			"Per-slot Overwhelm previews should still apply the Heavy Attack bonus."):
		return
	battle.enemies[1]["shield"] = 22
	battle.enemies[1]["wards"] = 0
	battle.enemies[1]["grit"] = 3
	battle.enemies[1]["round_grit_bonus"] = 0
	battle.allies[0]["momentum"] = 20
	var shielded_slot_preview: Dictionary = battle.preview_player_ability(heavy)
	if not _expect(int(shielded_slot_preview["hp_lost"]) == 12
			and str(shielded_slot_preview["summary"]).contains("34 dmg -> 12 after Shield"),
			"Selected-target previews should account for that enemy's Shield."):
		return
	battle.enemies[1]["shield"] = 0
	battle.enemies[1]["wards"] = 1
	var warded_slot_preview: Dictionary = battle.preview_player_ability(heavy)
	if not _expect(int(warded_slot_preview["hp_lost"]) == 0
			and str(warded_slot_preview["summary"]).contains("Blocked by WARD")
			and str(warded_slot_preview["summary"]).contains("attacker -2 Mom"),
			"Selected-target previews should report a Ward block on that enemy."):
		return
	battle.enemies[1]["wards"] = 0

	battle.allies[0]["momentum"] = 20
	battle.allies[0]["skill"] = 3
	battle.allies[1]["momentum"] = 8
	battle.allies[2]["momentum"] = 8
	battle.allies[3]["momentum"] = 8
	battle.enemies[0]["momentum"] = 10
	battle.enemies[1]["momentum"] = 18
	battle.enemies[1]["skill"] = 2
	battle.enemies[1]["health"] = 10
	battle.enemies[1]["wards"] = 0
	battle.enemies[1]["shield"] = 0
	battle.enemies[1]["grit"] = 3
	battle.enemies[1]["round_grit_bonus"] = 0
	battle.enemies[2]["momentum"] = 8
	battle.enemies[3]["momentum"] = 9
	var delayed_slot_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(str(delayed_slot_preview["next_action"]) == "Wolf acts",
			"A delayed spell preview should keep a living target in turn order until the spell resolves."):
		return

	battle.hit_feedback_events.clear()
	_clear_damage_numbers(battle)
	basic = load("res://data/abilities/basic_attack.tres")
	battle.allies[0]["momentum"] = 10
	battle.enemies[1]["momentum"] = 10
	battle.enemies[1]["health"] = 100
	battle._execute_ability(battle.allies[0], battle.enemies[1], basic)
	await process_frame
	if not _expect(battle.hit_feedback_events.size() == 1
			and int(battle.hit_feedback_events[0]["target_slot"]) == 1
			and str(battle.hit_feedback_events[0]["target_side"]) == "enemy",
			"Hit feedback should anchor to the specific struck enemy slot."):
		return
	var slot_numbers := _damage_numbers(battle)
	if not _expect(slot_numbers.size() == 1 and int(slot_numbers[0].get_meta("target_slot")) == 1,
			"Floating damage numbers should spawn on the struck 4v4 combatant."):
		return

	battle.enemies[1]["health"] = 0
	battle.selected_enemy_slot = 1
	battle._ensure_valid_targets()
	if not _expect(battle.selected_enemy_slot != 1 and int(battle.enemies[battle.selected_enemy_slot]["health"]) > 0,
			"KO retargeting should move off a defeated enemy slot."):
		return

	battle.enemies[2]["momentum"] = 0
	battle.enemies[2]["health"] = 100
	battle.enemies[2]["motive"] = 8
	battle.allies[0]["momentum"] = 5
	battle.allies[0]["motive"] = 10
	battle.allies[1]["momentum"] = 5
	battle.allies[2]["momentum"] = 5
	battle.allies[3]["momentum"] = 5
	battle.enemies[0]["momentum"] = 5
	battle.enemies[1]["health"] = 0
	battle.enemies[3]["momentum"] = 5
	var multi_refresh: bool = battle._refresh_round_for_sides(battle.allies, battle.enemies)
	if not _expect(multi_refresh and int(battle.enemies[2]["momentum"]) == 8,
			"A single living fighter at 0 Momentum should refresh the whole 4v4 field."):
		return
	if not _expect(int(battle.allies[0]["momentum"]) == 15,
			"Living allies should all gain Motive when any living fighter is depleted."):
		return

	game_state.rematch_combat_test()
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(battle.allies.size() == 4 and int(battle.allies[0]["momentum"]) == 22
			and int(battle.enemies[3]["momentum"]) == 19 and int(battle.enemies[1]["wards"]) == 1,
			"4v4 Rematch should restore the same custom starting values."):
		return

	game_state.return_to_combat_test()
	await process_frame
	await process_frame
	party_room = current_scene
	if not _expect(party_room.player_slots.size() == 4 and party_room.enemy_slots.size() == 4,
			"Edit Values should restore all 4v4 Quick Test slots."):
		return
	var restored_players: Array = party_room.collect_player_setups()
	var restored_enemies: Array = party_room.collect_enemy_setups()
	if not _expect(int(restored_players[0]["momentum"]) == 22 and int(restored_players[1]["health"]) == 120
			and int(restored_enemies[3]["momentum"]) == 19 and int(restored_enemies[1]["wards"]) == 1
			and party_room.enemy_slots[1]["wards"].button_pressed,
			"Edit Values should restore the previous 4v4 starting values, including the Ward toggle."):
		return
	if not _expect(party_room.player_slots[0]["wards"] is CheckBox
			and party_room.enemy_slots[0]["wards"] is CheckBox,
			"Quick Test should use an on/off Ward checkbox for every slot."):
		return
	if not _expect(int(party_room.player_slots[3]["motive"].min_value) == 1,
			"Every 4v4 Motive input should stay at least 1."):
		return
	var clamp_players: Array = party_room.collect_player_setups()
	var clamp_setup: Array = party_room.collect_enemy_setups()
	clamp_setup[0]["wards"] = 4
	game_state.begin_combat_test(clamp_players, clamp_setup)
	await process_frame
	await process_frame
	await process_frame
	battle = _current_battle()
	if not _expect(int(battle.enemies[0]["wards"]) == 1,
			"A Quick Test Ward value above 1 should clamp to on."):
		return

	for child in root.get_children():
		if child.name != "GameState":
			child.queue_free()
	await process_frame
	print("Combat test room checks passed.")
	quit()


func _current_battle():
	var game_state := root.get_node("GameState")
	if game_state.has_method("current_battle"):
		var battle = game_state.current_battle()
		if battle != null:
			return battle
	return current_scene


func _damage_numbers(battle: Node) -> Array[Label]:
	var numbers: Array[Label] = []
	var layer := battle.find_child("HitFeedback", true, false)
	if layer == null:
		return numbers
	for child in layer.get_children():
		if child is Label and child.has_meta("damage_number"):
			numbers.append(child)
	return numbers


func _clear_damage_numbers(battle: Node) -> void:
	var layer := battle.find_child("HitFeedback", true, false)
	if layer == null:
		return
	for child in layer.get_children():
		child.free()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
