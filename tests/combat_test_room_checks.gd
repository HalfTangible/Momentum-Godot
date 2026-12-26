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
	room.player_fields["wards"].value = 1
	room.enemy_fields["max_health"].value = 64
	room.enemy_fields["health"].value = 60
	room.enemy_fields["momentum"].value = 21
	room.enemy_fields["skill"].value = 5
	room.enemy_fields["motive"].value = 3
	room.enemy_fields["shield"].value = 2
	room.enemy_fields["wards"].value = 0

	var player_setup: Dictionary = room.collect_player_setup()
	var enemy_setup: Dictionary = room.collect_enemy_setup()
	if not _expect(player_setup["health"] == 77 and player_setup["momentum"] == 18,
			"The Quick Test room should collect custom player starting values."):
		return
	if not _expect(enemy_setup["preset"] == "assassin" and enemy_setup["motive"] == 3,
			"The Quick Test room should collect the Assassin preset overrides."):
		return

	room.start_fight()
	await process_frame
	await process_frame
	var game_state := root.get_node("GameState")
	var battle := current_scene
	if not _expect(battle != null and battle.has_method("preview_player_ability"),
			"Start Fight should launch the real battle scene."):
		return
	if not _expect(bool(game_state.combat_test_mode),
			"Start Fight should mark the battle as a Quick Test."):
		return
	if not _expect(int(battle.player["health"]) == 77 and int(battle.player["max_health"]) == 88,
			"A test fight should use the custom player Health values."):
		return
	if not _expect(int(battle.player["momentum"]) == 18 and int(battle.player["skill"]) == 4
			and int(battle.player["motive"]) == 6 and int(battle.player["shield"]) == 5
			and int(battle.player["wards"]) == 1,
			"A test fight should use the custom player Momentum, Skill, Motive, Shield, and Wards."):
		return
	if not _expect(int(battle.enemy["health"]) == 60 and int(battle.enemy["momentum"]) == 21
			and battle.enemy["name"] == "Assassin",
			"A test fight should use the custom enemy starting values."):
		return

	var rematch_setup: Dictionary = game_state.combat_test_player_setup.duplicate(true)
	game_state.rematch_combat_test()
	await process_frame
	await process_frame
	battle = current_scene
	if not _expect(int(battle.player["health"]) == 77 and int(battle.player["momentum"]) == 18
			and int(battle.enemy["momentum"]) == 21,
			"Rematch should restore the same custom starting values."):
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
			and int(restored_player["shield"]) == 5,
			"Edit Values should restore the previous custom starting values."):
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
	battle = current_scene
	if not _expect(battle != null and battle.has_method("preview_player_ability"),
			"The restored Quick Test values should still launch a fight."):
		return

	battle.player["momentum"] = 20
	battle.player["skill"] = 3
	battle.player["motive"] = 10
	battle.enemy["momentum"] = 10
	battle.enemy["skill"] = 3
	battle.enemy["motive"] = 10
	battle.enemy["health"] = 100
	battle.enemy["max_health"] = 100
	battle.enemy["shield"] = 0
	battle.enemy["wards"] = 0
	battle.enemy["grit"] = 0
	battle.player["health"] = 100
	battle.player["shield"] = 0
	battle.player["wards"] = 0
	battle.player["grit"] = 0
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

	battle.player["momentum"] = 10
	battle.enemy["momentum"] = 10
	battle.enemy["health"] = 100
	var basic: AbilityDefinition = load("res://data/abilities/basic_attack.tres")
	var basic_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(int(basic_preview["overwhelming_hits"]) == 0 and int(basic_preview["damage_total"]) == 9,
			"Equal stats should preview normal Basic Attack damage."):
		return
	if not _expect(str(basic_preview["next_action"]) == "Enemy acts",
			"Preview should report Enemy acts when the player falls behind on Momentum."):
		return

	battle.player["momentum"] = 3
	battle.enemy["momentum"] = 4
	var round_preview: Dictionary = battle.preview_player_ability(basic)
	if not _expect(str(round_preview["next_action"]) == "New Round (+Motive)",
			"Preview should report a new round when the action spends the last Momentum."):
		return

	battle.player["momentum"] = 26
	battle.enemy["momentum"] = 20
	battle.enemy["health"] = 100
	battle.enemy["wards"] = 1
	var combo: AbilityDefinition = load("res://data/abilities/combo.tres")
	var combo_preview: Dictionary = battle.preview_player_ability(combo)
	if not _expect(int(combo_preview["warded_hits"]) == 1,
			"Combo preview should account for a Ward blocking one hit."):
		return
	if not _expect(int(combo_preview["hp_lost"]) == 9,
			"Combo preview should match live damage after the Ward breaks."):
		return
	if not _expect(int(combo_preview["player_momentum_after"]) == 20,
			"Combo preview should spend Momentum for every hit."):
		return

	battle.player["momentum"] = 20
	battle.enemy["momentum"] = 10
	battle.enemy["health"] = 100
	battle.enemy["wards"] = 0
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

	battle.player["momentum"] = 3
	battle.player["motive"] = 10
	battle.player["skill"] = 3
	battle.enemy["momentum"] = 0
	battle.enemy["motive"] = 10
	battle.enemy["skill"] = 3
	battle.enemy["health"] = 100
	battle.enemy["grit"] = 2
	battle.enemy["wards"] = 0
	battle.enemy["shield"] = 0
	var refresh_preview: Dictionary = battle.preview_player_ability(firebolt)
	if not _expect(int(refresh_preview["damage_total"]) == 10 and int(refresh_preview["overwhelming_hits"]) == 0,
			"Firebolt preview should use refreshed enemy Momentum and cleared Grit when the cast starts a new round."):
		return
	if not _expect(str(refresh_preview["next_action"]) == "Spell resolves",
			"After a cast refresh, Firebolt should still preview the pending spell resolve when the player keeps the turn."):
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
	battle = current_scene
	if not _expect(int(battle.player["motive"]) == 1,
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
	battle = current_scene
	if not _expect(int(battle.player["motive"]) == 4,
			"A partial Quick Test setup should keep the Assassin sheet Motive."):
		return
	if not _expect(int(game_state.combat_test_player_setup.get("motive", 4)) == 4
			and not game_state.combat_test_player_setup.has("motive"),
			"A partial setup should not store a substituted Motive of 1."):
		return
	battle.player["motive"] = 0
	battle.player["momentum"] = 0
	battle.enemy["motive"] = 10
	battle.enemy["momentum"] = 8
	battle._finish_action()
	if not _expect(int(battle.player["motive"]) == 1 and int(battle.player["momentum"]) == 1,
			"A fighter should recover at least 1 Momentum on refresh because Motive cannot be less than 1."):
		return
	battle.player["motive"] = 10

	if not _expect(battle.get_node_or_null("HitFeedback") != null,
			"Battle should create a HitFeedback layer for floating damage numbers."):
		return
	battle.hit_feedback_events.clear()
	battle.player["momentum"] = 10
	battle.enemy["momentum"] = 10
	battle.enemy["health"] = 100
	battle.enemy["wards"] = 0
	battle.enemy["shield"] = 0
	battle._execute_ability(battle.player, battle.enemy, basic)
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
	battle.player["momentum"] = 20
	battle.enemy["momentum"] = 10
	battle.enemy["health"] = 100
	battle._execute_ability(battle.player, battle.enemy, heavy)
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
	battle.player["momentum"] = 26
	battle.enemy["momentum"] = 20
	battle.enemy["health"] = 100
	battle.enemy["wards"] = 1
	battle._execute_ability(battle.player, battle.enemy, combo)
	await process_frame
	var combo_numbers := _damage_numbers(battle)
	if not _expect(combo_numbers.size() == 3, "Combo should spawn a floating number for each hit."):
		return
	if not _expect(str(combo_numbers[0].text) == "WARD",
			"A warded hit should spawn a WARD popup instead of damage."):
		return
	if not _expect(combo_numbers[0].position != combo_numbers[1].position
			and combo_numbers[1].position != combo_numbers[2].position,
			"Multi-hit damage numbers should be staggered so they do not overlap."):
		return

	battle.hit_feedback_events.clear()
	_clear_damage_numbers(battle)
	battle.enemy["wards"] = 0
	battle.enemy["shield"] = 12
	battle.enemy["health"] = 100
	battle.player["momentum"] = 10
	battle.enemy["momentum"] = 10
	battle._execute_ability(battle.player, battle.enemy, basic)
	await process_frame
	var shielded_numbers := _damage_numbers(battle)
	if not _expect(shielded_numbers.size() == 1 and str(shielded_numbers[0].text) == "0",
			"A fully shielded hit should spawn a clean 0 popup."):
		return

	for child in root.get_children():
		if child.name != "GameState":
			child.queue_free()
	await process_frame
	print("Combat test room checks passed.")
	quit()


func _damage_numbers(battle: Node) -> Array[Label]:
	var numbers: Array[Label] = []
	var layer := battle.get_node_or_null("HitFeedback")
	if layer == null:
		return numbers
	for child in layer.get_children():
		if child is Label and child.has_meta("damage_number"):
			numbers.append(child)
	return numbers


func _clear_damage_numbers(battle: Node) -> void:
	var layer := battle.get_node_or_null("HitFeedback")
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
