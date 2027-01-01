extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var game_state := root.get_node("GameState")
	game_state.combat_test_mode = false
	game_state.pending_world_battle = false
	game_state.reset_party_to_hero()
	root.get_node("SaveManager").reset_save()
	root.get_node("QuestManager").reset_progress()
	var world: Node = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	await _finish_dialogue()
	var player: CharacterBody2D = world.get_node("Player")
	game_state.begin_battle("Goblin", "forest_edge", player.global_position)
	await process_frame
	await process_frame
	await process_frame
	var battle = game_state.current_battle()
	if not _expect(battle != null, "A hosted overworld battle should start for the layout check."):
		return

	var viewport_rect := Rect2(Vector2.ZERO, Vector2(480, 270))
	var turn_strip: Control = battle.find_child("TurnOrderStrip", true, false)
	if not _expect(turn_strip != null and viewport_rect.encloses(turn_strip.get_global_rect()),
			"The turn-order strip should stay within the game viewport."):
		return

	var ability_menu: PanelContainer = battle.find_child("AbilityMenu", true, false)
	var ability_buttons: HFlowContainer = battle.find_child("AbilityButtons", true, false)
	if not _expect(ability_menu != null and ability_buttons != null,
			"The JRPG command menu should exist."):
		return
	if not _expect(viewport_rect.encloses(ability_menu.get_global_rect()),
			"Ability menu should fit the viewport."):
		return
	for button_name in ["AttackButton", "SkillsButton", "DefendButton", "PassButton"]:
		var button: Button = ability_buttons.get_node_or_null(button_name)
		if not _expect(button != null and viewport_rect.encloses(button.get_global_rect()),
				button_name + " should be visible inside the viewport."):
			return

	battle.open_command_group("attack")
	await process_frame
	if not _expect(ability_buttons.get_child_count() >= 4,
			"Attack should open a submenu of damaging basics."):
		return
	var attack_names: PackedStringArray = battle.command_button_names()
	if not _expect(attack_names.has("Basic Attack") and attack_names.has("Combo")
			and attack_names.has("Heavy Attack") and not attack_names.has("Firebolt"),
			"Attack submenu should list damaging basics and leave Firebolt in Skills."):
		return
	for button in ability_buttons.get_children():
		if button is Control and not _expect(viewport_rect.encloses(button.get_global_rect()),
				str(button.name) + " should remain visible in the Attack submenu."):
			return

	battle.open_command_group("skills")
	await process_frame
	if not _expect(battle.command_button_names().has("Firebolt"),
			"Skills submenu should contain Firebolt."):
		return
	battle.open_command_group("defend")
	await process_frame
	var defend_names: PackedStringArray = battle.command_button_names()
	if not _expect(defend_names.has("Shield") and defend_names.has("Grit") and defend_names.has("Ward"),
			"Defend submenu should contain Shield, Grit, and Ward."):
		return

	if not _expect(battle.ally_battlers.size() == 1 and battle.enemy_battlers.size() == 1,
			"A default battle should spawn one battler per side."):
		return
	var ally_hp: ProgressBar = battle.ally_battlers[0].hp_bar
	if not _expect(ally_hp != null, "Each battler should have an HP bar above their head."):
		return

	game_state.finish_battle(false)
	await process_frame
	world.queue_free()
	await process_frame

	game_state.begin_combat_test(_party_setups(), _enemy_setups())
	await process_frame
	await process_frame
	await process_frame
	var party_battle = game_state.current_battle()
	if not _expect(party_battle != null and party_battle.allies.size() == 4 and party_battle.enemies.size() == 4,
			"A 4v4 Quick Test should load four allies and four enemies."):
		return
	if not _expect(party_battle.ally_battlers.size() == 4 and party_battle.enemy_battlers.size() == 4,
			"The 4v4 battlefield should spawn four battlers per side."):
		return
	var party_menu: PanelContainer = party_battle.find_child("AbilityMenu", true, false)
	if not _expect(party_menu != null and viewport_rect.encloses(party_menu.get_global_rect()),
			"The 4v4 ability menu should stay inside the viewport."):
		return
	var party_strip: Control = party_battle.find_child("TurnOrderStrip", true, false)
	if not _expect(party_strip != null and viewport_rect.encloses(party_strip.get_global_rect()),
			"The 4v4 turn-order strip should stay inside the viewport."):
		return

	party_battle.allies[0]["shield"] = 10
	party_battle.allies[1]["round_grit_bonus"] = 2
	party_battle.allies[2]["wards"] = 1
	party_battle.allies[2]["covered_by_side"] = "player"
	party_battle.allies[2]["covered_by_slot"] = 1
	party_battle.allies[2]["pending_spells"] = [{
		"ability": load("res://data/abilities/firebolt.tres"),
		"target_is_enemy": true,
		"target_slot": 0,
		"momentum_at_cast": 12,
	}]
	party_battle.enemies[0]["shield"] = 8
	party_battle.enemies[1]["wards"] = 1
	party_battle.enemies[2]["round_grit_bonus"] = 2
	party_battle.enemies[3]["shield"] = 6
	party_battle.enemies[3]["round_grit_bonus"] = 2
	party_battle.enemies[3]["wards"] = 1
	party_battle._update_combatant_cards()
	await process_frame
	await process_frame
	for battler in party_battle.ally_battlers + party_battle.enemy_battlers:
		var stat_label: Label = battler.stat_label
		if not _expect(stat_label != null and stat_label.visible,
				"Debug stat lines should be visible above battlers by default."):
			return
		if not _status_fits(stat_label, party_battle.debug_stat_line(
				party_battle.allies[battler.slot] if battler.side_name == "player" else party_battle.enemies[battler.slot]
			)):
			return
		if not _expect(party_battle.defense_badge(battler.side_name, battler.slot, "shield") != null,
				"Each battler should expose status icons next to the HP bar."):
			return
	if not _expect(viewport_rect.encloses(party_menu.get_global_rect()),
			"The 4v4 ability menu should stay inside the viewport after status icons appear."):
		return

	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	game_state.combat_test_mode = false
	game_state.pending_world_battle = false
	game_state.defeated_encounters.clear()
	game_state.set_party([
		"res://data/characters/hero.tres",
		"res://data/characters/vanguard.tres",
		"res://data/characters/mage.tres",
		"res://data/characters/scout.tres",
	])
	root.get_node("QuestManager").reset_progress()
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	await process_frame
	await process_frame
	var dialogue_manager := root.get_node("DialogueManager")
	var dialogue_guard := 0
	while dialogue_manager.is_dialogue_active() and dialogue_guard < 32:
		if dialogue_manager.is_waiting_for_choice():
			dialogue_manager.choose_dialogue_option(0)
		else:
			dialogue_manager.advance_dialogue()
		dialogue_guard += 1
		await process_frame
	player = world.get_node("Player")
	game_state.encounter_position = Vector2.ZERO
	game_state.begin_party_battle(["Goblin", "Wolf", "Slime", "Assassin"], "forest_edge", player.global_position)
	await process_frame
	await process_frame
	await process_frame
	var encounter_battle = game_state.current_battle()
	if not _expect(encounter_battle != null and encounter_battle.ally_battlers.size() == 4,
			"A 4v4 overworld encounter should spawn for the layout check."):
		return
	if encounter_battle.has_method("_fit_camera_to_formation"):
		encounter_battle._fit_camera_to_formation()
	if encounter_battle.has_method("_sync_overheads"):
		encounter_battle._sync_overheads()
	await process_frame
	var top_strip: Control = encounter_battle.find_child("TurnOrderStrip", true, false)
	var preview_bar: Control = encounter_battle.find_child("AbilityPreview", true, false)
	var bottom_menu: Control = encounter_battle.find_child("AbilityMenu", true, false)
	var canvas_xform: Transform2D = root.get_viewport().get_canvas_transform()
	var overhead_rects: Array[Rect2] = []
	var visible_arrows := 0
	for battler in encounter_battle.ally_battlers + encounter_battle.enemy_battlers:
		if battler.has_method("sync_overhead_to_screen"):
			battler.sync_overhead_to_screen(canvas_xform)
		var overhead: Control = battler.overhead_group() if battler.has_method("overhead_group") else battler.find_child("OverheadGroup", true, false)
		if not _expect(overhead != null, str(battler.name) + " should expose an overhead group."):
			return
		var head_screen: Vector2 = canvas_xform * battler.head_world_position()
		var overhead_rect: Rect2 = overhead.get_global_rect()
		var overhead_center_x := overhead_rect.position.x + overhead_rect.size.x * 0.5
		if not _expect(absf(overhead_center_x - head_screen.x) <= 10.0
				and overhead_rect.end.y <= head_screen.y + 6.0
				and head_screen.y - overhead_rect.end.y <= 18.0,
				str(battler.name) + " overhead group should sit directly above that battler's head."):
			return
		var feet_screen: Vector2 = canvas_xform * battler.global_position
		if not _expect(feet_screen.y >= top_strip.get_global_rect().end.y
				and feet_screen.y <= preview_bar.get_global_rect().position.y
				and overhead_rect.position.y >= top_strip.get_global_rect().end.y - 1.0
				and overhead_rect.end.y <= preview_bar.get_global_rect().position.y + 1.0
				and overhead_rect.end.y <= bottom_menu.get_global_rect().position.y,
				str(battler.name) + " and its overhead group should stay between the turn strip and bottom UI."):
			return
		for other in overhead_rects:
			if not _expect(not other.intersects(overhead_rect),
					str(battler.name) + " overhead group should not overlap another battler's labels."):
				return
		overhead_rects.append(overhead_rect)
		if battler.target_arrow != null and battler.target_arrow.visible:
			visible_arrows += 1
	if not _expect(visible_arrows == 1,
			"A 4v4 encounter should show only one target arrow over the selected target."):
		return
	var fill_rect: ColorRect = encounter_battle.ally_battlers[0].hp_fill
	if not _expect(fill_rect != null and fill_rect.visible and fill_rect.color.g > 0.6 and fill_rect.size.x > 40.0,
			"A full HP bar should use a clearly visible green fill."):
		return

	print("UI layout checks passed.")
	quit()


func _finish_dialogue() -> void:
	var dialogue_manager := root.get_node("DialogueManager")
	var guard := 0
	while dialogue_manager.is_dialogue_active() and guard < 32:
		if dialogue_manager.is_waiting_for_choice():
			dialogue_manager.choose_dialogue_option(0)
		else:
			dialogue_manager.advance_dialogue()
		guard += 1
		await process_frame


func _party_setups() -> Array[Dictionary]:
	return [
		_setup("hero", "res://data/characters/hero.tres", "Hero", 22),
		_setup("vanguard", "res://data/characters/vanguard.tres", "Vanguard", 8),
		_setup("mage", "res://data/characters/mage.tres", "Mage", 12),
		_setup("scout", "res://data/characters/scout.tres", "Scout", 18),
	]


func _enemy_setups() -> Array[Dictionary]:
	return [
		_setup("goblin", "res://data/characters/goblin.tres", "Goblin", 10),
		_setup("wolf", "res://data/characters/wolf.tres", "Wolf", 12),
		_setup("slime", "res://data/characters/slime.tres", "Slime", 8),
		_setup("assassin", "res://data/characters/assassin.tres", "Assassin", 16),
	]


func _setup(preset: String, path: String, fighter_name: String, momentum: int) -> Dictionary:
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


func _status_fits(label: Label, status_text: String) -> bool:
	if label == null:
		return _expect(false, "A 4v4 battler should expose a debug stat line.")
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_width := font.get_string_size(status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return _expect(text_width <= maxf(label.size.x, 60.0) + 0.5,
			"4v4 stat text should show Momentum, Skill, Grit, and Motive without clipping: " + status_text)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
