extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var battle: Control = load("res://scenes/battle.tscn").instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame

	var viewport_rect := Rect2(Vector2.ZERO, Vector2(480, 270))
	var combatants: HBoxContainer = battle.get_node("BattleMargin/BattleLayout/Combatants")
	for card_name in ["PlayerCard", "EnemyCard"]:
		var card: Control = combatants.get_node(card_name)
		if not _expect(viewport_rect.encloses(card.get_global_rect()),
				card_name + " should stay within the game viewport."):
			return

	var ability_menu: PanelContainer = battle.get_node("BattleMargin/BattleLayout/AbilityMenu")
	var ability_buttons: HFlowContainer = ability_menu.get_node("AbilityButtons")
	if not _expect(ability_menu.size.x <= 480, "Ability menu should fit the viewport width."):
		return
	if not _expect(ability_buttons.size.x <= ability_menu.size.x,
			"Ability buttons should use the available menu width."):
		return
	for button in ability_buttons.get_children():
		if not _expect(viewport_rect.encloses(button.get_global_rect()),
				button.text + " should be visible inside the viewport."):
			return
	var pass_button: Button = ability_buttons.get_node_or_null("PassButton")
	if not _expect(pass_button != null and pass_button.text == "Pass",
			"The player ability bar should include a Pass button."):
		return

	battle._show_category_abilities(AbilityDefinition.Category.OFFENSIVE)
	await process_frame
	var ability_rows: Array[float] = []
	if not _expect(ability_buttons.get_child_count() == 5,
			"All offensive abilities should be available in the ability menu."):
		return
	for button in ability_buttons.get_children():
		if not _expect(viewport_rect.encloses(button.get_global_rect()),
				button.text + " should remain visible in the ability menu."):
			return
		if not ability_rows.has(button.position.y):
			ability_rows.append(button.position.y)
	if not _expect(ability_rows.size() > 1, "Ability buttons should wrap onto another row."):
		return

	battle.queue_free()
	await process_frame

	var game_state := root.get_node("GameState")
	game_state.begin_combat_test(_party_setups(), _enemy_setups())
	await process_frame
	await process_frame
	var party_battle := current_scene
	if not _expect(party_battle != null and party_battle.allies.size() == 4 and party_battle.enemies.size() == 4,
			"A 4v4 Quick Test should load four allies and four enemies."):
		return
	var party_allies: HBoxContainer = party_battle.get_node("BattleMargin/BattleLayout/AllySlots")
	var party_enemies: HBoxContainer = party_battle.get_node("BattleMargin/BattleLayout/EnemySlots")
	if not _expect(party_allies.get_child_count() == 4 and party_enemies.get_child_count() == 4,
			"The 4v4 placeholder layout should show four cards per side."):
		return
	for card in party_allies.get_children() + party_enemies.get_children():
		if not _expect(viewport_rect.encloses(card.get_global_rect()),
				str(card.name) + " should stay within the 4v4 viewport."):
			return
	var party_menu: PanelContainer = party_battle.get_node("BattleMargin/BattleLayout/AbilityMenu")
	if not _expect(viewport_rect.encloses(party_menu.get_global_rect()),
			"The 4v4 ability menu should stay inside the viewport."):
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
	for index in range(party_battle.allies.size()):
		if not _status_fits(party_battle.ally_status_labels[index], party_battle._status_text(party_battle.allies[index])):
			return
	for index in range(party_battle.enemies.size()):
		if not _status_fits(party_battle.enemy_status_labels[index], party_battle._status_text(party_battle.enemies[index])):
			return
	for card in party_allies.get_children() + party_enemies.get_children():
		if not _expect(viewport_rect.encloses(card.get_global_rect()),
				str(card.name) + " should stay within the 4v4 viewport with defense badges."):
			return
		var badges: Control = card.find_child("DefenseBadges", true, false)
		if badges != null and badges.visible:
			if not _expect(card.get_global_rect().encloses(badges.get_global_rect()),
					str(card.name) + " defense badges should fit inside the fighter card."):
				return
			for badge in badges.get_children():
				if badge.visible and not _expect(viewport_rect.encloses(badge.get_global_rect()),
						str(card.name) + " " + str(badge.name) + " should stay inside the viewport."):
					return
	if not _expect(viewport_rect.encloses(party_menu.get_global_rect()),
			"The 4v4 ability menu should stay inside the viewport after defense badges appear."):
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
		return _expect(false, "A 4v4 fighter card should expose a status label.")
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var text_width := font.get_string_size(status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return _expect(text_width <= label.size.x + 0.5,
			"4v4 status text should show Momentum, Skill, Grit, and Motive without clipping: " + status_text)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
