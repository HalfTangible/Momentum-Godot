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
	print("UI layout checks passed.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true
