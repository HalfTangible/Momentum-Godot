extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var battle: Node = load("res://scenes/battle.tscn").instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame
	await process_frame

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
	var ally_hp: ProgressBar = battle.ally_battlers[0].get_node("HeadHud/HpBar")
	if not _expect(ally_hp != null, "Each battler should have an HP bar above their head."):
		return

	battle.queue_free()
	await process_frame

	var game_state := root.get_node("GameState")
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
		var stat_label: Label = battler.get_node("HeadHud/StatLine")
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

	print("UI layout checks passed.")
	quit()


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
	return _expect(text_width <= maxf(label.size.x, 80.0) + 0.5,
			"4v4 stat text should show Momentum, Skill, Grit, and Motive without clipping: " + status_text)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
