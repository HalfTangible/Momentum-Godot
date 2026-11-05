extends Control

const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")
const HERO_SHEET: CharacterSheet = preload("res://data/characters/hero.tres")
const ENEMY_SHEETS: Dictionary = {
	"goblin": preload("res://data/characters/goblin.tres"),
	"wolf": preload("res://data/characters/wolf.tres"),
	"slime": preload("res://data/characters/slime.tres"),
}

var player: Dictionary
var enemy: Dictionary
var player_health_bar: ProgressBar
var enemy_health_bar: ProgressBar
var player_health_label: Label
var enemy_health_label: Label
var player_status_label: Label
var enemy_status_label: Label
var turn_label: Label
var log_label: RichTextLabel
var command_row: HFlowContainer
var log_lines: Array[String] = []
var player_turn := false
var battle_over := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var enemy_key := str(GameState.current_enemy_name).to_lower()
	var enemy_sheet: CharacterSheet = ENEMY_SHEETS.get(enemy_key, ENEMY_SHEETS["goblin"])
	player = HERO_SHEET.create_runtime_combatant()
	enemy = enemy_sheet.create_runtime_combatant()
	_build_ui()
	_add_log(enemy["name"] + " appeared from the trees!")
	_update_combatant_cards()
	_advance_until_player_turn()


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.055, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.name = "BattleMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "BattleLayout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 3)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := Label.new()
	title.text = "MOMENTUM  /  ENCOUNTER"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.92, 0.85, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	turn_label = Label.new()
	turn_label.text = "Preparing..."
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	turn_label.add_theme_font_size_override("font_size", 11)
	turn_label.add_theme_color_override("font_color", Color(0.8, 0.91, 0.73))
	header.add_child(turn_label)

	var combatants := HBoxContainer.new()
	combatants.name = "Combatants"
	combatants.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combatants.add_theme_constant_override("separation", 5)
	layout.add_child(combatants)
	combatants.add_child(_make_combatant_card(player, true))
	combatants.add_child(_make_combatant_card(enemy, false))

	var log_panel := PanelContainer.new()
	log_panel.name = "BattleLog"
	log_panel.custom_minimum_size = Vector2(0, 34)
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = false
	log_label.fit_content = false
	log_label.scroll_following = true
	log_label.custom_minimum_size = Vector2(0, 26)
	log_label.add_theme_font_size_override("normal_font_size", 10)
	log_label.add_theme_color_override("default_color", Color(0.86, 0.9, 0.84))
	log_panel.add_child(log_label)

	var command_panel := PanelContainer.new()
	command_panel.name = "AbilityMenu"
	command_panel.custom_minimum_size = Vector2(0, 108)
	command_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.14, 0.12)))
	layout.add_child(command_panel)
	command_row = HFlowContainer.new()
	command_row.name = "AbilityButtons"
	command_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	command_row.add_theme_constant_override("h_separation", 4)
	command_row.add_theme_constant_override("v_separation", 3)
	command_panel.add_child(command_row)
	_show_categories()


func _make_combatant_card(combatant: Dictionary, is_player: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "PlayerCard" if is_player else "EnemyCard"
	card.custom_minimum_size = Vector2(0, 68)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.11, 0.17, 0.15) if is_player else Color(0.19, 0.12, 0.12))
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var portrait := TextureRect.new()
	var frame := AtlasTexture.new()
	frame.atlas = IDLE_SHEET
	frame.region = Rect2(0, 0, 64, 64)
	portrait.texture = frame
	portrait.custom_minimum_size = Vector2(34, 48)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_player:
		portrait.modulate = Color(1.0, 0.72, 0.68)
	row.add_child(portrait)

	var stats := VBoxContainer.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 2)
	row.add_child(stats)
	var name_label := Label.new()
	name_label.text = combatant["name"]
	name_label.add_theme_font_size_override("font_size", 13)
	stats.add_child(name_label)

	var health_label := Label.new()
	health_label.text = "HP: 100 / 100"
	health_label.add_theme_font_size_override("font_size", 10)
	stats.add_child(health_label)
	var health_bar := ProgressBar.new()
	health_bar.max_value = combatant["max_health"]
	health_bar.value = combatant["health"]
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(0, 8)
	stats.add_child(health_bar)
	var status_label := Label.new()
	status_label.add_theme_font_size_override("font_size", 9)
	status_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.73))
	stats.add_child(status_label)

	if is_player:
		player_health_bar = health_bar
		player_health_label = health_label
		player_status_label = status_label
	else:
		enemy_health_bar = health_bar
		enemy_health_label = health_label
		enemy_status_label = status_label
	return card


func _show_categories() -> void:
	_clear_command_row()
	if battle_over:
		var return_button := _make_button("Return to forest", Vector2(150, 40))
		return_button.pressed.connect(_return_to_forest)
		command_row.add_child(return_button)
		return
	if not player_turn:
		var waiting := Label.new()
		waiting.text = "Waiting for the enemy..."
		waiting.add_theme_color_override("font_color", Color(0.79, 0.84, 0.74))
		command_row.add_child(waiting)
		return

	var categories: Array[Dictionary] = [
		{"name": "Offensive", "value": AbilityDefinition.Category.OFFENSIVE},
		{"name": "Defensive", "value": AbilityDefinition.Category.DEFENSIVE},
		{"name": "Utility", "value": AbilityDefinition.Category.UTILITY},
	]
	for category in categories:
		var button := _make_button(category["name"], Vector2(112, 38))
		button.pressed.connect(_show_category_abilities.bind(category["value"]))
		command_row.add_child(button)


func _show_category_abilities(category: AbilityDefinition.Category) -> void:
	if not player_turn or battle_over:
		return
	_clear_command_row()
	var back_button := _make_button("Back", Vector2(66, 42))
	back_button.pressed.connect(_show_categories)
	command_row.add_child(back_button)

	for ability in player["abilities"]:
		if ability.category != category:
			continue
		var button := _make_button(
			ability.ability_name + "\n" + str(ability.momentum_cost) + " Momentum",
			Vector2(118, 48)
		)
		button.pressed.connect(_select_ability.bind(ability))
		command_row.add_child(button)


func _clear_command_row() -> void:
	for child in command_row.get_children():
		child.queue_free()


func _make_button(text: String, minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", 12)
	return button


func _select_ability(ability: AbilityDefinition) -> void:
	if not player_turn or battle_over:
		return
	player_turn = false
	var target_is_enemy := ability.category == AbilityDefinition.Category.OFFENSIVE
	var target: Dictionary = enemy if target_is_enemy else player
	if ability.delivery == AbilityDefinition.Delivery.DELAYED:
		_cast_spell(player, target_is_enemy, ability)
	else:
		_execute_ability(player, target, ability)
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _advance_until_player_turn() -> void:
	while not battle_over:
		if _check_battle_end():
			return
		player_turn = int(player["momentum"]) >= int(enemy["momentum"])
		if player_turn:
			if _resolve_pending_spell(player):
				_finish_action()
				if _check_battle_end():
					return
				continue
			turn_label.text = "Your turn"
			_show_categories()
			_update_combatant_cards()
			return

		turn_label.text = enemy["name"] + " is acting..."
		_show_categories()
		_update_combatant_cards()
		await get_tree().create_timer(0.65).timeout
		if _resolve_pending_spell(enemy):
			_finish_action()
			if _check_battle_end():
				return
			continue
		var ability: AbilityDefinition = _choose_enemy_ability()
		var target: Dictionary = player if ability.category == AbilityDefinition.Category.OFFENSIVE else enemy
		if ability.delivery == AbilityDefinition.Delivery.DELAYED:
			_cast_spell(enemy, false, ability)
			_finish_action()
			continue
		_execute_ability(enemy, target, ability)
		_finish_action()


func _choose_enemy_ability() -> AbilityDefinition:
	var options: Array[AbilityDefinition] = []
	for ability in enemy["abilities"]:
		if ability.category == AbilityDefinition.Category.OFFENSIVE:
			options.append(ability)
	if int(enemy["health"]) < 45:
		for ability in enemy["abilities"]:
			if ability.category == AbilityDefinition.Category.DEFENSIVE:
				options.append(ability)
	return options.pick_random()


func _cast_spell(user: Dictionary, target_is_enemy: bool, ability: AbilityDefinition) -> void:
	var cast_momentum: int = user["momentum"]
	user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	user["pending_spells"].append({
		"ability": ability,
		"target_is_enemy": target_is_enemy,
		"momentum_at_cast": cast_momentum,
	})
	_add_log(user["name"] + " begins casting " + ability.ability_name
		+ " at " + str(cast_momentum) + " Momentum.")
	_update_combatant_cards()


func _resolve_pending_spell(user: Dictionary) -> bool:
	if user["pending_spells"].is_empty():
		return false
	var pending: Dictionary = user["pending_spells"].pop_front()
	var target: Dictionary
	if pending["target_is_enemy"]:
		target = enemy
	else:
		target = player
	_add_log(user["name"] + " unleashes " + pending["ability"].ability_name + "!")
	_execute_ability(
		user,
		target,
		pending["ability"],
		pending["momentum_at_cast"],
		false
	)
	return true


func _execute_ability(
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	momentum_snapshot: int = -1,
	pay_momentum: bool = true
) -> void:
	if ability.momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + ability.momentum_bonus
		_add_log(user["name"] + " builds " + str(ability.momentum_bonus) + " Momentum.")

	if ability.damage > 0:
		for hit in range(ability.hits):
			if int(target["health"]) <= 0:
				break
			var attack_momentum := int(user["momentum"]) if momentum_snapshot < 0 else momentum_snapshot
			var overwhelming := _is_overwhelming(user, target, attack_momentum)
			if overwhelming:
				_add_log("Overwhelming! " + user["name"] + "'s hit breaks through.")
			var damage := ability.damage * (2 if overwhelming else 1)
			_apply_damage(target, damage)
			_add_log(user["name"] + " hits with " + ability.ability_name + " for "
				+ str(damage) + " damage.")
			if pay_momentum and ability.momentum_cost_per_hit:
				user["momentum"] = int(user["momentum"]) - ability.momentum_cost

	if ability.shield_amount > 0:
		user["shield"] = int(user["shield"]) + ability.shield_amount
		_add_log(user["name"] + " gains " + str(ability.shield_amount) + " shield.")
	if ability.grit_amount > 0:
		user["grit"] = ability.grit_amount
		_add_log(user["name"] + " braces against the next round of attacks.")
	if ability.ward_amount > 0:
		user["wards"] = int(user["wards"]) + ability.ward_amount
		_add_log(user["name"] + " prepares " + str(ability.ward_amount) + " ward.")

	if pay_momentum and not ability.momentum_cost_per_hit:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	_update_combatant_cards()


func _is_overwhelming(user: Dictionary, target: Dictionary, momentum_value: int) -> bool:
	return momentum_value + int(user["skill"]) \
		>= int(target["momentum"]) + int(target["skill"]) * 2


func _apply_damage(target: Dictionary, incoming_damage: int) -> void:
	if int(target["wards"]) > 0:
		target["wards"] = int(target["wards"]) - 1
		_add_log(target["name"] + "'s ward cancels a hit.")
		return

	var damage := incoming_damage
	if int(target["shield"]) > 0:
		var absorbed := mini(int(target["shield"]), damage)
		target["shield"] = int(target["shield"]) - absorbed
		damage -= absorbed
	if damage > 0 and int(target["grit"]) > 0:
		damage = maxi(1, damage - int(target["grit"]))
	target["health"] = maxi(0, int(target["health"]) - damage)


func _finish_action() -> void:
	if int(player["momentum"]) <= 0 or int(enemy["momentum"]) <= 0:
		while (int(player["momentum"]) <= 0 or int(enemy["momentum"]) <= 0) \
				and int(player["health"]) > 0 and int(enemy["health"]) > 0:
			if int(player["health"]) > 0:
				player["momentum"] = int(player["momentum"]) + int(player["motive"])
			if int(enemy["health"]) > 0:
				enemy["momentum"] = int(enemy["momentum"]) + int(enemy["motive"])
		player["grit"] = 0
		enemy["grit"] = 0
		_add_log("New round: Momentum restored.")
	_update_combatant_cards()


func _check_battle_end() -> bool:
	if battle_over:
		return true
	if int(enemy["health"]) <= 0:
		battle_over = true
		player_turn = false
		turn_label.text = "Victory!"
		_add_log(enemy["name"] + " is defeated.")
		_show_categories()
		return true
	if int(player["health"]) <= 0:
		battle_over = true
		player_turn = false
		turn_label.text = "Defeat"
		_add_log("Hero is down. Return to the forest to regroup.")
		_show_categories()
		return true
	return false


func _return_to_forest() -> void:
	GameState.finish_battle(int(enemy["health"]) <= 0)


func _update_combatant_cards() -> void:
	if player_health_bar == null:
		return
	player_health_bar.value = int(player["health"])
	enemy_health_bar.value = int(enemy["health"])
	player_health_label.text = "HP: %d / %d" % [player["health"], player["max_health"]]
	enemy_health_label.text = "HP: %d / %d" % [enemy["health"], enemy["max_health"]]
	player_status_label.text = _status_text(player)
	enemy_status_label.text = _status_text(enemy)
	if player["health"] > 0 and enemy["health"] > 0:
		turn_label.text = "Your turn" if player_turn else "Enemy momentum: " + str(enemy["momentum"])


func _status_text(combatant: Dictionary) -> String:
	var text := "Momentum: " + str(combatant["momentum"])
	if int(combatant["shield"]) > 0:
		text += "  Shield: " + str(combatant["shield"])
	if int(combatant["wards"]) > 0:
		text += "  Ward: " + str(combatant["wards"])
	return text


func _add_log(message: String) -> void:
	log_lines.append(message)
	while log_lines.size() > 3:
		log_lines.pop_front()
	if log_label != null:
		log_label.text = "\n".join(log_lines)


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.35, 0.44, 0.36, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style
