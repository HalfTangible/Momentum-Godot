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

	for child in root.get_children():
		if child.name != "GameState":
			child.queue_free()
	await process_frame
	print("Combat test room checks passed.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
